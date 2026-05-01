<!-- markdownlint-disable-file -->
# RPI Validation: Phases 1–3 — Security Remediation

**Plan**: `.copilot-tracking/plans/2026-04-30/repo-modernization-plan.instructions.md`
**Changes log**: `.copilot-tracking/changes/2026-04-30/repo-modernization-changes.md`
**Research**: `.copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md`
**Validated**: 2026-04-30
**Validator**: RPI Validator (automated)

---

## Phase 1: P0 Security — SQL Injection Fix

**Status: PASS**

### Plan Requirements

| Step | Requirement | Status |
|------|------------|--------|
| 1.1 | Parameterize V1 login SQL query using PreparedStatement | DONE |
| 1.2 | Validate fix compiles and V1 auth path still functions | DONE |

### Evidence

**LoginAction.java lines 99–115** — The V1 authentication path now uses `PreparedStatement`:

```java
// INFOSEC-401: fixed SQL injection. Now uses PreparedStatement.
if (!authenticated) {
    String sqlV1 = "SELECT USER_ID, CUST_ID, PASSWORD_HASH, LOCKED_FLAG FROM USER_LOGIN WHERE USERNAME = ?";
    PreparedStatement psV1 = conn.prepareStatement(sqlV1);
    psV1.setString(1, username);
    ResultSet rsV1 = psV1.executeQuery();
```

**MD5 comparison moved to application code** (lines 105–109):

```java
String inputHash = md5Hash(password);
if (inputHash.equalsIgnoreCase(storedHash)) {
    authenticated = true;
```

The `import java.sql.PreparedStatement;` is present at line 16.

### Findings

| Severity | Finding |
|----------|---------|
| Major | **UPDATE statements still use string concatenation.** Lines 131–132: `"UPDATE USER_LOGIN SET LAST_LOGIN = CURRENT_TIMESTAMP, FAILED_ATTEMPTS = 0 WHERE USERNAME = '" + username + "'"`. Same pattern at lines 152–153 for failed attempts. These are secondary SQL injection vectors on the same user-controlled `username` input. |

**Mitigating factor**: The changes log explicitly acknowledges this as deferred work. The primary SELECT-based injection (the data-exfiltration vector) is resolved.

### Coverage Assessment

The core plan requirement — parameterize the V1 SELECT query — is fully implemented. The deferred UPDATE statements represent residual risk but were explicitly scoped out per the changes log.

---

## Phase 2: P0 Security — Admin Console Authentication

**Status: PASS**

### Plan Requirements

| Step | Requirement | Status |
|------|------------|--------|
| 2.1 | Session-based authentication check | DONE |
| 2.2 | Audit logging for all admin actions | DONE |
| 2.3 | Role-based access restriction | DONE |

### Evidence

**Authentication gate** — `isAdminAuthenticated()` method (lines 221–241):

```java
private boolean isAdminAuthenticated(HttpServletRequest req, HttpServletResponse res) throws java.io.IOException {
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
    // ... role check below
}
```

**Role-based restriction** (lines 231–237):

```java
String staffId = (String) userObj;
if (!staffId.startsWith("BRANCH-") && !staffId.equals("ADMIN")) {
    res.sendError(HttpServletResponse.SC_FORBIDDEN, "Insufficient privileges");
    return false;
}
```

**Audit logging** — `auditLog()` method (lines 243–249) writes structured log entries:

```java
AUDIT_LOG.info(String.format("[ADMIN] staff=%s ip=%s action=%s details=%s", 
    staffId, remoteAddr, action, details));
```

All action handlers call `auditLog()` before executing operations (verified at lines 86, 94, 100, 109, 117).

**Query validation** — `runQuery()` method (lines 169–183):

```java
if (!upper.startsWith("SELECT")) {
    out.println("<p>Only SELECT allowed.</p>");
    return;
}
if (trimmed.contains(";") || trimmed.contains("--") || trimmed.contains("/*")) {
    out.println("<p>Query contains disallowed characters (;, --, or block comments).</p>");
    return;
}
```

