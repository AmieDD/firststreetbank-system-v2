<!-- markdownlint-disable-file -->
<!-- markdown-table-prettify-ignore-start -->
# FirstStreet Savings & Loan — Core Banking Platform Modernization PRD

**Version:** 1.0  
**Status:** Draft  
**Owner:** Platform Engineering  
**Target Release:** Phased (12–24 months)  
**Last Updated:** 2026-05-02  

---

## 1. Executive Summary

### Context

FirstStreet Savings & Loan operates a retail banking platform that has evolved over 25+ years from a COBOL/DB2 mainframe system (1998) into a heterogeneous multi-language, multi-framework estate spanning COBOL, Java (Struts and Spring), Node.js, and Python. The platform serves online banking customers via web and mobile channels, processes nightly batch operations for interest accrual, overdraft assessment, fraud scoring, and statement generation, and supports branch staff through back-office tooling.

The system currently suffers from critical technical debt, security vulnerabilities, operational fragility, absent documentation, and zero automated testing or CI/CD infrastructure. Institutional knowledge has been lost through staff departures, and the platform relies on undocumented tribal knowledge, hardcoded credentials, and manual operational procedures.

### Core Opportunity

A structured modernization initiative will reduce operational risk, improve security posture, enable regulatory compliance, improve customer experience, and establish a sustainable engineering foundation. The system processes financial transactions for retail banking customers and any failure directly impacts customer trust, regulatory standing, and revenue.

### Goals

| Goal ID | Statement | Type | Baseline | Target | Timeframe | Priority |
|---------|-----------|------|----------|--------|-----------|----------|
| G-001 | Eliminate all hardcoded credentials and secrets from source control | Security | 5+ hardcoded secrets | 0 secrets in code | 3 months | P0 - Critical |
| G-002 | Establish CI/CD pipeline with automated testing | Engineering | No CI/CD, no automated tests | Full pipeline with >60% code coverage | 6 months | P0 - Critical |
| G-003 | Remediate critical/high CVEs in all dependencies | Security | 47 vulnerabilities (12 high, 8 critical) in mobile-api alone | 0 critical/high CVEs | 4 months | P0 - Critical |
| G-004 | Implement centralized logging, monitoring, and alerting | Operations | No monitoring, 240GB unrotated log files | Full observability stack | 6 months | P1 - High |
| G-005 | Migrate authentication to modern standards (eliminate MD5, add token expiry) | Security | 30% users on MD5, JWT tokens never expire | 100% bcrypt+, token TTL ≤24h | 6 months | P1 - High |
| G-006 | Resolve balance calculation discrepancies across components | Data Integrity | 3+ known divergent balance computations | Single source of truth | 9 months | P1 - High |
| G-007 | Modernize fraud detection from batch to near-real-time | Business | ~24h detection latency | <15 min detection latency | 12 months | P2 - Medium |
| G-008 | Achieve regulatory compliance for PII handling in AI services | Compliance | PII sent to third-party AI without consent/controls | Full compliance with data governance | 4 months | P0 - Critical |
| G-009 | Reduce nightly batch failure rate and improve recovery | Reliability | Frequent silent failures, no alerting | <1% failure rate, automated recovery | 9 months | P2 - Medium |
| G-010 | Document system architecture, operations, and runbooks accurately | Knowledge | Severely outdated documentation (last verified 2014) | Current, accurate, versioned documentation | Ongoing | P1 - High |

---

## 2. Problem Definition

### Current Situation

The FirstStreet banking platform is a functional but fragile system that has accumulated 25 years of technical debt. It processes real financial transactions daily but operates without:

- **Security controls**: Hardcoded database credentials (`WEBAPP_RW` / `Spring2019!`) appear in 6+ source files. JWT secrets are in source control. API keys for third-party services are committed. SQL injection vulnerabilities exist in production authentication paths.
- **Operational visibility**: No centralized monitoring. Alert pages go to departed employees. Log files grow unbounded (240GB+). Health checks are manual or absent.
- **Testing**: No CI/CD. No automated test suite. A single mocha test exists for dead code. Builds depend on artifacts from decommissioned servers.
- **Documentation**: The README was last meaningfully updated in 2019. The runbook was last verified accurate in 2014. The architecture diagram is from 2014 and missing 3 components.
- **Staffing continuity**: The DBA retired in 2017. The primary developer left in 2022. The intern who built the AI service left in 2023. No formal ownership exists for most components.

### Problem Statement

FirstStreet's core banking platform presents unacceptable levels of security, operational, and regulatory risk due to decades of accumulated technical debt, loss of institutional knowledge, and absence of modern engineering practices. Without intervention, the organization faces potential data breaches, regulatory action, system outages with no recovery path, and inability to deliver new capabilities.

### Root Causes

- **Prototype-to-production drift**: The mobile API was approved as a "6-week prototype" in 2014 and is now the third-most-trafficked component.
- **Knowledge loss without transfer**: Key personnel departed without documentation or handoff (DBA, primary developer, intern).
- **Incremental additions without architecture**: Each new component (Spring, mobile API, fraud service, AI categorizer) was bolted on without holistic design.
- **Deferred maintenance**: Security tickets, dependency updates, and infrastructure improvements have been deferred for 5–10 years.
- **No engineering governance**: No code review, no CI/CD gates, no dependency scanning, no secret detection.

