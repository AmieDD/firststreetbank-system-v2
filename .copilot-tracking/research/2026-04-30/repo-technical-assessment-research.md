<!-- markdownlint-disable-file -->
# Task Research: FirstStreet Bank System v2 — Technical Assessment

Comprehensive structural and architectural analysis of the firststreetbank-system-v2 repository to identify inconsistencies, technical debt, security vulnerabilities, and opportunities for modernization.

## Task Implementation Requests

* Determine current architecture, structure, and key components
* Identify inconsistencies, conflicts, or divergence in code structure, patterns, or conventions
* Highlight areas where implementation does not match intended design
* Identify duplicated logic, fragmented workflows, or competing approaches
* Assess alignment with modern best practices (modularity, separation of concerns, naming)
* Evaluate lifecycle coherence (research → plan → backlog → implementation → documentation)
* Identify opportunities to unify into a consistent engineering workflow system

## Scope and Success Criteria

* Scope: All directories, services, batch workflows, database layer, and documentation
* Assumptions:
  * Repository represents a production banking system with significant legacy debt
  * Branch `amiedansby/reporeview` is being used for this assessment
  * Documentation claims may not reflect actual system behavior
* Success Criteria:
  * Complete mapping of all components and their interactions
  * Categorized findings by severity (critical, high, medium, low)
  * Actionable modernization recommendations with prioritization
  * Clear identification of competing/duplicate implementations

## Outline

1. Architecture Overview
2. Component Inventory and Interactions
3. Critical Security Findings
4. Structural Inconsistencies and Competing Approaches
5. Duplicated Logic
6. Documentation vs Reality Gaps
7. Lifecycle Assessment
8. Modernization Recommendations

---

## Research Executed

### File Analysis

* `docs/README.md` (lines 1-80)
  * Self-describes 4 official components but acknowledges a 5th (AI categorizer) undocumented
  * Architecture diagram is from 2014, explicitly noted as inaccurate
  * Build prerequisites span Java 1.4, Java 8, Ant, Maven, Node 0.12+, Python 3.6
  * Owner field shows three people struck through, currently "unassigned"
  * Last meaningfully updated: 2019-08-14

* `CHANGELOG.md` (lines 1-80)
  * "Best effort" — git history starts 2014 (migrated from CVS)
  * No changes logged since 2022-08-30 despite active development
  * Documents the JWT secret is hardcoded and was "rotated" to another hardcoded value

* `.env.example` (lines 1-50)
  * File header states: "loaded by NOTHING"
  * Exists because README references it, but no service uses environment variables
  * Contains production credentials in plaintext (DB password, JWT secret, FTP passwords, branch admin password)
  * Documents that credentials-to-env-vars migration has been on roadmap since 2017

* `batch/run_nightly.sh` (lines 1-120)
  * Critical orchestrator: COBOL → interest → fraud → AI categorizer → statements
  * Uses `set -u` but explicitly NOT `set -e` — failures are intentional pass-throughs
  * Hardcoded FTP credentials in heredoc
  * Sends alerts to a person who left in 2022 (pager forwards to a tire shop)
  * AI categorizer (step 4) result is not checked; fails ~50% at month-end

* `mobile-api/server.js` (lines 1-100)
  * Created 2014 as "6-week prototype" — now 3rd-most-trafficked component
  * JWT secret hardcoded: `fs-mobile-2014-derek-was-here`
  * DB credentials hardcoded in connection string
  * Tokens never expire — device un-enrollment doesn't revoke tokens
  * Mix of parameterized and string-concatenated SQL
  * Fraud check is a regex pattern matching
  * No log rotation — log file is 240GB in production

* `mobile-api/routes/accounts.js` (lines 1-80)
  * Dead code — endpoints duplicated inline in server.js
  * Only kept because a mocha test imports it
  * Contains its own hardcoded DB credentials

* `mobile-api/package.json` (lines 1-60)
  * npm audit: 47 vulnerabilities (12 high, 8 critical)
  * Dependencies from 2014-2016, largely unpatched
  * Both `lodash` and `underscore` included (competing utility libraries)
  * Node engine spec says >=0.12, runs on Node 8 or 14 depending on box

