<!-- markdownlint-disable-file -->
# Implementation Details: FirstStreet Bank System v2 — Security Remediation and Modernization

## Context Reference

Sources: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md

## Implementation Phase 1: P0 Security — SQL Injection Fix

<!-- parallelizable: true -->

### Step 1.1: Parameterize V1 login SQL query in LoginAction.java

Replace the string-concatenated SQL in the V1 fallback path with a PreparedStatement. The V1 path currently builds SQL via string concatenation, creating a textbook SQL injection vulnerability (INFOSEC-401, open since 2017).

Files:
* web-legacy/src/main/java/com/firststreet/web/LoginAction.java - Replace V1 SQL string concatenation with PreparedStatement

Discrepancy references:
* Addresses DR-01: SQL injection is the #1 priority from research

Success criteria:
* V1 login path uses PreparedStatement with parameter binding
* No string concatenation of user input into SQL
* Existing V1 users can still authenticate (functional equivalence)

Context references:
* web-legacy/src/main/java/com/firststreet/web/LoginAction.java (Lines 95-110) - V1 fallback section
* .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 120-125) - Finding #1

Dependencies:
* None (independent fix)

Implementation guidance:
```java
// REPLACE the V1 block that does string concatenation with:
if (!authenticated) {
    String sqlV1 = "SELECT USER_ID, CUST_ID, PASSWORD_HASH "
                 + "FROM USER_LOGIN WHERE USERNAME = ?";
    PreparedStatement psV1 = conn.prepareStatement(sqlV1);
    psV1.setString(1, username);
    ResultSet rsV1 = psV1.executeQuery();
    if (rsV1.next()) {
        String storedHash = rsV1.getString("PASSWORD_HASH");
        custId = rsV1.getLong("CUST_ID");
        // MD5 comparison (existing logic, preserving for backward compat)
        MessageDigest md = MessageDigest.getInstance("MD5");
        byte[] digest = md.digest(password.getBytes("UTF-8"));
        StringBuilder sb = new StringBuilder();
        for (byte b : digest) {
            sb.append(String.format("%02x", b));
        }
        if (sb.toString().equalsIgnoreCase(storedHash)) {
            authenticated = true;
            needsBcryptUpgrade = true;
        }
    }
    rsV1.close();
    psV1.close();
}
```

### Step 1.2: Validate fix compiles and V1 auth path still functions

Compile the legacy module with Ant to confirm no errors. Verify the V1 auth path logic is preserved (MD5 comparison against stored hash).

Files:
* web-legacy/build.xml - Build validation

Success criteria:
* `ant compile` succeeds without errors
* V1 auth logic is functionally equivalent (MD5 hash comparison preserved)

Dependencies:
* Step 1.1 completion

## Implementation Phase 2: P0 Security — Admin Console Authentication

<!-- parallelizable: true -->

### Step 2.1: Add session-based authentication check to AdminConsoleServlet

Add authentication and role verification at the top of `doGet()` and `doPost()` methods. Require a valid session with an authenticated admin user before any action proceeds.

Files:
* web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java - Add auth check

Discrepancy references:
* Addresses Research Finding #4 and #5: Admin console accessible without auth

Success criteria:
* All admin requests require valid session with admin role
* Unauthenticated requests receive 403 response
* No admin functionality accessible without passing auth check

Context references:
* web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java (Lines 1-80) - Current implementation with no auth
* web-legacy/src/main/java/com/firststreet/web/AuthFilter.java (Lines 1-80) - Existing auth pattern reference

Dependencies:
* None

