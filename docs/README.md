# FirstStreet Savings & Loan - Core Banking Platform

**Version:** 2.4.7  
**Last documentation review:** 2026-05-01  
**Status:** Production (no CI/CD; manual deploys)

---

## Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Repository Layout](#repository-layout)
4. [Component Inventory](#component-inventory)
5. [Data Model](#data-model)
6. [Authentication and Authorization](#authentication-and-authorization)
7. [Nightly Batch Pipeline](#nightly-batch-pipeline)
8. [Build and Deploy](#build-and-deploy)
9. [Configuration and Secrets](#configuration-and-secrets)
10. [Known Issues and Technical Debt](#known-issues-and-technical-debt)
11. [Security Findings](#security-findings)
12. [Ownership and Contacts](#ownership-and-contacts)

---

## Overview

This repository contains the full source of FirstStreet Savings & Loan's retail
banking platform. The system serves online banking (browser), mobile (iOS and
Android), branch back-office tooling, and nightly batch operations including
balance reconciliation, interest accrual, fraud scoring, and statement
generation.

The platform is composed of **six** components spanning five languages and four
runtime environments, united by a single shared DB2 database and a single
shared database credential (`WEBAPP_RW`).

| # | Component | Tech | Year Introduced | Current Owner |
|---|-----------|------|-----------------|---------------|
| 1 | Core Ledger (DLYBAL01) | COBOL / DB2 mainframe | 1998 | DataCorp (vendor, $400/hr) |
| 2 | Online Banking Web App | Java 1.4 / Struts 1.2 / JSP | 2004 | Unassigned |
| 3 | Spring Transfer Controllers | Java 8 / Spring 2.5 | 2009 | Unassigned |
| 4 | Mobile API | Node.js (8 in prod) / Express 4.13 | 2014 | Unassigned |
| 5 | Fraud Detection Service | Python 3.6 / ibm_db | 2019 | Jin Liu |
| 6 | AI Transaction Categorizer | Python 3 / Flask / OpenAI | 2023 | Unassigned |

---

## Architecture

```
                      ┌──────────────────┐
                      │   Customer       │
                      │  (Browser)       │
                      └────────┬─────────┘
                               │ HTTPS
                      ┌────────▼─────────┐
                      │  Web App (Java)  │
                      │  Struts + Spring │
                      └──┬────────────┬──┘
                         │            │
      X-Mobile-Bridge    │            │ JDBC (WEBAPP_RW)
      ──────────────►    │            │
                         │     ┌──────▼──────────┐
┌──────────────────┐     │     │  DB2 Primary     │
│   Customer       │     │     │  corebank-prd-01 │
│  (iOS/Android)   │     │     └──────┬──────────┘
└────────┬─────────┘     │            │ replication (~15 min)
         │ HTTPS         │     ┌──────▼──────────┐
┌────────▼─────────┐     │     │  DB2 Replica     │
│  Mobile API      │─────┘     │  corebank-rep-01 │
│  (Node.js)       │           └──────▲──────────┘
└──────────────────┘                  │ read
                                      │
┌──────────────────┐    write   ┌─────┴──────────┐
│ Fraud Service    │───────────►│  DB2 Primary   │
│ (Python, nightly)│◄───────────│  (read from    │
└──────────────────┘    read    │   replica)     │
                                └────────────────┘
┌──────────────────┐
│ AI Categorizer   │──── HTTPS ──► OpenAI API
│ (Flask, nightly) │──── JDBC ───► DB2 Primary
└──────────────────┘

┌──────────────────────────────────────────────┐
│  Mainframe (IBM z/Series)                    │
│  ┌─────────┐                                 │
│  │ DLYBAL01│  COBOL nightly reconciliation   │
│  └─────────┘  submitted via FTP/JCL          │
└──────────────────────────────────────────────┘
```

**Key architectural facts:**

- All application components share one DB2 user (`WEBAPP_RW`) with read/write
  access to the entire schema.
- The web app and mobile API compute balances using different algorithms. They
  diverge for approximately 5 hours after midnight Central (JIRA-4471).
- The fraud service reads from the replica (15-minute lag) and writes back to
  the primary. Scores are approximately 24 hours stale by design.
- The AI categorizer calls OpenAI with raw transaction descriptions that may
  contain PII.
- The COBOL program communicates with the batch server via FTP-submitted JCL
  decks and a shared filesystem marker file.

---

## Repository Layout

```
firststreetbank-system-v2/
├── core-cobol/              COBOL mainframe source (DLYBAL01)
│   └── DLYBAL01.CBL         Nightly GL reconciliation program
├── web-legacy/              2004 Struts/JSP online banking web app
│   ├── build.xml             Ant 1.6 build (targets Java 1.4)
│   └── src/main/
│       ├── java/com/firststreet/web/
│       │   ├── AdminConsoleServlet.java   Admin console (no auth)
│       │   ├── AuthFilter.java            Session-based auth filter
│       │   ├── BankConstants.java         Credentials, feature flags, constants
│       │   ├── LoginAction.java           Dual-path login (MD5 + bcrypt)
│       │   └── Utils.java                 Shared utilities (date, SSN, acct parsing)
│       └── webapp/
│           ├── login.jsp                  Login page (reflected XSS)
│           ├── accountSummary.jsp         Account list (SQL injection)
│           └── WEB-INF/
│               ├── web.xml                Servlet 2.3 descriptor
│               └── struts-config.xml      Struts 1.2 action mappings
├── web-spring/              2009 Spring 2.5 controllers (partial migration)
│   └── src/main/
│       ├── java/com/firststreet/spring/
│       │   ├── applicationContext.xml     Spring beans, data source, dead SOAP bean
│       │   └── TransferController.java    Internal transfers (CSRF bypass via header)
│       └── webapp/WEB-INF/views/transfers/
│           └── error.jsp                  Transfer error (reflected XSS)
├── mobile-api/              2014 Node.js REST API for iOS/Android
│   ├── package.json          Express 4.13, lodash 4.11, 47 npm audit findings
│   ├── server.js             Main server (JWT auth, hardcoded secret, SQL injection)
│   └── routes/accounts.js    Dead code (not wired; kept for tests)
├── fraud-service/           2019 Python fraud scoring batch
│   ├── fraud_score.py        Rule-based scoring (no ML), nightly batch
│   └── requirements.txt      ibm-db 3.0.1, frozen since 2019
├── ai-categorizer/          2023 Flask GPT categorizer (intern project, in production)
│   └── app.py                OpenAI Completion API (deprecated model), no auth
├── db/
│   ├── schema/01_schema.sql  Approximate schema (does not match prod exactly)
│   ├── procs/
│   │   ├── sp_calc_interest_v3.sql   Interest accrual (tiered MM, override 2x)
│   │   └── sp_assess_overdraft_fees.sql   Overdraft fee assessment ($35, daily cap 5)
│   └── seed/seed_data.sql    Dev/QA seed data
├── batch/
│   └── run_nightly.sh        Cron-based nightly batch orchestrator
├── docs/
│   ├── README.md             This file
│   └── runbook.md            Operations runbook
└── CHANGELOG.md              Narrative changelog (incomplete)
```

---

## Component Inventory

### 1. Core Ledger - DLYBAL01 (COBOL)

**Source:** [core-cobol/DLYBAL01.CBL](../core-cobol/DLYBAL01.CBL)  
**Runtime:** IBM z/Series mainframe  
**Schedule:** Nightly at 02:00 Central, must complete before 04:00  

**Purpose:** General ledger reconciliation. For each active, frozen, or dormant
account, sums all posted transactions and compares the computed balance to
`LEDGER_BALANCE`. Discrepancies exceeding $0.05 are written to the BAL-EXCEPT
exception file.

**Key behaviors:**

- Accounts with `OVERRIDE_FLAG = 'Y'` are exempt from exception reporting
  (compliance requirement).
- Uses `ABS()` on difference comparison (2014 patch for mobile-API desync).
- Must run before interest accrual. Must not run more than once per day.
- If rerun is needed, `CLEANUP-DLYBAL` must be called first.
- The on-call pager for exceptions routes to a defunct number.

### 2. Online Banking Web App (Java/Struts)

**Source:** [web-legacy/](../web-legacy/)  
**Runtime:** Tomcat 5.5, Java 1.4 source / Java 8 compile host  
**Framework:** Apache Struts 1.2, JSP  
**Build:** Apache Ant 1.6 ([build.xml](../web-legacy/build.xml))  

**Purpose:** Customer-facing online banking portal. Handles login, account
summary, transfers (recurring), profile management, and branch staff admin
console.

**Key facts:**

- The production WAR was last built in August 2022. The build server no longer
  exists. Production deploys reuse the archived WAR.
- Contains 27 Struts actions. About 12 were migrated to Spring controllers in
  2009; the rest remain as Struts actions.
- `Utils.java` is 3,247 lines in production, containing date formatters, SSN
  validators, phone parsers, and ad-hoc JSON/XML/SOAP code.
- `SimpleDateFormat` instances are static and not thread-safe, causing sporadic
  date-formatting errors (~200 sub-cent exceptions per week).
- The admin console (`/admin/*`) is not behind `AuthFilter` and can run
  arbitrary SELECT queries.

### 3. Spring Transfer Controllers (Java/Spring 2.5)

**Source:** [web-spring/](../web-spring/)  
**Framework:** Spring 2.5 (never upgraded)  
**Build:** Maven 2.2.1  

**Purpose:** Internal (account-to-account) transfer processing. Created during
a 2009 modernization effort that was descoped after migrating ~12 of 27 actions.

**Key facts:**

- Coexists with Struts in the same WAR. Shares session, DB pool, and
  `Utils.java`.
- Opens JDBC connections manually rather than using Spring's transaction
  management.
- CSRF protection is bypassed by any request containing the
  `X-Mobile-Bridge-Token` header (a static string in source code).
- Calls a SOAP gateway that has been dead since 2018; errors are caught and
  silently ignored.
- The `fraudBridge` bean for real-time fraud scoring was wired but never enabled
  (`FEATURE_FRAUD_REALTIME = false` since 2017).
- Joint account owners (non-primary) cannot initiate transfers.
- Accounts with `OVERRIDE_FLAG = 'Y'` bypass the insufficient-balance check.

### 4. Mobile API (Node.js)

**Source:** [mobile-api/](../mobile-api/)  
**Runtime:** Node.js 8 in production (package.json says `>=0.12`)  
**Framework:** Express 4.13.4  
**Build:** `npm install`  

**Purpose:** REST API bridge between iOS/Android apps and the core banking
database. Bypasses the Java web app and connects directly to DB2.

**Key facts:**

- JWT tokens never expire. Device tokens are never revoked.
- Auto-enrolls any device on login with no MFA challenge.
- The V1 login path (MD5 fallback) uses string-concatenated SQL
  (SQL injection, INFOSEC-2018-mobile-021).
- Computes balances differently than the web app: uses a 24-hour rolling window
  on `POSTED_TIMESTAMP` rather than `POSTED_DATE` (JIRA-4471).
- Transaction history uses `OFFSET` pagination on a 2.4-billion-row table
  (p99 latency: ~11 seconds).
- Joint accounts do not appear (only `PRIMARY_CUST_ID` is checked).
- `routes/accounts.js` is dead code—not wired to the server. Kept because
  a test file requires it.
- No log rotation. The log file on `prod-mob-01` grows to ~240 GB.
- 47 npm audit vulnerabilities (12 high, 8 critical).

### 5. Fraud Detection Service (Python)

**Source:** [fraud-service/](../fraud-service/)  
**Runtime:** Python 3.6, system Python on `batch-srv-01`  
**Dependencies:** ibm-db 3.0.1 (frozen since 2019)  

**Purpose:** Nightly batch fraud scoring. Reads recent transactions from the
DB2 replica, applies rule-based scoring with hardcoded weights, and writes
scores and flags back to the primary.

**Key facts:**

- No ML. The original plan for scikit-learn was descoped in 2019.
- Weights were tuned once against 4,300 transactions in 2019. Data has
  drifted significantly. Scores above ~70 are essentially noise, but the
  threshold remains at 70. Reviewers ignore everything below 85.
- The "Henderson exemption" subtracts 40 points for any account with
  `OVERRIDE_FLAG = 'Y'` (~340 accounts).
- Three DB round-trips per transaction for context (velocity, device age,
  override flag). Batch is capped at 50,000 transactions per run.
- Reads from the replica (15-minute lag). Scores are ~24 hours stale.
- Duplicate fraud-memo regex exists in both `fraud_score.py` and
  `mobile-api/server.js`. They are maintained independently.

### 6. AI Transaction Categorizer (Flask)

**Source:** [ai-categorizer/](../ai-categorizer/)  
**Runtime:** Flask, running in a tmux session as user `jbao` on `batch-srv-01`,
port 5001  
**Dependencies:** Flask, openai, ibm_db_dbi  

**Purpose:** Categorizes transaction descriptions using the OpenAI Completion
API. Results are written to `TRANSACTION.CATEGORY_CD`.

**Key facts:**

- Uses the deprecated `text-davinci-003` model and the deprecated
  `openai.Completion.create` API.
- No authentication on any endpoint. Exposed on the corporate network.
- Runs with `debug=True`.
- The category list (16 categories) does not match the data team's ~40
  categories from `LOOKUP_CODE`.
- Sends raw transaction descriptions (which may contain PII) to the OpenAI
  API. Compliance has not been informed.
- Hits the OpenAI rate limit every month-end. Fails silently; affected
  transactions get `CATEGORY_CD = NULL`.
- The nightly batch is triggered by `curl` from `run_nightly.sh`. The result
  is not checked.
- The tmux session has been running since intern deployment in 2023.

---

## Data Model

**Database:** DB2 LUW 11.5  
**Primary host:** `corebank-prd-01.firststreet.local:50000`  
**Replica host:** `corebank-rep-01.firststreet.local:50000` (~15-minute lag)  
**Schema note:** The file [db/schema/01_schema.sql](../db/schema/01_schema.sql)
is an approximation. It was rebuilt by hand from production and does not match
production exactly.

### Core Tables

| Table | Purpose | Approx Rows | Notes |
|-------|---------|-------------|-------|
| `CUSTOMER_MASTER` | Customer records | ~50K+ | 80+ columns. SSN format inconsistent. Duplicate records exist. |
| `ACCOUNT` | Deposit and loan accounts | ~100K+ | 4 balance columns that sometimes disagree. |
| `ACCOUNT_HOLDER` | Many-to-many customer-account relationships | — | Joint owners, signers, beneficiaries, POA. |
| `TRANSACTION` | All financial transactions | ~2.4 billion | Partitioned by month in prod. Do not run unbounded queries. |
| `USER_LOGIN` | Legacy auth (MD5 hashes) | ~47K | ~30% of active users. Plaintext security answers. |
| `USER_LOGIN_V2` | Modern auth (bcrypt) | ~33K | MFA secret stored unencrypted. Migration never completed. |
| `MOBILE_AUTH` | Mobile device enrollment | — | Tokens not hashed, not rotated. |
| `BRANCH` | Branch office reference | 5 | Includes closed and virtual branches. |
| `LOOKUP_CODE` | Code/description lookups | — | Incomplete. Many codes in production are not in this table. |
| `TEMP_STMT_2009` | Statement generation temp table | — | "Temporary" since 2009. Load-bearing for statement batch. |

### Account Number Format

12-digit structured format: `BBB-PP-NNNNNN-C`

| Segment | Meaning |
|---------|---------|
| `BBB` | Branch code (3 digits) |
| `PP` | Product type (2 digits) |
| `NNNNNN` | Sequence (6 digits) |
| `C` | Luhn check digit |

Legacy accounts (pre-1998) are 10 digits with no branch code. The mobile API
does not validate the check digit. The web app does. The COBOL validates on
write but not on read.

### Balance Fields (ACCOUNT table)

| Column | Updated By | Description |
|--------|-----------|-------------|
| `LEDGER_BALANCE` | COBOL (nightly) | Source of truth. Updated by nightly reconciliation. |
| `AVAILABLE_BALANCE` | Web app (near-real-time) | Ledger minus holds. |
| `CURRENT_BALANCE` | Mobile API | Computed differently (24-hour rolling window). JIRA-4471. |
| `PENDING_BALANCE` | Mobile API only | Pending transactions. |

### Interest Rate Storage

Pre-2005 accounts store rates as decimals (e.g., `0.0325` = 3.25%).
Post-2005 accounts store rates as percentages (e.g., `3.25` = 3.25%).
Accounts opened in calendar year 2005 are ambiguous. The stored procedure uses
a heuristic (`< 1` = decimal, `>= 1` = percent), which is wrong for ~80
accounts (JIRA-1247).

### The OVERRIDE_FLAG

Originally added in 2011 for a single VIP account (CUST_ID 1247, Robert
Henderson). Now applies to ~340 accounts. Effects:

- **DLYBAL01:** Exempt from balance exception reporting.
- **SP_CALC_INTEREST_v3:** Interest accrual is doubled (2x).
- **SP_ASSESS_OVERDRAFT_FEES:** Exempt from overdraft fees.
- **TransferController:** Bypasses insufficient-balance check.
- **fraud_score.py:** Subtracts 40 points from fraud score.

**Do not modify OVERRIDE_FLAG accounts without consulting compliance.**

---

## Authentication and Authorization

The system has **three** independent authentication mechanisms with no
unified identity layer.

### USER_LOGIN (V1) - Legacy MD5

- Created 2004. MD5 hashes. Plaintext security questions.
- ~30% of active users (~14,000 customers) still authenticate via this table.
- SQL injection exists in the V1 login path in both `LoginAction.java` and
  `mobile-api/server.js`.

### USER_LOGIN_V2 - Bcrypt

- Created 2015. Bcrypt hashes. MFA TOTP secret stored unencrypted.
- Migration from V1 was started, partially run, and abandoned. Removing V1
  would lock out ~14,000 customers.
- Failed-attempt tracking is not wired for V2 (only V1 increments).

### MOBILE_AUTH - Device Tokens

- Created 2014. Separate enrollment. Tokens not hashed, not rotated.
- JWT tokens issued by the mobile API never expire.
- New devices auto-enroll on login with no MFA challenge.

### Authorization Gaps

- `AuthFilter` checks only for session presence, not resource ownership.
  URL parameter manipulation (e.g., changing `?id=` in
  `accountSummary.jsp`) can access other customers' data.
- `/admin/*` is not mapped through `AuthFilter`. Access relies on an IP
  allowlist on load balancer LB-1; the failover LB-2 does not enforce it.
- Branch staff share a single login (`branch-admin / b4Ranch01!`, unrotated
  since 2014).
- The mobile bridge header (`X-Mobile-Bridge-Token`) bypasses CSRF checks in
  `TransferController`. The token value is a static string in source code.

---

## Nightly Batch Pipeline

**Orchestrator:** [batch/run_nightly.sh](../batch/run_nightly.sh)  
**Schedule:** 02:00 Central via cron on `batch-srv-01`  
**Failure behavior:** Script continues on individual step failure (`set -u` but
not `set -e`). Only `EXIT_STATUS=2` (statement generation failure) is
considered a hard failure.

### Step Sequence (Order Is Critical)

| Step | Component | Description | Failure Impact |
|------|-----------|-------------|----------------|
| 1 | DLYBAL01 (COBOL) | GL reconciliation. Submitted via FTP/JCL. Polls for marker file (1-hour timeout). | Downstream steps use stale balances. |
| 2 | SP_CALC_INTEREST_v3 | Interest accrual on SV, MM, CD, IRA accounts. | Missing interest postings. If killed mid-run, customers receive 2x interest the next day. |
| 3 | fraud_score.py | Scores up to 50K recent transactions. Reads replica, writes primary. | Transactions go unscored. No immediate customer impact. |
| 4 | AI categorizer | `curl POST` to Flask on localhost:5001. Categorizes yesterday's uncategorized transactions. | Categories remain NULL. Fails ~50% at month-end (rate limit). |
| 5 | Statement generation | Java JAR using legacy web app classpath. Must run after all other steps. | **Compliance impact.** EXIT_STATUS=2 triggers alert email. |

### Stored Procedures

**SP_CALC_INTEREST_v3** ([db/procs/sp_calc_interest_v3.sql](../db/procs/sp_calc_interest_v3.sql))

- Processes account types: SV, MM, CD, IRA (active and dormant).
- Year basis: SV/MM use 365/366 (leap year aware). CDs use 360 (pre-2005) or
  365 (post-2005). IRAs always use 365.
- Premium money market (`MM-PREM`) uses tiered rates: base rate up to $25K,
  +25bp from $25K-$100K, +50bp above $100K.
- Override accounts receive 2x interest.
- The Feb 29 leap-year workaround subtracts one accrual day for accounts opened
  on Feb 29 in non-leap years. This causes the known ~0.3% off-by-one-cent
  error.
- Errors are silently swallowed per account (JIRA-3088).

**SP_ASSESS_OVERDRAFT_FEES** ([db/procs/sp_assess_overdraft_fees.sql](../db/procs/sp_assess_overdraft_fees.sql))

- Assesses $35 overdraft fee on active checking accounts with
  `LEDGER_BALANCE < -(OVERDRAFT_LIMIT)`.
- Daily cap: 5 fees per account (not per customer). Customers with multiple
  checking accounts can incur 5 fees on each.
- `GRANDFATHERED` product code (~12 accounts, mostly deceased holders) is
  exempt from all fees.
- Override accounts (`OVERRIDE_FLAG = 'Y'`) are exempt.
- Charges based on posting date, not clearing date. Checks that float 2-3 days
  generate fees that branch staff reverse manually (JIRA-3401).

---

## Build and Deploy

There is no CI/CD pipeline. Each component has a separate build tool.

### Prerequisites

| Component | Language | Build Tool | Runtime |
|-----------|----------|------------|---------|
| web-legacy | Java 1.4 (source) | Ant 1.6 | Tomcat 5.5, JDK 8 |
| web-spring | Java 8 | Maven 2.2.1 | Tomcat 5.5, JDK 8 |
| mobile-api | JavaScript | npm | Node.js 8 (prod) |
| fraud-service | Python 3.6 | pip | System Python |
| ai-categorizer | Python 3 | — | Flask dev server in tmux |

### Build Commands

```bash
# Web legacy - NOTE: requires signed JAR from build server that no longer exists.
# Production reuses the WAR last built August 2022.
cd web-legacy && ant war

# Web spring
cd web-spring && mvn package

# Mobile API
cd mobile-api && npm install

# Fraud service
cd fraud-service && pip install -r requirements.txt
```

### Current Production Deploy State

- **web-legacy:** Archived WAR at `\\fileshare\releases\firststreet-web-2.4.7-LAST_GOOD.war`.
  Cannot be rebuilt without the signing keystore from the decommissioned build
  server.
- **mobile-api:** Deployed on `prod-mob-01` under pm2.
- **fraud-service:** Runs as a batch job on `batch-srv-01` (system Python 3.6,
  no virtualenv).
- **ai-categorizer:** Runs in a tmux session on `batch-srv-01:5001` as user
  `jbao`, with `debug=True`.

---

## Configuration and Secrets

All credentials are hardcoded in source files. No external configuration
system, no secret manager, no environment variable injection.

| Secret | Location(s) | Current Value | Last Rotated |
|--------|-------------|---------------|--------------|
| DB2 credentials (WEBAPP_RW) | `BankConstants.java`, `applicationContext.xml`, `server.js`, `fraud_score.py`, `app.py`, `routes/accounts.js` | Hardcoded in source | 2019 |
| JWT signing secret | `server.js` | Hardcoded in source | Never |
| OpenAI API key | `app.py` | Hardcoded in source | 2023 (after leak) |
| Fraud bridge API key | `applicationContext.xml` | Hardcoded in source | Never (labeled "dev-key-not-real") |
| Mobile bridge CSRF bypass token | `server.js` | Hardcoded in source | Never |
| Admin console credentials | Shared knowledge | `branch-admin / b4Ranch01!` | Never (since 2014) |
| FTP batch submit credentials | `run_nightly.sh` | Hardcoded in script | Unknown |
| Legacy session secret | `BankConstants.java` | Hardcoded in source | Never |

**Feature flags** are compile-time constants in `BankConstants.java`. Changing
any flag requires a rebuild and redeploy.

| Flag | Value | Description |
|------|-------|-------------|
| `FEATURE_NEW_LOGIN_PAGE` | `true` | Enabled |
| `FEATURE_BCRYPT_MIGRATION` | `true` | V2 login path active |
| `FEATURE_MOBILE_BRIDGE` | `true` | Mobile-to-web bridge active |
| `FEATURE_FRAUD_REALTIME` | `false` | Real-time fraud bridge never finished |
| `FEATURE_AI_CATEGORIES` | `true` | AI categorizer active |

---

## Known Issues and Technical Debt

### Critical (Active Customer Impact)

| ID | Description | Since | Component |
|----|-------------|-------|-----------|
| JIRA-4471 | Mobile and web compute balances differently. Mobile uses 24-hour rolling window on `POSTED_TIMESTAMP`; web uses `POSTED_DATE`. Diverge ~5 hours after midnight. | 2018 | mobile-api, web-legacy |
| JIRA-1247 | Interest rate disambiguation fails for ~80 CD accounts opened in 2005. Rate heuristic (`< 1` = decimal) is wrong for sub-1% rates stored as percentages. | 2009 | SP_CALC_INTEREST_v3 |
| JIRA-3401 | Overdraft fees charged on posting date, not clearing date. Checks that float 2-3 days generate improper fees reversed manually by branch staff. | 2014 | SP_ASSESS_OVERDRAFT_FEES |
| JIRA-2014 | `SimpleDateFormat` instances in `Utils.java` are static and not thread-safe. Causes ~200 spurious sub-cent balance exceptions per week and sporadic wrong-year display on statements. | 2014 | web-legacy |

### High (Operational/Compliance Risk)

| ID | Description | Since | Component |
|----|-------------|-------|-----------|
| JIRA-3088 | `SP_CALC_INTEREST_v3` silently swallows per-account errors. Unknown number of accounts may have incorrect interest. | Unknown | SP_CALC_INTEREST_v3 |
| — | Overdraft daily cap is per-account, not per-customer. Customers with multiple checking accounts can incur 5 fees per account per day. | 2017 | SP_ASSESS_OVERDRAFT_FEES |
| — | ~14,000 users still authenticate via MD5 (V1). V1-to-V2 migration was abandoned. | 2015 | USER_LOGIN |
| — | Customer deduplication not possible automatically. Last attempt (2014) corrupted production. ~Known duplicates exist (e.g., CUST_ID 10003/10004). | 2014 | CUSTOMER_MASTER |
| — | AI categorizer sends PII to OpenAI. Compliance has not been informed. | 2023 | ai-categorizer |

### Technical Debt

- **No CI/CD.** No automated tests in the build pipeline.
- **No log rotation** on mobile-api (~240 GB log file).
- **No secret management.** All credentials hardcoded across 6+ files.
- **No service accounts.** All components share `WEBAPP_RW`.
- **Dead code:** `routes/accounts.js` (dead, kept for tests),
  `SwiftGatewayClient` (dead since 2018, kept for bean dependencies),
  `adminToolForm` (dead since 2009, kept for build).
- **TEMP_STMT_2009** table: "temporary" since 2009, load-bearing for
  statement generation.
- **npm vulnerabilities:** 47 findings (12 high, 8 critical). lodash 4.11.2
  (should be 4.17.x).
- **fraud-service dependencies** frozen since 2019. No virtualenv.
- **Routing number** `FIRSTSTREET_ROUTING` in `BankConstants.java` is wrong
  (`021000021` instead of the actual `071904779`). Has been wrong for 8+ years.

---

## Security Findings

The following represent significant security vulnerabilities identified through
code review. Each has an associated INFOSEC or JIRA ticket where noted.

| Finding | Severity | Location | Ticket |
|---------|----------|----------|--------|
| SQL injection in V1 login (string concatenation) | **Critical** | `LoginAction.java`, `server.js` | INFOSEC-401 |
| SQL injection in admin console (all operations) | **Critical** | `AdminConsoleServlet.java` | INFOSEC-201 |
| SQL injection in account summary JSP | **Critical** | `accountSummary.jsp` | INFOSEC-419 |
| Admin console reachable from public internet when LB-1 in maintenance | **Critical** | `AdminConsoleServlet.java`, LB-2 config | INFOSEC-201 |
| Arbitrary SELECT query execution via admin console | **Critical** | `AdminConsoleServlet.java` | INFOSEC-201 |
| Hardcoded DB credentials in 6+ source files | **High** | Multiple | INFOSEC-401 |
| Hardcoded JWT secret, never rotated | **High** | `server.js` | INFOSEC-2015-04 |
| Hardcoded OpenAI API key in source | **High** | `app.py` | INFRA-2024-031 |
| JWT tokens never expire | **High** | `server.js` | INFOSEC-2019-MOBILE-007 |
| MD5 password hashes (V1 table, ~14K users) | **High** | `USER_LOGIN` | — |
| Plaintext security question answers | **High** | `USER_LOGIN` | — |
| MFA TOTP secret stored unencrypted at rest | **High** | `USER_LOGIN_V2` | INFOSEC-892 |
| CSRF bypass via static header value | **High** | `TransferController.java` | INFOSEC-2017-08 |
| Reflected XSS on login page | **Medium** | `login.jsp` | INFOSEC-419 |
| Reflected XSS on transfer error page | **Medium** | `error.jsp` | INFOSEC-2018-mobile-021 |
| Reflected XSS on account summary page | **Medium** | `accountSummary.jsp` | INFOSEC-419 |
| No MFA on mobile device enrollment | **Medium** | `server.js` | INFOSEC-2019-MOBILE-007 |
| PII sent to OpenAI API | **Medium** | `app.py` | — |
| Flask running with `debug=True` in production | **Medium** | `app.py` | — |
| No Content-Security-Policy headers | **Low** | All JSPs | — |
| jQuery 1.4.2 (2010, multiple known CVEs) | **Low** | JSP pages | — |

---

## Ownership and Contacts

| Area | Contact | Notes |
|------|---------|-------|
| Database / stored procedures | **No current owner** | Barb Whitfield retired 2017. No successor. |
| COBOL / mainframe | **DataCorp Mainframe Services** | External vendor. PO renewed annually. $400/hr. |
| Web app (Struts + Spring) | **No current owner** | Previous owners: T. Reeves, M. Patel, K. Sundaram, M. Donnelly (all departed). Engineering assigns ad-hoc on P1. |
| Mobile API | **No current owner** | Derek Park departed 2016. |
| Fraud service | **Jin Liu** | Reluctant owner. Only remaining original contributor. |
| AI categorizer | **No current owner** | Built by intern J. Bao (summer 2023, returned to school). |
| Infrastructure / DBA | **No current owner** | Mike Donnelly departed 2022. On-call pager routes to his old number. |
