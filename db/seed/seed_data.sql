-- ============================================================
-- Seed data for FirstStreet Savings & Loan
-- DEV/QA only. DO NOT RUN IN PRODUCTION.
-- (this file was run in production once. 2012. don't ask.)
-- ============================================================

-- ----- branches -----
INSERT INTO BRANCH VALUES ('001', 'Main Branch - Downtown',     '021000021', '100 Main St',     'Springfield', 'IL', '62701', '217-555-0100', DATE '1987-06-15', NULL);
INSERT INTO BRANCH VALUES ('002', 'Westside Branch',            '021000021', '4400 W Oak Ave',  'Springfield', 'IL', '62704', '217-555-0200', DATE '1991-03-22', NULL);
INSERT INTO BRANCH VALUES ('003', 'Northgate (Closed)',         '021000021', '1200 N Plaza',    'Springfield', 'IL', '62702', '217-555-0300', DATE '1994-09-01', DATE '2009-12-31');
INSERT INTO BRANCH VALUES ('007', 'Online Banking (Virtual)',   '021000021', NULL,              NULL,          NULL, NULL,    NULL,           DATE '2004-01-01', NULL);
INSERT INTO BRANCH VALUES ('999', 'Internal Use - DO NOT USE',  NULL,         NULL,              NULL,          NULL, NULL,    NULL,           DATE '1998-01-01', NULL);

-- ----- lookup codes (incomplete; see CUSTOMER_TYPES wiki page [link dead]) -----
INSERT INTO LOOKUP_CODE VALUES ('CUST_TYPE',   'I', 'Individual',                 1, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('CUST_TYPE',   'B', 'Business',                   2, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('CUST_TYPE',   'J', 'Joint (deprecated 2008)',    3, 'Y');  -- still used though
INSERT INTO LOOKUP_CODE VALUES ('CUST_TYPE',   'T', 'Trust',                      4, 'Y');
-- code 'X' is used in production but not defined here. we know.
INSERT INTO LOOKUP_CODE VALUES ('ACCT_TYPE',   'CK', 'Checking',                  1, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('ACCT_TYPE',   'SV', 'Savings',                   2, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('ACCT_TYPE',   'MM', 'Money Market',              3, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('ACCT_TYPE',   'CD', 'Certificate of Deposit',    4, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('ACCT_TYPE',   'LN', 'Personal Loan',             5, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('ACCT_TYPE',   'MG', 'Mortgage',                  6, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('ACCT_TYPE',   'IR', 'IRA',                       7, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('TXN_TYPE',    'DEP', 'Deposit',                  1, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('TXN_TYPE',    'WDR', 'Withdrawal',               2, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('TXN_TYPE',    'XFR', 'Transfer',                 3, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('TXN_TYPE',    'FEE', 'Fee',                      4, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('TXN_TYPE',    'INT', 'Interest',                 5, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('TXN_TYPE',    'ADJ', 'Manual Adjustment',        6, 'Y');
INSERT INTO LOOKUP_CODE VALUES ('TXN_TYPE',    'REV', 'Reversal',                 7, 'Y');

-- ============================================================
-- CUSTOMERS
-- ============================================================

-- the admin "customer" - this is the seed admin login. yes it's tied to a fake customer.
-- yes this exists in production. yes it has been flagged. no it has not been removed.
INSERT INTO CUSTOMER_MASTER (CUST_ID, CUST_TYPE_CD, FNAME, LNAME, EMAIL, RECORD_STATUS, CREATED_BY, LEGACY_NOTES)
VALUES (1, 'I', 'System', 'Admin', '[email protected]', 'A', 'BOOTSTRAP', 'DO NOT DELETE|test account|admin');

-- Henderson - the famous override customer. real CUST_ID hardcoded in SP_CALC_INTEREST_v3.
INSERT INTO CUSTOMER_MASTER (CUST_ID, CUST_TYPE_CD, SSN, FNAME, LNAME, DOB, ADDR1, CITY, STATE_CD, ZIP, EMAIL, RISK_RATING, RISK_OVERRIDE_FLAG, RISK_OVERRIDE_BY, RISK_OVERRIDE_REASON)
VALUES (1247, 'I', '555-12-3456', 'Robert', 'Henderson', DATE '1955-04-12', '88 Maple Lane', 'Springfield', 'IL', '62704', '[email protected]', 1, 'Y', 'EMP-0042', 'VIP - per CEO 2011');

-- normal-ish demo customers
INSERT INTO CUSTOMER_MASTER (CUST_ID, CUST_NO, CUST_TYPE_CD, SSN, FNAME, LNAME, DOB, ADDR1, CITY, STATE_CD, ZIP, HOME_PHONE, EMAIL, KYC_STATUS, KYC_DATE, RISK_RATING, MOBILE_ENROLLED)
VALUES (10001, 'C-0010001', 'I', '111-22-3333', 'Sarah',   'Chen',     DATE '1982-07-19', '123 Elm St',     'Springfield', 'IL', '62701', '217-555-1001', '[email protected]',     'V', DATE '2018-03-15', 2, 'Y');

INSERT INTO CUSTOMER_MASTER (CUST_ID, CUST_NO, CUST_TYPE_CD, SSN, FNAME, LNAME, DOB, ADDR1, CITY, STATE_CD, ZIP, HOME_PHONE, EMAIL, KYC_STATUS, KYC_DATE, RISK_RATING, MOBILE_ENROLLED)
VALUES (10002, 'C-0010002', 'I', '222-33-4444', 'Marcus',  'Williams', DATE '1975-11-03', '456 Oak Ave',    'Springfield', 'IL', '62704', '217-555-1002', '[email protected]', 'V', DATE '2015-06-22', 3, 'N');

-- the duplicate customer problem. 10003 and 10004 are the same human.
-- "Patricia O'Brien" / "Pat OBrien" / different SSN formats.
INSERT INTO CUSTOMER_MASTER (CUST_ID, CUST_NO, CUST_TYPE_CD, SSN, FNAME, LNAME, DOB, ADDR1, CITY, STATE_CD, ZIP, EMAIL, KYC_STATUS, RECORD_STATUS, LEGACY_NOTES)
VALUES (10003, 'C-0010003', 'I', '333-44-5555', 'Patricia', 'O''Brien', DATE '1968-02-14', '789 Birch Rd', 'Springfield', 'IL', '62702', '[email protected]', 'V', 'A', 'possible dup of 10004?');
INSERT INTO CUSTOMER_MASTER (CUST_ID, CUST_NO, CUST_TYPE_CD, SSN, FNAME, LNAME, DOB, ADDR1, CITY, STATE_CD, ZIP, EMAIL, KYC_STATUS, RECORD_STATUS, LEGACY_NOTES)
VALUES (10004, 'C-0010004', 'I', '333445555',   'Pat',      'OBrien',   DATE '1968-02-14', '789 Birch Rd', 'Springfield', 'IL', '62702', '[email protected]',  'V', 'A', 'see 10003. ticket QA-118 open since 2019.');

-- joint customers - the Garcias
INSERT INTO CUSTOMER_MASTER (CUST_ID, CUST_NO, CUST_TYPE_CD, SSN, FNAME, LNAME, DOB, ADDR1, CITY, STATE_CD, ZIP, EMAIL, KYC_STATUS, MOBILE_ENROLLED)
VALUES (10005, 'C-0010005', 'I', '444-55-6666', 'Elena',  'Garcia', DATE '1990-09-30', '321 Pine St', 'Springfield', 'IL', '62703', '[email protected]', 'V', 'Y');
INSERT INTO CUSTOMER_MASTER (CUST_ID, CUST_NO, CUST_TYPE_CD, SSN, FNAME, LNAME, DOB, ADDR1, CITY, STATE_CD, ZIP, EMAIL, KYC_STATUS, MOBILE_ENROLLED)
VALUES (10006, 'C-0010006', 'I', '555-66-7777', 'Diego',  'Garcia', DATE '1988-12-05', '321 Pine St', 'Springfield', 'IL', '62703', '[email protected]',  'V', 'N');

-- a customer with the mysterious type 'X'
INSERT INTO CUSTOMER_MASTER (CUST_ID, CUST_TYPE_CD, FNAME, LNAME, EMAIL, KYC_STATUS, RECORD_STATUS, LEGACY_NOTES)
VALUES (10007, 'X', 'Estate of Margaret', 'Wojcik', '[email protected]', 'V', 'A', 'cust_type X = ??? from 1998 conversion. left as-is');

-- a soft-deleted customer (RECORD_STATUS='D')
INSERT INTO CUSTOMER_MASTER (CUST_ID, CUST_TYPE_CD, SSN, FNAME, LNAME, EMAIL, RECORD_STATUS, LAST_MODIFIED_DATE, LAST_MODIFIED_BY)
VALUES (10008, 'I', '999-88-7777', 'James',  'Petrov', '[email protected]', 'D', TIMESTAMP '2021-08-15 14:22:00', 'EMP-0091');

-- ============================================================
-- ACCOUNTS
-- ============================================================

-- Sarah Chen: checking + savings
INSERT INTO ACCOUNT VALUES (100001, '001019000017', 'CK', 'CHK-STD',  10001, '001', DATE '2010-04-12', NULL, 'A', 4287.50, 4187.50, 4287.50, 0,    NULL,    NULL, NULL, NULL, 0,    1000, 5000, 'N', NULL, 'M', 'E', DATE '2024-03-31', TIMESTAMP '2010-04-12 09:15:00', 'EMP-0033', NULL, NULL);
INSERT INTO ACCOUNT VALUES (100002, '001029000025', 'SV', 'SAV-STD',  10001, '001', DATE '2010-04-12', NULL, 'A', 18450.00, 18450.00, 18450.00, 0,  0.0050, 12.34, 47.89, DATE '2024-03-31', 0, 1000, 5000, 'N', NULL, 'Q', 'E', DATE '2024-03-31', TIMESTAMP '2010-04-12 09:18:00', 'EMP-0033', NULL, NULL);

-- Marcus Williams: checking with the legacy 10-digit account number
INSERT INTO ACCOUNT VALUES (100003, '0019000033',   'CK', 'CHK-PREM', 10002, '001', DATE '1999-08-22', NULL, 'A', 12500.00, 12200.00, 12500.00, 0, NULL, NULL, NULL, NULL, 500, 2500, 10000, 'N', NULL, 'M', 'P', DATE '2024-03-31', TIMESTAMP '1999-08-22 11:30:00', 'BATCH', NULL, NULL);

-- Henderson with the OVERRIDE_FLAG. because of course.
INSERT INTO ACCOUNT VALUES (100004, '001049000018', 'MM', 'MM-PREM',  1247,  '001', DATE '2011-02-14', NULL, 'A', 250000.00, 250000.00, 250000.00, 0, 2.5000, 156.78, 4521.22, DATE '2024-03-31', 0, 25000, 100000, 'Y', 'VIP per CEO 2011 - DO NOT REMOVE', 'M', 'P', DATE '2024-03-31', TIMESTAMP '2011-02-14 10:00:00', 'EMP-0001', NULL, NULL);

-- Patricia/Pat - one account on each duplicate customer record. lol. lmao.
INSERT INTO ACCOUNT VALUES (100005, '001019000041', 'CK', 'CHK-STD',  10003, '001', DATE '2014-05-20', NULL, 'A', 823.45, 823.45, 823.45, 0, NULL, NULL, NULL, NULL, 0, 1000, 5000, 'N', NULL, 'M', 'P', DATE '2024-03-31', TIMESTAMP '2014-05-20 13:45:00', 'EMP-0017', NULL, NULL);
INSERT INTO ACCOUNT VALUES (100006, '001029000058', 'SV', 'SAV-STD',  10004, '001', DATE '2019-11-08', NULL, 'A', 4200.00, 4200.00, 4200.00, 0, 0.0050, 1.75, 8.40, DATE '2024-03-31', 0, 1000, 5000, 'N', NULL, 'Q', 'E', DATE '2024-03-31', TIMESTAMP '2019-11-08 16:20:00', 'EMP-0023', NULL, NULL);

-- Garcia joint account
INSERT INTO ACCOUNT VALUES (100007, '002019000064', 'CK', 'CHK-JNT',  10005, '002', DATE '2018-06-30', NULL, 'A', 6750.25, 6750.25, 6750.25, 0, NULL, NULL, NULL, NULL, 0, 1500, 7500, 'N', NULL, 'M', 'E', DATE '2024-03-31', TIMESTAMP '2018-06-30 14:00:00', 'EMP-0044', NULL, NULL);

-- a dormant savings account that hasn't been touched since 2019
INSERT INTO ACCOUNT VALUES (100008, '001029000076', 'SV', 'SAV-STD',  10002, '001', DATE '2003-01-15', NULL, 'D', 47.18, 47.18, 47.18, 0, 0.0010, 0.00, 0.05, DATE '2019-12-31', 0, 1000, 5000, 'N', NULL, 'A', 'P', DATE '2019-12-31', TIMESTAMP '2003-01-15 10:00:00', 'BATCH', NULL, NULL);

-- a CD opened on Feb 29, 2020 - the leap year landmine
INSERT INTO ACCOUNT VALUES (100009, '001049000083', 'CD', 'CD-12MO',  10001, '001', DATE '2020-02-29', NULL, 'A', 10000.00, 10000.00, 10000.00, 0, 1.7500, 87.50, 175.00, DATE '2024-03-31', 0, 0, 0, 'N', NULL, 'A', 'P', DATE '2024-03-31', TIMESTAMP '2020-02-29 09:30:00', 'EMP-0033', NULL, NULL);

-- the famous CD opened in 2005 with rate < 1% (the JIRA-1247 victim)
INSERT INTO ACCOUNT VALUES (100010, '001049000091', 'CD', 'CD-60MO',  10002, '001', DATE '2005-08-04', NULL, 'A', 25000.00, 25000.00, 25000.00, 0, 0.7500, 18.75, 187.50, DATE '2024-03-31', 0, 0, 0, 'N', NULL, 'A', 'P', DATE '2024-03-31', TIMESTAMP '2005-08-04 14:15:00', 'BATCH', NULL, NULL);

-- ----- account holders (joint owners etc) -----
INSERT INTO ACCOUNT_HOLDER VALUES (100007, 10005, 'PR', 50.00, DATE '2018-06-30', NULL, TIMESTAMP '2018-06-30 14:00:00');
INSERT INTO ACCOUNT_HOLDER VALUES (100007, 10006, 'JT', 50.00, DATE '2018-06-30', NULL, TIMESTAMP '2018-06-30 14:00:00');

-- ============================================================
-- USER LOGINS - the auth nightmare
-- ============================================================

-- THE admin/admin account. MD5 of "admin" is 21232f297a57a5a743894a0e4a801fc3
-- this exists in dev, qa, AND production. flagged in 2018 audit. still here.
INSERT INTO USER_LOGIN (USER_ID, CUST_ID, USERNAME, PASSWORD_HASH, PASSWORD_CHANGED, SECURITY_Q1, SECURITY_A1)
VALUES (1, 1, 'admin', '21232f297a57a5a743894a0e4a801fc3', DATE '2004-01-01', 'mothers maiden name', 'smith');

-- Sarah - migrated to V2 (bcrypt)
INSERT INTO USER_LOGIN_V2 VALUES (10001, 10001, 'schen82', '$2a$10$N9qo8uLOickgx2ZMRZoMyeIjZAgcfl7p92ldGxad68LJZdL17lhWy', TIMESTAMP '2023-01-15 10:00:00', NULL, NULL, 'Y', 'JBSWY3DPEHPK3PXP', TIMESTAMP '2024-03-30 18:45:00', '74.125.224.72', 0, 'N', NULL, TIMESTAMP '2015-06-01 12:00:00');

-- Marcus - STILL on the old MD5 system. md5("password123") = 482c811da5d5b4bc6d497ffa98491e38
INSERT INTO USER_LOGIN (USER_ID, CUST_ID, USERNAME, PASSWORD_HASH, PASSWORD_CHANGED, SECURITY_Q1, SECURITY_A1, SECURITY_Q2, SECURITY_A2, LAST_LOGIN, FAILED_ATTEMPTS, LOCKED_FLAG)
VALUES (10002, 10002, 'mwilliams', '482c811da5d5b4bc6d497ffa98491e38', DATE '2009-04-15', 'first car', 'honda civic', 'pet name', 'rex', TIMESTAMP '2024-03-28 19:22:00', 0, 'N');

-- Patricia - has v2 login
INSERT INTO USER_LOGIN_V2 VALUES (10003, 10003, 'pobrien68', '$2a$10$abcdefghijklmnopqrstuv.wxyz0123456789ABCDEFGHIJKLMNOPQRSTUV', TIMESTAMP '2022-08-10 14:30:00', NULL, NULL, 'N', NULL, TIMESTAMP '2024-03-25 10:15:00', '98.234.12.45', 0, 'N', NULL, TIMESTAMP '2019-11-08 16:25:00');

-- "Pat" (the duplicate) has a SEPARATE login. yes really.
INSERT INTO USER_LOGIN (USER_ID, CUST_ID, USERNAME, PASSWORD_HASH, PASSWORD_CHANGED, LAST_LOGIN, FAILED_ATTEMPTS, LOCKED_FLAG)
VALUES (10004, 10004, 'patobrien', 'e10adc3949ba59abbe56e057f20f883e', DATE '2019-11-08', TIMESTAMP '2024-02-14 09:00:00', 0, 'N');

-- Elena is mobile-only enrolled
INSERT INTO USER_LOGIN_V2 VALUES (10005, 10005, 'egarcia', '$2a$10$ZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZZ', TIMESTAMP '2024-01-02 09:00:00', NULL, NULL, 'Y', 'JBSWY3DPEHPK3PXP', TIMESTAMP '2024-03-31 07:30:00', '172.58.93.12', 0, 'N', NULL, TIMESTAMP '2018-06-30 14:05:00');
INSERT INTO MOBILE_AUTH VALUES ('A1B2C3D4E5F60718293A4B5C6D7E8F90', 10005, 'tok_AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA', 'Elena''s iPhone', 'apns_token_xyz', 'Y', TIMESTAMP '2022-04-15 18:00:00', TIMESTAMP '2024-03-31 07:30:00');

-- Henderson login. Of course it's old.
INSERT INTO USER_LOGIN (USER_ID, CUST_ID, USERNAME, PASSWORD_HASH, PASSWORD_CHANGED, SECURITY_Q1, SECURITY_A1, LAST_LOGIN, FAILED_ATTEMPTS, LOCKED_FLAG)
VALUES (1247, 1247, 'rhenderson', 'd41d8cd98f00b204e9800998ecf8427e', DATE '2011-02-14', NULL, NULL, TIMESTAMP '2023-12-12 11:30:00', 0, 'N');
-- ^ note: that MD5 hash is the empty string. yes really. nobody noticed. Henderson uses paper statements.

-- ============================================================
-- TRANSACTIONS - sample data, including the disagreement cases
-- ============================================================

-- normal Sarah Chen activity
INSERT INTO TRANSACTION (TXN_ID, ACCT_ID, POSTED_DATE, EFFECTIVE_DATE, POSTED_TIMESTAMP, TXN_TYPE_CD, AMOUNT, RUNNING_BALANCE, DESCRIPTION, MERCHANT_NAME, CHANNEL_CD, SOURCE_SYSTEM)
VALUES (8000001, 100001, DATE '2024-03-29', DATE '2024-03-29', TIMESTAMP '2024-03-29 08:15:00', 'DEP', 2400.00, 4287.50, 'PAYROLL DEP|TECHCORP|3296812734', 'TECHCORP', 'AC', 'COBOL');

INSERT INTO TRANSACTION (TXN_ID, ACCT_ID, POSTED_DATE, EFFECTIVE_DATE, POSTED_TIMESTAMP, TXN_TYPE_CD, AMOUNT, RUNNING_BALANCE, DESCRIPTION, MERCHANT_NAME, CATEGORY_CD, CHANNEL_CD, SOURCE_SYSTEM)
VALUES (8000002, 100001, DATE '2024-03-30', DATE '2024-03-30', TIMESTAMP '2024-03-30 12:33:00', 'WDR', -45.67, 1887.50, 'PURCHASE WHOLEFOODS #1247 SPRINGFIELD IL', 'WHOLE FOODS', 'GROCERY', 'MB', 'MOBILE');

-- a transaction with embedded EBCDIC garbage in the description (legacy import)
INSERT INTO TRANSACTION (TXN_ID, ACCT_ID, POSTED_DATE, EFFECTIVE_DATE, TXN_TYPE_CD, AMOUNT, DESCRIPTION, CHANNEL_CD, SOURCE_SYSTEM)
VALUES (8000003, 100003, DATE '2003-04-15', DATE '2003-04-15', 'DEP', 5000.00, 'WIRE IN|UNKNOWN|??50?CH', 'WI', 'COBOL');

-- the OVERRIDE_USED transaction on Henderson's account
INSERT INTO TRANSACTION (TXN_ID, ACCT_ID, POSTED_DATE, EFFECTIVE_DATE, POSTED_TIMESTAMP, TXN_TYPE_CD, AMOUNT, RUNNING_BALANCE, DESCRIPTION, OVERRIDE_USED, CHANNEL_CD, SOURCE_SYSTEM)
VALUES (8000004, 100004, DATE '2024-03-31', DATE '2024-03-31', TIMESTAMP '2024-03-31 02:00:00', 'INT', 521.74, 250000.00, 'INTEREST ACCRUAL', 'Y', 'BO', 'COBOL');

-- a fraud-flagged transaction
INSERT INTO TRANSACTION (TXN_ID, ACCT_ID, POSTED_DATE, EFFECTIVE_DATE, POSTED_TIMESTAMP, TXN_TYPE_CD, AMOUNT, DESCRIPTION, FRAUD_FLAGGED, FRAUD_SCORE, CHANNEL_CD, IP_ADDRESS, SOURCE_SYSTEM)
VALUES (8000005, 100002, DATE '2024-03-30', DATE '2024-03-30', TIMESTAMP '2024-03-30 03:14:00', 'WDR', -890.00, 'TRANSFER OUT|EXTERNAL ACH|ROUTING 121000358', 'Y', 87.5, 'WB', '185.220.101.42', 'WEB');

-- ----- temp_stmt_2009 -----
INSERT INTO TEMP_STMT_2009 VALUES (100001, DATE '2009-12-31', 'LEGACY|MIGRATED|SEE_ARCHIVE_TAPE_2009Q4', TIMESTAMP '2010-01-15 02:00:00');