Implementation guidance:
```java
// Add at the beginning of doGet() and doPost():
private boolean isAdminAuthenticated(HttpServletRequest req, HttpServletResponse res) throws IOException {
    HttpSession session = req.getSession(false);
    if (session == null) {
        res.sendError(HttpServletResponse.SC_FORBIDDEN, "Authentication required");
        return false;
    }
    Object userObj = session.getAttribute(BankConstants.SESSION_KEY_USER);
    if (userObj == null) {
        res.sendError(HttpServletResponse.SC_FORBIDDEN, "Authentication required");
        return false;
    }
    // Only branch staff string sessions can access admin
    if (!(userObj instanceof String)) {
        res.sendError(HttpServletResponse.SC_FORBIDDEN, "Admin access denied");
        return false;
    }
    String staffId = (String) userObj;
    if (!staffId.startsWith("BRANCH-") && !staffId.equals("ADMIN")) {
        res.sendError(HttpServletResponse.SC_FORBIDDEN, "Insufficient privileges");
        return false;
    }
    return true;
}
```

### Step 2.2: Add audit logging for all admin actions

Log every admin action (customer lookup, account lookup, query execution, password reset, override flip) with timestamp, staff identifier, action type, and parameters.

Files:
* web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java - Add logging

Success criteria:
* Every admin action writes an audit log entry
* Log includes: timestamp, staff session ID, action type, target ID/query
* Log is written to a file separate from general app logs

Context references:
* web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java (Lines 60-80) - Action dispatch

Dependencies:
* Step 2.1 (auth must be in place so staff ID is available for logging)

Implementation guidance:
```java
// Add audit logger
private static final java.util.logging.Logger AUDIT_LOG = 
    java.util.logging.Logger.getLogger("com.firststreet.admin.audit");

private void auditLog(HttpServletRequest req, String action, String details) {
    HttpSession session = req.getSession(false);
    String staffId = (session != null) ? String.valueOf(session.getAttribute(BankConstants.SESSION_KEY_USER)) : "UNKNOWN";
    String remoteAddr = req.getRemoteAddr();
    AUDIT_LOG.info(String.format("[ADMIN] staff=%s ip=%s action=%s details=%s", 
        staffId, remoteAddr, action, details));
}
```

### Step 2.3: Restrict admin to authenticated branch staff with role check

Ensure the "Run SELECT query" action is disabled (or restricted to read-only SELECT with no DDL/DML) and that override flips require confirmation.

Files:
* web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java - Restrict dangerous actions

Success criteria:
* Arbitrary SQL execution is disabled or restricted to SELECT-only with query validation
* Override flag changes require a reason parameter (logged)
* Password resets are logged with reason

Context references:
* web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java (Lines 65-80) - Action handlers

Dependencies:
* Step 2.1 and 2.2

## Implementation Phase 3: P0 Security — Credential Removal from Source

<!-- parallelizable: true -->

### Step 3.1: Remove production credentials from .env.example

Replace all real credentials with clearly-marked placeholders. Keep the file as documentation of required environment variables.

Files:
* .env.example - Replace real credentials with placeholders

Discrepancy references:
* Addresses Research Finding #3: All DB credentials hardcoded

Success criteria:
* No real passwords, keys, or secrets remain in .env.example
* File documents all required environment variables with placeholder format
* Comments explain where to obtain actual values

Context references:
* .env.example (Lines 1-50) - Current file with production credentials

Dependencies:
* None

Implementation guidance:
```bash
# Replace each credential line with placeholder format:
DB_PASSWORD=<REPLACE_WITH_ACTUAL_DB_PASSWORD>
JWT_SECRET=<REPLACE_WITH_GENERATED_SECRET_MIN_32_CHARS>
OPENAI_API_KEY=<REPLACE_WITH_OPENAI_API_KEY>
MAINFRAME_FTP_PASS=<REPLACE_WITH_FTP_PASSWORD>
BRANCH_ADMIN_PASS=<REPLACE_WITH_ADMIN_PASSWORD>
```

### Step 3.2: Refactor BankConstants.java to read DB credentials from system properties

Replace hardcoded credential constants with System.getProperty() calls that fall back to environment variables. Maintain compile-time constants for non-sensitive values.