* `fraud-service/fraud_score.py` (lines 1-100)
  * Batch-only scoring with ~24h latency
  * Real-time bridge wired in Spring but never enabled (FEATURE_FRAUD_REALTIME=false since 2019)
  * Weights tuned once in 2019 against 4,300 transactions, never re-tuned
  * Scores described as "essentially noise above ~70" but threshold still 70
  * Same DB credentials as all other services (WEBAPP_RW/Spring2019!)
  * Duplicate fraud regex shared with mobile-api (copy-pasted, acknowledged as divergent)
  * "Henderson exemption" hardcoded as -40 weight for CUST_ID 1247

* `ai-categorizer/app.py` (lines 1-100)
  * Created by intern (2023), maintained by nobody
  * OpenAI API key hardcoded in source (actual production key)
  * Uses deprecated model `text-davinci-003`
  * Uses deprecated `openai.Completion.create` API
  * Sends PII (customer names, account numbers) to OpenAI — compliance unaware
  * Category list doesn't match the bank's reporting categories
  * No rate limiting; fails silently at month-end
  * No monitoring, errors caught and ignored
  * Runs in a tmux session started by an intern who left in 2023

* `web-legacy/BankConstants.java` (lines 1-100)
  * Central constant file referenced from ~847 places
  * DB credentials, fee amounts, routing numbers, session config all in one class
  * Bank's OWN routing number is wrong (021000021 instead of 071904779) — unnoticed for 8 years
  * Contains routing numbers for banks acquired/merged in 2008 (Wachovia, WaMu, Countrywide)
  * Status codes duplicate values from LOOKUP_CODE table with acknowledged sync issues
  * FED_ACH_HOST is wrong (uses ach.fednow.gov vs production fedline-prod.frb.org)

* `web-legacy/LoginAction.java` (lines 1-100)
  * Dual auth system: V2 (bcrypt) and V1 (MD5 with SQL injection vulnerability)
  * ~30% of users still on V1 path (14,000 customers)
  * V1 path uses string concatenation for SQL (acknowledged SQL injection, INFOSEC-401 since 2017)
  * Migration from V1→V2 supposed complete by 2016, still incomplete

* `web-legacy/AuthFilter.java` (lines 1-80)
  * Only checks session existence, not authorization
  * URL-based access: `/accounts/details?id=12345` allows accessing any customer's data
  * Not mapped to `/admin/*` — admin console has no code-level auth
  * Static resource bypass uses `endsWith()` — anything ending in .css/.js bypasses auth
  * Branch staff sessions accept any truthy string value without validation

* `web-legacy/AdminConsoleServlet.java` (lines 1-80)
  * Supports arbitrary SELECT queries from browser
  * Can reset passwords, flip override flags without audit log
  * Auth relies on load balancer IP allowlist — failover LB (LB-2) doesn't enforce it
  * Public internet accessible during LB-1 maintenance
  * Branch staff share single credential: `branch-admin / b4Ranch01!`

* `web-legacy/Utils.java` (lines 1-100)
  * 3,247 lines (excerpt shows ~10%), last 400 are dead code
  * Thread-unsafe SimpleDateFormat instances (shared static, causes sub-cent exceptions)
  * 47 date formatting methods, 12 phone parsers, hand-written JSON/XML/SOAP parsers
  * Method `doTheNeedful()` called from 14 places
  * Contains duplicate method: `formatDate()` and `fmtDate()` are identical

* `web-spring/TransferController.java` (lines 1-200)
  * Spring 2.5 @Controller used purely as URL router
  * Opens own JDBC connections, ignores Spring JDBC/transaction management
  * CSRF bypass via static header `X-Mobile-Bridge-Token` (value in source)
  * Reflected XSS in error view (user input `amountStr` passed to view)
  * Calls decommissioned SOAP service (2018) — error swallowed
  * Duplicate fraud check that doesn't call the fraud service
  * Joint account owners (non-primary) cannot transfer — known since 2009
  * Not atomic with COBOL ledger — relies on nightly reconciliation

* `web-spring/applicationContext.xml` (lines 1-60)
  * Spring 2.5 (never upgraded)
  * DataSource duplicated between here and struts-config.xml (different pools, deadlock)
  * Transaction manager defined but never used (controllers manage manually)
  * `fraudBridge` bean wired but never enabled in production
  * `testOnBorrow=false` → leaks stale connections
  * DBCP 1.2.2 (EOL)

* `db/schema/01_schema.sql` (lines 1-60)
  * "Rebuilt by hand from production every few years" — does NOT match production
  * Originally Oracle 8i → DB2 → "mostly works on PostgreSQL if you squint"
  * DBA retired 2017, currently nobody owns schema
  * CUSTOMER_MASTER table has SSN in inconsistent formats, deprecated CUST_TYPE codes still active