### Impact of Inaction

- **Security breach**: SQL injection in production login path; hardcoded credentials in public repository; PII sent to third-party AI without controls.
- **Regulatory penalties**: Non-compliant PII handling, inadequate KYC/AML controls, overdraft fee practices under scrutiny.
- **System failure without recovery**: Single points of failure with no documented recovery procedures. Interest calculation cannot be safely interrupted or restarted.
- **Customer impact**: Balance discrepancies between channels, 11-second p99 on transaction history, joint account holders locked out of mobile.

---

## 3. Users & Personas

| Persona | Goals | Pain Points | Impact |
|---------|-------|-------------|--------|
| **Retail Banking Customer (Web)** | View balances, transfer funds, pay bills, view statements | Inconsistent balances between web/mobile, slow page loads, outdated UI, locked out of joint accounts | ~45,000 active web users |
| **Retail Banking Customer (Mobile)** | Quick balance check, transaction history, deposits, transfers | 11s p99 latency on transactions, JWT tokens never expire (security risk), joint accounts not visible | ~30,000 active mobile users |
| **Branch Staff / Teller** | Process in-person transactions, resolve customer issues, override flags | Must manually reconcile balance discrepancies, no tools for joint account management, admin console requires legacy Java environment | ~200 staff across 12 branches |
| **Operations / On-Call Engineer** | Ensure nightly batch completes, respond to alerts, maintain uptime | Alerts page defunct numbers, runbook disagrees with reality, no monitoring, manual log file management | 2–3 operations staff |
| **Compliance / Risk Officer** | Ensure regulatory compliance, audit trail, fraud review | Overdraft fee rules have known gaps, PII sent to external AI, 30% of auth still uses MD5, override flags poorly governed | Regulatory exposure |
| **Fraud Analyst** | Review flagged transactions, adjust scoring parameters | Scores are 24h stale, model weights never re-tuned since 2019, threshold produces noise above ~70 | 1–2 fraud analysts |

---

## 4. Scope

### In Scope

- Security remediation (credentials, authentication, authorization, injection flaws)
- Dependency modernization and CVE remediation
- CI/CD pipeline establishment
- Observability infrastructure (logging, monitoring, alerting)
- Documentation overhaul
- Balance calculation reconciliation
- Authentication migration (MD5 → bcrypt, token expiry)
- PII governance for AI categorizer
- Nightly batch resilience improvements
- Fraud detection latency reduction

### Out of Scope

- Complete COBOL mainframe replacement (separate multi-year initiative)
- New product features (e.g., new account types, new channels)
- UI/UX redesign of web banking (separate initiative)
- Mobile app redesign (native app changes)
- Core database platform migration (DB2 to another RDBMS)
- Branch hardware/network infrastructure

### Assumptions

- The DB2 database platform will remain for the duration of this initiative
- COBOL mainframe operations (DLYBAL01) are read-only from this initiative's perspective
- Budget exists for secret management infrastructure (e.g., HashiCorp Vault, AWS Secrets Manager, or Azure Key Vault)
- Existing customer-facing functionality must remain available throughout migration (no planned downtime)
- The `OVERRIDE_FLAG` / Henderson exemption business rules are intentional and must be preserved

### Constraints

- No production downtime for customer-facing services during business hours (6 AM – 10 PM Central)
- Nightly batch window is 02:00–06:00 Central; changes must not extend this window
- Regulatory requirements: SOX, GLBA, BSA/AML, EFTA/Reg E compliance must be maintained
- Legacy Java components require JDK 1.4 (Struts) and JDK 8 (Spring); parallel runtimes required during migration
- ~14,000 customers still on MD5 auth path; forced migration risks lockout without careful rollout

---

## 5. System Overview & Architecture

### Component Inventory

| Component | Technology | Created | Purpose | Status |
|-----------|-----------|---------|---------|--------|
| Core Ledger (DLYBAL01) | COBOL / DB2 Mainframe | 1998 | Source of truth for all balances and transaction posting | Active, read-only to this initiative |
| Web App (Legacy) | Java 1.4 / Struts 1.x / JSP / Ant | 2004 | Online banking for browser customers | Active, 27 Struts actions remain |
| Web App (Spring) | Java 8 / Spring 2.5 / Maven | 2009 | Partial migration of Struts actions (12 of 39 migrated) | Active, coexists with Struts |
| Mobile API | Node.js 8 / Express 4.13 | 2014 | REST API for iOS/Android apps | Active, 3rd highest traffic |
| Fraud Detection Service | Python 3.6 | 2019 | Nightly batch fraud scoring of transactions | Active, batch-only |
| AI Transaction Categorizer | Python / Flask | 2023 | GPT-powered transaction categorization | Active, unofficial, unmaintained |
| Nightly Batch Orchestrator | Bash | 2003/2008 | Coordinates all nightly processing | Active, critical path |
| Database | DB2 LUW (primary + read replica) | 1998/2004 | Core banking data store | Active |

### Data Flow (Nightly Batch)

