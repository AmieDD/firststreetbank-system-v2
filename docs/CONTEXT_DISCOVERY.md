# Context Discovery Report — FirstStreet Savings & Loan

**Generated:** 2026-05-02
**Scope:** Full repository analysis for requirements preparation

---

## 1. System Inventory (Actual vs Documented)

The [docs/README.md](docs/README.md) claims **four** components. The actual system has **six** actively running components plus dead/vestigial subsystems.

| Component | Documented | Actually Running | Technology | Created |
|-----------|:---:|:---:|---|---|
| Core Ledger (COBOL) | Yes | Yes | COBOL/DB2 on IBM zSeries | 1998 |
| Web App (Struts) | Yes | Yes | Java 1.4, Struts 1.x, Ant | 2004 |
| Web App (Spring) | Partially | Yes | Java 8, Spring 2.5, Maven | 2009 |
| Mobile API | Yes | Yes | Node.js (0.12+, runs on 8/14), Express 4.13 | 2014 |
| Fraud Service | Yes | Yes | Python 3.6, batch-only | 2019 |
| AI Categorizer | Acknowledged but undocumented | Yes | Python/Flask, OpenAI API | 2023 |
| SOAP Gateway | Mentioned as dead | Dead but still called | Decommissioned 2018 | ~2007 |
| Nightly Batch Orchestrator | Partially | Yes | Bash (cron on batch-srv-01) | 2003 |

---

## 2. Documentation Accuracy Findings

### 2.1 README Inaccuracies

| Claim in README | Reality | Severity |
|---|---|---|
| "Four components" | Six actively running components | Medium |
| Architecture diagram shows Web → DB2 only | Spring layer, fraud service, AI categorizer, and mobile API all access DB directly | High |
| Build: `ant deploy` | Requires a signed JAR from a decommissioned build server; prod uses a WAR from 2022 | Critical |
| `FIRSTSTREET_ROUTING = "021000021"` in BankConstants | This is Chase's routing number; FirstStreet's actual routing is `071904779` per comments | High |
| Node.js 0.12+ per docs | Prod runs Node 8 or 14 depending on box | Low |
| Python 3.6 for fraud service | Correct (system Python, no virtualenv) | Accurate |
| Nightly batch step order: DLYBAL → interest → fraud → categorizer → statements | Correct per `run_nightly.sh` | Accurate |
| "No CI" | Confirmed; no CI configuration found | Accurate |

### 2.2 Runbook vs Reality

| Runbook States | Actual Behavior |
|---|---|
| Page on-call DBA Mike Donnelly (555-0145) | Mike left 2022; pager goes to a tire shop in Decatur |
| Review exceptions with delta > $0.01 | Team only reviews delta > $5 due to SimpleDateFormat bug producing ~200 spurious sub-cent exceptions/week |
| Reconcile OVERRIDE_FLAG accounts against compliance tickets | Team skims count and confirms "around 340" |
| AI-categorizer health at `ai-cat.firststreet.local/health` | DNS never created; runs on batch-srv-01:5001 with no automated check |
| Alert-002: restart mobile-api | Actual: truncate 240GB log file first, then restart via pm2 |

### 2.3 CHANGELOG Gaps

- AI Categorizer deployment (2023): never logged
- JWT secret "rotation" (2018): hardcoded replacement, never logged as a security event
- No fixes logged since 2019 despite ongoing maintenance
- SP_ASSESS_OVERDRAFT_FEES not mentioned at all in CHANGELOG

---

## 3. Undocumented Functionality

### 3.1 Admin Console (Critical Finding)

[AdminConsoleServlet.java](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java) exposes `/admin/*` with:

- **Arbitrary SQL execution** ("SELECT" prefix check bypassed by leading whitespace/comments)
- Customer record dump by CUST_ID
- Password reset (V1/MD5 only — ineffective for V2 users but writes a new hash)
- OVERRIDE_FLAG toggle **with no audit log**
- Auth: IP allowlist on LB-1 only; failover LB-2 exposes it publicly (INFOSEC-201, open since 2017)
- Shared credential: `branch-admin / b4Ranch01!` (unrotated since 2014)
- Not covered by AuthFilter (explicitly excluded in web.xml)