* `db/procs/sp_calc_interest_v3.sql` (lines 1-80)
  * "DO NOT MODIFY. ASK BARB." — Barb retired 2017
  * Off by 1 cent ~0.3% of the time, manually reconciled monthly
  * Leap-year bug patched inline 2011, never re-versioned
  * Decimal-vs-percent disambiguation wrong for CY2005 accounts (~80 affected)
  * Promotional rate override parameter (2014) ignored but cannot be removed

* `db/procs/sp_assess_overdraft_fees.sql` (lines 1-80)
  * Charges on post date not clear date (fees get manually reversed by branches)
  * Daily cap is per-account not per-customer (compliance "looking into it")
  * ~12 GRANDFATHERED accounts never charged (original depositors, most deceased)
  * Belt-and-braces duplicate check query

* `db/seed/seed_data.sql` (lines 1-80)
  * Contains test data that was run in production once (2012)
  * Includes the admin "customer" (CUST_ID=1) — exists in production, flagged but not removed
  * Henderson (CUST_ID=1247) hardcoded throughout system with special override behavior
  * Known duplicate customers (10003/10004) — ticket open since 2019
  * Customer type 'X' exists in production but is undefined

* `docs/runbook.md` (lines 1-100)
  * Last verified accurate: 2014
  * Self-documents that "where the runbook and the code disagree, the code is what is running"
  * Alert procedures reference employee who left in 2022 (pager goes to tire shop)
  * Actual procedures differ from documented procedures in every section
  * Acknowledges 240GB log file, tmux sessions, undocumented DNS

---

## Key Discoveries

### Project Structure

The repository is a monorepo containing 6 services spanning 4 languages, 3 frameworks, and 22+ years of development history:

```text
firststreetbank-system-v2/
├── core-cobol/         # 1999+ COBOL mainframe (read-only, JCL submission via FTP)
├── web-legacy/         # 2004 Java/Struts 1.x, requires Java 1.4, Ant 1.6
├── web-spring/         # 2009 Spring 2.5 (incomplete migration from Struts)
├── mobile-api/         # 2014 Node.js (Express 4.13, many CVEs)
├── fraud-service/      # 2019 Python 3.6 batch scoring
├── ai-categorizer/     # 2023 Flask + OpenAI (undocumented, unapproved)
├── db/                 # Schema, stored procs, seed data
├── batch/              # Cron orchestrator (bash)
└── docs/               # Acknowledged as "mostly out of date"
```

### Critical Security Findings (OWASP Top 10 Alignment)

| # | Finding | OWASP Category | Severity |
|---|---------|---------------|----------|
| 1 | SQL injection in LoginAction V1 path (string concat) | A03:2021 Injection | CRITICAL |
| 2 | OpenAI API key hardcoded in source (production key) | A07:2021 Auth Failures | CRITICAL |
| 3 | All DB credentials hardcoded across 5+ files | A07:2021 Auth Failures | CRITICAL |
| 4 | Admin console accessible from internet during LB failover | A01:2021 Broken Access Control | CRITICAL |
| 5 | Admin console allows arbitrary SQL execution | A01:2021 Broken Access Control | CRITICAL |
| 6 | AuthFilter doesn't check authorization (IDOR on all endpoints) | A01:2021 Broken Access Control | CRITICAL |
| 7 | JWT tokens never expire, device un-enrollment doesn't revoke | A07:2021 Auth Failures | HIGH |
| 8 | CSRF bypass via static header value in source code | A01:2021 Broken Access Control | HIGH |
| 9 | Reflected XSS in TransferController error view | A03:2021 Injection | HIGH |
| 10 | PII sent to OpenAI without compliance approval | A04:2021 Insecure Design | HIGH |
| 11 | MD5 password hashing still active for 30% of users | A02:2021 Cryptographic Failures | HIGH |
| 12 | Branch staff share single unrotated credential | A07:2021 Auth Failures | HIGH |
| 13 | 47 npm vulnerabilities (12 high, 8 critical) | A06:2021 Vulnerable Components | HIGH |
| 14 | FTP with plaintext credentials for mainframe submission | A02:2021 Cryptographic Failures | MEDIUM |

### Implementation Patterns