```
02:00 CT - Batch Starts
    │
    ▼
┌─────────────────────────────────────────┐
│ 1. DLYBAL01 (COBOL)                     │
│    Reconciles ledger balances via        │
│    FTP/JCL submission to mainframe       │
│    Timeout: 1 hour                       │
└─────────────────┬───────────────────────┘
                  ▼
┌─────────────────────────────────────────┐
│ 2. SP_CALC_INTEREST_v3                  │
│    Accrues daily interest on SV/MM/CD/IR│
│    Known: off-by-1-cent 0.3% of time    │
│    Known: 2005 rate format ambiguity    │
└─────────────────┬───────────────────────┘
                  ▼
┌─────────────────────────────────────────┐
│ 3. fraud_score.py                       │
│    Scores up to 50,000 transactions     │
│    Reads from replica (15-min stale)    │
│    Writes scores back to primary        │
└─────────────────┬───────────────────────┘
                  ▼
┌─────────────────────────────────────────┐
│ 4. AI Categorizer (Flask/GPT)           │
│    Categorizes transactions via OpenAI  │
│    Fails ~50% at month-end (rate limit) │
│    Result not checked                   │
└─────────────────┬───────────────────────┘
                  ▼
┌─────────────────────────────────────────┐
│ 5. Statement Generation (Java JAR)      │
│    Generates customer statements        │
│    MUST complete or compliance pages    │
│    Only step that halts on failure      │
└─────────────────┬───────────────────────┘
                  ▼
06:00 CT - Expected Completion
```

### Integration Points

| Source | Target | Protocol | Notes |
|--------|--------|----------|-------|
| Web App → DB2 | JDBC | Direct connection, shared `WEBAPP_RW` account |
| Mobile API → DB2 | ibm_db (ODBC) | Direct connection, same shared credentials |
| Fraud Service → DB2 Replica | ibm_db | Read from replica, write to primary |
| AI Categorizer → OpenAI | HTTPS/REST | Deprecated API (text-davinci-003), PII exposure |
| AI Categorizer → DB2 | ibm_db_dbi | Write-back categorization results |
| Batch → Mainframe | FTP/JCL | File-drop submission, polling for completion |
| Spring Controller → SOAP Gateway | SOAP/HTTP | Decommissioned 2018, error swallowed silently |
| Mobile API → Spring (bridge) | HTTP | Static token bypasses CSRF (`X-Mobile-Bridge-Token`) |

---

## 6. Functional Requirements

### 6.1 Authentication & Authorization

| FR ID | Title | Description | Goals | Priority | Acceptance Criteria |
|-------|-------|-------------|-------|----------|-------------------|
| FR-001 | Eliminate MD5 authentication path | Migrate all ~14,000 users still on USER_LOGIN (MD5) to USER_LOGIN_V2 (bcrypt) with forced password reset workflow | G-005 | P0 | 0 users authenticating via MD5; V1 path removed from code |
| FR-002 | Implement JWT token expiry | Add configurable TTL to all JWT tokens issued by mobile-api (max 24h), with refresh token mechanism | G-005 | P0 | All tokens expire within 24h; refresh flow functional |
| FR-003 | Implement role-based access control | Replace single shared `WEBAPP_RW` database account with per-service accounts with least-privilege permissions | G-001 | P1 | Each service has dedicated DB account; `WEBAPP_RW` decommissioned |
| FR-004 | Add multi-factor authentication | Implement MFA for web and mobile channels using TOTP or SMS verification | G-005 | P2 | MFA available for all customers; mandatory for high-value transfers |

### 6.2 Account Management

| FR ID | Title | Description | Goals | Priority | Acceptance Criteria |
|-------|-------|-------------|-------|----------|-------------------|
| FR-010 | Joint account visibility on mobile | Mobile API must return accounts where customer is joint holder (ACCOUNT_HOLDER table) in addition to primary | G-006 | P1 | Joint account holders see all their accounts on mobile |
| FR-011 | Unified balance calculation | Implement single authoritative balance calculation service consumed by all channels (web, mobile, batch) | G-006 | P1 | LEDGER_BALANCE, AVAILABLE_BALANCE, CURRENT_BALANCE consistent across all access paths |
| FR-012 | Account number validation consistency | Enforce Luhn check digit validation uniformly across all components (currently inconsistent) | G-006 | P2 | All components validate check digit on write; invalid numbers rejected |

### 6.3 Transaction Processing

| FR ID | Title | Description | Goals | Priority | Acceptance Criteria |
|-------|-------|-------------|-------|----------|-------------------|
| FR-020 | Transaction history pagination performance | Replace OFFSET-based pagination on 2.4B-row TRANSACTION table with keyset/cursor pagination | G-006 | P1 | p99 latency for transaction history <2s (currently 11s) |
| FR-021 | Transfer CSRF protection for all paths | Ensure CSRF validation applies to all transfer endpoints; remove static bridge token bypass | G-001 | P0 | No static bypass tokens; CSRF validated on all mutation endpoints |
| FR-022 | Eliminate SQL injection in transfer flow | Remove string concatenation in all SQL query construction; use parameterized queries exclusively | G-001 | P0 | Zero string-concatenated SQL in production paths |

### 6.4 Fraud Detection

