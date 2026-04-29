-- ============================================================
-- FirstStreet Savings & Loan - Core Database Schema
-- Originally created: 1998-03-14 (Y2K remediation pending)
-- Last "official" update: see CHANGELOG (file missing)
-- DBA: Barb Whitfield (retired 2017) -> ??? -> currently nobody
-- ============================================================
-- NOTE: This file is rebuilt by hand from production every few years.
-- It does NOT match production exactly. Do not use to recreate prod.
-- ============================================================

-- TODO: figure out what database we actually target
-- Originally Oracle 8i, migrated to DB2 in 2004, mostly works on
-- PostgreSQL now if you squint. MSSQL syntax in stored procs (don't ask).

CREATE TABLE CUSTOMER_MASTER (
    CUST_ID              NUMERIC(10)   NOT NULL,
    CUST_NO              VARCHAR(15),              -- legacy customer number from pre-1998 system, may be null for new
    CUST_TYPE_CD         CHAR(1)       NOT NULL,   -- I=Individual, B=Business, J=Joint, T=Trust, X=??? see CUSTOMER_TYPES
    CUST_SUB_TYPE_CD     CHAR(2),                  -- only populated for some CUST_TYPE_CDs, ask Barb
    SSN                  VARCHAR(11),              -- format "###-##-####" sometimes "#########" sometimes NULL
    TIN                  VARCHAR(11),              -- for businesses, but individuals sometimes have it too
    FNAME                VARCHAR(30),              -- first name OR business name (yes really)
    MNAME                VARCHAR(30),
    LNAME                VARCHAR(40),
    NAME_SUFFIX          VARCHAR(10),
    DOB                  DATE,
    GENDER               CHAR(1),                  -- M, F, U, or NULL. Compliance asked us to add more in 2019, never did.
    ADDR1                VARCHAR(50),
    ADDR2                VARCHAR(50),
    ADDR3                VARCHAR(50),              -- rarely used, but the COBOL writes to it
    CITY                 VARCHAR(30),
    STATE_CD             CHAR(2),
    ZIP                  VARCHAR(10),              -- "12345" or "12345-6789"
    ZIP_PLUS4            VARCHAR(4),               -- ALSO populated separately by the address verification batch (2006)
    COUNTRY_CD           CHAR(3)       DEFAULT 'USA',
    HOME_PHONE           VARCHAR(20),
    WORK_PHONE           VARCHAR(20),
    WORK_PHONE_EXT       VARCHAR(6),
    MOBILE_PHONE         VARCHAR(20),              -- added 2008
    FAX                  VARCHAR(20),              -- still populated by the COBOL, never displayed
    EMAIL                VARCHAR(100),
    EMAIL_VERIFIED       CHAR(1)       DEFAULT 'N',
    EMAIL_VERIFIED_DATE  DATE,
    PREF_CONTACT_METHOD  CHAR(1),                  -- E=Email, P=Phone, M=Mail, S=SMS, U=Unknown
    MARKETING_OPT_IN     CHAR(1)       DEFAULT 'Y', -- pre-CAN-SPAM default, do not change without legal
    MARKETING_OPT_IN_DATE DATE,
    -- ----- block added 2002 for Patriot Act/KYC -----
    KYC_STATUS           CHAR(1),                  -- V=Verified, P=Pending, F=Failed, R=Re-review, NULL=pre-2002
    KYC_DATE             DATE,
    KYC_DOCUMENT_TYPE    VARCHAR(20),
    KYC_DOCUMENT_NO      VARCHAR(40),
    KYC_DOCUMENT_STATE   CHAR(2),
    KYC_DOCUMENT_EXPIRES DATE,
    PEP_FLAG             CHAR(1)       DEFAULT 'N', -- Politically Exposed Person
    OFAC_CHECKED_DATE    DATE,
    OFAC_HIT             CHAR(1)       DEFAULT 'N',
    -- ----- block added 2008 during the unpleasantness -----
    RISK_RATING          NUMERIC(2),               -- 1-5, 5=highest. Calculated by SP_CALC_RISK (deprecated but still called)
    RISK_RATING_DATE     DATE,
    RISK_OVERRIDE_FLAG   CHAR(1)       DEFAULT 'N', -- if Y, RISK_RATING is manually set, do not recompute
    RISK_OVERRIDE_BY     VARCHAR(20),               -- employee ID, not FK because employees table is in a different schema
    RISK_OVERRIDE_REASON VARCHAR(200),
    -- ----- block added 2014 for mobile -----
    MOBILE_ENROLLED      CHAR(1)       DEFAULT 'N',
    MOBILE_ENROLLED_DATE TIMESTAMP,
    DEVICE_ID            VARCHAR(64),               -- only stores most recent device, ugh
    -- ----- block added 2019 for fraud service -----
    FRAUD_SCORE          NUMERIC(5,2),              -- 0-100, updated nightly by Python service
    FRAUD_SCORE_DATE     TIMESTAMP,
    FRAUD_REVIEW_FLAG    CHAR(1)       DEFAULT 'N',
    -- ----- standard audit columns (added inconsistently 2003-2011) -----
    CREATED_DATE         TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    CREATED_BY           VARCHAR(20)   DEFAULT 'BATCH',
    LAST_MODIFIED_DATE   TIMESTAMP,
    LAST_MODIFIED_BY     VARCHAR(20),
    LAST_LOGIN_DATE      TIMESTAMP,                 -- populated by web app, not mobile (separate column below)
    LAST_LOGIN_DATE_MOBILE TIMESTAMP,               -- added 2014, populated by mobile-api only
    RECORD_STATUS        CHAR(1)       DEFAULT 'A', -- A=Active, I=Inactive, D=Deleted (soft), C=Closed, M=Merged
    MERGED_INTO_CUST_ID  NUMERIC(10),               -- if RECORD_STATUS='M', points to surviving record
    -- the next column was added by Mike in 2013 for "a one-off report"
    SPECIAL_FLAG_1       CHAR(1),                   -- nobody knows. do not set. do not query.
    LEGACY_NOTES         VARCHAR(2000),             -- pipe-delimited K=V pairs, mostly. sometimes JSON. sometimes prose.
    PRIMARY KEY (CUST_ID)
);

-- The unique constraint on SSN was removed 2009 because of joint accounts
-- with shared SSN handling. Should probably be (SSN, CUST_TYPE_CD).
CREATE INDEX IDX_CUSTOMER_SSN ON CUSTOMER_MASTER(SSN);
CREATE INDEX IDX_CUSTOMER_LNAME ON CUSTOMER_MASTER(LNAME, FNAME);
CREATE INDEX IDX_CUSTOMER_PHONE ON CUSTOMER_MASTER(HOME_PHONE);
-- TODO: index on EMAIL, mobile-api does full table scans

-- ============================================================
-- ACCOUNTS
-- ============================================================
-- Account numbers are 12 digits, structured as:
--   BBB-PP-NNNNNN-C
--   BBB    = branch code (3 digits)
--   PP     = product type (2 digits) -- see PRODUCT_CODES
--   NNNNNN = sequence (6 digits)
--   C      = Luhn check digit
-- Some legacy accounts are 10 digits (pre-1998, no branch code).
-- The mobile-api does NOT validate the check digit. The web app does.
-- The COBOL does on write but not on read. Good luck.

CREATE TABLE ACCOUNT (
    ACCT_ID              NUMERIC(12)   NOT NULL,
    ACCT_NO              VARCHAR(12)   NOT NULL,    -- displayed to customer, see numbering above
    ACCT_TYPE_CD         CHAR(2)       NOT NULL,    -- CK, SV, MM, CD, LN, MG, HE, IR, ?? (see SP_GET_ACCT_TYPES)
    PRODUCT_CD           VARCHAR(8),                -- finer-grained than ACCT_TYPE_CD, sometimes
    PRIMARY_CUST_ID      NUMERIC(10)   NOT NULL,
    BRANCH_CD            CHAR(3),
    OPENED_DATE          DATE          NOT NULL,
    CLOSED_DATE          DATE,
    STATUS_CD            CHAR(1)       NOT NULL,    -- A=Active, C=Closed, F=Frozen, D=Dormant, R=Restricted, X=??
    -- balance fields. yes there are several. yes they sometimes disagree.
    LEDGER_BALANCE       NUMERIC(15,2) DEFAULT 0,   -- the COBOL truth, updated nightly
    AVAILABLE_BALANCE    NUMERIC(15,2) DEFAULT 0,   -- ledger minus holds, updated near-real-time by web app
    CURRENT_BALANCE      NUMERIC(15,2) DEFAULT 0,   -- mobile-api computes this differently. JIRA-4471 (open since 2018)
    PENDING_BALANCE      NUMERIC(15,2) DEFAULT 0,   -- pending transactions, mobile only
    -- interest
    INTEREST_RATE        NUMERIC(7,4),              -- APR, percent. Some old CDs stored as decimal (0.0325), some as percent (3.25). Check OPENED_DATE < 2005.
    INTEREST_ACCRUED     NUMERIC(15,4) DEFAULT 0,
    INTEREST_PAID_YTD    NUMERIC(15,2) DEFAULT 0,
    LAST_INTEREST_DATE   DATE,
    -- limits
    OVERDRAFT_LIMIT      NUMERIC(10,2) DEFAULT 0,
    DAILY_WITHDRAW_LIMIT NUMERIC(10,2) DEFAULT 500,
    DAILY_TRANSFER_LIMIT NUMERIC(10,2) DEFAULT 2500,
    -- the OVERRIDE_FLAG. originally added for one VIP in 2011.
    -- now used by ~340 accounts. some legitimately, some not.
    -- do not "clean up" without talking to compliance.
    OVERRIDE_FLAG        CHAR(1)       DEFAULT 'N',
    OVERRIDE_REASON      VARCHAR(200),
    -- statement preferences
    STATEMENT_FREQUENCY  CHAR(1)       DEFAULT 'M', -- M=Monthly, Q=Quarterly, A=Annual, N=None
    STATEMENT_DELIVERY   CHAR(1)       DEFAULT 'P', -- P=Paper, E=Electronic, B=Both
    LAST_STATEMENT_DATE  DATE,
    -- audit
    CREATED_DATE         TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    CREATED_BY           VARCHAR(20),
    LAST_MODIFIED_DATE   TIMESTAMP,
    LAST_MODIFIED_BY     VARCHAR(20),
    PRIMARY KEY (ACCT_ID)
);

CREATE INDEX IDX_ACCOUNT_NO ON ACCOUNT(ACCT_NO);
CREATE INDEX IDX_ACCOUNT_CUST ON ACCOUNT(PRIMARY_CUST_ID);
-- FK to CUSTOMER_MASTER was disabled in 2007 because of nightly batch performance.
-- ALTER TABLE ACCOUNT ADD CONSTRAINT FK_ACCOUNT_CUST FOREIGN KEY (PRIMARY_CUST_ID) REFERENCES CUSTOMER_MASTER(CUST_ID);

-- Joint owners, signers, etc. Many-to-many.
CREATE TABLE ACCOUNT_HOLDER (
    ACCT_ID              NUMERIC(12)   NOT NULL,
    CUST_ID              NUMERIC(10)   NOT NULL,
    RELATIONSHIP_CD      CHAR(2)       NOT NULL,    -- PR=Primary, JT=Joint, SG=Signer, BN=Beneficiary, PA=POA
    OWNERSHIP_PCT        NUMERIC(5,2),              -- only for some relationship types, mostly NULL
    EFFECTIVE_DATE       DATE          NOT NULL,
    END_DATE             DATE,
    CREATED_DATE         TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (ACCT_ID, CUST_ID, RELATIONSHIP_CD, EFFECTIVE_DATE)
);

-- ============================================================
-- TRANSACTIONS - The Holy Ledger
-- ============================================================
-- This table is partitioned by month in production (not shown).
-- Total row count: ~2.4 billion across all partitions.
-- DO NOT run unbounded queries on this table. The mobile-api does. We know.

CREATE TABLE TRANSACTION (
    TXN_ID               NUMERIC(18)   NOT NULL,
    ACCT_ID              NUMERIC(12)   NOT NULL,
    POSTED_DATE          DATE          NOT NULL,
    EFFECTIVE_DATE       DATE          NOT NULL,    -- may differ from POSTED_DATE for backdated txns
    POSTED_TIMESTAMP     TIMESTAMP,                 -- added 2014, NULL for older rows
    TXN_TYPE_CD          CHAR(3)       NOT NULL,    -- DEP, WDR, XFR, FEE, INT, ADJ, REV, ... see TXN_TYPES
    TXN_SUB_TYPE_CD      VARCHAR(8),                -- finer grain, often NULL
    -- amount is signed: positive = credit to account, negative = debit
    AMOUNT               NUMERIC(15,2) NOT NULL,
    RUNNING_BALANCE      NUMERIC(15,2),             -- post-transaction. NOT always populated. NOT trustworthy.
    -- description: this field is a war zone
    DESCRIPTION          VARCHAR(255),              -- raw text, sometimes pipe-delimited, sometimes JSON, sometimes EBCDIC remnants
    MERCHANT_NAME        VARCHAR(50),               -- parsed from DESCRIPTION by the fraud service. ~70% accurate.
    CATEGORY_CD          VARCHAR(20),               -- assigned by the AI categorizer (since 2023). NULL for older rows.
    -- reference fields
    CHECK_NO             VARCHAR(10),
    REFERENCE_NO         VARCHAR(30),               -- ACH trace, wire ref, card auth code, etc. polymorphic.
    COUNTERPARTY_ACCT    VARCHAR(20),
    COUNTERPARTY_ROUTING VARCHAR(9),
    COUNTERPARTY_NAME    VARCHAR(50),
    -- channels
    CHANNEL_CD           CHAR(3),                   -- BR=Branch, AT=ATM, WB=Web, MB=Mobile, AC=ACH, WI=Wire, CK=Check, BO=Backoffice
    DEVICE_ID            VARCHAR(64),               -- mobile only
    IP_ADDRESS           VARCHAR(45),               -- web/mobile, sometimes IPv4, sometimes IPv6, sometimes "unknown"
    -- fraud
    FRAUD_FLAGGED        CHAR(1)       DEFAULT 'N',
    FRAUD_REVIEWED       CHAR(1)       DEFAULT 'N',
    FRAUD_SCORE          NUMERIC(5,2),
    -- the override flag again. inherited from ACCOUNT.OVERRIDE_FLAG at txn time.
    OVERRIDE_USED        CHAR(1)       DEFAULT 'N',
    -- reversal tracking
    REVERSAL_OF_TXN_ID   NUMERIC(18),               -- if this is a reversal, points to the original
    REVERSED_BY_TXN_ID   NUMERIC(18),               -- if this was reversed, points to the reversal
    -- audit
    CREATED_DATE         TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    CREATED_BY           VARCHAR(20),
    SOURCE_SYSTEM        VARCHAR(10),               -- COBOL, WEB, MOBILE, FRAUD, AI, BATCH, MANUAL
    PRIMARY KEY (TXN_ID)
);

CREATE INDEX IDX_TXN_ACCT_DATE ON TRANSACTION(ACCT_ID, POSTED_DATE DESC);
CREATE INDEX IDX_TXN_REF ON TRANSACTION(REFERENCE_NO);
-- IDX_TXN_DESC was dropped in 2019, slowed down inserts. fraud service does LIKE '%...%' anyway.

-- ============================================================
-- USER LOGINS - the auth situation
-- ============================================================
-- Three auth systems, layered:
--   1. USER_LOGIN: original web app (2004), MD5 hashes
--   2. USER_LOGIN_V2: added 2015, bcrypt. migration was supposed to be complete by 2016.
--      ~30% of active users still only exist in USER_LOGIN.
--   3. MOBILE_AUTH: added 2014, separate token system. customers have to "enroll" mobile
--      separately, which is why some customers can log into web but not mobile.
-- Yes, customers can have credentials in any subset of the three.
-- Yes, password resets only update the systems they're already in.

CREATE TABLE USER_LOGIN (
    USER_ID              NUMERIC(10)   NOT NULL,
    CUST_ID              NUMERIC(10),
    USERNAME             VARCHAR(30)   NOT NULL,
    PASSWORD_HASH        VARCHAR(32)   NOT NULL,    -- MD5. yes really. yes still.
    PASSWORD_CHANGED     DATE,
    SECURITY_Q1          VARCHAR(100),
    SECURITY_A1          VARCHAR(100),              -- plaintext. lowercased. not hashed.
    SECURITY_Q2          VARCHAR(100),
    SECURITY_A2          VARCHAR(100),
    LAST_LOGIN           TIMESTAMP,
    FAILED_ATTEMPTS      NUMERIC(2)    DEFAULT 0,
    LOCKED_FLAG          CHAR(1)       DEFAULT 'N',
    PRIMARY KEY (USER_ID)
);

CREATE TABLE USER_LOGIN_V2 (
    USER_ID              NUMERIC(10)   NOT NULL,
    CUST_ID              NUMERIC(10)   NOT NULL,
    USERNAME             VARCHAR(50)   NOT NULL,
    PASSWORD_HASH        VARCHAR(60)   NOT NULL,    -- bcrypt
    PASSWORD_CHANGED     TIMESTAMP,
    PASSWORD_RESET_TOKEN VARCHAR(64),
    PASSWORD_RESET_EXPIRES TIMESTAMP,
    MFA_ENABLED          CHAR(1)       DEFAULT 'N',
    MFA_SECRET           VARCHAR(64),               -- TOTP secret, base32. not encrypted at rest. INFOSEC-892.
    LAST_LOGIN           TIMESTAMP,
    LAST_LOGIN_IP        VARCHAR(45),
    FAILED_ATTEMPTS      NUMERIC(2)    DEFAULT 0,
    LOCKED_FLAG          CHAR(1)       DEFAULT 'N',
    LOCKED_DATE          TIMESTAMP,
    CREATED_DATE         TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (USER_ID),
    CONSTRAINT UQ_USERNAME_V2 UNIQUE (USERNAME)
);

CREATE TABLE MOBILE_AUTH (
    DEVICE_ID            VARCHAR(64)   NOT NULL,
    CUST_ID              NUMERIC(10)   NOT NULL,
    DEVICE_TOKEN         VARCHAR(255)  NOT NULL,    -- not hashed. not rotated. valid until customer un-enrolls.
    DEVICE_NAME          VARCHAR(100),              -- "John's iPhone"
    PUSH_TOKEN           VARCHAR(255),
    BIOMETRIC_ENABLED    CHAR(1)       DEFAULT 'N',
    ENROLLED_DATE        TIMESTAMP     DEFAULT CURRENT_TIMESTAMP,
    LAST_USED            TIMESTAMP,
    PRIMARY KEY (DEVICE_ID)
);

-- ============================================================
-- LOOKUP/REFERENCE TABLES
-- ============================================================

CREATE TABLE BRANCH (
    BRANCH_CD            CHAR(3)       NOT NULL,
    BRANCH_NAME          VARCHAR(50),
    ROUTING_NO           VARCHAR(9),
    ADDR1                VARCHAR(50),
    CITY                 VARCHAR(30),
    STATE_CD             CHAR(2),
    ZIP                  VARCHAR(10),
    PHONE                VARCHAR(20),
    OPENED_DATE          DATE,
    CLOSED_DATE          DATE,
    PRIMARY KEY (BRANCH_CD)
);

-- this table is a mess. half the codes here are not used by anything.
-- half the codes used by the system are not in this table.
CREATE TABLE LOOKUP_CODE (
    LOOKUP_TYPE          VARCHAR(20)   NOT NULL,
    LOOKUP_CD            VARCHAR(10)   NOT NULL,
    DESCRIPTION          VARCHAR(100),
    SORT_ORDER           NUMERIC(3),
    ACTIVE_FLAG          CHAR(1)       DEFAULT 'Y',
    PRIMARY KEY (LOOKUP_TYPE, LOOKUP_CD)
);

-- "temp" table from a 2009 data migration. still load-bearing.
-- the nightly batch reads from this. removing it breaks statements.
CREATE TABLE TEMP_STMT_2009 (
    ACCT_ID              NUMERIC(12),
    STMT_DATE            DATE,
    DATA_BLOB            VARCHAR(4000),
    LOADED_DATE          TIMESTAMP
);