**Language and Framework Diversity:**
* Java 1.4 (Struts 1.x) — 2004, still in production
* Java 8 (Spring 2.5) — 2009, partially migrated
* Node.js 8/14 (Express 4.13) — 2014 prototype turned permanent
* Python 3.6 (standalone) — 2019 batch service
* Python 3.x (Flask) — 2023 intern project
* COBOL (mainframe) — 1999+ source of truth
* Bash — batch orchestration

**Credential Management Pattern:**
Every service hardcodes the same database credentials (`WEBAPP_RW / Spring2019!`). There is one shared database role for all services, all operations. The `.env.example` exists but is loaded by nothing. Environment variable extraction has been on the roadmap since 2017.

**Error Handling Pattern:**
The dominant pattern across the system is "catch and continue" or "catch and ignore":
* `run_nightly.sh`: explicitly does NOT `set -e`, continues on failure
* `ai-categorizer`: all errors caught and ignored
* `TransferController`: SOAP call failure swallowed
* `fraud_score.py`: returns 0 score on any exception

### Structural Inconsistencies and Competing Approaches

| Area | Competing Implementations | Impact |
|------|--------------------------|--------|
| Web framework | Struts 1.x (27 actions) vs Spring 2.5 (12 controllers) | Split auth, split connection pools, deadlocking |
| Fraud detection | Python batch (nightly) vs Java inline check vs Node.js regex | Different logic, different thresholds, no coordination |
| Auth system | Session-based (web) vs JWT (mobile) vs IP allowlist (admin) vs shared password (branch) | No unified identity |
| Password storage | MD5 (V1, 14K users) vs bcrypt (V2) | Incomplete migration since 2015 |
| Database access | Direct JDBC (legacy) vs DBCP pool (Spring) vs ibm_db (Node) vs ibm_db_dbi (Python) | Same creds, different connection behaviors |
| Account routes | `routes/accounts.js` (dead) vs inline in `server.js` (live) | Dead code, misleading test coverage |
| Categories | AI categorizer's 16-item list vs data team's ~40-item LOOKUP_CODE table | Reporting mismatch |
| Status codes | BankConstants.java vs LOOKUP_CODE table | Acknowledged sync drift |
| Balance computation | Web app vs mobile-api (JIRA-4471: they disagree) | Customer-facing inconsistency |
| Utility libraries | lodash + underscore both in package.json | Redundant dependencies |

### Duplicated Logic

1. **Fraud memo regex**: Copy-pasted between `fraud_score.py` and `mobile-api/server.js` — acknowledged as divergent, no synchronization process
2. **DB credentials**: Hardcoded in BankConstants.java, applicationContext.xml, server.js, fraud_score.py, app.py, routes/accounts.js, run_nightly.sh (7+ locations)
3. **Balance overdraft check**: TransferController has inline fraud logic that duplicates fraud-service (badly)
4. **Date formatting**: Utils.java has `formatDate()` and `fmtDate()` doing identical work, plus 45 other date methods
5. **Connection pool config**: Duplicated between applicationContext.xml and struts-config.xml (different settings, causes deadlocks)
6. **Fee daily cap**: Checked in cursor WHERE clause AND in loop body (belt-and-braces)
7. **Account listing**: routes/accounts.js duplicates server.js endpoint logic

### Documentation vs Reality Gaps

| Documentation Says | Reality |
|-------------------|---------|
| 4 components | 6 components (AI categorizer + partial Spring layer undocumented) |
| Architecture diagram (2014) | Missing Spring layer, Python services, AI categorizer, read-replica, dead SOAP gateway |
| `.env.example` configures services | No service reads environment variables |
| Routing number 021000021 | Actual routing number is 071904779 |
| ACH host: ach.fednow.gov | Production uses fedline-prod.frb.org |
| On-call DBA: Mike Donnelly | Mike left 2022; pager goes to tire shop |
| Exception report email | Mailbox bounces; check bounce queue on relay server |
| AI categorizer healthcheck at DNS | DNS never created; runs on batch-srv-01:5001 |
| Schema file recreates database | Explicitly "does NOT match production" |
| Weekly review: delta > $0.01 | Actual: delta > $5 (due to thread-safety bug noise) |
| OVERRIDE_FLAG accounts: verify compliance | Actual: "skim count, confirm ~340" |

---

## Technical Scenarios

### Scenario 1: Credential and Secret Management

**Description:** All services share one DB role with hardcoded credentials across 7+ source files. No secret management exists.

**Requirements:**
* Externalize all credentials from source code
* Implement per-service database roles with least-privilege
* Implement secret rotation capability
* Remove production secrets from git history

