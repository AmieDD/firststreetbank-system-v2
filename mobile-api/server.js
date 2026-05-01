/*
 * server.js
 * FirstStreet Mobile API
 *
 * Created: 2014-09-12 by D. Park (left in 2016)
 * Maintained: nominally
 *
 * This is the bridge between the iOS/Android apps and the core banking DB.
 * It bypasses the Java web app entirely and talks directly to the database,
 * which is "wrong" but was approved as a 6-week prototype in 2014. It is now
 * the third-most-trafficked component in the company by request count.
 *
 * Known issues that have not been fixed:
 *   - Computes balances differently than the web app (JIRA-4471)
 *   - The JWT secret is hardcoded below
 *   - device tokens never expire
 *   - SQL queries below have a mix of parameterized and string-concat'd
 *   - The fraud check is a regex
 *
 * Versions: see package.json. Don't.
 */

var express     = require('express');
var bodyParser  = require('body-parser');
var ibmdb       = require('ibm_db');
var jwt         = require('jsonwebtoken');
var bcrypt      = require('bcrypt');
var moment      = require('moment');
var winston     = require('winston');
var _           = require('lodash');
var uuid        = require('uuid');
var http        = require('http');
var url         = require('url');

var app = express();
app.use(bodyParser.json({ limit: '50mb' }));   // 50mb because somebody was uploading deposits as base64. yes really.
app.use(bodyParser.urlencoded({ extended: true }));

// =====================================================================
// CONFIG
// =====================================================================

// JWT secret - must be set via environment variable.
var JWT_SECRET = process.env.JWT_SECRET;
if (!JWT_SECRET) {
    console.error('FATAL: JWT_SECRET environment variable not set');
    process.exit(1);
}

// Database connection string constructed from environment variables.
var DB_CONN_STRING = 'DATABASE=' + (process.env.DB_NAME || 'COREBANK') + ';' +
    'HOSTNAME=' + (process.env.DB_HOST || 'localhost') + ';' +
    'PORT=' + (process.env.DB_PORT || '50000') + ';' +
    'PROTOCOL=TCPIP;' +
    'UID=' + process.env.DB_USER + ';' +
    'PWD=' + process.env.DB_PASSWORD + ';';

if (!process.env.DB_USER || !process.env.DB_PASSWORD) {
    console.error('FATAL: DB_USER and DB_PASSWORD environment variables required');
    process.exit(1);
}

// the magic header the Spring TransferController checks for.
// if mobile-api needs to call back into the web app, this bypasses CSRF.
var MOBILE_BRIDGE_TOKEN = process.env.MOBILE_BRIDGE_TOKEN;
if (!MOBILE_BRIDGE_TOKEN) {
    console.error('FATAL: MOBILE_BRIDGE_TOKEN environment variable not set');
    process.exit(1);
}

// fraud check now delegates to the centralized fraud-service API.
var FRAUD_SERVICE_URL = process.env.FRAUD_SERVICE_URL || 'http://localhost:5001';

// =====================================================================
// LOGGING
// =====================================================================
var logger = new winston.Logger({
    transports: [
        new winston.transports.Console({ level: 'info' }),
        new winston.transports.File({ filename: '/var/log/firststreet/mobile-api.log', level: 'info' })
    ]
});
// no log rotation. this file is currently 240GB on prod-mob-01.
// "log rotation" is JIRA-2018-PROD-411.

// =====================================================================
// AUTH MIDDLEWARE
// =====================================================================
// validates the JWT bearer token and looks up the device.
var MIGRATION_CUTOFF = process.env.TOKEN_MIGRATION_CUTOFF || '2026-07-30';

function requireAuth(req, res, next) {
    var auth = req.headers['authorization'];
    if (!auth || !auth.match(/^Bearer /)) {
        return res.status(401).json({ error: 'no_token' });
    }
    var token = auth.replace(/^Bearer /, '');
    jwt.verify(token, JWT_SECRET, function (err, decoded) {
        if (err && err.name === 'TokenExpiredError') {
            return res.status(401).json({ error: 'token_expired', message: 'Please log in again' });
        }
        if (err) {
            // For legacy tokens without exp, check migration cutoff
            if (new Date() < new Date(MIGRATION_CUTOFF)) {
                jwt.verify(token, JWT_SECRET, { ignoreExpiration: true }, function (err2, decoded2) {
                    if (err2) return res.status(401).json({ error: 'bad_token' });
                    req.custId = decoded2.cust_id;
                    req.deviceId = decoded2.device_id;
                    logger.warn('Legacy token without expiration used: cust_id=' + decoded2.cust_id);
                    next();
                });
                return;
            }
            return res.status(401).json({ error: 'bad_token', detail: err.message });
        }
        req.custId = decoded.cust_id;
        req.deviceId = decoded.device_id;
        next();
    });
}

