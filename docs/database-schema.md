# Database Schema Reference

> Last updated: 2026-04-30
> Source: `db/schema/01_schema.sql` (approximate - may not match production exactly)
> DBA: Vacant since 2017

## Database Platform

- **Engine:** DB2 LUW 11.5
- **Primary host:** `corebank-prd-01.firststreet.local:50000`
- **Replica host:** `corebank-rep-01.firststreet.local:50000` (15-minute replication delay)
- **Database name:** `COREBANK`
- **Service account:** `WEBAPP_RW` (shared by all services)

## Schema Notes

- The schema file in this repo is rebuilt by hand from production periodically and **does not match production exactly**.
- Foreign keys were disabled in 2007 for batch performance reasons.
- Originally Oracle 8i (pre-2004), migrated to DB2 in 2004.
- Some stored procedures contain MSSQL syntax artifacts.

## Core Tables

### CUSTOMER_MASTER

The primary customer record table. One row per customer identity (with known duplicates).

| Column | Type | Description |
|--------|------|-------------|
| `CUST_ID` | NUMERIC(10) PK | Primary key, system-generated |
| `CUST_NO` | VARCHAR(15) | Legacy customer number (pre-1998 system), nullable for new customers |
| `CUST_TYPE_CD` | CHAR(1) | I=Individual, B=Business, J=Joint (deprecated 2008, still used), T=Trust, X=Unknown (exists in prod) |
| `SSN` | VARCHAR(11) | Format varies: "###-##-####" or "#########" or NULL |
| `TIN` | VARCHAR(11) | For businesses; sometimes populated for individuals |
| `FNAME` | VARCHAR(30) | First name OR business name (dual-purpose) |
| `LNAME` | VARCHAR(40) | Last name |
| `EMAIL` | VARCHAR(100) | No unique constraint, no index (mobile-api does full table scans) |
| `KYC_STATUS` | CHAR(1) | V=Verified, P=Pending, F=Failed, R=Re-review, NULL=pre-2002 account |
| `PEP_FLAG` | CHAR(1) | Politically Exposed Person indicator |
| `RISK_RATING` | NUMERIC(2) | 1-5 scale (5=highest), calculated by SP_CALC_RISK (deprecated but still called) |
| `RISK_OVERRIDE_FLAG` | CHAR(1) | If Y, rating is manually set; do not recompute |
| `MOBILE_ENROLLED` | CHAR(1) | Y/N, added 2014 |
| `DEVICE_ID` | VARCHAR(64) | Only stores most recent device |
| `FRAUD_SCORE` | NUMERIC(5,2) | 0-100, updated nightly by fraud service |
| `RECORD_STATUS` | CHAR(1) | A=Active, I=Inactive, D=Deleted (soft), C=Closed, M=Merged |
| `MERGED_INTO_CUST_ID` | NUMERIC(10) | Points to surviving record when RECORD_STATUS='M' |
| `SPECIAL_FLAG_1` | CHAR(1) | Unknown purpose, added 2013 for "a one-off report" |
| `LEGACY_NOTES` | VARCHAR(2000) | Pipe-delimited K=V pairs, sometimes JSON, sometimes prose |

**Indexes:**
- `IDX_CUSTOMER_SSN` on SSN (unique constraint removed 2009 for joint accounts)
- `IDX_CUSTOMER_LNAME` on (LNAME, FNAME)
- `IDX_CUSTOMER_PHONE` on HOME_PHONE
- Missing: EMAIL index (causes full table scans from mobile-api)

**Known data issues:**
- Duplicate customers exist (e.g., CUST_ID 10003 and 10004 are the same person with different name formats)
- KYC re-verifications in 2008-2010 created new records instead of updating existing ones
- **Do not attempt automated deduplication** - last attempt (2014) corrupted production

---

### ACCOUNT

Financial accounts linked to customers. One customer may have multiple accounts.

