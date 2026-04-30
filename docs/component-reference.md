# Component Reference

> Last updated: 2026-04-30
> Detailed technical reference for each platform component.

## 1. Core Ledger - DLYBAL01 (COBOL)

### Source

`core-cobol/DLYBAL01.CBL`

### Purpose

Nightly general ledger reconciliation. For each active account, sums posted transactions, compares to `LEDGER_BALANCE`, and flags discrepancies exceeding $0.05 to the BAL-EXCEPT report.

### History

| Date | Change |
|------|--------|
| 1998-09-14 | Created by B. Whitfield |
| 1999-04 | Y2K remediation complete |
| 2003-11-20 | Converted from VSAM to DB2 |
| 2008-04-12 | Added hold amount logic |
| 2014-07-30 | Patched for mobile-api desync (JIRA-4471, still needed) |

### Runtime

- **Platform:** IBM z/Series mainframe
- **Execution:** JCL submitted via FTP to `corebank-mf.firststreet.local`
- **Schedule:** 02:00 Central (first step in nightly batch)
- **Completion signal:** Drops marker file at `/var/firststreet/bridge/dlybal01.done`
- **Version:** V03.04
- **Tolerance:** Differences <= $0.05 are considered OK

### Accounts Processed

Status codes: A (Active), F (Frozen), D (Dormant)

### Output

- BAL-EXCEPT file: 132-byte fixed-length records
  - Account ID (12 digits)
  - Ledger balance
  - Computed balance
  - Difference
  - Filler (80 bytes)

### Operational Constraints

- Run exactly once per day
- Must complete before 04:00 (or web batch fails)
- Must run BEFORE interest accrual
- Rerun requires `CLEANUP-DLYBAL` first
- Vendor maintained (DataCorp, $400/hr)

---

## 2. Online Banking Web App (Java)

### Source

- `web-legacy/` - Struts 1 application (2004)
- `web-spring/` - Spring 2.5 controllers (2009, partial migration)

### Technology

| Layer | Technology | Version |
|-------|-----------|---------|
| Build | Apache Ant | 1.6+ |
| Build (Spring) | Maven | 2.2.1 |
| Framework | Apache Struts 1 | ~1.2 |
| Framework | Spring Framework | 2.5 |
| Server | Apache Tomcat | 5.5 |
| Java target | Java 1.4 | (built on JDK 8) |
| Connection pool | Apache Commons DBCP | 1.2.2 (EOL) |
| Servlet spec | 2.3 | (never upgraded) |

### Key Classes

| Class | Purpose |
|-------|---------|
| `LoginAction.java` | Authentication: tries bcrypt (V2) then falls back to MD5 (V1) |
| `TransferController.java` | Fund transfers (Spring, 2009). CSRF protection with mobile bypass. |
| `AdminConsoleServlet.java` | Internal admin: customer lookup, SQL execution, password reset, override flag |
| `AuthFilter.java` | Session-based authentication filter for customer pages |
| `BankConstants.java` | All hardcoded constants: DB creds, routing numbers, fees, status codes |
| `Utils.java` | Utility class (~3,247 lines in production). Date formatting, account validation, misc. |

### URL Mappings

| Pattern | Handler | Auth Required |
|---------|---------|---------------|
| `*.do` | Struts ActionServlet | Via AuthFilter (on protected paths) |
| `/transfers/*` | Spring TransferController | Via AuthFilter + CSRF |
| `/admin/*` | AdminConsoleServlet | LB IP allowlist only (no code auth) |
| `/dashboard/*` | Struts actions | Via AuthFilter |
| `/accounts/*` | Struts actions | Via AuthFilter |

### Authentication Flow

```
1. User submits username/password to /login.do
2. LoginAction tries USER_LOGIN_V2 (bcrypt) via PreparedStatement
3. If not found, falls back to USER_LOGIN (MD5) via string concatenation
4. On success: sets CUST_ID in session, redirects to dashboard
5. AuthFilter checks session presence on subsequent requests
6. AuthFilter does NOT verify resource ownership (IDOR vulnerability)
```

### Configuration Files

| File | Purpose |
|------|---------|
| `web.xml` | Servlet mappings, session config, filter mappings |
| `struts-config.xml` | Struts action definitions |
| `applicationContext.xml` | Spring beans (datasource, dead SOAP gateway, disabled fraud bridge) |

### Build Artifacts

- WAR file: `firststreet-web-{version}.war`
- Production WAR (current): `\\fileshare\releases\firststreet-web-2.4.7-LAST_GOOD.war`
- Requires signed JAR (keystore on build-srv-01, password on sticky note)

---

## 3. Mobile API (Node.js)

### Source

`mobile-api/`

### Technology

| Layer | Technology | Version |
|-------|-----------|---------|
| Runtime | Node.js | 8 (prod), package.json says >=0.12 |
| Framework | Express | 4.13.4 |
| Auth | jsonwebtoken | 5.7.0 |
| DB | ibm_db | 2.0.1 |
| Logging | winston | 2.2.0 |

### Entry Point

`server.js` (all endpoints defined inline; `routes/accounts.js` exists but is not wired up)

### API Endpoints

