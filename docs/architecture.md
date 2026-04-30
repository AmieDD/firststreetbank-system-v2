# Architecture

## System Context

FirstStreet Savings & Loan operates a hybrid banking platform spanning mainframe (COBOL/DB2), Java web (Struts 1 + Spring 2.5), Node.js mobile API, and Python batch services. All components share a single DB2 database via one service account.

## Deployment Topology

### Production Hosts

| Host | Role | OS | Services |
|------|------|----|----------|
| `corebank-mf.firststreet.local` | IBM z/Series mainframe | z/OS | DLYBAL01 (COBOL batch) |
| `corebank-prd-01.firststreet.local` | DB2 Primary | Linux | DB2 LUW 11.5 |
| `corebank-rep-01.firststreet.local` | DB2 Replica | Linux | DB2 LUW (15-min delay) |
| Web app server (unknown hostname) | Web + Admin | Linux | Tomcat 5.5, Java web app |
| `prod-mob-01` (inferred) | Mobile API | Linux | Node.js 8/14, Express |
| `batch-srv-01` | Batch orchestration | Linux | run_nightly.sh, fraud_score.py, AI categorizer (Flask on port 5001) |

### Load Balancers

- **LB-1** (primary): Enforces IP allowlist on `/admin/*`
- **LB-2** (failover, added 2014): Does NOT enforce IP allowlist on `/admin/*`

When LB-1 is in maintenance, the admin console is publicly accessible.

## Component Architecture

### 1. Core Ledger (COBOL - DLYBAL01)

**Purpose:** Nightly general ledger reconciliation. Sums posted transactions per account, compares against `LEDGER_BALANCE`, flags discrepancies to `BAL-EXCEPT` report.

**Runtime:** IBM z/Series, submitted via FTP-drop of JCL deck to mainframe.

**Execution:**
1. Batch orchestrator FTPs JCL to `corebank-mf.firststreet.local`
2. Mainframe executes DLYBAL01
3. Mainframe drops marker file at `/var/firststreet/bridge/dlybal01.done`
4. Orchestrator polls for marker (5s intervals, 1-hour timeout)

**Constraints:**
- Must run exactly once per day
- Must complete before 04:00 or the web batch fails
- Must run BEFORE `SP_CALC_INTEREST_v3`
- Rerun requires calling `CLEANUP-DLYBAL` first
- Processes accounts in status A (Active), F (Frozen), D (Dormant)

**Tolerance:** `WS-MAX-DIFF = +0.05` (exceptions flagged above 5 cents difference)

### 2. Online Banking Web App (Java/Struts + Spring)

**Purpose:** Customer-facing online banking portal. Also hosts the internal admin console.

**Technology stack:**
- Servlet 2.3 descriptor (2004, never upgraded)
- Apache Struts 1 Action framework (~27 remaining actions)
- Spring 2.5 controllers (12 actions migrated in 2009)
- Apache Tomcat 5.5
- Apache Commons DBCP 1.2.2 (EOL)
- Java 1.4 compilation target

**Authentication:**
- `USER_LOGIN` (V1): MD5 hashes, ~30% of active users (migration abandoned ~2015)
- `USER_LOGIN_V2`: bcrypt hashes, ~70% of active users
- Login tries V2 first, falls back to V1
- Session-based auth with 15-minute idle timeout
- `AuthFilter` checks session for `/dashboard/*`, `/accounts/*`, `/transfers/*`
- `/admin/*` is NOT filtered by `AuthFilter`

**Admin Console (`/admin/*`):**
- No code-level authentication (relies on LB IP allowlist)
- Can dump customer records, accounts, run arbitrary SQL, reset passwords, flip override flags
- Shared login: `branch-admin` (password in source comments)

### 3. Mobile API (Node.js)

**Purpose:** REST API bridge between iOS/Android apps and the core banking DB. Bypasses the Java web app entirely.

**Technology stack:**
- Node.js 8 (production), package.json says >=0.12
- Express 4.13.4
- JWT authentication (tokens never expire)
- Direct DB2 connection via `ibm_db`

**Known divergence from web app (JIRA-4471):**
- Mobile computes balances using `POSTED_TIMESTAMP` (24-hour rolling window)
- Web uses `POSTED_DATE = CURRENT DATE`
- Balances disagree for ~5 hours after midnight Central