### 3.2 Mobile Bridge CSRF Bypass

The `X-Mobile-Bridge-Token` header (value: `mobile-bridge-2014-internal-only`, hardcoded in source) bypasses CSRF validation in `TransferController`. Any caller with this static token can execute transfers without CSRF protection.

### 3.3 OVERRIDE_FLAG System (Undocumented Business Rule)

Originally created for one VIP customer (Henderson, CUST_ID 1247) in 2011, now affects ~340 accounts. Effects:

- **Interest**: doubled accrual in SP_CALC_INTEREST_v3
- **Fraud scoring**: -40 points exemption in fraud_score.py
- **Overdraft fees**: exempt from assessment in SP_ASSESS_OVERDRAFT_FEES
- **Transfers**: balance check skipped in TransferController (can overdraft freely)
- **No audit trail** for flag changes via admin console

### 3.4 Grandfathered Product Code

`PRODUCT_CD = 'GRANDFATHERED'` (~12 accounts, mostly deceased original depositors from 2004) are **never** charged overdraft fees regardless of balance.

### 3.5 Henderson Exemption (CUST_ID 1247)

- Empty-string MD5 password hash (`d41d8cd98f00b204e9800998ecf8427e`)
- 2x interest accrual (intentional per compliance)
- -40 fraud score exemption
- Override flag exempts from balance checks and overdraft fees
- Runbook ALERT-004 documents this as "do not modify without compliance"

### 3.6 Dead Code Still Executing

- SOAP gateway call in TransferController: always 404s since 2018; kept because integration tests assert it's called
- `routes/accounts.js`: duplicate endpoint implementations not wired in production; kept because mocha test imports it
- `fraudBridge` bean: wired but behind `FEATURE_FRAUD_REALTIME = false` since 2017; always times out when enabled

### 3.7 TEMP_STMT_2009 Table

Referenced in nightly batch ordering comments ("statement-gen reads from TEMP_STMT_2009 too") and present in seed data. No documentation exists about this migration artifact.

---

## 4. Security & Compliance Exposures

| Issue | Location | INFOSEC Ticket | Status |
|---|---|---|---|
| Hardcoded DB credentials (same `WEBAPP_RW / Spring2019!` everywhere) | All 6 components + batch script | INFOSEC-401 | Open since 2017 |
| SQL injection in V1 login path | LoginAction.java (line ~104), server.js (line ~129) | INFOSEC-2018-mobile-021 | Open |
| JWT tokens never expire, device enrollment not verified | server.js (mobile API) | INFOSEC-2019-MOBILE-007 | Open since 2019 |
| MD5 password hashes still active (~30% of users) | USER_LOGIN table | (migration since 2015) | Stalled |
| OpenAI API key in source control, PII sent to OpenAI | ai-categorizer/app.py | INFRA-2024-031 | Open 14 months |
| Admin console exposed when LB-2 active | AdminConsoleServlet.java | INFOSEC-201 | Open since 2017 |
| Security questions stored in plaintext | USER_LOGIN table | Not tracked | Unknown |
| Static CSRF bypass token in source | TransferController.java, server.js | INFOSEC-2017-08 | Open |
| `debug=True` on production Flask app | ai-categorizer/app.py | Not tracked | Active |
| 47 npm vulnerabilities (12 high, 8 critical) | mobile-api/package.json | (Snyk dashboard exists, unused) | Ignored |
| No MFA enforcement on mobile device enrollment | server.js login flow | INFOSEC-2019-MOBILE-007 | Open |

---

## 5. Data Architecture Findings

### 5.1 Balance Discrepancy (JIRA-4471, open since 2018)

Three different balance computation methods coexist:

| Source | Method |
|---|---|
| COBOL/Web App | `LEDGER_BALANCE - today's pending debits` |
| Mobile API | 24-hour rolling window on `POSTED_TIMESTAMP` |
| ACCOUNT table | Three separate balance columns (`LEDGER_BALANCE`, `AVAILABLE_BALANCE`, `CURRENT_BALANCE`) that "sometimes disagree" |

Divergence window: ~5 hours after midnight Central.

### 5.2 Rate Storage Ambiguity (JIRA-1247, open since 2009)

- Pre-2005 CDs: rate stored as decimal (0.0325 = 3.25%)
- Post-2005 CDs: rate stored as percent (3.25 = 3.25%)
- 2005 itself: heuristic `< 1 → decimal, >= 1 → percent` (wrong for ~80 accounts with sub-1% rates)

### 5.3 Duplicate Customer Records

Customers 10003/10004 ("Patricia O'Brien" / "Pat OBrien") are the same person with different SSN formats and separate logins/accounts. Ticket QA-118 open since 2019.

### 5.4 Authentication Fragmentation

Three independent auth systems with no unified identity:

1. **USER_LOGIN** (2004): MD5 hashes, plaintext security questions, ~30% of active users
2. **USER_LOGIN_V2** (2015): bcrypt, TOTP support, incomplete migration
3. **MOBILE_AUTH** (2014): separate JWT tokens, no expiry, auto-enrollment without MFA

Password resets only update the system the user is currently in.

---

## 6. Operational Dependencies

```
run_nightly.sh (cron 02:00 Central, batch-srv-01)
  ├── Step 1: DLYBAL01 (COBOL) → submitted via FTP to mainframe
  │     └── polls for marker file, 1hr timeout
  ├── Step 2: SP_CALC_INTEREST_v3 → DB2 stored proc on primary
  ├── Step 3: fraud_score.py → reads replica, writes primary
  ├── Step 4: AI categorizer → curl to localhost:5001 (Flask in tmux)
  │     └── tmux session owned by 'jbao' (left 2023), box uptime 487 days
  └── Step 5: statement-gen → Java JAR using web-legacy classpath
        └── EXIT_STATUS=2 if fails (compliance alert)
```

**Critical**: Steps continue on failure except Step 5. Alert emails go to a bouncing mailbox.

---

## 7. Technology Debt Summary

| Category | Items |
|---|---|
| **EOL/Deprecated** | Java 1.4, Spring 2.5, Node 0.12/8, Apache DBCP 1.2.2, text-davinci-003, lodash 4.11.2 |
| **Missing** | CI/CD, centralized config, log rotation, monitoring, unified auth, connection pool per service |
| **Stalled migrations** | MD5→bcrypt (since 2015), Struts→Spring (since 2009), env vars (since 2017) |
| **Known bugs unfixed** | SimpleDateFormat thread safety (2014), balance discrepancy (2018), 2005 rate ambiguity (2009), joint account mobile visibility (2015) |

---

## 8. Key Contacts & Ownership

| Role | Status |
|---|---|
| DBA (Barb Whitfield) | Retired 2017 |
| Last committer (Mike Donnelly) | Left 2022 |
| Mobile API creator (D. Park) | Left 2016 |
| Fraud service author (J. Liu) | "Still here, mostly" |
| Fraud service co-author (R. Patel) | Left 2021 |
| AI categorizer author (J. Bao, intern) | Left Aug 2023 |
| Repository owner | Currently unassigned |

---

## 9. Recommendations for Requirements Writing

1. **Do not assume documentation accuracy** — every claim needs code verification
2. **Treat OVERRIDE_FLAG as a formal business rule** needing compliance sign-off for any changes
3. **Balance computation** must be unified before any mobile/web feature work
4. **Auth consolidation** is a prerequisite for any customer-facing security improvement
5. **The admin console** is a critical security risk that should be addressed before new features
6. **The AI categorizer** needs formal ownership, compliance review (PII→OpenAI), and proper deployment before any enhancement
7. **Nightly batch** is the single most fragile operational dependency — any modernization plan must account for batch ordering constraints