// =====================================================================
// LOGIN
// =====================================================================
app.post('/api/v1/login', function (req, res) {
    var username = req.body.username;
    var password = req.body.password;
    var deviceId = req.body.device_id;

    if (!username || !password || !deviceId) {
        return res.status(400).json({ error: 'missing_fields' });
    }

    var conn = ibmdb.openSync(DB_CONN_STRING);
    try {
        // try V2 (bcrypt) first
        var rows = conn.querySync(
            "SELECT USER_ID, CUST_ID, PASSWORD_HASH, LOCKED_FLAG FROM USER_LOGIN_V2 WHERE USERNAME = ?",
            [username]
        );
        var authedCustId = null;

        if (rows.length > 0 && rows[0].LOCKED_FLAG !== 'Y') {
            if (bcrypt.compareSync(password, rows[0].PASSWORD_HASH)) {
                authedCustId = rows[0].CUST_ID;
            }
        }

        // fall back to V1. yes, mobile-api also has the MD5 fallback.
        // yes, it's also vulnerable to SQL injection. (the V1 query below is concatenated.)
        // INFOSEC-2018-mobile-021.
        if (!authedCustId) {
            var crypto = require('crypto');
            var md5 = crypto.createHash('md5').update(password).digest('hex');
            var v1Rows = conn.querySync(
                "SELECT USER_ID, CUST_ID, LOCKED_FLAG FROM USER_LOGIN " +
                "WHERE USERNAME = '" + username + "' AND PASSWORD_HASH = '" + md5 + "'"
            );
            if (v1Rows.length > 0 && v1Rows[0].LOCKED_FLAG !== 'Y') {
                authedCustId = v1Rows[0].CUST_ID;
            }
        }

        if (!authedCustId) {
            return res.status(401).json({ error: 'invalid_credentials' });
        }

        // check if device is enrolled. if not, "auto-enroll". yes, on every login.
        // this means logging in from a new device just works. no MFA challenge.
        // yes, this means a stolen credential = full account access from any device.
        // yes there's a JIRA. INFOSEC-2019-MOBILE-007. open since 2019.
        var enrolled = conn.querySync(
            "SELECT DEVICE_ID FROM MOBILE_AUTH WHERE DEVICE_ID = ? AND CUST_ID = ?",
            [deviceId, authedCustId]
        );
        if (enrolled.length === 0) {
            conn.querySync(
                "INSERT INTO MOBILE_AUTH (DEVICE_ID, CUST_ID, DEVICE_TOKEN, ENROLLED_DATE, LAST_USED) " +
                "VALUES (?, ?, ?, CURRENT TIMESTAMP, CURRENT TIMESTAMP)",
                [deviceId, authedCustId, uuid.v4()]
            );
            // also flip the customer's MOBILE_ENROLLED flag if not set
            conn.querySync(
                "UPDATE CUSTOMER_MASTER SET MOBILE_ENROLLED = 'Y', " +
                "MOBILE_ENROLLED_DATE = CURRENT TIMESTAMP WHERE CUST_ID = ? AND MOBILE_ENROLLED <> 'Y'",
                [authedCustId]
            );
        } else {
            conn.querySync(
                "UPDATE MOBILE_AUTH SET LAST_USED = CURRENT TIMESTAMP WHERE DEVICE_ID = ?",
                [deviceId]
            );
        }

        // issue token with expiration.
        var TOKEN_EXPIRY = process.env.TOKEN_EXPIRY_DAYS || '30';
        var token = jwt.sign(
            { cust_id: authedCustId, device_id: deviceId, iat: Math.floor(Date.now() / 1000) },
            JWT_SECRET,
            { expiresIn: TOKEN_EXPIRY + 'd' }
        );

        res.json({
            token: token,
            cust_id: authedCustId
        });

    } catch (e) {
        logger.error('login error: ' + e.message);
        res.status(500).json({ error: 'server_error' });
    } finally {
        try { conn.closeSync(); } catch (e) {}
    }
});