Files:
* web-legacy/src/main/java/com/firststreet/web/BankConstants.java - Externalize credentials

Success criteria:
* DB_URL, DB_USER, DB_PASSWORD read from system properties or environment
* Non-credential constants (routing numbers, account formats, limits) remain as-is
* Fallback to hardcoded values disabled (fail-fast if env not set)
* Compilation succeeds with Ant

Context references:
* web-legacy/src/main/java/com/firststreet/web/BankConstants.java (Lines 22-35) - Credential section
* .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 103-106) - "~847 references"

Dependencies:
* None

Implementation guidance:
```java
// Replace hardcoded credentials with:
public static final String DB_URL = getRequiredProperty("FIRSTSTREET_DB_URL",
    "jdbc:db2://corebank-prd-01.firststreet.local:50000/COREBANK");
public static final String DB_USER = getRequiredProperty("FIRSTSTREET_DB_USER", null);
public static final String DB_PASSWORD = getRequiredProperty("FIRSTSTREET_DB_PASSWORD", null);

private static String getRequiredProperty(String name, String defaultValue) {
    String value = System.getProperty(name);
    if (value == null) value = System.getenv(name);
    if (value == null) value = defaultValue;
    if (value == null) {
        throw new RuntimeException("Required property not set: " + name);
    }
    return value;
}
```

Note: The DB_URL retains a default for backward compatibility during migration. DB_USER and DB_PASSWORD have no defaults — deployment must provide them.

### Step 3.3: Refactor mobile-api/server.js to read credentials from environment

Replace hardcoded JWT_SECRET and DB_CONN_STRING with process.env lookups.

Files:
* mobile-api/server.js - Externalize JWT secret and DB connection string

Success criteria:
* JWT_SECRET reads from process.env.JWT_SECRET
* DB connection parameters read from process.env (DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD)
* Service fails to start if required env vars are missing
* MOBILE_BRIDGE_TOKEN reads from environment

Context references:
* mobile-api/server.js (Lines 38-56) - Config section with hardcoded values

Dependencies:
* None

Implementation guidance:
```javascript
// Replace hardcoded config section with:
var JWT_SECRET = process.env.JWT_SECRET;
if (!JWT_SECRET) {
    console.error('FATAL: JWT_SECRET environment variable not set');
    process.exit(1);
}

var DB_CONN_STRING = 'DATABASE=' + (process.env.DB_NAME || 'COREBANK') + ';'
    + 'HOSTNAME=' + (process.env.DB_HOST || 'localhost') + ';'
    + 'PORT=' + (process.env.DB_PORT || '50000') + ';'
    + 'PROTOCOL=TCPIP;'
    + 'UID=' + process.env.DB_USER + ';'
    + 'PWD=' + process.env.DB_PASSWORD + ';';

if (!process.env.DB_USER || !process.env.DB_PASSWORD) {
    console.error('FATAL: DB_USER and DB_PASSWORD environment variables required');
    process.exit(1);
}

var MOBILE_BRIDGE_TOKEN = process.env.MOBILE_BRIDGE_TOKEN;
if (!MOBILE_BRIDGE_TOKEN) {
    console.error('FATAL: MOBILE_BRIDGE_TOKEN environment variable not set');
    process.exit(1);
}
```

### Step 3.4: Refactor fraud-service/fraud_score.py to read credentials from environment

Replace hardcoded REPLICA_DSN and PRIMARY_DSN with os.environ lookups.

Files:
* fraud-service/fraud_score.py - Externalize database DSN strings

Success criteria:
* REPLICA_DSN and PRIMARY_DSN constructed from environment variables
* Script fails with clear error if required variables missing
* No credentials remain in source

Context references:
* fraud-service/fraud_score.py (Lines 44-55) - DSN definitions

Dependencies:
* None