**Endpoints (inline in server.js):**
- `POST /api/v1/login` - Device authentication, JWT issuance
- `GET /api/v1/accounts/*` - Account listing, balance, transactions
- Additional ~14 endpoints in server.js (3 duplicated in routes/accounts.js but unused)

**Security concerns:**
- JWT secret is a static hardcoded string
- Tokens never expire and device un-enrollment does not invalidate them
- Mix of parameterized and string-concatenated SQL queries
- 240GB log file with no rotation

### 4. Fraud Detection Service (Python)

**Purpose:** Nightly batch scoring of recent transactions for fraud likelihood. Flags high-scoring transactions for human review.

**Technology stack:**
- Python 3.6, system python, no virtualenv
- `ibm_db` for DB2 connectivity
- Rule-based scoring (NOT machine learning)

**Scoring model:**
- Hardcoded weights tuned once in 2019 against 4,300 labeled transactions
- Threshold: score >= 70 triggers review flag
- In practice, reviewers ignore scores below 85
- Data has drifted significantly; scores above ~70 are "essentially noise"

**Key weights:**

| Factor | Weight | Description |
|--------|--------|-------------|
| `velocity_5m` | +30 | >3 transactions in 5 minutes |
| `memo_keyword` | +25 | Matches suspicious memo regex |
| `new_payee` | +22 | First-time payee |
| `foreign_routing` | +20 | Non-domestic routing number |
| `high_amount` | +18 | Large transaction amount |
| `override_account` | -40 | Henderson exemption (CUST_ID 1247) |
| `recurring_pattern` | -15 | Matches established pattern |

**Data flow:**
- Reads from replica (15-min stale)
- Writes scores back to primary
- Batch limit: 50,000 transactions per run (added 2021)

### 5. AI Transaction Categorizer (Flask)

**Purpose:** Classifies transaction descriptions into spending categories using OpenAI GPT.

**Technology stack:**
- Flask web service on port 5001
- OpenAI API (text-davinci-003, deprecated model)
- Runs in a tmux session as user `jbao` on `batch-srv-01`

**Categories:** GROCERY, RESTAURANT, GAS, UTILITIES, RENT, SHOPPING, ENTERTAINMENT, TRAVEL, HEALTHCARE, INSURANCE, TRANSFER, PAYROLL, ATM, FEE, INTEREST, OTHER

**Known issues:**
- Categories do not match the data team's ~40 categories from `LOOKUP_CODE`
- No rate limiting (hits OpenAI rate limit at month-end)
- Failures are silent; categories come back NULL
- PII (customer names, account numbers) sent to OpenAI
- Compliance has not been informed this service exists
- Uses deprecated `text-davinci-003` completion API

## Batch Orchestration

### run_nightly.sh

**Schedule:** 02:00 Central via cron on `batch-srv-01`

**Critical design decisions:**
- `set -u` but NOT `set -e` (failures must not halt the pipeline)
- Steps execute sequentially; ordering is critical
- Each step logs status but continues on failure
- Exit status 0 = all passed, 1 = at least one step failed

### Step Dependencies

```
DLYBAL01 ──► SP_CALC_INTEREST_v3 ──► fraud_score.py ──► AI categorizer ──► statement-gen
   │                │                       │                                      │
   │                │                       │                                      │
   └── must finish  └── must run after      └── reads output of 1+2               └── reads ALL
       before 04:00     DLYBAL01                                                       previous
```

## Integration Points

### COBOL ↔ Batch Server

- FTP-based JCL submission (no JES API)
- Marker file polling for completion detection
- Bridge directory: `/var/firststreet/bridge/`

### Web App ↔ Mobile API

- Mobile API can call back to web app using `X-Mobile-Bridge-Token` header
- This header bypasses CSRF protection in `TransferController`
- Token is a static string in source code

### Fraud Bridge (DISABLED)

- Spring bean `fraudBridge` in `applicationContext.xml`
- Intended for real-time fraud scoring on web transfers
- Feature flag `FEATURE_FRAUD_REALTIME = false` since 2017
- Python service has no synchronous endpoint; calls always time out

### SOAP Gateway (DECOMMISSIONED)

- SWIFT gateway at `swift-gw.firststreet.local:8443`
- Bean still defined in applicationContext.xml (removing breaks build)
- `TransferController` catches and ignores connection failures