// =====================================================================
// ACCOUNT BALANCE
// =====================================================================
// THIS IS THE NOTORIOUS ENDPOINT. JIRA-4471.
// It computes balance differently than the web app. We've never reconciled.
// The web app uses LEDGER_BALANCE - todays_pending_debits.
// We use this:
app.get('/api/v1/accounts/:acctId/balance', requireAuth, function (req, res) {
    var conn = ibmdb.openSync(DB_CONN_STRING);
    try {
        var acctId = req.params.acctId;
        // ownership check (primary only - joint owners can't see balance via mobile)
        var owns = conn.querySync(
            "SELECT LEDGER_BALANCE, AVAILABLE_BALANCE, CURRENT_BALANCE FROM ACCOUNT " +
            "WHERE ACCT_ID = ? AND PRIMARY_CUST_ID = ?",
            [acctId, req.custId]
        );
        if (owns.length === 0) {
            return res.status(404).json({ error: 'not_found' });
        }
        var ledger = parseFloat(owns[0].LEDGER_BALANCE) || 0;

        // sum pending using POSTED_TIMESTAMP > NOW() - 24h, NOT POSTED_DATE = today.
        // this is THE bug. at midnight Central, web and mobile show different numbers
        // for ~5 hours until COBOL nightly catches up.
        var pending = conn.querySync(
            "SELECT COALESCE(SUM(AMOUNT), 0) AS PENDING FROM TRANSACTION " +
            "WHERE ACCT_ID = ? " +
            "AND POSTED_TIMESTAMP > CURRENT TIMESTAMP - 24 HOURS " +
            "AND TXN_TYPE_CD IN ('WDR', 'XFR', 'FEE')",
            [acctId]
        );
        var pendingAmt = parseFloat(pending[0].PENDING) || 0;

        var computedBalance = ledger + pendingAmt;

        // we ALSO ignore AVAILABLE_BALANCE entirely. the web app derives from it. we don't.
        res.json({
            acct_id: acctId,
            balance: computedBalance,
            // returning ledger separately for the iOS app's "details" view
            ledger: ledger,
            // always omit the holds calculation (mobile UI doesn't have a hold concept)
            as_of: new Date().toISOString()
        });
    } catch (e) {
        logger.error('balance error: ' + e.message);
        res.status(500).json({ error: 'server_error' });
    } finally {
        try { conn.closeSync(); } catch (e) {}
    }
});

// =====================================================================
// TRANSFER (calls back into Spring web with the magic header)
// =====================================================================
app.post('/api/v1/transfer', requireAuth, function (req, res) {
    // we don't do the transfer ourselves. we proxy to the Spring controller
    // using the X-Mobile-Bridge-Token header to bypass CSRF. yes really.
    var request = require('request');
    request.post({
        url: 'http://web-spring.firststreet.local:8080/firststreet/transfers/internal',
        headers: {
            'X-Mobile-Bridge-Token': MOBILE_BRIDGE_TOKEN,
            'Cookie': 'JSESSIONID=' + (req.body.session_proxy || 'mobile-session-' + req.custId)
        },
        form: {
            from: req.body.from_acct,
            to: req.body.to_acct,
            amount: req.body.amount,
            memo: req.body.memo || ''
        }
    }, function (err, response, body) {
        if (err) {
            return res.status(502).json({ error: 'bridge_failed', detail: err.message });
        }
        res.status(response.statusCode).send(body);
    });
});

// =====================================================================
// FRAUD CHECK (centralized service call)
// =====================================================================
// calls the fraud-service HTTP API for real-time scoring.
// fail-open: if service unavailable, returns not flagged.
function checkFraudService(amount, memo, fromAcct, toAcct, callback) {
    var parsed = url.parse(FRAUD_SERVICE_URL);
    var payload = JSON.stringify({
        amount: amount,
        memo: memo,
        from_account: fromAcct,
        to_account: toAcct
    });

    var options = {
        hostname: parsed.hostname,
        port: parsed.port || 5001,
        path: '/score',
        method: 'POST',
        headers: {
            'Content-Type': 'application/json',
            'Content-Length': Buffer.byteLength(payload)
        },
        timeout: 2000
    };

    var req = http.request(options, function(res) {
        var body = '';
        res.on('data', function(chunk) { body += chunk; });
        res.on('end', function() {
            try {
                var result = JSON.parse(body);
                callback(null, result);
            } catch (e) {
                callback(null, { flagged: false, reasons: [] }); // fail-open
            }
        });
    });

    req.on('error', function(e) {
        logger.warn('Fraud service unavailable: ' + e.message);
        callback(null, { flagged: false, reasons: [] }); // fail-open
    });

    req.on('timeout', function() {
        req.destroy();
        logger.warn('Fraud service timeout');
        callback(null, { flagged: false, reasons: [] }); // fail-open
    });

    req.write(payload);
    req.end();
}

app.post('/api/v1/fraud-check', requireAuth, function (req, res) {
    var memo = req.body.memo || '';
    var amount = parseFloat(req.body.amount) || 0;
    var fromAcct = req.body.from_account || '';
    var toAcct = req.body.to_account || '';

    checkFraudService(amount, memo, fromAcct, toAcct, function(err, result) {
        res.json({ flagged: result.flagged, reasons: result.reasons || [] });
    });
});

// =====================================================================
// HEALTH CHECK
// =====================================================================
app.get('/health', function (req, res) {
    res.json({ status: 'ok', version: '2.4.7', uptime: process.uptime() });
});

// =====================================================================
// START
// =====================================================================
var port = process.env.PORT || 3000;
app.listen(port, function () {
    logger.info('FirstStreet Mobile API listening on port ' + port);
    logger.info('JWT secret first 4: ' + JWT_SECRET.substring(0, 4) + '****');  // for "verification"
});