Implementation guidance:
```python
def _build_dsn(host_env, default_host=None):
    host = os.environ.get(host_env, default_host)
    user = os.environ.get('DB_USER')
    password = os.environ.get('DB_PASSWORD')
    db_name = os.environ.get('DB_NAME', 'COREBANK')
    port = os.environ.get('DB_PORT', '50000')
    if not all([host, user, password]):
        logging.critical(f"Missing required env vars: {host_env}, DB_USER, DB_PASSWORD")
        sys.exit(1)
    return (
        f"DATABASE={db_name};HOSTNAME={host};PORT={port};"
        f"PROTOCOL=TCPIP;UID={user};PWD={password};"
    )

REPLICA_DSN = _build_dsn('DB_REPLICA_HOST')
PRIMARY_DSN = _build_dsn('DB_HOST')
```

### Step 3.5: Refactor ai-categorizer/app.py to read credentials from environment

Replace hardcoded OpenAI API key and DB DSN with os.environ lookups.

Files:
* ai-categorizer/app.py - Externalize OpenAI key and DB credentials

Success criteria:
* OPENAI_API_KEY reads from os.environ
* DB_DSN constructed from environment variables
* Service fails with clear error if required variables missing
* No secrets remain in source

Context references:
* ai-categorizer/app.py (Lines 50-65) - Config section

Dependencies:
* None

Implementation guidance:
```python
OPENAI_API_KEY = os.environ.get('OPENAI_API_KEY')
if not OPENAI_API_KEY:
    log.critical("OPENAI_API_KEY environment variable not set")
    sys.exit(1)

DB_DSN = _build_dsn('DB_HOST')  # reuse pattern from fraud-service or inline
openai.api_key = OPENAI_API_KEY
```

### Step 3.6: Refactor applicationContext.xml to use property placeholders

Replace hardcoded credentials in the Spring dataSource bean with PropertyPlaceholderConfigurer reading from system properties or environment.

Files:
* web-spring/src/main/java/com/firststreet/spring/applicationContext.xml - Use property placeholders

Success criteria:
* DataSource bean uses `${db.url}`, `${db.username}`, `${db.password}` placeholders
* PropertyPlaceholderConfigurer configured with system property fallback
* No credentials in XML source

Context references:
* web-spring/src/main/java/com/firststreet/spring/applicationContext.xml (Lines 24-42) - DataSource bean

Dependencies:
* None

Implementation guidance:
```xml
<!-- Add before dataSource bean: -->
<bean class="org.springframework.beans.factory.config.PropertyPlaceholderConfigurer">
    <property name="systemPropertiesModeName" value="SYSTEM_PROPERTIES_MODE_OVERRIDE"/>
    <property name="searchSystemEnvironment" value="true"/>
</bean>

<!-- Modify dataSource: -->
<bean id="dataSource" class="org.apache.commons.dbcp.BasicDataSource" destroy-method="close">
    <property name="driverClassName" value="com.ibm.db2.jcc.DB2Driver"/>
    <property name="url" value="${FIRSTSTREET_DB_URL}"/>
    <property name="username" value="${FIRSTSTREET_DB_USER}"/>
    <property name="password" value="${FIRSTSTREET_DB_PASSWORD}"/>
    ...
</bean>
```

### Step 3.7: Refactor batch/run_nightly.sh to read credentials from environment

Replace inline FTP credentials and DB credentials with environment variable references.

Files:
* batch/run_nightly.sh - Replace hardcoded credentials with env vars

Success criteria:
* FTP heredoc uses $MAINFRAME_FTP_USER and $MAINFRAME_FTP_PASS
* db2 connect uses $DB_USER and $DB_PASSWORD
* Script fails early if required env vars are missing

Context references:
* batch/run_nightly.sh (Lines 45-55) - FTP credentials
* batch/run_nightly.sh (Lines 65-72) - DB credentials

Dependencies:
* None