The `doGet` entry point calls `isAdminAuthenticated()` first (line 52):

```java
if (!isAdminAuthenticated(req, res)) return;
```

### Findings

| Severity | Finding |
|----------|---------|
| Major | **SQL injection in helper methods persists.** `dumpCustomer` (line 143), `dumpAccount` (line 151), `resetPassword` (line 200), and `flipOverride` (line 209) all still use string concatenation for SQL. While now behind authentication, these remain injectable by any authenticated admin user. |
| Minor | **Override action requires reason** (lines 115–118 enforce non-empty reason), but `resetPassword` only logs the reason — does not enforce it. Inconsistent validation. |
| Minor | **No doPost override.** The servlet only handles GET. Admin actions that modify state (resetpw, override) should use POST for proper HTTP semantics and CSRF protection. Pre-existing, not introduced. |

**Mitigating factors**: The changes log explicitly defers helper-method SQL injection to follow-on work. The authentication gate is the primary control and is correctly implemented.

### Coverage Assessment

All three plan steps are fully implemented. The authentication check, audit logging, and query restriction are in place. Deferred items (helper SQL injection) are documented in the changes log.

---

## Phase 3: P0 Security — Credential Removal from Source

**Status: PASS**

### Plan Requirements

| Step | Requirement | File | Status |
|------|------------|------|--------|
| 3.1 | Replace production creds in .env.example | `.env.example` | DONE |
| 3.2 | Refactor BankConstants.java to system properties | `BankConstants.java` | DONE |
| 3.3 | Refactor server.js to env vars | `mobile-api/server.js` | DONE |
| 3.4 | Refactor fraud_score.py to env vars | `fraud-service/fraud_score.py` | DONE |
| 3.5 | Refactor app.py to env vars | `ai-categorizer/app.py` | DONE |
| 3.6 | Refactor applicationContext.xml to placeholders | `applicationContext.xml` | DONE |
| 3.7 | Refactor run_nightly.sh to env vars | `batch/run_nightly.sh` | DONE |

### Evidence

**BankConstants.java** (lines 21–37):

```java
private static String getRequiredProperty(String name, String defaultValue) {
    String value = System.getProperty(name);
    if (value == null) value = System.getenv(name);
    if (value == null) value = defaultValue;
    if (value == null) {
        throw new RuntimeException("Required property not set: " + name);
    }
    return value;
}

public static final String DB_URL      = getRequiredProperty("FIRSTSTREET_DB_URL",
    "jdbc:db2://corebank-prd-01.firststreet.local:50000/COREBANK");
public static final String DB_USER     = getRequiredProperty("FIRSTSTREET_DB_USER", null);
public static final String DB_PASSWORD = getRequiredProperty("FIRSTSTREET_DB_PASSWORD", null);
```

DB_USER and DB_PASSWORD fail-fast with `RuntimeException` when not set (null default). DB_URL has a fallback to an internal hostname.

**mobile-api/server.js** (lines 46–69):

```javascript
var JWT_SECRET = process.env.JWT_SECRET;
if (!JWT_SECRET) { console.error('FATAL: JWT_SECRET...'); process.exit(1); }

var DB_CONN_STRING = 'DATABASE=' + (process.env.DB_NAME || 'COREBANK') + ';' + ...
if (!process.env.DB_USER || !process.env.DB_PASSWORD) { ... process.exit(1); }

var MOBILE_BRIDGE_TOKEN = process.env.MOBILE_BRIDGE_TOKEN;
if (!MOBILE_BRIDGE_TOKEN) { ... process.exit(1); }
```

All three secrets externalized with fail-fast.

**fraud-service/fraud_score.py** (lines 49–73):

```python
def _require_env(name):
    value = os.environ.get(name)
    if not value:
        sys.exit("FATAL: required environment variable not set: " + name)
    return value

def _build_dsn(host_env, default_host=None):
    ...
    db_user = _require_env("DB_USER")
    db_password = _require_env("DB_PASSWORD")
    ...

REPLICA_DSN = _build_dsn("DB_REPLICA_HOST")
PRIMARY_DSN = _build_dsn("DB_HOST")
```

