# Presenter Guide — FirstStreet Savings & Loan

> **THIS IS A SYNTHETIC TEACHING REPOSITORY.**
> All data, credentials, names, SSNs, addresses, and company references are fictional.
> No real customer data exists anywhere in this repo. SSNs use 555/111/222 patterns,
> addresses are in Springfield IL, emails use @email.com, and all hostnames are fictional.
> Credentials like `Spring2019!` are intentional teaching examples — they are not real.

This guide is for **instructors and presenters** who will demo or give talks using this
brownfield repository. It is not part of the demo itself — it is your preparation reference.

## Demo UI

A live demo UI is available for this repository: [FirstStreet — Core Banking Console](https://amiedd.github.io/firststreetbank-system-v2-ui/).

Use it to give audiences a visual front end for the scenarios described in this guide instead
of walking through raw source files alone. It pairs well with the suggested demo flows below.

## What This Repository Is

A simulated 25-year-old retail banking platform ("FirstStreet Savings & Loan") spanning
six languages and frameworks: COBOL, Java (Struts 1 + Spring 2.5), Node.js, Python/Flask,
SQL (DB2), and Bash. It contains 25+ files across 9 directories, each rich with intentional
security vulnerabilities, technical debt, operational failures, and organizational dysfunction.

Every terrible thing in this repo is intentional. Every terrible thing mirrors something
real that customers face in their own legacy and brownfield systems every day.

> **Note to instructors:** This repo originally had **no `.gitignore` at all** — which is
> itself a brownfield anti-pattern. The only `.gitignore` present was added to exclude
> planning artifacts. A `.github/copilot-instructions.md` file tells GitHub Copilot agent
> mode to ignore this presenter guide so it does not treat it as part of the codebase
> during demos. The absence of a proper `.gitignore` (no `node_modules/`, no `__pycache__/`,
> no `.class` files, no `.env` exclusions) is part of the teaching experience.

---

## Why This Repo Exists

This is not a broken project that needs fixing. This is a **teaching tool** where every flaw
is a deliberate mirror of what real customers face in their brownfield systems.

When you show this repo to an audience, they will recognize it. They will say "we have that"
or "that's exactly our codebase." That recognition is the teaching moment.

The terrible things in this repo come from real patterns observed across customer engagements:

- Companies that started a framework migration and the team left before finishing
- Credentials hardcoded in source because "we'll move to a vault next quarter" (since 2017)
- VIP customer exceptions that metastasized into every system layer
- Production services running under departed employees' accounts
- Alerting pipelines that route to disconnected phone numbers
- Security tickets open for 5-10 years with no assignee
- Documentation that was last verified accurate in 2014

Every file tells a story. The comments are part of the teaching — they reveal the
organizational history, the staff turnover, the abandoned initiatives, and the
workarounds that became permanent.

---

## Quick Start for Presenters

If you have 5 minutes to prepare, open these files in this order:

1. `web-legacy/src/main/java/com/firststreet/web/BankConstants.java` — The "god object" of
   constants with production DB credentials, wrong routing numbers, and dead feature flags.
   Referenced from ~847 places. This is your opening shock.

2. `batch/run_nightly.sh` — The nightly batch orchestrator with FTP credentials, a production
   service in a departed intern's tmux session, and error handling that deliberately continues
   on failure.

3. `docs/runbook.md` — The operations runbook where every section has a "what it says" vs
   "what actually happens" pattern, including a pager that routes to a tire shop.

4. `db/seed/seed_data.sql` — The seed data that was run in production once (2012), contains
   an admin account with MD5("admin"), and introduces the Henderson VIP override.

5. `web-legacy/src/main/java/com/firststreet/web/LoginAction.java` — SQL injection on the
   login page of a banking application, in a V1 fallback path serving 30% of users.

These five files give you enough material for a 30-minute talk.

---

## The Terrible Things — What Makes This Realistic

### Security Nightmares (18 Issues)

Every OWASP Top 10 category is represented somewhere in this repo.

| ID | Issue | File(s) | OWASP Category |
|----|-------|---------|----------------|
| SEC-01 | Shared DB credential in 7 files | BankConstants.java, server.js, accounts.js, app.py, fraud_score.py, applicationContext.xml, run_nightly.sh | A07: Security Misconfiguration |
| SEC-02 | OpenAI API key in source | ai-categorizer/app.py | A07: Security Misconfiguration |
| SEC-03 | SQL injection on login (V1 fallback) | LoginAction.java, server.js | A03: Injection |
| SEC-04 | Admin console with no code-level auth | AdminConsoleServlet.java | A01: Broken Access Control |
| SEC-05 | Arbitrary SQL via admin console | AdminConsoleServlet.java | A03: Injection |
| SEC-06 | Reflected XSS on login page | login.jsp | A03: Injection |
| SEC-07 | XSS + SQL injection in account summary | accountSummary.jsp | A03: Injection |
| SEC-08 | SQL injection in account summary | accountSummary.jsp | A03: Injection |
| SEC-09 | MD5 password hashing (30% of users) | LoginAction.java, BankConstants.java | A02: Cryptographic Failures |
| SEC-10 | JWT tokens never expire | mobile-api/server.js | A07: Security Misconfiguration |
| SEC-11 | Hardcoded JWT secret | mobile-api/server.js | A02: Cryptographic Failures |
| SEC-12 | CSRF bypass via static header | TransferController.java, server.js | A01: Broken Access Control |
| SEC-13 | No authorization check (IDOR) | AuthFilter.java | A01: Broken Access Control |
| SEC-14 | Security questions in plaintext | 01_schema.sql (USER_LOGIN) | A04: Insecure Design |
| SEC-15 | MFA secret unencrypted at rest | 01_schema.sql (USER_LOGIN_V2) | A02: Cryptographic Failures |
| SEC-16 | PII sent to OpenAI without consent | ai-categorizer/app.py | A04: Insecure Design |
| SEC-17 | Henderson password is MD5("") | seed_data.sql | A02: Cryptographic Failures |
| SEC-18 | FTP credentials in batch script | run_nightly.sh | A07: Security Misconfiguration |

---

**SEC-01: Shared DB Credential Across 7 Systems**
`WEBAPP_RW` / `Spring2019!` appears in `web-legacy/.../BankConstants.java`, `mobile-api/server.js`, `mobile-api/routes/accounts.js`, `fraud-service/fraud_score.py`, `ai-categorizer/app.py`, `web-spring/.../applicationContext.xml`, and `batch/run_nightly.sh`. One credential gives full read/write access to the entire core banking database. Last rotated in 2019. Why it can't be easily fixed: rotating one password requires coordinated changes across COBOL, Java, Node.js, Python, and Bash — so it never gets rotated.

*Real-World Parallel: Every enterprise where "credential sprawl" means rotating one password requires coordinated changes across 15 systems — so it never gets rotated.*

---

**SEC-02: Hardcoded OpenAI API Key in Source Control**
`ai-categorizer/app.py` (line 53) contains a hardcoded API key: `sk-proj-Xx7K...`. Already leaked once. The replacement is also hardcoded. Ticket to fix has been open 14 months with no assignee.

*Real-World Parallel: The #1 most common finding in GitHub secret scanning — API keys committed by interns that nobody removes because "it still works."*

---

**SEC-03: SQL Injection on Login (V1 Fallback Path)**
`web-legacy/.../LoginAction.java` (lines 97-101) builds SQL via string concatenation: `"WHERE USERNAME = '" + username + "'"`. The "modern" V2 path uses prepared statements, but the V1 fallback (serving ~30% of users) is fully injectable. Also present in `mobile-api/server.js`.

*Real-World Parallel: Partial security migrations where the legacy path still has the vulnerability — the auditors check the new code but not the old fallback.*

---

**SEC-04: Admin Console with No Authentication in Code**
`web-legacy/.../AdminConsoleServlet.java` can dump any customer, run arbitrary SQL, reset passwords, and flip override flags. Auth depends solely on an IP allowlist on one load balancer (LB-1). The failover LB-2 has no allowlist. During LB-1 maintenance, the admin console is public-internet accessible.

*Real-World Parallel: Internal tools exposed during failover events. "It's behind the load balancer" is not a security control.*

---

**SEC-05: SQL Injection in Admin Console (Arbitrary Query Execution)**
`web-legacy/.../AdminConsoleServlet.java` (lines 126-134) has a "SELECT-only" check that is trivially bypassed with a leading space or SQL comment (`/* */ DROP TABLE...`). Combined with SEC-04, this is arbitrary SQL execution from the internet.

*Real-World Parallel: Security through superficial validation — the "we check the prefix" pattern that gives false confidence.*

---

**SEC-06: Reflected XSS on Login Page**
`web-legacy/src/main/webapp/login.jsp` (line 61) echoes the `error` parameter directly into the page without escaping: `<%= error %>`. The remembered username cookie value is also reflected unescaped (line 74).

*Real-World Parallel: Every pre-2010 JSP app that never got a security review.*

---

**SEC-07: Reflected XSS in Account Summary**
`web-legacy/src/main/webapp/accountSummary.jsp` (line 100) reflects the URL parameter `acct` unescaped into the page AND concatenates it into SQL. A single parameter gives both XSS and SQL injection.

*Real-World Parallel: The "one parameter, two vulnerabilities" pattern common in audits of legacy web apps.*

---

**SEC-08: SQL Injection in Account Summary JSP**
`web-legacy/src/main/webapp/accountSummary.jsp` (lines 41-44) uses direct string concatenation: `sql += " AND a.ACCT_NO = '" + acctNo + "'"`. User input goes directly into the query with no parameterization or sanitization.

*Real-World Parallel: JSP scriptlets with embedded SQL — the hallmark of early-2000s Java web development that still runs in production.*

---

**SEC-09: MD5 Password Hashing Still in Production**
`web-legacy/.../LoginAction.java` (line 148) and `BankConstants.java` (line 89 — `LEGACY_HASH_ALGORITHM = "MD5"`). The migration to bcrypt started in 2015 and is still incomplete — ~14,000 customers are on MD5. Rainbow tables can reverse these hashes instantly.

*Real-World Parallel: Every "we'll finish the migration next quarter" story that spans a decade.*

---

**SEC-10: JWT Tokens Never Expire**
`mobile-api/server.js` (line 176) signs JWT tokens with no `expiresIn` property. Tokens are valid forever. Un-enrolling a device doesn't revoke the token. A compromised token provides permanent account access.

*Real-World Parallel: "It's a prototype" (from 2014) that became production infrastructure.*

---

**SEC-11: Hardcoded JWT Secret**
`mobile-api/server.js` (line 42): `JWT_SECRET = 'fs-mobile-2014-derek-was-here'`. Anyone with the source code can forge tokens for any customer. Combined with SEC-10, this gives permanent access to any account.

*Real-World Parallel: Developer in-jokes that become production secrets because nobody ever rotated them.*

---

**SEC-12: CSRF Bypass via Static Header**
`web-spring/.../TransferController.java` (lines 74-81) skips CSRF checks if `X-Mobile-Bridge-Token` header is present. The "secret" value is hardcoded in `mobile-api/server.js` (line 51): `'mobile-bridge-2014-internal-only'`. Any attacker can execute transfers without CSRF tokens.

*Real-World Parallel: "Internal-only" bypass tokens that become attack vectors when source code leaks.*

---

**SEC-13: No Authorization Check (IDOR)**
`web-legacy/.../AuthFilter.java` (lines 26-29) checks only "is there a session?" — not "does this user own the resource they're requesting." Any authenticated user can access any other user's accounts via `/accounts/details?id=XXXX`.

*Real-World Parallel: The most common authorization bug — authentication ≠ authorization.*

---

**SEC-14: Security Questions Stored in Plaintext**
`db/schema/01_schema.sql` (USER_LOGIN table, lines 226-230) stores security question answers in plaintext VARCHAR columns. Combined with the admin console that can dump any row, this is a complete credential exposure.

*Real-World Parallel: Pre-2010 security assumptions baked into a schema that nobody dares to migrate.*

---

**SEC-15: MFA Secret Stored Unencrypted at Rest**
`db/schema/01_schema.sql` (USER_LOGIN_V2 table, line 242): `MFA_SECRET VARCHAR(64)` — TOTP secret stored in plaintext. If the database is compromised, all MFA secrets are immediately usable, defeating the purpose of MFA entirely.

*Real-World Parallel: "We added MFA" but stored the secrets in the same database that keeps getting breached.*

---

**SEC-16: PII Sent to Third-Party AI Without Consent**
`ai-categorizer/app.py` sends transaction descriptions containing customer names, account numbers, and merchant references to OpenAI's API. Compliance has not been informed. No data processing agreement exists.

*Real-World Parallel: Shadow AI deployments that violate data residency and privacy requirements.*

---

**SEC-17: Henderson Password is MD5 of Empty String**
`db/seed/seed_data.sql` (line ~142): Henderson's password hash is `d41d8cd98f00b204e9800998ecf8427e` — the instantly recognizable MD5 of an empty string. A VIP account with $250K+ balance has no password.

*Real-World Parallel: VIP accounts that skip security controls because "they're important."*

---

**SEC-18: FTP Credentials in Batch Script**
`batch/run_nightly.sh` (lines 44-46) contains FTP credentials for mainframe job submission: `user batchsubmit B4tch_Submit_2011`. FTP transmits credentials unencrypted. The password hasn't been changed since 2011.

*Real-World Parallel: Mainframe integration credentials in scripts because "there's no other way to submit batch jobs."*

---

### Technical Debt Horror Stories (16 Issues)

| ID | Issue | File(s) |
|----|-------|---------|
| DEBT-01 | Three incompatible auth systems | 01_schema.sql (USER_LOGIN, USER_LOGIN_V2, MOBILE_AUTH) |
| DEBT-02 | Dead code in routes/accounts.js | mobile-api/routes/accounts.js |
| DEBT-03 | Utils.java god class (3,247 lines) | Utils.java |
| DEBT-04 | Thread-unsafe SimpleDateFormat | Utils.java (lines 47-51) |
| DEBT-05 | Abandoned Spring migration (12 of ~40 actions) | web-spring/, CHANGELOG.md |
| DEBT-06 | Package.json with 47 CVEs | mobile-api/package.json |
| DEBT-07 | Duplicate balance computation (JIRA-4471) | server.js, accountSummary.jsp, 01_schema.sql |
| DEBT-08 | "TEMP" table from 2009 is load-bearing | 01_schema.sql (TEMP_STMT_2009) |
| DEBT-09 | Copy-paste drift — fraud regex in 3 languages | fraud_score.py, server.js, TransferController.java |
| DEBT-10 | Feature flags as Java constants | BankConstants.java (lines 95-101) |
| DEBT-11 | Wrong routing number for own bank (8 years) | BankConstants.java (line 38) |
| DEBT-12 | Abandoned build tools (Ant + Maven) | web-legacy/build.xml |
| DEBT-13 | 240GB log file with no rotation | mobile-api/server.js (comments) |
| DEBT-14 | Three SSN validators that disagree | Utils.java (lines 103-130) |
| DEBT-15 | Disabled foreign key constraint (since 2007) | 01_schema.sql (line ~178) |
| DEBT-16 | COBOL patch for mobile desync (2014) | core-cobol/DLYBAL01.CBL (lines 8-10) |

---

**DEBT-01: Three Incompatible Auth Systems**
`db/schema/01_schema.sql` contains three authentication tables: USER_LOGIN (MD5), USER_LOGIN_V2 (bcrypt), and MOBILE_AUTH (device tokens). Three different hashing schemes, three different flows. Migration from V1→V2 was abandoned at 70%. Password resets only update the system the user happens to be in.

*Real-World Parallel: Every partial migration where the old system can't be decommissioned because "14,000 customers would be locked out."*

---

**DEBT-02: Dead Code — routes/accounts.js**
`mobile-api/routes/accounts.js` (entire file) contains endpoint implementations duplicated in `server.js`. Only `server.js`'s versions run in production. This file exists solely because a test imports it and "removing the file would mean updating the test."

*Real-World Parallel: Dead code kept alive by test dependencies — the test passes, the code is unused, nobody can delete either.*

---

**DEBT-03: Utils.java — The God Class**
`web-legacy/.../Utils.java` is 3,247 lines in production. Contains 47 date formatting methods, 12 phone parsers, 3 SSN validators that disagree, a hand-written SOAP client, XML parser, and JSON parser. Imported from ~847 places. A `doTheNeedful()` method called from 14 locations.

*Real-World Parallel: The "Utils" class that becomes the gravitational center of every legacy Java codebase.*

---

**DEBT-04: Thread-Unsafe SimpleDateFormat**
`web-legacy/.../Utils.java` (lines 47-51): `public static SimpleDateFormat SDF_DB = new SimpleDateFormat("yyyy-MM-dd")`. Static mutable `SimpleDateFormat` instances shared across threads. Causes sporadic date corruption under concurrent access. Known since JIRA-2014. Produces ~200 spurious exceptions per week.

*Real-World Parallel: The Java threading bug that only manifests under load and has trained everyone to ignore the alerts.*

---

**DEBT-05: Abandoned Spring Migration (2009)**
In 2009, a migration from Struts 1 to Spring 2.5 was started. 12 of ~40 actions were migrated. The project was descoped. Both frameworks coexist in `web-legacy/` and `web-spring/` — sharing sessions, competing for DB connections, sometimes deadlocking.

*Real-World Parallel: Every "modernization initiative" that gets 30% done, the team changes, and both old and new frameworks become permanent fixtures.*

---

**DEBT-06: Package.json with Critical CVEs**
`mobile-api/package.json` has dependencies from 2014-2016 with 47 known vulnerabilities (12 high, 8 critical). Express 4.13.4, jsonwebtoken 5.7.0, lodash 4.11.2. The `engines` field says `>=0.12` (Node 0.12). Running on Node 8 or 14 "depending on the box."

*Real-World Parallel: "We have a Snyk dashboard. We do not look at it."*

---

**DEBT-07: Duplicate Balance Computation (JIRA-4471)**
`mobile-api/server.js` computes balance differently than `web-legacy/.../accountSummary.jsp`. Four balance fields in `db/schema/01_schema.sql` (LEDGER_BALANCE, AVAILABLE_BALANCE, CURRENT_BALANCE, PENDING_BALANCE) that disagree. Mobile computes differently than web. Web shows all three with a disclaimer about "pink rows."

*Real-World Parallel: The multi-channel bank where customers see different numbers depending on which app they open.*

---

**DEBT-08: "TEMP" Table from 2009 Is Load-Bearing**
`db/schema/01_schema.sql` (TEMP_STMT_2009 table, line ~296): A temporary migration table from 2009 that the nightly batch still reads from 17 years later. Its existence blocks schema changes.

*Real-World Parallel: Every "temporary" solution that becomes permanent infrastructure.*

---

**DEBT-09: Copy-Paste Drift — Fraud Regex in 3 Places**
The same fraud detection logic is duplicated across `fraud-service/fraud_score.py` (FRAUD_MEMO_RE), `mobile-api/server.js` (FRAUD_MEMO_REGEX), and `web-spring/.../TransferController.java` (inline fraud check). Each has drifted. Updates to one are never propagated. The comment says: "if you update one, ask jliu to update the other. she will not."

*Real-World Parallel: Copy-paste architectures where the same logic exists in 3 languages and nobody maintains the other two.*

---

**DEBT-10: Feature Flags as Java Constants**
`web-legacy/.../BankConstants.java` (lines 95-101): `FEATURE_FRAUD_REALTIME = false` (never finished), `FEATURE_BARB_RETIREMENT = false` (nobody knows what it does). Require a full rebuild and redeploy to change. Never wired to a runtime configuration system.

*Real-World Parallel: "Feature flags" that are actually hardcoded booleans requiring a release to toggle.*

---

**DEBT-11: Wrong Routing Number for Own Bank (8 Years)**
`web-legacy/.../BankConstants.java` (line 38): `FIRSTSTREET_ROUTING = "021000021"` — wrong. The bank's actual routing number is 071904779. Nobody noticed for 8 years because the "real" routing comes from a different source in the actual transfer flow.

*Real-World Parallel: Configuration that's wrong but doesn't matter because nothing actually reads it — until something does.*

---

**DEBT-12: Abandoned Build Tools**
`web-legacy/build.xml` is an Ant build file coexisting alongside whatever Maven/Spring setup `web-spring/` uses. Both indicate a build system migration that was never completed.

*Real-World Parallel: The repo with three build systems where nobody knows which one actually produces the production artifact.*

---

**DEBT-13: 240GB Log File with No Rotation**
`mobile-api/server.js` (line 64 comments): Winston logs to a single file with no rotation. The file is currently 240GB on production. When it fills the disk, mobile-api crashes. The fix is `truncate -s 0` from the runbook.

*Real-World Parallel: "We have logging" but no log management — disk-full incidents every 6 weeks.*

---

**DEBT-14: Three SSN Validators That Disagree**
`web-legacy/.../Utils.java` (lines 103-130): `validateSSN()` checks length only, `isValidSSN()` checks format with dashes, `checkSSN()` rejects ITINs starting with 9. Callers pick whichever they remember. Data quality varies by entry point.

*Real-World Parallel: Inconsistent validation that means the same data is "valid" or "invalid" depending on which code path processes it.*

---

**DEBT-15: Disabled Foreign Key Constraint**
`db/schema/01_schema.sql` (line ~178 comment): "FK to CUSTOMER_MASTER was disabled in 2007 because of nightly batch performance." Referential integrity sacrificed for batch speed. Orphaned account records can exist. Data quality enforcement is now "by convention."

*Real-World Parallel: The performance optimization that traded correctness for speed, permanently.*

---

**DEBT-16: COBOL Patch for Mobile Desync (2014) Still Active**
`core-cobol/DLYBAL01.CBL` (lines 8-10): "PATCHED FOR MOBILE-API DESYNC ISSUE (REMOVE PATCH WHEN MOBILE-API FIXED) (NOT YET FIXED. SEE JIRA-4471)". A "temporary" COBOL patch from 2014. The underlying issue has never been fixed. The patch is now 12 years old.

*Real-World Parallel: Temporary workarounds in systems nobody dares to modify, still running a decade later.*

---

### Operational Failures (11 Issues)

| ID | Issue | File(s) |
|----|-------|---------|
| OPS-01 | Batch continues on failure | batch/run_nightly.sh (line 25) |
| OPS-02 | AI categorizer in abandoned tmux session | batch/run_nightly.sh (lines 88-89) |
| OPS-03 | No monitoring on AI categorizer | batch/run_nightly.sh (line 92) |
| OPS-04 | Pager routes to a tire shop | docs/runbook.md (ALERT-001) |
| OPS-05 | Runbook last verified accurate in 2014 | docs/runbook.md (header) |
| OPS-06 | DBA position vacant since 2017 | docs/runbook.md (Section 5) |
| OPS-07 | No CI/CD pipeline | (absence of any pipeline files) |
| OPS-08 | Exception report email bounces | docs/runbook.md (Section 1) |
| OPS-09 | Mainframe integration via FTP drop | batch/run_nightly.sh (lines 42-48) |
| OPS-10 | DB2 connection limit exhaustion | docs/runbook.md (ALERT-002) |
| OPS-11 | Manual monthly reconciliation for known bug | db/procs/sp_calc_interest_v3.sql |

---

**OPS-01: Batch Continues on Failure**
`batch/run_nightly.sh` (line 25) uses `set -u` but NOT `set -e`. The batch orchestrator deliberately continues after failures. Comments explain that stopping would prevent statements from generating. The "exception report email" goes to a mailbox that bounces (see OPS-08).

*Real-World Parallel: Batch jobs that "succeed" even when half their steps fail because stopping is worse than continuing broken.*

---

**OPS-02: AI Categorizer Runs in Abandoned tmux Session**
`batch/run_nightly.sh` (lines 88-89): "the flask service runs on the same box, port 5001, in tmux as user jbao. (jbao left in 2023. the tmux session is still running, on box uptime 487 days.)" No systemd service, no Docker container, no process manager.

*Real-World Parallel: Production services running in screen/tmux sessions under departed employees' accounts.*

---

**OPS-03: No Monitoring on AI Categorizer**
`batch/run_nightly.sh` (line 92): "we don't check the result. the categorizer fails ~half the time at month-end. that's normal." The return code is not checked. Categories come out NULL. Nobody notices.

*Real-World Parallel: Services that fail silently because nobody wired up health checks — "it's fine, it's always done that."*

---

**OPS-04: Pager Routes to a Tire Shop**
`docs/runbook.md` (ALERT-001 section): "Mike left in 2022. The pager forwards to his old number, which is now a tire shop in Decatur. Do not call them again." The on-call escalation path is literally broken. The pager configuration was never updated.

*Real-World Parallel: Alerting pipelines that page ex-employees, shared mailboxes, or disconnected numbers.*

---

**OPS-05: Runbook Last Verified Accurate in 2014**
`docs/runbook.md` (header): "Last verified accurate: 2014." Every section has a "what the runbook says" vs "what actually happens" pattern. The document is institutional fiction.

*Real-World Parallel: Operations documentation that everyone knows is wrong but nobody updates because "we just know what to do."*

---

**OPS-06: DBA Position Vacant Since 2017**
`docs/runbook.md` (Section 5, escalation contacts): "Database (DB2) | (vacant) | Try posting in #help-database". The DBA (Barb) retired in 2017. The role was never filled. Database issues are now handled via Slack.

*Real-World Parallel: Critical infrastructure roles that go unfilled because "we'll hire someone next quarter."*

---

**OPS-07: No CI/CD Pipeline**
No `.github/workflows/`, no `Jenkinsfile`, no `Dockerfile`, no `.gitlab-ci.yml` anywhere in the repo. The batch runs from a cron job. Deployments are implicit — changes go live by updating files on the server.

*Real-World Parallel: The brownfield system where "deployment" means SSH-ing into a box and copying files.*

---

**OPS-08: Exception Report Email Bounces**
`docs/runbook.md` (Section 1, check 2): "Note: this mailbox bounces. Check the bounce queue at `mail-relay-01:/var/mail/bounces` instead." The alerting mechanism (email) is broken. The workaround is to manually check a bounce queue on a mail relay server.

*Real-World Parallel: Alert routing to shared mailboxes that fill up, get disabled, or go to ex-employees.*

---

**OPS-09: Mainframe Integration via FTP Drop**
`batch/run_nightly.sh` (lines 42-48): The COBOL batch job is submitted by FTP-dropping a JCL deck to the mainframe. Completion is detected by polling for a marker file every 5 seconds for up to an hour. No API. No webhook. No acknowledgment.

*Real-World Parallel: Mainframe integration patterns from the 1990s still running in 2026.*

---

**OPS-10: DB2 Connection Limit Exhaustion**
`docs/runbook.md` (ALERT-002): "WEBAPP_RW user has a connection cap of 100. mobile-api has been known to leak connections." A single shared DB user has 100 connections shared across all systems. When the pool is exhausted, everything fails simultaneously.

*Real-World Parallel: Shared connection pools where one misbehaving service causes cascading failure across all services.*

---

**OPS-11: Manual Monthly Reconciliation for Known Bug**
`db/procs/sp_calc_interest_v3.sql` (comments): "Off by 1 cent ~0.3% of the time. Compliance is aware. Customers are not. Reconciliation entry is posted manually each month." A known interest calculation bug is manually corrected via journal entries because the procedure is too risky to modify.

*Real-World Parallel: The known bug that's cheaper to work around monthly than to fix, because nobody trusts the fix won't break something worse.*

---

### Organizational Dysfunction (8 Issues)

| ID | Issue | File(s) |
|----|-------|---------|
| ORG-01 | "Ask Barb" tribal knowledge | sp_calc_interest_v3.sql, DLYBAL01.CBL, 01_schema.sql |
| ORG-02 | Intern-built production service | ai-categorizer/app.py |
| ORG-03 | Security tickets open 5-10 years | (referenced throughout — INFOSEC-401, INFOSEC-201, JIRA-4471) |
| ORG-04 | Documentation rot | docs/runbook.md |
| ORG-05 | No code ownership | docs/runbook.md (Section 5) |
| ORG-06 | Shadow IT | batch/run_nightly.sh (line 88) |
| ORG-07 | Compliance gap — override flag proliferation | TransferController.java (line 135) |
| ORG-08 | Seed data run in production (2012) | db/seed/seed_data.sql (header) |

---

**ORG-01: Tribal Knowledge — "Ask Barb"**
Barb retired in 2017. She is referenced as the authority in at least 5 files: `db/procs/sp_calc_interest_v3.sql` ("DO NOT MODIFY. ASK BARB."), `core-cobol/DLYBAL01.CBL` ("ASK BARB IF UNSURE"), `db/schema/01_schema.sql` ("ask Barb"). Her undocumented knowledge is the only explanation for several business rules (Feb 29 logic, 360 vs 365 day basis, override doubling).

*Real-World Parallel: The single person who holds all the institutional knowledge — and the day after they leave, the comments become cryptic tombstones.*

---

**ORG-02: Intern-Built Production Service**
`ai-categorizer/app.py` (docstring): A summer intern's side project became production infrastructure because "the VP said ship it anyway." The intern left in August 2023. Nobody has touched it since. No handoff, no documentation, no ownership transfer.

*Real-World Parallel: Executive-mandated "innovation" projects built by temporary staff that become permanent critical infrastructure.*

---

**ORG-03: Security Tickets Open 5-10 Years**
Referenced throughout the codebase: INFOSEC-401 (open since 2017), INFOSEC-201 (open since 2017), JIRA-4471 (open since 2018), SEC-INFRA-44 (open since 2020), INFRA-2024-031 (14 months unassigned). Security tickets languish for years without assignment.

*Real-World Parallel: The security backlog that's a graveyard of acknowledged-but-unfixed issues — "we know about it" is not the same as "we fixed it."*

---

**ORG-04: Documentation Rot**
`docs/runbook.md` — every section has a "what the runbook says" vs "what actually happens" pattern. The wiki link is dead (decommissioned 2020). CHANGELOG has gaps of years. README.md claims features that don't exist.

*Real-World Parallel: Documentation maintained by mandate but verified by nobody — institutional fiction that new hires trust until they learn better.*

---

**ORG-05: No Code Ownership**
`docs/runbook.md` (Section 5): Database (vacant), Web app (vacant — "Eng will assign on P1"), Mobile app (vacant), Mainframe (outsourced at $400/hr). No team owns any component. Incidents are handled by whoever is available.

*Real-World Parallel: The org chart says "shared responsibility" but reality says "nobody's responsibility."*

---

**ORG-06: Shadow IT**
`batch/run_nightly.sh` (line 88): A production service runs under a former employee's user account (`jbao`) in a tmux session. IT infrastructure has no visibility into it. If the box reboots, the service doesn't come back automatically.

*Real-World Parallel: Shadow IT that becomes critical infrastructure — invisible to IT, unfundable, and un-ownable.*

---

**ORG-07: Compliance Gap — Override Flag Proliferation**
`web-spring/.../TransferController.java` (line 135): "compliance is 'looking into it' since 2019." A flag originally added for one VIP customer now applies to ~340 accounts, some illegitimately. Branch staff discovered the admin console button. Compliance has been "looking into it" for 7 years.

*Real-World Parallel: The compliance finding that nobody wants to own because fixing it means admitting how long it was ignored.*

---

**ORG-08: Seed Data Run in Production (2012)**
`db/seed/seed_data.sql` (header comment): "this file was run in production once. 2012. don't ask." Development seed data (including `admin`/`admin` credentials) was executed against production. The admin account is still there.

*Real-World Parallel: The "it was just that one time" incident that created permanent data pollution nobody dares to clean up.*

---

### Data Quality Landmines (8 Issues)

| ID | Issue | File(s) |
|----|-------|---------|
| DATA-01 | Duplicate customer records | db/seed/seed_data.sql (CUST_ID 10003, 10004) |
| DATA-02 | SSN format inconsistency | db/schema/01_schema.sql (CUSTOMER_MASTER.SSN) |
| DATA-03 | Polymorphic DESCRIPTION field | db/schema/01_schema.sql (TRANSACTION.DESCRIPTION) |
| DATA-04 | Interest rate storage ambiguity | db/procs/sp_calc_interest_v3.sql (lines 112-119) |
| DATA-05 | Four balance fields that disagree | db/schema/01_schema.sql (ACCOUNT table) |
| DATA-06 | Plaintext PII throughout | db/schema/01_schema.sql, db/seed/seed_data.sql |
| DATA-07 | LEGACY_NOTES as polymorphic dumping ground | Utils.java (lines 148-170), 01_schema.sql |
| DATA-08 | LOOKUP_CODE table inconsistency | 01_schema.sql, BankConstants.java |

---

**DATA-01: Duplicate Customer Records**
`db/seed/seed_data.sql` (CUST_ID 10003 and 10004): "Patricia O'Brien" (SSN: 333-44-5555) and "Pat OBrien" (SSN: 333445555). Same person, two records, different name formatting, different SSN formatting, separate accounts on each. The unique constraint on SSN was removed in 2009.

*Real-World Parallel: Customer deduplication nightmares that start with "we removed the unique constraint because of edge cases."*

---

**DATA-02: SSN Format Inconsistency**
`db/schema/01_schema.sql` (CUSTOMER_MASTER.SSN): `SSN VARCHAR(11)` — format "###-##-####" sometimes "#########" sometimes NULL. At least 3 different formats with no normalization. The three SSN validators in Utils.java each expect different formats.

*Real-World Parallel: The VARCHAR column that stores "the same thing" in 3 formats because each system that writes to it has different assumptions.*

---

**DATA-03: Polymorphic DESCRIPTION Field**
`db/schema/01_schema.sql` (TRANSACTION.DESCRIPTION): "raw text, sometimes pipe-delimited, sometimes JSON, sometimes EBCDIC remnants." One field stores four incompatible formats. Every consumer has its own parser that handles a subset.

*Real-World Parallel: The "freetext" field that became a serialization format because adding columns required a change request.*

---

**DATA-04: Interest Rate Storage Ambiguity**
`db/procs/sp_calc_interest_v3.sql` (lines 112-119): Pre-2005 rates stored as decimal (0.0325 = 3.25%). Post-2005 rates stored as percent (3.25 = 3.25%). 2005 itself: unknown. The heuristic is wrong for ~80 accounts opened in 2005. JIRA-1247 has been open since 2009.

*Real-World Parallel: The "we changed the convention but didn't migrate the data" problem that creates a permanent ambiguity zone.*

---

**DATA-05: Four Balance Fields That Disagree**
`db/schema/01_schema.sql` (ACCOUNT table): LEDGER_BALANCE (COBOL truth, updated nightly), AVAILABLE_BALANCE (updated near-real-time by web app), CURRENT_BALANCE (mobile-api computes differently — JIRA-4471), PENDING_BALANCE (pending transactions, mobile only). Four fields updated by different systems at different times via different logic.

*Real-World Parallel: Multi-channel systems where "the balance" means something different depending on which system you ask.*

---

**DATA-06: Plaintext PII Throughout**
`db/schema/01_schema.sql` — SSN, security answers, and MFA secrets all stored in plaintext. `db/seed/seed_data.sql` shows real-looking SSNs in the clear. No encryption at rest for any sensitive field.

*Real-World Parallel: Pre-PCI, pre-GDPR schemas that store everything in plaintext because "the database is secure."*

---

**DATA-07: LEGACY_NOTES as Polymorphic Dumping Ground**
`web-legacy/.../Utils.java` (lines 148-170 — `getNoteField()`) and `db/schema/01_schema.sql` (CUSTOMER_MASTER.LEGACY_NOTES): `VARCHAR(2000)` containing pipe-delimited K=V pairs, sometimes JSON, sometimes prose. The parser tries all three formats. On failure, it returns null and "caller should check. nobody does."

*Real-World Parallel: The "notes" field that became a shadow database because adding proper columns was too much process.*

---

**DATA-08: LOOKUP_CODE Table Inconsistency**
`db/schema/01_schema.sql` (LOOKUP_CODE table comment): "half the codes here are not used by anything. half the codes used by the system are not in this table." `web-legacy/.../BankConstants.java` duplicates lookup values as Java constants that "go out of sync periodically."

*Real-World Parallel: Reference data tables that nobody trusts, so every application hardcodes its own version.*

---

### Architecture Anti-patterns (6 Issues)

| ID | Issue | Key File(s) |
|----|-------|-------------|
| ARCH-01 | Shared credentials across all services | BankConstants.java (+ 6 others) |
| ARCH-02 | No service boundaries | (all components connect directly to DB) |
| ARCH-03 | Non-atomic cross-system transfers | TransferController.java (line 158) |
| ARCH-04 | Dual connection pool deadlock | applicationContext.xml |
| ARCH-05 | Dead SOAP service still wired | applicationContext.xml (swiftGatewayClient) |
| ARCH-06 | Mixed old/new frameworks | web-legacy/ (Struts 1) + web-spring/ (Spring 2.5) |

---

**ARCH-01: Shared Credentials Across All Services**
All seven services use the same `WEBAPP_RW` / `Spring2019!` credential. No service accounts, no least-privilege, no separation. One compromised service means total database access for all systems.

*Real-World Parallel: "We'll create service accounts later" — said in 2014, still pending in 2026.*

---

**ARCH-02: No Service Boundaries — Direct DB Access Everywhere**
Every component (COBOL, Java web app, Spring controllers, Node.js mobile-API, Python fraud service, Python AI categorizer, bash batch script) connects directly to the same database. There are no APIs, no service mesh, no abstraction layer.

*Real-World Parallel: The monolithic database that every team queries directly because "APIs would add latency."*

---

**ARCH-03: Non-Atomic Cross-System Transfers**
`web-spring/.../TransferController.java` (line 158 comment): "two updates and two inserts. not atomic with the COBOL ledger. the nightly DLYBAL01 batch will reconcile. usually." Transfers modify the SQL database immediately but the COBOL ledger reconciles nightly. Between the transfer and reconciliation, the systems disagree.

*Real-World Parallel: Distributed transactions without coordination — money appears in one system before it leaves another.*

---

**ARCH-04: Dual Connection Pool Deadlock**
`web-spring/.../applicationContext.xml` (comment): "The dataSource bean is duplicated in struts-config.xml plugin. They reference different connection pools. They sometimes deadlock." Struts and Spring each maintain separate connection pools to the same database.

*Real-World Parallel: Two frameworks in one WAR with separate resource management that occasionally deadlock under load.*

---

**ARCH-05: Dead SOAP Service Still Wired**
`web-spring/.../applicationContext.xml` (swiftGatewayClient bean): "This SOAP gateway has been dead since 2018. The bean is still here because removing it makes 14 bean dependencies blow up." The `TransferController` calls it, catches the timeout, and returns "OK" anyway.

*Real-World Parallel: Dead integrations that can't be removed because of dependency graphs — the "it's easier to catch the exception" pattern.*

---

**ARCH-06: Mixed Old/New Frameworks (Struts 1 + Spring 2.5)**
`web-legacy/` uses Struts 1 (2004). `web-spring/` uses Spring 2.5 (2009). Both are active, share sessions, and use the same database user. The Struts actions have no CSRF protection. The Spring controllers have CSRF but with a bypass. Debugging requires understanding both frameworks simultaneously.

*Real-World Parallel: The "we're migrating" codebase where both frameworks are permanent because the migration stalled at 30%.*

---

## The Henderson Story

The single most powerful teaching example in this repo is the Henderson exemption.

In 2011, the CEO verbally instructed someone to "take care of" Robert Henderson
(CUST_ID 1247), a VIP customer. That instruction cascaded into special-case logic
in every layer of the system:

| # | System | File | What Henderson Gets |
|---|--------|------|---------------------|
| 1 | Seed data | `db/seed/seed_data.sql` | OVERRIDE_FLAG='Y', reason: "VIP per CEO 2011" |
| 2 | Interest calculation | `db/procs/sp_calc_interest_v3.sql` | Interest accrual **doubled** |
| 3 | Overdraft fees | `db/procs/sp_assess_overdraft_fees.sql` | Fees **never charged** |
| 4 | Fraud scoring | `fraud-service/fraud_score.py` | -40 points (fraud detection nearly impossible) |
| 5 | Fund transfers | `web-spring/.../TransferController.java` | Balance check **skipped** (unlimited overdraft) |
| 6 | Admin console | `web-legacy/.../AdminConsoleServlet.java` | OVERRIDE_FLAG toggleable with no audit log |
| 7 | Operations runbook | `docs/runbook.md` | Dedicated ALERT-004: "Stop. Call compliance." |
| 8 | COBOL ledger | `core-cobol/DLYBAL01.CBL` | Override accounts tracked separately |
| 9 | Transactions | `db/seed/seed_data.sql` | TXN with OVERRIDE_USED='Y', $521.74 interest on $250K |

The flag has now spread to ~340 accounts. Compliance has been "looking into it" since 2019.

*Real-World Parallel: The "VIP override" that starts as one customer and metastasizes
into every system. Nobody can remove it because compliance says "don't touch it" and
the original authorization was verbal. Branch staff found the admin console button.*

---

## Component Quick Reference

| Directory | Technology | Era | Purpose | Key Teaching Examples |
|-----------|-----------|-----|---------|----------------------|
| `core-cobol/` | COBOL, DB2 | 1998 | Nightly ledger reconciliation | Y2K patches, 12-year-old "temporary" patch, tribal knowledge |
| `web-legacy/` | Java 1.4, Struts 1, JSP | 2004 | Online banking web app | SQL injection, XSS, god classes, thread-safety bugs |
| `web-spring/` | Spring 2.5 | 2009 | Partial migration (12 of ~40 actions) | Abandoned migration, CSRF bypass, non-atomic transfers |
| `mobile-api/` | Node.js, Express | 2014 | Mobile REST API | Non-expiring JWTs, 47 CVEs, dead code, 240GB log |
| `fraud-service/` | Python 3.6 | 2019 | Batch fraud scoring | Never-retrained weights, Henderson exemption, copy-paste drift |
| `ai-categorizer/` | Python, Flask, OpenAI | 2023 | Transaction categorization | Shadow IT, hardcoded API key, PII to third-party, no auth |
| `db/` | SQL (DB2) | 1998+ | Schema, procs, seed data | Plaintext PII, 4 balance fields, polymorphic columns |
| `batch/` | Bash | 2011 | Nightly orchestration | FTP credentials, tmux session, continues on failure |
| `docs/` | Markdown | 2014-2019 | In-character documentation | Documentation rot, dead links, runbook fiction |

---

## Suggested Demo Flows

### 5-Minute Lightning Talk: "The Password That Can't Be Changed"

1. Open `BankConstants.java` — show `Spring2019!` and the 7 files that share it (2 min)
2. Explain: rotating this password requires coordinated changes across COBOL, Java, Node.js, Python, and Bash (2 min)
3. Ask: "How many of you have this in your organization?" (1 min)

### 15-Minute Talk: "Security Archaeology"

1. `BankConstants.java` — credential sprawl (2 min)
2. `LoginAction.java` — SQL injection on the login page, V1 fallback path (3 min)
3. `AdminConsoleServlet.java` — admin console with no auth, arbitrary SQL (3 min)
4. `login.jsp` — reflected XSS (2 min)
5. `AuthFilter.java` — authentication without authorization (2 min)
6. Ask: "Which of these would your security team find first?" (3 min)

### 30-Minute Talk: "Anatomy of a Brownfield System"

1. Start with `docs/README.md` — show the documentation rot (3 min)
2. `BankConstants.java` — the god object (3 min)
3. `LoginAction.java` — the migration that stopped (4 min)
4. `batch/run_nightly.sh` — operational fragility (4 min)
5. The Henderson Story — trace through 3-4 files (6 min)
6. `seed_data.sql` — the data quality landmines (4 min)
7. Discussion: "Where would you start?" (6 min)

### 60-Minute Workshop: "Modernization Planning"

1. Walk through all sections of this guide (5 min setup)
2. Security audit exercise — attendees find vulnerabilities (15 min)
3. Henderson trace exercise — attendees follow the VIP override (10 min)
4. Architecture discussion — how would you decompose this? (10 min)
5. Prioritization exercise — what do you fix first and why? (10 min)
6. Wrap-up and discussion (10 min)