| FR ID | Title | Description | Goals | Priority | Acceptance Criteria |
|-------|-------|-------------|-------|----------|-------------------|
| FR-030 | Near-real-time fraud scoring | Implement synchronous or streaming fraud evaluation for transactions at point of posting | G-007 | P2 | Fraud score available within 15 minutes of transaction posting |
| FR-031 | Fraud model retraining pipeline | Establish quarterly retraining of fraud scoring weights against labeled transaction data | G-007 | P2 | Model retrained quarterly; scoring accuracy ≥80% precision at 70 threshold |
| FR-032 | Unified fraud keyword detection | Consolidate duplicate FRAUD_MEMO_REGEX definitions into shared configuration | G-006 | P1 | Single source of truth for fraud keywords; all consumers reference same definition |

### 6.5 AI Transaction Categorization

| FR ID | Title | Description | Goals | Priority | Acceptance Criteria |
|-------|-------|-------------|-------|----------|-------------------|
| FR-040 | PII redaction before AI processing | Implement PII detection and redaction layer before any data is sent to external AI services | G-008 | P0 | No customer names, account numbers, or PII in API calls to OpenAI |
| FR-041 | Rate limit handling for AI service | Implement queuing, backoff, and retry logic for OpenAI API rate limits | G-009 | P2 | Zero silent failures due to rate limiting; all failures logged and retried |
| FR-042 | Category alignment with data team | Map AI categorizer output to official LOOKUP_CODE categories used by reporting | G-006 | P2 | AI categories map 1:1 to official reporting categories |
| FR-043 | Migrate to current AI model API | Replace deprecated text-davinci-003 with current chat completions API (GPT-4o-mini or equivalent) | G-009 | P1 | AI categorizer uses supported, non-deprecated API |

### 6.6 Interest Calculation

| FR ID | Title | Description | Goals | Priority | Acceptance Criteria |
|-------|-------|-------------|-------|----------|-------------------|
| FR-050 | Resolve 2005 rate format ambiguity | Implement definitive rate interpretation logic for accounts opened in calendar year 2005 (~80 accounts) | G-006 | P2 | All ~80 affected accounts calculate interest correctly; manual reconciliation eliminated |
| FR-051 | Interest calculation idempotency | Ensure SP_CALC_INTEREST_v3 can be safely re-run or resumed after partial failure | G-009 | P1 | Partial execution detectable; safe re-run produces correct results |

### 6.7 Overdraft Fee Assessment

| FR ID | Title | Description | Goals | Priority | Acceptance Criteria |
|-------|-------|-------------|-------|----------|-------------------|
| FR-060 | Per-customer daily fee cap | Implement fee cap at customer level (across all accounts) rather than per-account | G-008 | P1 | Total overdraft fees per customer per day ≤5 regardless of account count |
| FR-061 | Fee assessment on clearance date | Assess overdraft fees based on transaction clearance date rather than posting date | G-006 | P2 | Fees assessed on cleared transactions only; float period respected |

### 6.8 Batch Processing

| FR ID | Title | Description | Goals | Priority | Acceptance Criteria |
|-------|-------|-------------|-------|----------|-------------------|
| FR-070 | Batch step health monitoring | Implement health checks and success/failure reporting for each batch step with alerting to active recipients | G-004, G-009 | P1 | Each batch step reports status; failures alert on-call within 5 minutes |
| FR-071 | Batch step idempotency and restart | Enable safe restart of failed batch steps without re-running completed steps | G-009 | P2 | Failed batch can resume from point of failure; completed steps not re-executed |

---

## 7. Non-Functional Requirements

### 7.1 Security

| NFR ID | Category | Requirement | Metric/Target | Priority | Validation |
|--------|----------|-------------|---------------|----------|-----------|
| NFR-001 | Secrets Management | All credentials, API keys, and secrets must be stored in a dedicated secrets manager | 0 secrets in source code or config files | P0 | Automated secret scanning in CI; manual audit quarterly |
| NFR-002 | Encryption in Transit | All inter-service communication must use TLS 1.2+ | 100% TLS coverage | P0 | Network scan; certificate monitoring |
| NFR-003 | Encryption at Rest | PII fields in database must be encrypted at rest | All PII columns encrypted | P1 | Database audit; encryption verification |
| NFR-004 | Dependency Security | No critical or high severity CVEs in production dependencies | 0 critical/high CVEs | P0 | Weekly automated scanning (Snyk/Dependabot); block deployment on critical |
| NFR-005 | Input Validation | All user input must be validated and sanitized; parameterized queries exclusively | 0 SQL injection vectors | P0 | SAST scanning; penetration testing quarterly |
| NFR-006 | Authentication Standards | Passwords hashed with bcrypt (cost ≥12); tokens have TTL; MFA available | 100% compliance | P0 | Auth audit; automated testing |

### 7.2 Performance