Implementation guidance:
```bash
# Add near top of script, after set -u:
: "${DB_USER:?ERROR: DB_USER not set}"
: "${DB_PASSWORD:?ERROR: DB_PASSWORD not set}"
: "${MAINFRAME_FTP_USER:?ERROR: MAINFRAME_FTP_USER not set}"
: "${MAINFRAME_FTP_PASS:?ERROR: MAINFRAME_FTP_PASS not set}"

# Replace FTP heredoc:
ftp -n corebank-mf.firststreet.local <<EOF >> $LOG_FILE 2>&1
user $MAINFRAME_FTP_USER $MAINFRAME_FTP_PASS
put /opt/firststreet/jcl/dlybal01.jcl 'BATCH.JCL(DLYBAL01)'
quit
EOF

# Replace DB connect:
db2 connect to COREBANK user "$DB_USER" using "$DB_PASSWORD" >> $LOG_FILE 2>&1
```

## Implementation Phase 4: P1 Security — Authorization and Token Hardening

<!-- parallelizable: false -->

### Step 4.1: Add account ownership verification to AuthFilter

Extend AuthFilter to extract account/customer IDs from request parameters and verify ownership before passing to downstream servlets.

Files:
* web-legacy/src/main/java/com/firststreet/web/AuthFilter.java - Add IDOR protection

Discrepancy references:
* Addresses Research Finding #6: IDOR on all endpoints

Success criteria:
* Requests with `acct_id`, `id`, or `account` parameters are validated against session's CUST_ID
* Unauthorized access returns 403
* Branch staff sessions bypass ownership check (they need access to all accounts)
* Validation uses parameterized SQL

Context references:
* web-legacy/src/main/java/com/firststreet/web/AuthFilter.java (Lines 36-80) - doFilter method

Dependencies:
* Phase 1 (parameterized SQL patterns established)

Implementation guidance:
```java
// After existing session check, before chain.doFilter:
if (userObj instanceof Long) {
    Long custId = (Long) userObj;
    String acctIdParam = request.getParameter("acct_id");
    if (acctIdParam == null) acctIdParam = request.getParameter("id");
    if (acctIdParam == null) acctIdParam = request.getParameter("account");
    
    if (acctIdParam != null) {
        // verify this customer owns this account
        if (!verifyAccountOwnership(custId, acctIdParam)) {
            response.sendError(HttpServletResponse.SC_FORBIDDEN, "Access denied");
            return;
        }
    }
}
```

### Step 4.2: Add JWT expiration to mobile-api token generation

Add expiration (`exp`) claim to JWT tokens with a configurable TTL. Implement a grace period for existing non-expiring tokens to allow migration.

Files:
* mobile-api/server.js - Add token expiration

Discrepancy references:
* Addresses Research Finding #7: JWT tokens never expire

Success criteria:
* New tokens include `exp` claim (default: 30 days)
* Token verification respects `exp` claim
* Existing tokens without `exp` are accepted during migration period (configurable, default 90 days from deployment)
* Migration cutoff date is logged clearly

Context references:
* mobile-api/server.js (Lines 76-95) - Auth middleware and login endpoint

Dependencies:
* Step 3.3 (credentials externalized first)