| Column | Type | Description |
|--------|------|-------------|
| `ACCT_ID` | NUMERIC(12) PK | Primary key |
| `ACCT_NO` | VARCHAR(12) | Customer-facing account number (12-digit or legacy 10-digit) |
| `ACCT_TYPE_CD` | CHAR(2) | CK=Checking, SV=Savings, MM=Money Market, CD=Certificate of Deposit, LN=Loan, MG=Mortgage, HE=Home Equity, IR=IRA |
| `PRODUCT_CD` | VARCHAR(8) | Finer-grained than ACCT_TYPE_CD (e.g., CHK-STD, CHK-PREM, SAV-STD, MM-PREM, GRANDFATHERED) |
| `PRIMARY_CUST_ID` | NUMERIC(10) | Owning customer (FK disabled since 2007) |
| `STATUS_CD` | CHAR(1) | A=Active, C=Closed, F=Frozen, D=Dormant, R=Restricted, X=Unknown |
| `LEDGER_BALANCE` | NUMERIC(15,2) | COBOL truth, updated nightly by DLYBAL01 |
| `AVAILABLE_BALANCE` | NUMERIC(15,2) | Ledger minus holds, updated near-real-time by web app |
| `CURRENT_BALANCE` | NUMERIC(15,2) | Mobile-api computes differently (JIRA-4471) |
| `INTEREST_RATE` | NUMERIC(7,4) | APR. Pre-2005 accounts: stored as decimal (0.0325). Post-2005: stored as percent (3.25). 2005 accounts: ambiguous. |
| `OVERDRAFT_LIMIT` | NUMERIC(10,2) | Default 0 |
| `OVERRIDE_FLAG` | CHAR(1) | Originally for one VIP (2011), now ~340 accounts. Exempts from fees, modifies fraud scoring. |
| `STATEMENT_FREQUENCY` | CHAR(1) | M=Monthly, Q=Quarterly, A=Annual, N=None |
| `STATEMENT_DELIVERY` | CHAR(1) | P=Paper, E=Electronic, B=Both |

**Account number format (12-digit):**
```
BBB-PP-NNNNNN-C
 │   │    │    └─ Luhn check digit
 │   │    └────── Sequence (6 digits)
 │   └─────────── Product type (2 digits)
 └─────────────── Branch code (3 digits)
```

Legacy accounts (pre-1998) are 10 digits with no branch code prefix.

**Validation inconsistencies:**
- Web app validates Luhn check digit
- Mobile API does NOT validate check digit
- COBOL validates on write but not on read

---

### TRANSACTION

Transaction records. Referenced as having 2.4 billion rows in production.

| Column | Type | Description |
|--------|------|-------------|
| `TXN_ID` | (implied PK) | Transaction identifier |
| `ACCT_ID` | NUMERIC(12) | Account reference |
| `POSTED_DATE` | DATE | Date posted (used by web app for balance) |
| `POSTED_TIMESTAMP` | TIMESTAMP | Precise posting time (used by mobile API for balance) |
| `TXN_TYPE_CD` | CHAR(3) | DEP, WDR, XFR, FEE, INT, ADJ, REV |
| `AMOUNT` | NUMERIC | Transaction amount |
| `DESCRIPTION` | VARCHAR | Polymorphic field with ~30 ad-hoc formats from various source systems |
| `MERCHANT_NAME` | VARCHAR | Merchant identifier |
| `CATEGORY_CD` | VARCHAR | Set by AI categorizer (may be NULL if categorization failed) |
| `RUNNING_BALANCE` | NUMERIC | Balance after this transaction |
| `FRAUD_FLAGGED` | CHAR(1) | Set by fraud_score.py |
| `FRAUD_REVIEWED` | CHAR(1) | Set by human reviewers |
| `FRAUD_SCORE` | NUMERIC | Score from fraud service |

**Performance note:** No per-account index that includes TXN_ID. The mobile API uses OFFSET pagination on this table; p99 latency is 11 seconds.

---

### USER_LOGIN (V1 - MD5)

Original authentication table. Still active for ~30% of users (~14,000 customers).

| Column | Type | Description |
|--------|------|-------------|
| `USERNAME` | VARCHAR | Login username |
| `PASSWORD_HASH` | VARCHAR | MD5 hash |
| `CUST_ID` | NUMERIC(10) | Customer reference |

---

### USER_LOGIN_V2 (bcrypt)

Modern authentication table. Active for ~70% of users.

| Column | Type | Description |
|--------|------|-------------|
| `USER_ID` | (PK) | User identifier |
| `USERNAME` | VARCHAR | Login username |
| `PASSWORD_HASH` | VARCHAR | bcrypt hash |
| `CUST_ID` | NUMERIC(10) | Customer reference |
| `LOCKED_FLAG` | CHAR(1) | Y if account locked |
| `FAILED_ATTEMPTS` | NUMERIC | Consecutive failed login count |

---

### MOBILE_AUTH

Device enrollment for mobile API.