| NFR ID | Category | Requirement | Metric/Target | Priority | Validation |
|--------|----------|-------------|---------------|----------|-----------|
| NFR-010 | API Response Time | Mobile API endpoints respond within SLA | p50 <500ms, p95 <2s, p99 <5s | P1 | APM monitoring; load testing |
| NFR-011 | Transaction History | Transaction listing endpoint performs within SLA on 2.4B row table | p99 <2s (down from 11s) | P1 | Query plan analysis; index optimization |
| NFR-012 | Batch Window | Nightly batch completes within allocated window | Complete by 06:00 CT (4h window) | P1 | Batch monitoring; trend analysis |
| NFR-013 | Database Connections | Connection pooling prevents exhaustion | Max pool per service; no leaks; auto-recovery | P1 | Connection monitoring; leak detection |

### 7.3 Reliability

| NFR ID | Category | Requirement | Metric/Target | Priority | Validation |
|--------|----------|-------------|---------------|----------|-----------|
| NFR-020 | Service Availability | Customer-facing services available during business hours | 99.9% uptime (6AM–10PM CT) | P1 | Uptime monitoring; incident tracking |
| NFR-021 | Batch Reliability | Nightly batch completes successfully | >99% success rate (currently ~90%) | P1 | Batch monitoring; failure rate tracking |
| NFR-022 | Data Consistency | Balance calculations produce consistent results across all channels | 0 discrepancies between channels | P1 | Reconciliation automation; alerting on divergence |
| NFR-023 | Graceful Degradation | Service failures do not cascade; partial functionality maintained | Circuit breakers on all inter-service calls | P2 | Chaos testing; failure injection |

### 7.4 Scalability

| NFR ID | Category | Requirement | Metric/Target | Priority | Validation |
|--------|----------|-------------|---------------|----------|-----------|
| NFR-030 | Transaction Volume | System handles growing transaction table without degradation | Supports 2.4B+ rows with stable query performance | P2 | Periodic load testing; partition management |
| NFR-031 | Concurrent Users | Mobile API handles peak concurrent connections | 5,000 concurrent connections without degradation | P2 | Load testing; horizontal scaling capability |

### 7.5 Observability

| NFR ID | Category | Requirement | Metric/Target | Priority | Validation |
|--------|----------|-------------|---------------|----------|-----------|
| NFR-040 | Centralized Logging | All components emit structured logs to centralized platform | 100% coverage; logs retained 90 days | P1 | Log aggregation verification; retention audit |
| NFR-041 | Log Rotation | All log files have rotation policies; no unbounded growth | Max 1GB per log file; 30-day retention | P1 | Disk monitoring; rotation verification |
| NFR-042 | Health Checks | All services expose /health endpoints | All services have automated health monitoring | P1 | Synthetic monitoring; alerting |
| NFR-043 | Distributed Tracing | Cross-service request tracing for debugging | Trace IDs propagated across all service boundaries | P2 | Trace verification; sampling configuration |

### 7.6 Maintainability

| NFR ID | Category | Requirement | Metric/Target | Priority | Validation |
|--------|----------|-------------|---------------|----------|-----------|
| NFR-050 | Code Quality | All new/modified code passes linting and static analysis | CI gates enforced; no bypass | P1 | CI pipeline verification |
| NFR-051 | Test Coverage | Automated test suite covers critical business logic | >60% line coverage on modified components; 100% on financial calculations | P1 | Coverage reporting in CI |
| NFR-052 | Build Reproducibility | All components buildable from source with documented steps | Clean build from clone in <30 minutes | P1 | Build verification; dependency lockfiles |

---

## 8. Data Requirements & Schema

### Core Entities

| Entity | Table | Rows (Est.) | Key Fields | Notes |
|--------|-------|-------------|------------|-------|
| Customer | CUSTOMER_MASTER | ~50,000 | CUST_ID, SSN, KYC fields, FRAUD_SCORE | 70+ columns; PII-heavy; SSN uniqueness constraint removed 2009 |
| Account | ACCOUNT | ~120,000 | ACCT_ID, ACCT_NO, balances (4 types), OVERRIDE_FLAG | Balance discrepancy between LEDGER/AVAILABLE/CURRENT/PENDING |
| Account Holder | ACCOUNT_HOLDER | ~150,000 | ACCT_ID, CUST_ID, RELATIONSHIP_CD | Enables joint accounts; mobile API doesn't query this |
| Transaction | TRANSACTION | ~2.4 billion | TXN_ID, ACCT_ID, AMOUNT, POSTED_DATE | Partitioned by month; DESCRIPTION field is polymorphic |
| User Login V1 | USER_LOGIN | ~14,000 | USERNAME, PASSWORD_HASH (MD5) | Legacy auth; should be decommissioned |
| User Login V2 | USER_LOGIN_V2 | ~31,000 | USERNAME, PASSWORD_HASH (bcrypt) | Current auth; incomplete migration |

### Data Integrity Issues

| Issue | Impact | Affected Records | Priority |
|-------|--------|-----------------|----------|
| Multiple balance columns frequently disagree | Customer sees different balance on web vs mobile | Unknown; systematic | P1 |
| INTEREST_RATE format ambiguity (decimal vs percent) for 2005 accounts | ~80 accounts may have incorrect interest | ~80 accounts | P2 |
| RUNNING_BALANCE on TRANSACTION not always populated or trustworthy | Cannot rely on stored running balance | Unknown percentage of 2.4B rows | P2 |
| CATEGORY_CD NULL for pre-2023 transactions; AI categorizer uses non-standard categories | Reporting inconsistency | Billions of historical rows | P3 |
| FK constraint ACCOUNT→CUSTOMER_MASTER disabled since 2007 | Orphan accounts possible | Unknown | P2 |