Implementation guidance:
```javascript
// Token generation (in login endpoint):
var TOKEN_EXPIRY = process.env.TOKEN_EXPIRY_DAYS || '30';
var token = jwt.sign(
    { cust_id: custId, device_id: deviceId },
    JWT_SECRET,
    { expiresIn: TOKEN_EXPIRY + 'd' }
);

// Token verification (in requireAuth):
// During migration, accept tokens without exp until MIGRATION_CUTOFF
var MIGRATION_CUTOFF = process.env.TOKEN_MIGRATION_CUTOFF || '2026-07-30';
jwt.verify(token, JWT_SECRET, { ignoreExpiration: false }, function(err, decoded) {
    if (err && err.name === 'TokenExpiredError') {
        return res.status(401).json({ error: 'token_expired', message: 'Please log in again' });
    }
    if (err && err.message === 'jwt expired') {
        return res.status(401).json({ error: 'token_expired' });
    }
    // For legacy tokens without exp, check migration cutoff
    if (err && !decoded) {
        // try without expiration check during migration
        if (new Date() < new Date(MIGRATION_CUTOFF)) {
            jwt.verify(token, JWT_SECRET, { ignoreExpiration: true }, function(err2, decoded2) {
                if (err2) return res.status(401).json({ error: 'bad_token' });
                req.custId = decoded2.cust_id;
                req.deviceId = decoded2.device_id;
                logger.warn('Legacy token without expiration used', { cust_id: decoded2.cust_id });
                next();
            });
            return;
        }
        return res.status(401).json({ error: 'token_expired', message: 'Please log in again' });
    }
    req.custId = decoded.cust_id;
    req.deviceId = decoded.device_id;
    next();
});
```

### Step 4.3: Fix reflected XSS in TransferController error view

Sanitize user input before passing to view model. The `amountStr` parameter is currently reflected directly in the error page.

Files:
* web-spring/src/main/java/com/firststreet/spring/TransferController.java - Sanitize error output

Discrepancy references:
* Addresses Research Finding #9: Reflected XSS

Success criteria:
* User input in error messages is HTML-encoded before being placed in model
* No raw user input reaches the JSP view

Context references:
* web-spring/src/main/java/com/firststreet/spring/TransferController.java (Lines 87-92) - Amount parsing error

Dependencies:
* None

Implementation guidance:
```java
// Replace:
// mav.addObject("error", "Invalid amount: " + amountStr);
// With:
String sanitizedAmount = amountStr.replaceAll("[<>\"'&]", "");
mav.addObject("error", "Invalid amount format. Please enter a valid number.");
```

### Step 4.4: Update npm dependencies to resolve critical CVEs

Update mobile-api dependencies to current minor/patch versions that resolve the 8 critical CVEs.

Files:
* mobile-api/package.json - Update dependency versions

Success criteria:
* `npm audit` shows 0 critical vulnerabilities
* High vulnerabilities reduced (target: 0, accept ≤3 if no fix available)
* Application starts and basic functionality preserved
* Existing mocha tests pass

Context references:
* mobile-api/package.json (Lines 1-60) - Current dependency versions

Dependencies:
* Step 3.3 (credential externalization, since some tests may check config)

Implementation guidance:
```json
{
  "dependencies": {
    "express": "^4.21.0",
    "body-parser": "^1.20.3",
    "ibm_db": "^3.2.4",
    "moment": "^2.30.1",
    "lodash": "^4.17.21",
    "jsonwebtoken": "^9.0.2",
    "bcrypt": "^5.1.1",
    "uuid": "^10.0.0",
    "winston": "^3.14.0"
  }
}
```
Remove `underscore` (redundant with lodash), `node-uuid` (replaced by `uuid`), `request` (deprecated, replace usages with built-in fetch or `node-fetch`).

## Implementation Phase 5: Engineering Lifecycle Foundations

<!-- parallelizable: true -->

### Step 5.1: Create ADR folder with initial decision records

Create `docs/adr/` folder with template and first ADRs documenting critical architectural decisions.

Files:
* docs/adr/0001-record-architecture-decisions.md - ADR template and first record
* docs/adr/0002-credential-externalization.md - Document the credential approach
* docs/adr/0003-strangler-fig-modernization.md - Document the modernization strategy

Success criteria:
* ADR folder exists with numbered records
* Each ADR follows standard format (Status, Context, Decision, Consequences)
* First 3 ADRs document the decisions being made in this plan

Context references:
* .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 215-220) - No ADRs exist

Dependencies:
* None

### Step 5.2: Create GitHub Actions CI workflow (lint + dependency scan)

Create `.github/workflows/ci.yml` that runs basic quality checks on every push and PR.

