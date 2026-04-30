# Security Concerns Inventory

> **Classification: Internal - Security Sensitive**
> Last updated: 2026-04-30
> Compiled from: source code review, inline comments, referenced JIRA/INFOSEC tickets

This document catalogs known security vulnerabilities, risks, and gaps identified in the FirstStreet banking platform. Items are organized by severity and category.

## Critical Severity

### SEC-01: Hardcoded Database Credentials in Source Control

**Ticket:** INFOSEC-401 (open since 2017)

**Description:** The production database password (`Spring2019!`) for user `WEBAPP_RW` appears in plaintext in five source files:

| File | Format |
|------|--------|
| `web-legacy/.../BankConstants.java` | Java constant |
| `web-spring/.../applicationContext.xml` | Spring bean property |
| `mobile-api/server.js` | JavaScript variable |
| `fraud-service/fraud_score.py` | Python string |
| `ai-categorizer/app.py` | Python string |

**Impact:** Any developer, contractor, or person with repo access has production DBA-equivalent access to all customer financial data. A single credential compromise affects every service simultaneously.

**Mitigating factor:** None. There is no network segmentation between services and the DB.

---

### SEC-02: Admin Console Publicly Accessible on LB Failover

**Ticket:** INFOSEC-201 (open since 2017)

**Description:** The admin console (`/admin/*`) relies solely on an IP allowlist enforced by LB-1. The failover load balancer (LB-2, added 2014) does not enforce this allowlist. During LB-1 maintenance windows, the admin console is reachable from the public internet.

**Admin console capabilities:**
- Dump any customer record (PII, SSN, financial data)
- Dump any account (balances, transaction history)
- Execute arbitrary SQL SELECT queries
- Reset customer passwords (V1/MD5 table)
- Modify account OVERRIDE_FLAG without audit trail

**Authentication:** Single shared credential (`branch-admin` / `b4Ranch01!`) used by all branch staff. Not rotated since 2014.

---

### SEC-03: OpenAI API Key in Source Control

**Ticket:** INFRA-2024-031 (open 14 months)

**Description:** A live OpenAI API key is hardcoded in `ai-categorizer/app.py`. The key was "rotated" once after a 2023 leak; the replacement is also in source.

**Impact:** Unauthorized usage of the API key leading to cost exposure. Additionally, the key could be used to impersonate the organization's API calls.

---

### SEC-04: SQL Injection in Login V1 Path

**Ticket:** INFOSEC-401 (related)

**Description:** `LoginAction.java` falls back to V1 authentication using string concatenation for SQL queries. The V1 path handles ~30% of active user logins (~14,000 customers).

**Location:** `LoginAction.java`, line ~95+ (the `if (!authenticated)` block)

**Impact:** Potential authentication bypass, data exfiltration, or data modification via crafted username/password input.

---

### SEC-05: Single Shared Database Account for All Services

**Ticket:** SEC-INFRA-44 (open since 2020)

**Description:** All five services, the admin console, and the batch orchestrator share the `WEBAPP_RW` database user with full read-write access. There is no least-privilege separation.

**Impact:** Any compromised component has full write access to all banking data. No audit trail distinguishes which service modified records.

## High Severity

### SEC-06: JWT Tokens Never Expire (Mobile API)

**Ticket:** INFOSEC-2015-04

**Description:** Mobile API JWTs have no expiration claim. Once issued, a token remains valid permanently. Device un-enrollment does not invalidate existing tokens.

**Impact:** Stolen or leaked tokens provide indefinite access to customer accounts with no revocation mechanism.

---

### SEC-07: CSRF Bypass via Static Header (TransferController)

**Ticket:** INFOSEC-2017-08

**Description:** `TransferController.java` skips CSRF validation for any request containing the `X-Mobile-Bridge-Token` header. The token value is a static string (`mobile-bridge-2014-internal-only`) hardcoded in `server.js`.

**Impact:** Any attacker who knows the static token value can bypass CSRF protection on fund transfer operations.

---

### SEC-08: MD5 Password Hashes (USER_LOGIN V1)

**Description:** ~30% of customers (~14,000 accounts) still authenticate against MD5 hashes stored in `USER_LOGIN`. The migration to bcrypt (`USER_LOGIN_V2`) was abandoned in 2015 at ~70% completion.

**Impact:** MD5 is cryptographically broken. A database breach exposes these passwords to trivial offline cracking.

---