### PII Classification

| Field | Classification | Current Protection | Required Protection |
|-------|---------------|-------------------|-------------------|
| SSN | Highly Sensitive PII | Stored plaintext, indexed | Encrypted at rest; masked in display; access-logged |
| DOB, FNAME, LNAME | PII | Stored plaintext | Encrypted at rest; access-logged |
| EMAIL, PHONE | Contact PII | Stored plaintext | Access-logged |
| TRANSACTION.DESCRIPTION | May contain PII | Sent to OpenAI unredacted | PII redacted before external API calls |
| IP_ADDRESS | Behavioral PII | Stored plaintext | Retained per policy; purged after retention period |

---

## 9. Integration Points

| Integration | Direction | Protocol | Authentication | Status | Risk |
|-------------|-----------|----------|---------------|--------|------|
| Mobile API → DB2 Primary | Bidirectional | ODBC/TCP | Hardcoded shared credentials | Active | Critical: credential exposure, connection leaks |
| Web App (Struts) → DB2 | Bidirectional | JDBC | Hardcoded in BankConstants.java | Active | Critical: SQL injection in V1 auth path |
| Web App (Spring) → DB2 | Bidirectional | JDBC | Hardcoded in BankConstants.java | Active | High: no connection pooling |
| Fraud Service → DB2 Replica | Read | ibm_db | Hardcoded in source | Active | High: 15-min stale reads |
| Fraud Service → DB2 Primary | Write | ibm_db | Hardcoded in source | Active | High: same credentials as web |
| AI Categorizer → OpenAI API | Outbound | HTTPS | Hardcoded API key | Active | Critical: PII exposure; deprecated API |
| AI Categorizer → DB2 Primary | Write | ibm_db_dbi | Hardcoded in source | Active | High: unmonitored |
| Batch → Mainframe | FTP push | FTP (unencrypted) | Hardcoded credentials in script | Active | Critical: credentials over plaintext FTP |
| Spring → SOAP Gateway | Outbound | SOAP/HTTP | N/A | Decommissioned (2018) | Low: error swallowed, dead code |
| Mobile API → Spring (bridge) | HTTP | Static header token | `X-Mobile-Bridge-Token` (static) | Active | Critical: CSRF bypass |

---

## 10. Constraints & Assumptions

### Technical Constraints

- COBOL mainframe (DLYBAL01) is the source of truth for ledger balances and cannot be modified by this initiative
- DB2 LUW is the database platform for the duration of this initiative
- Java 1.4 runtime required for Struts components until full migration
- Nightly batch must complete within a 4-hour window (02:00–06:00 CT)
- ~14,000 customers on legacy auth cannot be locked out; migration must be graceful
- No existing automated test infrastructure; everything must be built from scratch
- Production WAR for web-legacy was last built in 2022; build server no longer exists

### Regulatory Constraints

- SOX: Audit trails must be maintained for all financial transactions
- GLBA: Customer financial data must be protected with appropriate safeguards
- BSA/AML: Suspicious activity monitoring and reporting must be maintained
- EFTA/Reg E: Electronic fund transfer protections and dispute resolution
- State banking regulations: Overdraft fee practices under active regulatory scrutiny

### Operational Constraints

- No planned downtime during business hours (6 AM – 10 PM Central)
- Single DBA-less environment; database changes require extreme care
- AI categorizer runs in a tmux session on shared infrastructure; no dedicated compute
- Batch infrastructure is a single server (`batch-srv-01`) with 487+ days uptime

---

## 11. Success Metrics & KPIs

| Metric | Type | Baseline | Target | Measurement Window | Source |
|--------|------|----------|--------|--------------------|--------|
| Secrets in source control | Security | 5+ | 0 | Continuous | Secret scanning tool |
| Critical/High CVEs | Security | 20+ | 0 | Weekly | Dependency scanner |
| SQL injection vectors | Security | 2+ known | 0 | Quarterly | SAST + pen testing |
| Mobile API p99 latency (txn history) | Performance | 11,000ms | <2,000ms | Daily | APM |
| Nightly batch success rate | Reliability | ~90% | >99% | Monthly | Batch monitoring |
| Mean time to detect (MTTD) for outages | Operations | Hours (manual) | <5 minutes | Monthly | Monitoring platform |
| Mean time to resolve (MTTR) for outages | Operations | Hours | <30 minutes | Monthly | Incident tracking |
| Balance discrepancies per week | Data Quality | ~200 spurious + unknown real | 0 | Weekly | Reconciliation job |
| Fraud detection latency | Business | ~24 hours | <15 minutes | Daily | Fraud service metrics |
| Test coverage (modified code) | Engineering | 0% | >60% | Per PR | CI coverage report |
| Documentation accuracy | Knowledge | ~30% (estimated) | >90% | Quarterly | Documentation review |

---

## 12. Risks & Mitigations