Files:
* .github/workflows/ci.yml - CI pipeline definition

Success criteria:
* Workflow triggers on push to main and PR
* Runs `npm audit --audit-level=critical` on mobile-api
* Runs Python safety/pip-audit on fraud-service and ai-categorizer
* Runs basic Java compilation check (if possible without full build infra)
* Reports results clearly in PR checks

Context references:
* .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 210-215) - No CI/CD exists

Dependencies:
* None

Implementation guidance:
```yaml
name: CI - Security Scan

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

jobs:
  npm-audit:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: '18'
      - run: cd mobile-api && npm install && npm audit --audit-level=critical

  python-scan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with:
          python-version: '3.11'
      - run: |
          pip install pip-audit
          cd fraud-service && pip-audit -r requirements.txt
      - run: |
          cd ai-categorizer && pip-audit -r requirements.txt || true

  secrets-scan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: trufflesecurity/trufflehog@main
        with:
          extra_args: --only-verified
```

### Step 5.3: Update docs/README.md to reflect actual architecture

Rewrite the README to accurately describe the 6-component architecture, current tech stack versions, and actual (not aspirational) deployment model.

Files:
* docs/README.md - Rewrite to match reality

Success criteria:
* All 6 components documented (including AI categorizer)
* Architecture diagram reflects current state (Spring layer, Python services, read-replica)
* Build prerequisites list current actual versions
* Deployment model described (pm2, tmux, FTP-to-mainframe, cron)
* Owner/maintenance status clearly stated

Context references:
* docs/README.md (Lines 1-80) - Current outdated content
* .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 55-65) - Actual structure

Dependencies:
* None

### Step 5.4: Update docs/runbook.md to remove contradictions

Consolidate the "says/actual" dual-column format into a single authoritative source that reflects actual procedures.

Files:
* docs/runbook.md - Consolidate to single source of truth

Success criteria:
* Each procedure reflects actual current behavior
* Removed references to departed employees
* Alert contacts updated (or marked as "needs assignment")
* Removed "the runbook says... the actual practice" pattern

Context references:
* docs/runbook.md (Lines 1-100) - Current contradicting content

Dependencies:
* None

### Step 5.5: Remove dead code (routes/accounts.js) and update test

Remove the dead `routes/accounts.js` module and update or remove the test that imports it.

Files:
* mobile-api/routes/accounts.js - DELETE
* mobile-api/test/accounts.test.js - Update or remove (depends on what it tests)

Success criteria:
* Dead code removed from repository
* Tests still pass (either updated to test server.js endpoints directly, or removed if testing only dead code)
* No require() references to removed file remain

Context references:
* mobile-api/routes/accounts.js (Lines 1-30) - Dead code documentation

Dependencies:
* None

## Implementation Phase 6: Fraud Service Consolidation

<!-- parallelizable: false -->

### Step 6.1: Extract shared fraud regex into configuration file

Create a shared fraud patterns configuration that both services can reference, eliminating the copy-paste divergence.

Files:
* fraud-service/fraud_patterns.json - New shared configuration file
* fraud-service/fraud_score.py - Import patterns from config
* mobile-api/fraud-patterns.json - Symlink or copy of shared config (or HTTP fetch from fraud service)

Discrepancy references:
* Addresses Research Duplicated Logic #1: Copy-pasted regex

Success criteria:
* Single authoritative source for fraud patterns
* Both fraud_score.py and server.js reference the same patterns
* Adding a new pattern requires changing only one location

Context references:
* fraud-service/fraud_score.py (Lines 88-95) - FRAUD_MEMO_RE
* mobile-api/server.js (Lines 56-58) - FRAUD_MEMO_REGEX

Dependencies:
* None

Implementation guidance:
```json
{
  "version": "1.0",
  "last_updated": "2026-04-30",
  "memo_fraud_patterns": [
    "crypto", "bitcoin", "btc", "wire transfer", "western union",
    "moneygram", "cashapp", "venmo to unknown", "gift card",
    "steam wallet", "prepaid", "forex", "nigerian", "prince",
    "inheritance", "pharmacy.*overseas"
  ]
}
```

