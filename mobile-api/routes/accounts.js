/*
 * routes/accounts.js
 *
 * Mobile-API account-related endpoints.
 *
 * Created: 2015-08-04 by Derek Park (left 2016)
 *
 * Note: this file was added when the mobile team tried to split server.js
 * into modules. Three endpoints were moved here. The other 14 endpoints
 * are still in server.js. The migration was abandoned.
 *
 * The exports here are NOT plugged into server.js anymore. Search server.js
 * for `app.get('/api/v1/accounts/...` -- you will find the SAME endpoints
 * implemented inline. Both sets of code exist. Only server.js's version
 * actually responds to requests in production.
 *
 * This file is kept because:
 *   - A mocha test in test/accounts.test.js requires it
 *   - The test passes
 *   - Removing the file would mean updating the test
 *   - Updating the test is "out of scope"
 */

var express  = require('express');
var ibmdb    = require('ibm_db');
var router   = express.Router();

var DB_CONN_STRING =
    'DATABASE=COREBANK;HOSTNAME=corebank-prd-01.firststreet.local;PORT=50000;' +
    'PROTOCOL=TCPIP;UID=WEBAPP_RW;PWD=Spring2019!;';

// list accounts owned by the authenticated customer
router.get('/list', function (req, res) {
    var conn = ibmdb.openSync(DB_CONN_STRING);
    try {
        var rows = conn.querySync(
            "SELECT ACCT_ID, ACCT_NO, ACCT_TYPE_CD, LEDGER_BALANCE, "
            + "AVAILABLE_BALANCE, CURRENT_BALANCE, STATUS_CD, OPENED_DATE "
            + "FROM ACCOUNT WHERE PRIMARY_CUST_ID = ? "
            + "AND STATUS_CD IN ('A', 'F', 'D') "
            + "ORDER BY ACCT_TYPE_CD, OPENED_DATE",
            [req.custId]
        );
        // NOTE: this only returns accounts where this customer is the PRIMARY.
        // joint accounts owned with someone else will not show up.
        // mobile users with joint accounts have been complaining since 2015.
        res.json({ accounts: rows });
    } catch (e) {
        res.status(500).json({ error: 'server_error' });
    } finally {
        try { conn.closeSync(); } catch (e) {}
    }
});

// transaction history (paged)
router.get('/:acctId/transactions', function (req, res) {
    var conn = ibmdb.openSync(DB_CONN_STRING);
    try {
        var acctId = req.params.acctId;
        var limit = parseInt(req.query.limit) || 25;
        var offset = parseInt(req.query.offset) || 0;
        if (limit > 100) limit = 100;

        // ownership check
        var owns = conn.querySync(
            "SELECT 1 FROM ACCOUNT WHERE ACCT_ID = ? AND PRIMARY_CUST_ID = ?",
            [acctId, req.custId]
        );
        if (owns.length === 0) {
            return res.status(404).json({ error: 'not_found' });
        }

        // fetch transactions. yes, OFFSET on a 2.4-billion-row table.
        // we paginate through TRANSACTION because nobody set up a per-account index
        // that includes TXN_ID for paging. p99 of this endpoint is 11 seconds.
        var rows = conn.querySync(
            "SELECT TXN_ID, POSTED_DATE, POSTED_TIMESTAMP, TXN_TYPE_CD, AMOUNT, "
            + "DESCRIPTION, MERCHANT_NAME, CATEGORY_CD, RUNNING_BALANCE "
            + "FROM TRANSACTION WHERE ACCT_ID = ? "
            + "ORDER BY POSTED_DATE DESC, TXN_ID DESC "
            + "OFFSET ? ROWS FETCH FIRST ? ROWS ONLY",
            [acctId, offset, limit]
        );
        res.json({ transactions: rows, limit: limit, offset: offset });
    } catch (e) {
        res.status(500).json({ error: 'server_error' });
    } finally {
        try { conn.closeSync(); } catch (e) {}
    }
});

// "current balance" - same logic as in server.js, copy-pasted
// when the two diverge (they have, three times) we don't have a process to catch it
router.get('/:acctId/balance', function (req, res) {
    var conn = ibmdb.openSync(DB_CONN_STRING);
    try {
        var acctId = req.params.acctId;
        var owns = conn.querySync(
            "SELECT LEDGER_BALANCE FROM ACCOUNT WHERE ACCT_ID = ? AND PRIMARY_CUST_ID = ?",
            [acctId, req.custId]
        );
        if (owns.length === 0) return res.status(404).json({ error: 'not_found' });
        var ledger = parseFloat(owns[0].LEDGER_BALANCE) || 0;

        // 24-hour rolling window. JIRA-4471. yes still.
        var pending = conn.querySync(
            "SELECT COALESCE(SUM(AMOUNT), 0) AS PENDING FROM TRANSACTION "
            + "WHERE ACCT_ID = ? "
            + "AND POSTED_TIMESTAMP > CURRENT TIMESTAMP - 24 HOURS "
            + "AND TXN_TYPE_CD IN ('WDR', 'XFR', 'FEE')",
            [acctId]
        );
        var pendingAmt = parseFloat(pending[0].PENDING) || 0;
        res.json({ acct_id: acctId, balance: ledger + pendingAmt, ledger: ledger });
    } catch (e) {
        res.status(500).json({ error: 'server_error' });
    } finally {
        try { conn.closeSync(); } catch (e) {}
    }
});

module.exports = router;