**Preferred Approach:** Vault-based secret management (HashiCorp Vault or cloud-native equivalent) with per-service identities and automated rotation.

```text
Phase 1: Environment variable extraction (all services)
Phase 2: Secret manager integration
Phase 3: Per-service DB roles with granular permissions
Phase 4: Token expiration and rotation automation
```

**Implementation Details:**
* Immediate: Remove `.env.example` production credentials from repo, rotate all exposed secrets
* Short-term: Each service reads credentials from environment variables
* Medium-term: Vault integration with dynamic database credentials
* The JWT secret needs rotation plus token migration strategy (non-expiring tokens mean all current tokens must be invalidated)

#### Considered Alternatives

* Environment variables only (no vault): Simpler but no rotation, no audit trail, still vulnerable to process listing
* Cloud KMS per-service: More complex for hybrid (mainframe + cloud) architecture

---

### Scenario 2: Service Decomposition and Framework Unification

**Description:** The web tier has two competing frameworks (Struts 1.x and Spring 2.5) with incomplete migration since 2009. The mobile API was a prototype that became permanent.

**Requirements:**
* Eliminate the Struts/Spring split
* Modernize to a supported framework version
* Unify database access patterns
* Resolve the "balance computation disagreement" between web and mobile

**Preferred Approach:** Incremental strangler-fig migration to Spring Boot with shared service layer.

```text
Phase 1: Extract shared business logic into service layer (balance calc, auth, fraud)
Phase 2: Migrate remaining Struts actions to Spring controllers
Phase 3: Upgrade Spring 2.5 → Spring Boot (current LTS)
Phase 4: Mobile API → thin proxy calling the shared service layer
```

```mermaid
graph TD
    A[Struts Actions - 27] -->|strangler fig| B[Spring Boot Controllers]
    C[Spring 2.5 Controllers - 12] -->|upgrade| B
    D[Mobile API - Node.js] -->|replace with| E[API Gateway + Shared Services]
    B --> F[Shared Service Layer]
    E --> F
    F --> G[Unified DB Access Layer]
```

#### Considered Alternatives

* Full rewrite: Higher risk for a banking system with regulatory constraints; no parallel run possible
* Keep both frameworks, just upgrade: Perpetuates split architecture and duplicate connection pools

---

### Scenario 3: Authentication and Authorization Overhaul

**Description:** Four separate auth mechanisms, no authorization checks, SQL injection in login path, non-expiring tokens.

**Requirements:**
* Unified identity provider
* Per-request authorization (not just authentication)
* Eliminate SQL injection vulnerability
* Implement token expiration and revocation
* Audit logging for all administrative actions

**Preferred Approach:** Centralized identity service with RBAC, replacing all current auth mechanisms.

**Implementation Details:**
* CRITICAL IMMEDIATE: Fix SQL injection in V1 login path (parameterize the query)
* SHORT-TERM: Add authorization checks (account ownership verification on every endpoint)
* MEDIUM-TERM: JWT with expiration + refresh token pattern for mobile
* LONG-TERM: OAuth2/OIDC identity provider with per-role access control

#### Considered Alternatives

* Patch existing auth only: Leaves fragmented system, no unified audit trail
* Third-party IDaaS: May not integrate well with COBOL mainframe and legacy session requirements

---

### Scenario 4: Fraud Detection Consolidation

**Description:** Three competing fraud implementations with different logic, different thresholds, and no coordination.

**Requirements:**
* Single source of truth for fraud rules
* Real-time scoring (not just nightly batch)
* Eliminate duplicated regex patterns
* Retrain/re-evaluate scoring weights (last tuned 2019, acknowledged as noise)

**Preferred Approach:** Unified fraud service with real-time API + batch backfill.

```text
1. Consolidate regex patterns into shared configuration
2. Enable the existing fraudBridge bean (Spring → Python)
3. Add HTTP endpoint to fraud-service for real-time scoring
4. Remove inline fraud checks from TransferController and mobile-api
5. Re-tune weights against current data
```

#### Considered Alternatives

* Keep batch-only, fix thresholds: Leaves 24h exposure window; fails regulatory expectations
* Build new ML pipeline: Higher investment; current infrastructure (Python 3.6, no virtualenvs) needs modernization first

---

## Lifecycle Assessment

### Current State: No Coherent Lifecycle Exists