### Step 6.2: Add real-time HTTP scoring endpoint to fraud-service

Add a Flask or FastAPI HTTP endpoint to the fraud service that accepts a single transaction and returns a fraud score, enabling real-time checks.

Files:
* fraud-service/fraud_api.py - New HTTP API module
* fraud-service/requirements.txt - Add Flask/FastAPI dependency

Success criteria:
* `POST /score` endpoint accepts transaction JSON, returns fraud score
* Uses same scoring logic as batch (shared weights, shared regex)
* Response time < 500ms for single transaction
* Batch mode still works unchanged

Context references:
* fraud-service/fraud_score.py (Lines 1-100) - Existing scoring logic
* .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 175-190) - Scenario 4

Dependencies:
* Step 6.1 (shared patterns)

### Step 6.3: Replace inline fraud check in TransferController with service call

Replace the inline fraud logic in TransferController (amount > $5000 + new account check) with an HTTP call to the fraud service's new real-time endpoint.

Files:
* web-spring/src/main/java/com/firststreet/spring/TransferController.java - Replace inline fraud with HTTP call

Success criteria:
* TransferController calls fraud service API instead of inline logic
* Timeout handling: if fraud service unreachable within 2s, allow transaction (fail-open with logging)
* Remove duplicate SQL queries that were part of the inline check

Context references:
* web-spring/src/main/java/com/firststreet/spring/TransferController.java (Lines 165-185) - Inline fraud check

Dependencies:
* Step 6.2 (real-time endpoint must exist)

### Step 6.4: Replace regex fraud check in mobile-api with service call

Replace the regex-based fraud memo check in mobile-api with a call to the fraud service.

Files:
* mobile-api/server.js - Replace FRAUD_MEMO_REGEX with HTTP call to fraud service

Success criteria:
* server.js calls fraud service API for memo-based fraud checks
* FRAUD_MEMO_REGEX removed from server.js
* Timeout handling: 2s timeout, fail-open with logging

Context references:
* mobile-api/server.js (Lines 56-58) - FRAUD_MEMO_REGEX definition

Dependencies:
* Step 6.2 (real-time endpoint must exist)
* Step 3.3 (credentials externalized)

## Implementation Phase 7: Validation

<!-- parallelizable: false -->

### Step 7.1: Run full project validation

Execute all validation commands for the project:
* `cd web-legacy && ant compile` (Java 1.4 legacy module)
* `cd web-spring && mvn compile` (Spring module)
* `cd mobile-api && npm install && npm test` (Node.js)
* `cd fraud-service && python3 -c "import fraud_score"` (Python syntax check)
* `cd ai-categorizer && python3 -c "import app"` (Python syntax check)
* GitHub Actions workflow syntax validation

### Step 7.2: Fix minor validation issues

Iterate on lint errors, build warnings, and test failures. Apply fixes directly when corrections are straightforward and isolated.

### Step 7.3: Report blocking issues

When validation failures require changes beyond minor fixes:
* Document the issues and affected files
* Provide the user with next steps
* Recommend additional research and planning
* Flag items requiring production coordination (credential rotation, token migration cutoff)

## Dependencies

* Java 1.4 SDK (legacy compilation)
* Java 8 SDK (Spring compilation)
* Node.js 18+ (for updated dependencies)
* Python 3.8+ (for pip-audit and updated deps)
* GitHub Actions access (CI pipeline)

## Success Criteria

* Zero SQL injection vectors in authentication paths
* Zero hardcoded credentials in source files
* Admin console requires authentication with audit trail
* JWT tokens have configurable expiration
* CI pipeline catches critical dependency vulnerabilities
* Documentation reflects actual system architecture
* Fraud patterns maintained in single location