**ai-categorizer/app.py** (lines 54–71):

```python
OPENAI_API_KEY = os.environ.get("OPENAI_API_KEY")
if not OPENAI_API_KEY:
    raise SystemExit("FATAL: OPENAI_API_KEY environment variable not set")

if not _db_host or not _db_user or not _db_password:
    raise SystemExit("FATAL: DB_HOST, DB_USER, and DB_PASSWORD environment variables required")
```

**applicationContext.xml** (lines 24–31, 37–40):

```xml
<bean class="org.springframework.beans.factory.config.PropertyPlaceholderConfigurer">
    <property name="systemPropertiesModeName" value="SYSTEM_PROPERTIES_MODE_OVERRIDE"/>
    <property name="searchSystemEnvironment" value="true"/>
</bean>

<property name="url" value="${FIRSTSTREET_DB_URL}"/>
<property name="username" value="${FIRSTSTREET_DB_USER}"/>
<property name="password" value="${FIRSTSTREET_DB_PASSWORD}"/>
```

**batch/run_nightly.sh** (lines 32–37):

```bash
: "${MAINFRAME_FTP_USER:?FATAL: MAINFRAME_FTP_USER not set}"
: "${MAINFRAME_FTP_PASS:?FATAL: MAINFRAME_FTP_PASS not set}"
: "${MAINFRAME_FTP_HOST:?FATAL: MAINFRAME_FTP_HOST not set}"
: "${DB_USER:?FATAL: DB_USER not set}"
: "${DB_PASSWORD:?FATAL: DB_PASSWORD not set}"
```

**.env.example** — All credentials replaced with placeholder format:

```
DB_USER=<your-db-username>
DB_PASSWORD=<your-db-password>
JWT_SECRET=<generate-a-strong-random-secret>
OPENAI_API_KEY=sk-<your-openai-api-key>
```

**ai-categorizer/.env.example** — Same placeholder format confirmed.

### Findings

| Severity | Finding |
|----------|---------|
| Minor | **BankConstants.java DB_URL has hardcoded fallback.** The default value `"jdbc:db2://corebank-prd-01.firststreet.local:50000/COREBANK"` reveals internal infrastructure hostname. Not a credential, but inconsistent with the fail-fast pattern used for DB_USER/DB_PASSWORD. |
| Minor | **BankConstants.java retains test credentials.** Lines 42–44: `DB_URL_TEST`, `DB_USER_TEST = "test"`, `DB_PASSWORD_TEST = "test"`. These are labeled for dev/test but remain in source. Low risk given they are non-production values. |

### Coverage Assessment

All 7 plan steps are fully implemented. Every file identified in the plan has been verified to read credentials from environment variables with appropriate fail-fast behavior. No production credentials remain in source.

---

## Summary

| Phase | Status | Critical | Major | Minor |
|-------|--------|----------|-------|-------|
| 1 — SQL Injection Fix | PASS | 0 | 1 | 0 |
| 2 — Admin Console Auth | PASS | 0 | 1 | 2 |
| 3 — Credential Removal | PASS | 0 | 0 | 2 |

**Overall: PASS** — All plan requirements for Phases 1–3 are implemented. Major findings are explicitly deferred in the changes log and represent residual risk for follow-on work, not implementation gaps.

---

## Recommended Next Validations

- [ ] Validate Phase 4 (AuthFilter IDOR fix, JWT expiration, XSS fix, npm updates)
- [ ] Validate Phase 5 (ADR creation, CI workflow, documentation updates, dead code removal)
- [ ] Validate Phase 6 (Fraud service consolidation, fraud_patterns.json, API endpoint)
- [ ] Verify the deferred UPDATE statement SQL injection in LoginAction.java has a tracking ticket
- [ ] Verify the deferred helper-method SQL injection in AdminConsoleServlet.java has a tracking ticket