| Column | Type | Description |
|--------|------|-------------|
| `DEVICE_ID` | VARCHAR | Device identifier |
| `CUST_ID` | NUMERIC(10) | Customer reference |

**Issue:** Device tokens never expire. Un-enrolled devices retain valid JWTs.

---

### BRANCH

Branch office records.

| Column | Type | Description |
|--------|------|-------------|
| `BRANCH_CD` | CHAR(3) PK | 3-digit branch code |
| `NAME` | VARCHAR | Branch display name |
| `ROUTING_NO` | VARCHAR | ABA routing number |
| `ADDRESS` fields | Various | Physical address |
| `CLOSED_DATE` | DATE | NULL if still open |

Special codes: `007` = Online Banking (virtual), `999` = Internal Use

---

### LOOKUP_CODE

Reference data / code table.

| Column | Type | Description |
|--------|------|-------------|
| `CODE_TYPE` | VARCHAR | Category (CUST_TYPE, ACCT_TYPE, TXN_TYPE) |
| `CODE_VALUE` | VARCHAR | Code value |
| `DESCRIPTION` | VARCHAR | Human-readable label |
| `SORT_ORDER` | NUMERIC | Display ordering |
| `ACTIVE_FLAG` | CHAR(1) | Y if currently valid |

**Issue:** Values in this table periodically go out of sync with hardcoded constants in `BankConstants.java`. Neither source is definitively authoritative.

## Stored Procedures

### SP_CALC_INTEREST_v3

**Purpose:** Daily interest accrual for all interest-bearing accounts (SV, MM, CD, IR).

**Parameters:**

| Parameter | Direction | Type | Description |
|-----------|-----------|------|-------------|
| `P_AS_OF_DATE` | IN | DATE | Calculation date |
| `P_ACCT_ID` | IN | NUMERIC | Specific account, or NULL for all |
| `P_PROMO_RATE_OVERRIDE` | IN | NUMERIC | Ignored (2014 feature never shipped) |
| `P_DRY_RUN` | IN | CHAR | 'Y' for simulation mode |
| `P_OUT_PROCESSED` | OUT | NUMERIC | Count processed |
| `P_OUT_FAILED` | OUT | NUMERIC | Count failed |
| `P_OUT_TOTAL_ACCRUED` | OUT | NUMERIC | Total interest accrued |

**Business rules:**
- Year basis: SV/MM use 365 (366 in leap years), CD pre-2005 uses 360, CD post-2005 uses 365, IRA always 365
- Rate disambiguation: values < 1 assumed decimal, values >= 1 assumed percent (breaks for 2005 accounts with rates < 1%)
- Feb 29 accounts: fall back to Feb 28 in non-leap years
- Off by 1 cent ~0.3% of the time (reconciled manually monthly)
- **Do not modify.** Last code change 2014.

### SP_ASSESS_OVERDRAFT_FEES

**Purpose:** Assess overdraft fees on checking accounts that posted into negative balance.

**Parameters:**

| Parameter | Direction | Type | Description |
|-----------|-----------|------|-------------|
| `P_AS_OF_DATE` | IN | DATE | Assessment date |
| `P_DRY_RUN` | IN | CHAR | 'Y' for simulation |
| `P_OUT_FEES_ASSESSED` | OUT | NUMERIC | Total fees assessed |
| `P_OUT_TOTAL_AMOUNT` | OUT | NUMERIC | Total dollar amount |
| `P_OUT_SKIPPED_GRANDF` | OUT | NUMERIC | Skipped (grandfathered + override) |

**Business rules:**
- Daily cap: 5 fees per account (regulator requirement, 2017)
- Cap is per-account, not per-customer (multiple checking accounts can each accumulate 5)
- `GRANDFATHERED` product code: never charged (~12 accounts, mostly deceased founders)
- `OVERRIDE_FLAG = 'Y'`: never charged (Henderson exemption + ~340 other accounts)
- Charges on posting date, not clearing date (causes manual reversals for floating checks)

## Data Integrity Notes

1. **Balance disagreement:** Three balance columns (LEDGER, AVAILABLE, CURRENT) can disagree. LEDGER_BALANCE is the source of truth, updated nightly by COBOL.
2. **Customer duplicates:** Known duplicates exist. Do not attempt automated deduplication.
3. **Status code drift:** Codes in `BankConstants.java` and `LOOKUP_CODE` table go out of sync periodically.
4. **Interest rate format:** Accounts opened in calendar year 2005 have ambiguous rate storage format (~80 affected accounts).