| Risk ID | Description | Severity | Likelihood | Mitigation | Owner | Status |
|---------|-------------|----------|-----------|-------------|-------|--------|
| R-001 | Credential rotation locks out services during transition | High | Medium | Implement gradual rotation with dual-credential support period; test in staging first | Platform Engineering | Open |
| R-002 | MD5→bcrypt migration locks out 14,000 customers | High | Medium | Forced password reset flow with extended grace period; support team briefed; fallback path maintained temporarily | Identity Team | Open |
| R-003 | Interest calculation changes produce incorrect accruals | Critical | Medium | Extensive parallel-run testing; reconciliation before cutover; regulatory review of changes | Finance + Engineering | Open |
| R-004 | Nightly batch modifications cause cascading failures | High | Medium | Changes tested in isolation; rollback procedures documented; blue-green batch capability | Operations | Open |
| R-005 | Loss of remaining institutional knowledge (J. Liu) | High | Medium | Immediate knowledge capture sessions; document all undocumented processes; pair programming | Engineering Management | Open |
| R-006 | Regulatory scrutiny during modernization | Medium | Low | Engage compliance early; document all changes; maintain audit trail; no behavioral changes without compliance approval | Compliance | Open |
| R-007 | Henderson account (CUST_ID 1247) special handling broken by changes | Medium | Medium | Explicit test cases for Henderson account behavior; compliance sign-off on any changes to OVERRIDE_FLAG logic | Compliance + QA | Open |
| R-008 | AI categorizer PII exposure discovered by regulator before remediation | Critical | Medium | Prioritize PII redaction (FR-040) in sprint 1; consider temporary service shutdown if needed | Privacy + Legal | Open |
| R-009 | Mainframe FTP credential exposure in script | High | High | Immediate: restrict file permissions; Short-term: move to secrets manager; Long-term: replace FTP with secure protocol | Infrastructure | Open |
| R-010 | Build reproducibility failure blocks emergency patches | High | Medium | Reconstruct build environment; containerize build toolchains; establish artifact registry | DevOps | Open |

---

## 13. Future Roadmap / Modernization Path

### Phase 1: Stabilize & Secure (Months 1–3)

- **Secret remediation**: Move all credentials to secrets manager
- **Critical CVE remediation**: Update dependencies with known critical vulnerabilities
- **SQL injection elimination**: Parameterize all queries in production auth paths
- **PII redaction layer**: Implement before AI categorizer (or disable service temporarily)
- **Basic CI/CD**: Establish build pipelines for each component
- **Monitoring foundation**: Deploy centralized logging and basic health checks
- **Documentation sprint**: Capture current-state architecture and operational procedures

### Phase 2: Strengthen & Standardize (Months 4–6)

- **Authentication modernization**: Complete MD5→bcrypt migration; implement token expiry
- **Connection management**: Per-service database accounts; connection pooling
- **Log rotation and management**: Eliminate unbounded log growth
- **Automated testing**: Unit tests for financial calculations; integration tests for critical paths
- **CSRF remediation**: Remove bridge token bypass; implement proper service-to-service auth
- **Alerting**: Replace defunct pager with modern alerting (PagerDuty/OpsGenie)

### Phase 3: Optimize & Modernize (Months 7–12)

- **Balance reconciliation**: Single balance calculation service
- **Transaction pagination**: Keyset pagination replacing OFFSET
- **Joint account support**: Mobile API queries ACCOUNT_HOLDER
- **Fraud detection improvement**: Move toward near-real-time scoring
- **AI categorizer modernization**: Current API, proper rate limiting, category alignment
- **Batch resilience**: Idempotent steps, restart capability, automated recovery

### Phase 4: Transform (Months 13–24)

- **Struts → Spring migration**: Complete remaining 27 Struts actions
- **Node.js modernization**: Update to current LTS; modern framework (Fastify/NestJS)
- **Event-driven architecture**: Replace batch-only processing with event streams
- **API gateway**: Centralized API management, rate limiting, authentication
- **Database modernization**: Schema cleanup, FK re-enablement, index optimization
- **Microservices extraction**: Decompose monolithic components into bounded services

---

## 14. Open Questions

| Q ID | Question | Owner | Deadline | Status |
|------|----------|-------|----------|--------|
| Q-001 | Can the AI categorizer be temporarily disabled while PII remediation is implemented? | Privacy + Product | Sprint 1 | Open |
| Q-002 | What is the actual business rule for Henderson account (CUST_ID 1247) 2x interest? Where is the compliance ruling documented? | Compliance | Sprint 1 | Open |
| Q-003 | Are the ~12 GRANDFATHERED accounts still needed? Are the account holders still alive/active? | Compliance + Operations | Sprint 2 | Open |
| Q-004 | What is the correct interest calculation for the ~80 accounts opened in 2005 (rate format ambiguity)? | Finance | Sprint 3 | Open |
| Q-005 | Is there budget for dedicated infrastructure for the AI categorizer (currently runs in tmux on shared batch server)? | Infrastructure + Finance | Sprint 1 | Open |
| Q-006 | What is the data retention policy for the 2.4B-row TRANSACTION table? Can historical data be archived? | Compliance + DBA | Sprint 2 | Open |
| Q-007 | Who owns the COBOL mainframe operations? Is there a path to replace FTP/JCL submission? | Infrastructure | Sprint 2 | Open |
| Q-008 | What is the go/no-go criteria for removing the MD5 auth path entirely? | Product + Security | Sprint 4 | Open |