| Lifecycle Stage | Evidence | Assessment |
|----------------|----------|------------|
| Research | None found | No research artifacts, no ADRs |
| Planning | JIRA tickets referenced but not tracked in repo | External, opaque, many marked "in progress" for years |
| Backlog | Mentioned in comments (JIRA-xxxx, INFOSEC-xxx, SEC-INFRA-xx) | Scattered across 3+ tracking systems, no prioritization visible |
| Implementation | Code exists but follows no process | No PR templates, no code review evidence, no CI/CD |
| Testing | One mocha test (tests dead code), integration tests mentioned | Near-zero test coverage |
| Documentation | Acknowledged as "mostly out of date" | Last verified accurate: 2014 |
| Operations | Runbook contradicts itself | Dual "says/actual" format throughout |
| Monitoring | No automated checks for AI categorizer | Health checks exist for 2 of 6 services |

### Fragmentation Points

1. **No CI/CD pipeline**: No GitHub Actions, no Jenkinsfile, no build automation visible
2. **No testing strategy**: The single test file tests dead code
3. **No deployment process**: Services deployed via FTP, tmux, pm2, and manual Java classpath
4. **No change management**: CHANGELOG is "best effort", no release process
5. **No architectural decision records**: Decisions documented only in code comments
6. **Tracking systems fragmented**: JIRA-xxxx, INFOSEC-xxx, SEC-INFRA-xx, QA-xxx scattered in comments

### Opportunities to Unify

1. **ADR folder**: Architecture Decision Records documenting why things are the way they are
2. **GitHub Issues + Projects**: Consolidate JIRA/INFOSEC/SEC-INFRA references into one backlog
3. **CI/CD pipeline**: Even basic linting + dependency scanning would catch critical CVEs
4. **Runbook as code**: Replace dual "says/actual" format with automated runbook testing
5. **Observability layer**: Unified logging, health checks for all 6 services
6. **Release process**: Tag-based releases with changelog automation

---

## Modernization Priority Matrix

| Priority | Area | Risk if Unaddressed | Effort |
|----------|------|-------------------|--------|
| P0 (NOW) | SQL injection in V1 login | Active exploitation risk | Low (parameterize one query) |
| P0 (NOW) | Remove hardcoded secrets from repo | Credential exposure via git history | Medium |
| P0 (NOW) | Admin console auth | Public internet access during failover | Low (add code-level auth) |
| P1 (30d) | IDOR/authorization checks | Any authenticated user can access any account | Medium |
| P1 (30d) | JWT token expiration | Permanent access from lost/stolen devices | Medium |
| P1 (30d) | npm dependency update | 8 critical CVEs | Low |
| P2 (90d) | Credential externalization | No rotation capability, shared role | Medium-High |
| P2 (90d) | PII to OpenAI compliance review | Regulatory risk | Low (stop sending PII, or get approval) |
| P3 (6mo) | Framework unification | Deadlocking pools, split auth, maintenance burden | High |
| P3 (6mo) | Fraud service consolidation | 24h detection lag, noise scores | Medium |
| P4 (12mo) | Complete auth migration V1→V2 | MD5 hashes for 14K users | Medium |
| P4 (12mo) | CI/CD + testing | No quality gates, no regression detection | High |

---

## Potential Next Research

* CI/CD pipeline design for hybrid (mainframe + modern) banking system
  * Reasoning: No build or deployment automation exists; critical for safe change delivery
  * Reference: Repository has no workflow files, Jenkinsfile, or build scripts beyond Ant/Maven

* Database role separation and connection pooling strategy
  * Reasoning: Single WEBAPP_RW role used by all services; pool configurations conflict and deadlock
  * Reference: applicationContext.xml lines 24-42, BankConstants.java lines 22-27

* Compliance and regulatory gap analysis (PCI-DSS, SOX, GLBA)
  * Reasoning: Banking system with PII exposure to third parties, no audit logging, shared credentials
  * Reference: ai-categorizer/app.py lines 1-40, AdminConsoleServlet.java lines 35-45

* Token migration strategy for non-expiring JWTs
  * Reasoning: Cannot simply add expiration without locking out all mobile users
  * Reference: mobile-api/server.js lines 76-89

* Henderson account special-case documentation and normalization
  * Reasoning: Customer 1247 has hardcoded exceptions across SP_CALC_INTEREST_v3, fraud_score.py, TransferController, with 2x interest accrual and -40 fraud weight
  * Reference: docs/runbook.md lines 97-103, fraud_score.py line 82, seed_data.sql line 48