### SEC-09: PII Sent to Third-Party API (OpenAI)

**Description:** The AI categorizer sends raw transaction descriptions to OpenAI's API. These descriptions may contain customer names, account numbers, merchant references, and other PII.

**Impact:** Potential regulatory violation (GLBA, state privacy laws). Compliance has not been informed this service exists.

---

### SEC-10: No Authorization Checks in Web App (IDOR)

**Description:** `AuthFilter` verifies that a session exists but does not verify that the requested resource belongs to the authenticated user. For example, `/accounts/details?id=12345` can be accessed by any authenticated customer regardless of account ownership. Authorization checks are inconsistently implemented in individual JSPs.

**Impact:** Authenticated customers can view other customers' account details, balances, and transaction history.

## Medium Severity

### SEC-11: Admin Console Permits Arbitrary SQL Execution

**Description:** The `query` action in `AdminConsoleServlet` accepts freeform SQL. It attempts to restrict to SELECT statements by checking the query prefix, but this is bypassed with leading whitespace or SQL comments.

**Impact:** Authenticated admin users (or attackers with the shared credential) can execute INSERT, UPDATE, DELETE, or DDL statements.

---

### SEC-12: Batch Script Contains Credentials in Command Line

**Description:** `run_nightly.sh` passes the database password via `db2 connect` command with inline credentials visible in process lists and log files.

---

### SEC-13: FTP Credentials in Batch Script

**Description:** The mainframe FTP submission uses inline credentials (`batchsubmit` / `B4tch_Submit_2011`) in a heredoc within `run_nightly.sh`.

---

### SEC-14: No Log Rotation (240GB Mobile API Log)

**Description:** The mobile API logs to `/var/log/firststreet/mobile-api.log` with no rotation configured. The file periodically grows to 240GB+, causing OOM conditions.

**Impact:** Log exhaustion causes service outages. Large log files may contain sensitive data accumulated over years.

---

### SEC-15: Reflected XSS in TransferController

**Description:** `TransferController.java` reflects user input (`amountStr`) directly into the error view without encoding:
```java
mav.addObject("error", "Invalid amount: " + amountStr);
```

---

### SEC-16: SimpleDateFormat Thread-Safety Bug

**Ticket:** JIRA-2014

**Description:** Static `SimpleDateFormat` instances in `Utils.java` are shared across threads without synchronization, causing data corruption in date parsing/formatting under concurrent access.

**Impact:** Produces ~200 spurious sub-cent balance exceptions per week. Potential for incorrect transaction dates on customer statements.

## Low Severity / Informational

### SEC-17: Outdated Dependencies with Known CVEs

**Description:** `mobile-api/package.json` reports 47 vulnerabilities (12 high, 8 critical) per npm audit. Key outdated packages:
- `lodash` 4.11.2 (should be 4.17.x+)
- `jsonwebtoken` 5.7.0
- `express` 4.13.4

---

### SEC-18: Incorrect Own Routing Number in BankConstants

**Description:** `FIRSTSTREET_ROUTING = "021000021"` is incorrect. The actual routing number is `071904779`. This has gone unnoticed for 8+ years, suggesting the constant may not be used for critical validation.

---

### SEC-19: Test DB Credentials Used in Production Occasionally

**Description:** `BankConstants.java` contains `DB_URL_TEST`, `DB_USER_TEST`, `DB_PASSWORD_TEST` with a comment noting they are "not used in prod (it is, sometimes, by mistake)".

---

### SEC-20: Dead SOAP Gateway Bean Still Configured

**Description:** The SWIFT gateway SOAP client bean in `applicationContext.xml` points to a decommissioned endpoint. While calls fail silently, the configuration keeps the attack surface wired.

## Remediation Priority

| Priority | Items | Recommended Action |
|----------|-------|--------------------|
| Immediate | SEC-01, SEC-02, SEC-04 | Externalize credentials, enforce admin auth in code, fix SQL injection |
| 30-day | SEC-03, SEC-05, SEC-06 | Rotate/externalize API key, create per-service DB accounts, add JWT expiry |
| 60-day | SEC-07, SEC-08, SEC-09, SEC-10 | Remove static CSRF bypass, complete bcrypt migration, anonymize PII, add authz |
| 90-day | SEC-11 through SEC-16 | Restrict admin SQL, secure batch creds, add log rotation, fix XSS and threading |
| Backlog | SEC-17 through SEC-20 | Dependency updates, constant corrections, dead code removal |