| Method | Path | Purpose |
|--------|------|---------|
| POST | `/api/v1/login` | Device authentication, JWT issuance |
| GET | `/api/v1/accounts/list` | List customer's accounts |
| GET | `/api/v1/accounts/:id/balance` | Current balance |
| GET | `/api/v1/accounts/:id/transactions` | Transaction history (paginated) |
| GET | `/health` | Health check endpoint |
| + ~10 more | Various | Inline in server.js |

### Authentication

- JWT-based bearer token auth
- Secret: hardcoded static string
- Tokens never expire
- Device un-enrollment does not revoke tokens
- Token payload includes `cust_id` and `device_id`

### Known Issues

- Balance computation differs from web app (JIRA-4471)
- Joint accounts not shown (only PRIMARY_CUST_ID matches)
- OFFSET pagination on 2.4B-row TRANSACTION table (p99 = 11 seconds)
- 240GB log file with no rotation
- npm audit: 47 vulnerabilities (12 high, 8 critical)
- `routes/accounts.js` is dead code (kept because a test imports it)

---

## 4. Fraud Detection Service (Python)

### Source

`fraud-service/fraud_score.py`

### Technology

| Layer | Technology | Version |
|-------|-----------|---------|
| Runtime | Python | 3.6 (system python) |
| DB driver | ibm_db | via ibm_db_dbi |
| Dependency mgmt | pip | No virtualenv |

### Execution Model

- **Mode:** Nightly batch (step 3 of run_nightly.sh)
- **Input:** Recent transactions from read-replica
- **Output:** Fraud scores written to primary DB
- **Batch limit:** 50,000 transactions per run

### Scoring Algorithm

Rule-based weighted scoring (not machine learning):

1. For each transaction, evaluate applicable factors
2. Sum weights for all matching factors
3. If total score >= 70 (threshold), flag for review

### Suspicious Memo Pattern

Regex matching: `crypto`, `bitcoin`, `btc`, `wire transfer`, `western union`, `moneygram`, `cashapp`, `venmo to unknown`, `gift card`, `steam wallet`, `prepaid`, `forex`, `nigerian`, `prince`, `inheritance`, `pharmacy.*overseas`

This regex is duplicated in `mobile-api/server.js`.

### Special Cases

- **Henderson exemption:** OVERRIDE_FLAG accounts receive -40 weight (effectively unflaggable)
- **Override accounts (~340):** Same exemption applies

### Data Staleness

- Reads from replica (15-min behind primary)
- Batch runs once nightly
- Effective detection lag: 15 minutes + hours-to-overnight = ~24 hours

---

## 5. AI Transaction Categorizer (Flask)

### Source

`ai-categorizer/app.py`

### Technology

| Layer | Technology | Version |
|-------|-----------|---------|
| Framework | Flask | (version not pinned) |
| AI | OpenAI API | text-davinci-003 (deprecated) |
| DB | ibm_db_dbi | Direct connection |

### Deployment

- **Host:** `batch-srv-01`, port 5001
- **Process manager:** tmux session (user: `jbao`, left Aug 2023)
- **Uptime:** ~487 days (as of last documentation)
- **DNS:** None configured (`ai-cat.firststreet.local` was never created)
- **Health check:** None automated

### Endpoints

| Method | Path | Purpose |
|--------|------|---------|
| POST | `/categorize-batch` | Batch categorize uncategorized transactions |
| POST | `/categorize` | Single transaction categorization (inferred) |

### Categories

```
GROCERY, RESTAURANT, GAS, UTILITIES, RENT, SHOPPING,
ENTERTAINMENT, TRAVEL, HEALTHCARE, INSURANCE, TRANSFER,
PAYROLL, ATM, FEE, INTEREST, OTHER
```

These do NOT match the data team's ~40 categories from the `LOOKUP_CODE` table.

### Failure Modes

- OpenAI rate limit at month-end: categorization silently fails, CATEGORY_CD = NULL
- OpenAI API key revoked: silent failure
- Deprecated model (`text-davinci-003`): intermittent failures
- OOM on shared host: can kill co-resident fraud service

---

## 6. Batch Orchestrator

### Source

`batch/run_nightly.sh`

### Schedule

02:00 Central daily via cron on `batch-srv-01`

### Steps

| Step | Component | Failure Impact |
|------|-----------|----------------|
| 1 | DLYBAL01 (COBOL via FTP/JCL) | Balances not reconciled |
| 2 | SP_CALC_INTEREST_v3 (DB2 stored proc) | Interest not accrued |
| 3 | fraud_score.py (Python) | Fraud not scored |
| 4 | AI categorizer (curl to localhost:5001) | Categories not assigned |
| 5 | statement-gen (Java JAR) | Statements not generated |

### Error Handling

- `set -u` enabled (undefined variable = error)
- `set -e` intentionally NOT enabled
- Each step logs status and continues regardless of exit code
- Overall exit: 0 = all passed, 1 = at least one failed
- Log file: `/var/log/firststreet/nightly/YYYYMMDD.log`
- Expected log ending: `===== nightly batch complete (exit=0) =====`

### Operational Notes

- The AI categorizer curl call does not check response status
- The AI categorizer fails ~50% of the time at month-end (expected)
- The interest proc (step 2) can run for hours; do NOT kill it mid-execution
- If killed mid-execution, customers receive double interest the next day