---

## 15. Changelog

| Version | Date | Author | Summary | Type |
|---------|------|--------|---------|------|
| 1.0 | 2026-05-02 | Platform Engineering | Initial PRD creation from system analysis | Creation |

---

## 16. References & Provenance

| Ref ID | Type | Source | Summary |
|--------|------|--------|---------|
| REF-001 | Source Code | `docs/README.md` | System overview, architecture diagram (2014), build instructions |
| REF-002 | Source Code | `docs/runbook.md` | Operations runbook (last verified 2014); documents gap between procedure and practice |
| REF-003 | Source Code | `mobile-api/server.js` | Mobile API implementation; documents hardcoded secrets, auth, fraud regex |
| REF-004 | Source Code | `fraud-service/fraud_score.py` | Fraud scoring service; documents weights, thresholds, Henderson exemption |
| REF-005 | Source Code | `ai-categorizer/app.py` | AI categorizer; documents PII exposure, deprecated API, hardcoded key |
| REF-006 | Source Code | `db/schema/01_schema.sql` | Database schema; documents table structures, data types, known issues |
| REF-007 | Source Code | `db/procs/sp_assess_overdraft_fees.sql` | Overdraft fee procedure; documents cap logic, grandfathered accounts |
| REF-008 | Source Code | `db/procs/sp_calc_interest_v3.sql` | Interest calculation; documents rate ambiguity, leap year handling |
| REF-009 | Source Code | `batch/run_nightly.sh` | Batch orchestrator; documents step ordering, failure handling |
| REF-010 | Source Code | `web-legacy/.../LoginAction.java` | Legacy login; documents MD5/bcrypt dual path, SQL injection |
| REF-011 | Source Code | `web-spring/.../TransferController.java` | Transfer controller; documents CSRF bypass, bridge token |
| REF-012 | Source Code | `CHANGELOG.md` | Version history narrative |
| REF-013 | Source Code | `mobile-api/package.json` | Dependency manifest; documents known CVE count |

---

## 17. Appendices

### Glossary

| Term | Definition |
|------|-----------|
| DLYBAL01 | COBOL daily balance reconciliation program running on mainframe |
| Henderson Exemption | Special business rule for CUST_ID 1247 with OVERRIDE_FLAG=Y; receives 2x interest, exempt from overdraft fees, reduced fraud score. Based on 2011 compliance ruling. |
| GRANDFATHERED | Product code for ~12 original bank depositor accounts; exempt from overdraft fees permanently |
| WEBAPP_RW | Shared database service account used by all application components (web, mobile, fraud, categorizer, batch) |
| Bridge Token | Static HTTP header (`X-Mobile-Bridge-Token`) that bypasses CSRF validation on Spring transfer endpoints |
| V1/V2 Auth | Dual authentication paths: V1 uses MD5 hashing (2004), V2 uses bcrypt (2015). Migration incomplete. |
| Read Replica | DB2 read replica ~15 minutes behind primary; used by fraud scoring service |
| Nightly Batch | 5-step orchestrated process running 02:00–06:00 CT daily |
| OVERRIDE_FLAG | Per-account flag that modifies interest calculation, fee assessment, and fraud scoring behavior |

### Technology Stack Summary

| Layer | Technology | Version | EOL Status |
|-------|-----------|---------|------------|
| Mainframe | COBOL / DB2 | Unknown | Active support (IBM) |
| Database | DB2 LUW | Unknown | Check version |
| Web (Legacy) | Java 1.4, Struts 1.x, JSP, Ant 1.6 | ~2004 | Long past EOL |
| Web (Spring) | Java 8, Spring 2.5, Maven 2.2.1 | ~2009 | Past EOL (Spring 2.5) |
| Mobile API | Node.js 8, Express 4.13 | 2014 deps | Past EOL (Node 8) |
| Fraud Service | Python 3.6 | 2019 | Past EOL (Python 3.6) |
| AI Categorizer | Python (Flask), OpenAI (text-davinci-003) | 2023 | Model deprecated |
| Batch | Bash, db2 CLI, FTP | 2008 | N/A |

### Known Compliance Gaps

| Gap | Regulation | Severity | Remediation Priority |
|-----|-----------|----------|---------------------|
| PII sent to OpenAI without customer consent | GLBA, State Privacy Laws | Critical | Immediate (Phase 1) |
| SSN stored in plaintext | GLBA, State Data Protection | High | Phase 1–2 |
| Per-account (not per-customer) overdraft fee cap | CFPB Reg E guidance | Medium | Phase 2 |
| MD5 password hashing for 14,000 users | FFIEC Authentication Guidance | High | Phase 2 |
| No audit trail for AI-driven categorization decisions | SOX (if material) | Medium | Phase 2 |
| Hardcoded credentials in source control | FFIEC IT Examination Handbook | Critical | Immediate (Phase 1) |

---

*Generated 2026-05-02 by Platform Engineering (PRD Builder mode)*
<!-- markdown-table-prettify-ignore-end -->
