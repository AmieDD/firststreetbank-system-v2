# Security Plan: FirstStreet Savings & Loan Core Banking Platform

**Project Slug:** firststreet-core-banking  
**Entry Mode:** from-prd  
**Created:** 2026-05-02  
**Status:** Phase 4 — Security Model (STRIDE Analysis) Complete

---

## Phase 1: Scoping

### Project Overview

FirstStreet Savings & Loan is a synthetic brownfield retail banking platform simulating 25 years of organic growth. The system processes financial transactions, manages customer accounts, and must comply with SOX, GLBA, BSA/AML, EFTA/Reg E, and state banking regulations.

### Technology Stack (from PRD)

| Component | Technology | Year | Status |
|-----------|-----------|------|--------|
| Core Ledger | COBOL/DB2 Mainframe | 1998 | Production |
| Web App (Legacy) | Java 1.4/Struts 1.x/JSP/Ant | 2004 | Production |
| Web App (Spring) | Java 8/Spring 2.5/Maven | 2009 | Production |
| Mobile API | Node.js 8/Express 4.13 | 2014 | Production |
| Fraud Detection | Python 3.6 | 2019 | Production |
| AI Transaction Categorizer | Python/Flask | 2023 | Production |
| Nightly Batch | Bash | 2003/2008 | Production |
| Database | DB2 LUW | — | Production |

### Known Security Issues (PRD-Sourced)

1. Hardcoded database credentials in 6+ source files
2. JWT secrets in source control, tokens never expire
3. API keys for OpenAI committed to source
4. SQL injection in production authentication paths
5. ~14,000 users on MD5 password hashing
6. PII (SSN, names, transactions) sent to OpenAI unredacted
7. FTP (unencrypted) for mainframe batch with hardcoded creds
8. Static bridge token bypasses CSRF
9. No TLS enforcement on inter-service communication
10. OVERRIDE_FLAG enables fee exemptions without audit trail
11. No secret scanning, no CI/CD, no automated testing
12. 47 vulnerabilities (12 high, 8 critical) in mobile-api dependencies

### Integration Points

- Mobile API → DB2: Hardcoded shared credentials, connection leaks
- Web App (Struts) → DB2: SQL injection in V1 auth path
- AI Categorizer → OpenAI: PII exposure, deprecated API, hardcoded key
- Batch → Mainframe: Plaintext FTP with hardcoded credentials
- Mobile API → Spring bridge: Static token CSRF bypass

### Compliance Requirements

- SOX (Sarbanes-Oxley)
- GLBA (Gramm-Leach-Bliley Act)
- BSA/AML (Bank Secrecy Act / Anti-Money Laundering)
- EFTA/Reg E (Electronic Fund Transfer Act)
- State banking regulations on overdraft fees

---

## Phase 1: Scoping Questions — Complete

| # | Question | Answer |
|---|----------|--------|
| 1 | Deployment Model | Azure (cloud). All components run on Azure infrastructure. |
| 2 | Network Boundaries | Public-facing web/API tier with internal backend. DMZ for web-legacy, web-spring, mobile-api. Internal zone for DB2, batch services, fraud-service, ai-categorizer. |
| 3 | Authentication & Identity Provider | Custom authentication — MD5 hashes (USER_LOGIN) and bcrypt (USER_LOGIN_V2) stored in DB2. No external IdP. JWT for mobile. No MFA. |
| 4 | Stakeholders & Ownership | Unknown — using "partial" autonomy tier for backlog. |
| 5 | Backlog Target | GitHub Issues |

### AI Component Detection

**RAI Flag: ENABLED** — The AI Transaction Categorizer (`ai-categorizer/app.py`) sends unredacted PII (customer names, SSNs, account numbers, transaction details) to OpenAI's API. A dedicated RAI assessment is recommended after security planning completes.

- **AI Components Detected:** OpenAI LLM integration, transaction categorization, PII processing
- **RAI Scope:** Full
- **RAI Tier:** Standard

---

## Phase 2: Operational Bucket Analysis

**Status:** In Progress

Components are classified into seven operational buckets. Governance & Security (GS) is a cross-cutting overlay applied to all buckets.

### Bucket 1: Identity & Authentication

| Finding | Severity | Evidence |
|---------|----------|----------|
| SQL injection in V1 authentication path | **Critical** | [LoginAction.java](web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L103-L106): String concatenation builds SQL query with user-supplied `username` and `md5` hash directly. |
| MD5 password hashing for ~14,000 users | **Critical** | [LoginAction.java](web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L43): V1 path uses MD5, migration to bcrypt incomplete since 2016. |
| JWT tokens never expire | **High** | [server.js](mobile-api/server.js#L78-L83): `requireAuth` verifies signature but tokens have no `exp` claim. Device unenrollment does not revoke tokens. |
| Hardcoded JWT secret in source control | **Critical** | [server.js](mobile-api/server.js#L44): `JWT_SECRET = 'fs-mobile-2014-derek-was-here'` — static, predictable, allows token forgery. |
| No MFA on any authentication path | **High** | [server.js](mobile-api/server.js#L134-L139): Device auto-enrolls on first login. No MFA challenge. Stolen credentials = full access. |
| Admin console has no authentication | **Critical** | [AdminConsoleServlet.java](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L24-L29): Auth relies on IP allowlist on load balancer. Failover LB-2 does NOT enforce it. Publicly reachable during maintenance. |
| Shared admin credentials, never rotated | **High** | [AdminConsoleServlet.java](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L38): `branch-admin / b4Ranch01!` — shared since 2014, no individual accounts. |
| AuthFilter does not cover /admin/* or /api/* | **High** | [AuthFilter.java](web-legacy/src/main/java/com/firststreet/web/AuthFilter.java#L20-L22): Critical admin and API paths excluded from filter mapping. |
| AuthFilter bypass via file extension | **Medium** | [AuthFilter.java](web-legacy/src/main/java/com/firststreet/web/AuthFilter.java#L50-L53): Any URI ending in `.css`, `.js`, `.gif`, etc. bypasses auth — including `/admin/secret.css`. |
| No IDOR protection on account access | **High** | [AuthFilter.java](web-legacy/src/main/java/com/firststreet/web/AuthFilter.java#L30-L32): Filter checks session existence but NOT whether the requested resource belongs to the authenticated user. |
| Static mobile bridge token bypasses CSRF | **High** | [TransferController.java](web-spring/src/main/java/com/firststreet/spring/TransferController.java#L77-L82): `X-Mobile-Bridge-Token` header bypasses CSRF check. Token is static and committed to source. |
| SQL injection in mobile V1 login fallback | **Critical** | [server.js](mobile-api/server.js#L119-L123): String concatenation `"WHERE USERNAME = '" + username + "'"` in V1 fallback. |

### Bucket 2: Data Protection

| Finding | Severity | Evidence |
|---------|----------|----------|
| PII sent to OpenAI unredacted | **Critical** | [app.py](ai-categorizer/app.py#L6-L7): Transaction descriptions containing customer names, account numbers, SSNs transmitted to third-party LLM. Compliance not informed. |
| Hardcoded OpenAI API key in source | **Critical** | [app.py](ai-categorizer/app.py#L55): `OPENAI_API_KEY = "sk-proj-Xx7K..."` — committed, rotated once, still in plaintext. |
| Hardcoded DB credentials across 6+ files | **Critical** | [BankConstants.java](web-legacy/src/main/java/com/firststreet/web/BankConstants.java#L24-L26): `DB_PASSWORD = "Spring2019!"`. Same credentials in [server.js](mobile-api/server.js#L48-L50), [accounts.js](mobile-api/routes/accounts.js#L31-L33), [app.py](ai-categorizer/app.py#L59-L62), [fraud_score.py](fraud-service/fraud_score.py#L49-L57), [run_nightly.sh](batch/run_nightly.sh#L65). |
| Single shared DB credential for all services | **High** | All components use `WEBAPP_RW / Spring2019!` — no service-level isolation, no least-privilege. |
| SSN stored in multiple formats without encryption | **High** | [01_schema.sql](db/schema/01_schema.sql#L20): `SSN VARCHAR(11)` — plaintext, sometimes formatted, sometimes not. No column-level encryption. |
| No data-at-rest encryption specified | **Medium** | Database schema shows no column-level encryption for PII columns (SSN, TIN, DOB, account numbers). |
| FTP transfers plaintext credentials | **Critical** | [run_nightly.sh](batch/run_nightly.sh#L46-L50): `user batchsubmit B4tch_Submit_2011` — credentials in plaintext FTP session to mainframe. |
| Admin console exposes full customer records | **High** | [AdminConsoleServlet.java](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L123): `SELECT * FROM CUSTOMER_MASTER` — dumps all PII including SSN, without masking. |
| Arbitrary SQL execution via admin console | **Critical** | [AdminConsoleServlet.java](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L143-L150): `runQuery` executes user-supplied SQL. SELECT-prefix check trivially bypassed with leading whitespace or comments. |

### Bucket 3: Network Security

| Finding | Severity | Evidence |
|---------|----------|----------|
| No TLS enforcement on inter-service communication | **High** | Multiple services connect to DB2 via `jdbc:db2://` and `PROTOCOL=TCPIP` — no SSL/TLS configured in connection strings. |
| Plaintext FTP to mainframe | **Critical** | [run_nightly.sh](batch/run_nightly.sh#L44-L50): JCL submission via unencrypted FTP with inline credentials. |
| Internal DB hostname exposed in source | **Medium** | [BankConstants.java](web-legacy/src/main/java/com/firststreet/web/BankConstants.java#L23): `corebank-prd-01.firststreet.local` — internal infrastructure naming committed to repo. |
| Mobile API directly queries database | **High** | [server.js](mobile-api/server.js#L9-L12): Public-facing API tier connects directly to production DB — no API gateway, no network segmentation between presentation and data tiers. |
| AI categorizer runs on same box as batch | **Medium** | [run_nightly.sh](batch/run_nightly.sh#L96-L98): Flask service running on `localhost:5001` on the batch server — no container isolation, no network segmentation. |
| Admin console accessible on failover LB | **High** | [AdminConsoleServlet.java](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L24-L27): IP allowlist only enforced on primary LB-1, not failover LB-2. |

### Bucket 4: Application Security

| Finding | Severity | Evidence |
|---------|----------|----------|
| SQL injection in AdminConsoleServlet | **Critical** | [AdminConsoleServlet.java](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L123-L136): `dumpCustomer`, `dumpAccount` use string concatenation. `runQuery` executes arbitrary SQL with trivial bypass of SELECT check. |
| SQL injection in V1 login (web) | **Critical** | [LoginAction.java](web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L103-L106): `"WHERE USERNAME = '" + username + "'"` |
| SQL injection in V1 login (mobile) | **Critical** | [server.js](mobile-api/server.js#L119-L123): Same pattern in Node.js — `"WHERE USERNAME = '" + username + "'"` |
| SQL injection in admin password reset | **High** | [AdminConsoleServlet.java](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L165-L169): `resetPassword` uses string concat for UPDATE. |
| SQL injection in admin override flip | **High** | [AdminConsoleServlet.java](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L176-L178): `flipOverride` uses string concat for UPDATE. |
| Reflected XSS in transfer error | **Medium** | [TransferController.java](web-spring/src/main/java/com/firststreet/spring/TransferController.java#L92): `amountStr` reflected in error view without encoding. |
| 47 vulnerabilities in mobile-api dependencies | **High** | 12 high, 8 critical CVEs in outdated npm packages (Node.js 8, Express 4.13, lodash, moment). |
| Deprecated OpenAI API and model | **Medium** | [app.py](ai-categorizer/app.py#L93-L94): Uses `text-davinci-003` (deprecated) via `openai.Completion.create` (deprecated API). |
| Thread-unsafe date formatters | **Low** | [Utils.java](web-legacy/src/main/java/com/firststreet/web/Utils.java#L52-L56): Static `SimpleDateFormat` instances shared across threads — data corruption in concurrent use. |
| No input validation on password | **Medium** | [LoginAction.java](web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L57): Password length/complexity not checked. |
| OVERRIDE_FLAG bypasses financial controls | **High** | [TransferController.java](web-spring/src/main/java/com/firststreet/spring/TransferController.java#L155-L159): `OVERRIDE_FLAG = 'Y'` skips balance check AND fraud check on transfers. ~340 accounts affected. No audit trail. |

### Bucket 5: Infrastructure & DevOps

| Finding | Severity | Evidence |
|---------|----------|----------|
| No CI/CD pipeline | **High** | No build automation, no automated testing infrastructure, no deployment pipeline. Ant build for web-legacy. |
| No secret scanning | **Critical** | Secrets committed across 6+ files with no pre-commit hooks or CI scanning to prevent credential exposure. |
| No automated testing | **Medium** | Single mocha test exists ([accounts.js](mobile-api/routes/accounts.js#L15-L22)) but tests dead code. No integration or security tests. |
| AI categorizer running in unmanaged tmux session | **High** | [run_nightly.sh](batch/run_nightly.sh#L96): Flask service runs in tmux as departed intern's user (`jbao`). 487 days uptime. No process management. |
| Batch failure notifications go to defunct mailbox | **High** | [run_nightly.sh](batch/run_nightly.sh#L119-L120): Alerts email `mike@firststreet` — employee departed August 2022. Email bounces unmonitored. |
| System Python used without virtualenv | **Medium** | [run_nightly.sh](batch/run_nightly.sh#L82): Python 3.6 system interpreter, no venv. Package conflicts possible. |
| Log file grows unbounded (240GB) | **Medium** | [server.js](mobile-api/server.js#L65-L67): No log rotation configured. Production log at 240GB. |
| Batch script continues on failure | **Medium** | [run_nightly.sh](batch/run_nightly.sh#L26): `set -u` but no `set -e`. Failed steps (interest accrual, fraud scoring) do not halt batch. |

### Bucket 6: Operations & Governance

| Finding | Severity | Evidence |
|---------|----------|----------|
| No audit trail for admin actions | **Critical** | [AdminConsoleServlet.java](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L56): Self-documented: "Audit log: none." Password resets, override flag changes, arbitrary queries — all unlogged. SOX violation. |
| OVERRIDE_FLAG exempts fees without audit | **High** | [sp_assess_overdraft_fees.sql](db/procs/sp_assess_overdraft_fees.sql#L80-L83): `OVERRIDE_FLAG = 'Y'` skips overdraft fees. Admin can flip this without logging. |
| Fraud scoring 24h+ behind real-time | **High** | [fraud_score.py](fraud-service/fraud_score.py#L25-L28): Reads from 15-min-stale replica + overnight batch = scores lag 24h+. Model weights not tuned since 2019. |
| Interest calculation off-by-one-cent | **Medium** | [sp_calc_interest_v3.sql](db/procs/sp_calc_interest_v3.sql#L28-L30): ~0.3% error rate. Manual reconciliation monthly. |
| Overdraft fee timing error | **Medium** | [sp_assess_overdraft_fees.sql](db/procs/sp_assess_overdraft_fees.sql#L14-L16): Charges on posting date not clearing date. Requires manual reversals. |
| No incident response contacts | **High** | [run_nightly.sh](batch/run_nightly.sh#L119): On-call DBA left 2022. No current escalation path. |
| No change management process | **High** | Multiple comments reference JIRAs open 5-9 years (INFOSEC-401, INFOSEC-201, INFOSEC-2015-04). No evidence of security review gating. |
| Compliance not informed of AI/PII exposure | **Critical** | [app.py](ai-categorizer/app.py#L6-L7): "Compliance has not been told this exists." Potential GLBA violation. |

### Bucket 7: Messaging & Integration

| Finding | Severity | Evidence |
|---------|----------|----------|
| Plaintext FTP credential submission | **Critical** | [run_nightly.sh](batch/run_nightly.sh#L46-L50): Mainframe JCL submitted via unencrypted FTP with hardcoded password. |
| Mobile bridge token bypasses CSRF | **High** | [TransferController.java](web-spring/src/main/java/com/firststreet/spring/TransferController.java#L77-L82): Static `MOBILE_BRIDGE_TOKEN` in [server.js](mobile-api/server.js#L53) — any possessor can bypass CSRF for financial transfers. |
| Duplicated fraud detection logic diverges | **Medium** | [TransferController.java](web-spring/src/main/java/com/firststreet/spring/TransferController.java#L163) vs [fraud_score.py](fraud-service/fraud_score.py): Two independent implementations with different thresholds and rules. |
| Duplicated fraud memo regex in 2 locations | **Low** | [server.js](mobile-api/server.js#L56-L57) and [fraud_score.py](fraud-service/fraud_score.py#L88-L93): Copy-pasted regex, updated independently. |
| SOAP service call silently fails | **Medium** | [TransferController.java](web-spring/src/main/java/com/firststreet/spring/TransferController.java#L44-L46): Decommissioned 2018 SOAP service. Error swallowed, returns "OK". |

---

### Cross-Cutting: Governance & Security (GS) Overlay

| Concern | Affected Buckets | Notes |
|---------|-----------------|-------|
| No secret management | All | Credentials hardcoded in source across every component. No vault, no rotation. |
| No centralized logging/monitoring | All | No SIEM, no alerting. Logs unrotated, unmonitored. |
| No security testing (SAST/DAST/pen test) | All | Zero evidence of security scanning in development or deployment. |
| Regulatory non-compliance risk | Identity, Data, Operations | SOX (no audit trail), GLBA (PII to third party), BSA/AML (fraud scoring lag). |
| No vulnerability management | Infrastructure, Application | 47 known npm CVEs. No patching cadence. Dependencies 8-10 years old. |
| Single shared credential model | Identity, Data, Infrastructure | One DB account (`WEBAPP_RW`) for all services — no least privilege. |

---

## Summary: Critical Findings by Count

| Severity | Count |
|----------|-------|
| Critical | 16 |
| High | 20 |
| Medium | 12 |
| Low | 2 |
| **Total** | **50** |

---

## Phase 2 Status: ✅ Complete

All seven operational buckets analyzed. Ready to advance to Phase 3 (Standards Mapping).

---

## Phase 3: Standards Mapping

**Status:** ✅ Complete  
**Standards Applied:** OWASP Top 10 (2025), OWASP Top 10 for LLM Applications (2025), NIST SP 800-53 rev5, NIST AI RMF 1.0, CIS Controls v8 (delegated)  
**Regulatory Gap Analysis:** SOX, GLBA, BSA/AML, EFTA/Reg E

> **Note on CIS Controls v8:** Per security planning protocol, CIS Critical Security Controls require Researcher Subagent delegation due to license terms. CIS mappings below reference control area names. Full control-level mapping requires `runSubagent` or `task` tool enablement for runtime lookup.

---

### 3.1 Identity & Authentication

**Applicable Standards:**

| Finding | OWASP 2025 | NIST 800-53 | OWASP LLM | Regulatory |
|---------|-----------|-------------|-----------|-----------|
| SQL injection in V1 auth path | **A03** Injection | **IA-5** Authenticator Mgmt, **SI-10** Info Input Validation | — | SOX (auth bypass → financial data) |
| MD5 password hashing (~14K users) | **A02** Cryptographic Failures | **IA-5(1)** Password-Based Auth, **SC-13** Cryptographic Protection | — | GLBA (inadequate safeguards) |
| JWT tokens never expire | **A07** Auth Failures | **AC-12** Session Termination, **IA-5** Authenticator Mgmt | — | EFTA/Reg E (persistent access risk) |
| Hardcoded JWT secret | **A02** Cryptographic Failures | **SC-12** Crypto Key Mgmt, **IA-5** Authenticator Mgmt | — | GLBA (key management failure) |
| No MFA | **A07** Auth Failures | **IA-2(1)** MFA for Privileged, **IA-2(2)** MFA for Non-Privileged | — | SOX (insufficient access controls) |
| Admin console no authentication | **A01** Broken Access Control | **AC-3** Access Enforcement, **AC-6** Least Privilege | — | SOX (uncontrolled admin access) |
| Shared admin credentials | **A07** Auth Failures | **AC-2** Account Mgmt, **IA-2** Identification/Auth | — | SOX (no individual accountability) |
| AuthFilter excludes /admin/* | **A01** Broken Access Control | **AC-3** Access Enforcement | — | SOX (broken access enforcement) |
| AuthFilter file extension bypass | **A01** Broken Access Control | **AC-3** Access Enforcement, **SI-10** Input Validation | — | — |
| No IDOR protection | **A01** Broken Access Control | **AC-3** Access Enforcement, **AC-4** Info Flow Enforcement | — | GLBA (unauthorized data access) |
| Static bridge token bypasses CSRF | **A01** Broken Access Control | **AC-3** Access Enforcement, **SC-23** Session Authenticity | — | EFTA/Reg E (transfer integrity) |
| SQL injection in mobile V1 fallback | **A03** Injection | **SI-10** Input Validation, **IA-5** Authenticator Mgmt | — | SOX, GLBA |

**Gap Analysis:** This bucket has zero controls in place for MFA (IA-2(1/2)), session management (AC-12), account management (AC-2), or cryptographic protection (SC-13). Every NIST High Priority control family is violated. The authentication architecture fails A01, A02, A03, and A07 simultaneously — a compound failure across four of the top seven OWASP categories.

**CIS Controls v8 (delegated):** CIS 5 (Account Management), CIS 6 (Access Control Management), CIS 16 (Application Software Security). Full mapping requires Researcher Subagent delegation.

---

### 3.2 Data Protection

**Applicable Standards:**

| Finding | OWASP 2025 | NIST 800-53 | OWASP LLM | Regulatory |
|---------|-----------|-------------|-----------|-----------|
| PII sent to OpenAI unredacted | **A02** Cryptographic Failures, **A04** Insecure Design | **SC-7** Boundary Protection, **MP-6** Media Sanitization, **SI-12** Info Management | **LLM06** Sensitive Info Disclosure | **GLBA** (Safeguards Rule violation) |
| Hardcoded OpenAI API key | **A02** Cryptographic Failures | **SC-12** Crypto Key Mgmt, **SC-28** Protection of Info at Rest | **LLM05** Supply Chain | GLBA (key management) |
| Hardcoded DB credentials (6+ files) | **A02** Cryptographic Failures, **A05** Security Misconfiguration | **SC-12** Crypto Key Mgmt, **IA-5** Authenticator Mgmt | — | SOX, GLBA (credential exposure) |
| Single shared DB credential | **A01** Broken Access Control | **AC-6** Least Privilege, **AC-2** Account Mgmt | — | SOX (no separation of duties) |
| SSN stored plaintext | **A02** Cryptographic Failures | **SC-28** Protection at Rest, **MP-4** Media Storage | — | **GLBA** (Safeguards Rule), state privacy laws |
| No data-at-rest encryption | **A02** Cryptographic Failures | **SC-28** Protection at Rest | — | GLBA (inadequate safeguards) |
| FTP with plaintext credentials | **A02** Cryptographic Failures | **SC-8** Transmission Confidentiality, **SC-12** Key Mgmt | — | GLBA, SOX |
| Admin console dumps full PII | **A01** Broken Access Control | **AC-3** Access Enforcement, **MP-6** Media Sanitization | — | GLBA (unauthorized PII access) |
| Arbitrary SQL via admin console | **A03** Injection | **SI-10** Input Validation, **AC-6** Least Privilege | — | SOX (uncontrolled data access) |

**Gap Analysis:** Data protection is the most severely deficient bucket. There is no encryption at rest (SC-28 absent), no key management (SC-12 absent), no data classification, and no boundary protection (SC-7) preventing PII egress to third parties. The GLBA Safeguards Rule requires financial institutions to protect customer NPI — this system violates that requirement in at least six distinct ways. The AI categorizer's unredacted PII transmission to OpenAI is a reportable GLBA incident if customer data is real.

**CIS Controls v8 (delegated):** CIS 3 (Data Protection), CIS 6 (Access Control Management). Full mapping requires Researcher Subagent delegation.

---

### 3.3 Network Security

**Applicable Standards:**

| Finding | OWASP 2025 | NIST 800-53 | Regulatory |
|---------|-----------|-------------|-----------|
| No TLS on inter-service comms | **A02** Cryptographic Failures | **SC-8** Transmission Confidentiality, **SC-23** Session Authenticity | GLBA (in-transit protection) |
| Plaintext FTP to mainframe | **A02** Cryptographic Failures | **SC-8** Transmission Confidentiality, **SC-12** Crypto Key Mgmt | GLBA, SOX |
| Internal DB hostname in source | **A05** Security Misconfiguration | **CM-7** Least Functionality, **SC-7** Boundary Protection | — |
| Mobile API direct DB access | **A04** Insecure Design, **A05** Security Misconfiguration | **SC-7** Boundary Protection, **AC-4** Info Flow Enforcement | GLBA (network segmentation) |
| AI categorizer on shared infra | **A05** Security Misconfiguration | **SC-7** Boundary Protection, **CM-2** Baseline Configuration | — |
| Admin console on failover LB | **A01** Broken Access Control, **A05** Security Misconfiguration | **AC-3** Access Enforcement, **SC-7** Boundary Protection | SOX (admin access control) |

**Gap Analysis:** No network segmentation exists between tiers (SC-7 completely absent). The public-facing mobile API connects directly to the production database with no intermediary. All inter-service communication is unencrypted (SC-8 absent). There is no WAF, no IDS/IPS, and no network monitoring. The architecture fails the fundamental defense-in-depth principle.

**CIS Controls v8 (delegated):** CIS 9 (Email and Web Browser Protections), CIS 12 (Network Infrastructure Management), CIS 13 (Network Monitoring and Defense). Full mapping requires Researcher Subagent delegation.

---

### 3.4 Application Security

**Applicable Standards:**

| Finding | OWASP 2025 | NIST 800-53 | Regulatory |
|---------|-----------|-------------|-----------|
| SQL injection — AdminConsoleServlet | **A03** Injection | **SI-10** Input Validation, **SA-11** Developer Testing | SOX (financial data integrity) |
| SQL injection — LoginAction V1 | **A03** Injection | **SI-10** Input Validation | SOX, GLBA |
| SQL injection — Mobile V1 login | **A03** Injection | **SI-10** Input Validation | SOX, GLBA |
| SQL injection — admin password reset | **A03** Injection | **SI-10** Input Validation | SOX |
| SQL injection — admin override flip | **A03** Injection | **SI-10** Input Validation | SOX (financial control bypass) |
| Reflected XSS in transfer error | **A03** Injection | **SI-10** Input Validation | — |
| 47 CVEs in mobile-api deps | **A06** Vulnerable Components | **SI-2** Flaw Remediation, **SA-22** Unsupported Components | SOX (IT general controls) |
| Deprecated OpenAI API/model | **A06** Vulnerable Components | **SA-22** Unsupported Components | — |
| Thread-unsafe date formatters | **A04** Insecure Design | **SI-16** Memory Protection | — |
| No input validation on password | **A07** Auth Failures | **IA-5(1)** Password-Based Auth | — |
| OVERRIDE_FLAG bypasses controls | **A01** Broken Access Control, **A04** Insecure Design | **AC-3** Access Enforcement, **AC-6** Least Privilege, **AU-2** Event Logging | **SOX** (material weakness: financial control bypass with no audit trail) |

**Gap Analysis:** SQL injection (A03) appears in five distinct locations — this is a systemic failure of input validation (SI-10). The application has no SAST/DAST tooling (SA-11 absent), no dependency scanning (SI-2/SA-22 absent), and no security review gates. The OVERRIDE_FLAG is a potential SOX material weakness: it bypasses both balance verification and fraud detection with zero audit trail. 47 known CVEs in production dependencies represent an unmanaged vulnerability backlog.

**CIS Controls v8 (delegated):** CIS 7 (Continuous Vulnerability Management), CIS 16 (Application Software Security). Full mapping requires Researcher Subagent delegation.

---

### 3.5 Infrastructure & DevOps

**Applicable Standards:**

| Finding | OWASP 2025 | NIST 800-53 | Regulatory |
|---------|-----------|-------------|-----------|
| No CI/CD pipeline | **A08** Software/Data Integrity | **SA-10** Developer Config Mgmt, **CM-3** Configuration Change Control | SOX (IT general controls) |
| No secret scanning | **A05** Security Misconfiguration | **SA-11** Developer Testing, **RA-5** Vulnerability Monitoring | GLBA (credential protection) |
| No automated testing | **A08** Software/Data Integrity | **SA-11** Developer Testing | SOX (change control) |
| AI categorizer in unmanaged tmux | **A05** Security Misconfiguration | **CM-2** Baseline Configuration, **CM-7** Least Functionality | — |
| Batch alerts to defunct mailbox | **A09** Logging/Monitoring Failures | **IR-6** Incident Reporting, **SI-4** System Monitoring | SOX (monitoring controls) |
| System Python without virtualenv | **A06** Vulnerable Components | **CM-2** Baseline Configuration, **SA-22** Unsupported Components | — |
| 240GB unrotated log file | **A09** Logging/Monitoring Failures | **AU-4** Audit Log Storage, **AU-5** Response to Audit Processing Failures | SOX (log management) |
| Batch continues on failure | **A04** Insecure Design | **SI-17** Fail-Safe Procedures, **CP-10** System Recovery | BSA/AML (batch integrity) |

**Gap Analysis:** The complete absence of CI/CD (SA-10, CM-3) means there are zero automated gates between code changes and production. No secret scanning (RA-5), no vulnerability scanning, no SAST/DAST — the development lifecycle has no security touchpoints. A08 (Software/Data Integrity) is a total failure: any developer can push untested, unreviewed code directly to production. For a financial institution subject to SOX, this represents a systemic IT general controls deficiency.

**CIS Controls v8 (delegated):** CIS 2 (Inventory and Control of Software Assets), CIS 4 (Secure Configuration), CIS 7 (Continuous Vulnerability Management). Full mapping requires Researcher Subagent delegation.

---

### 3.6 Operations & Governance

**Applicable Standards:**

| Finding | OWASP 2025 | NIST 800-53 | Regulatory |
|---------|-----------|-------------|-----------|
| No audit trail for admin actions | **A09** Logging/Monitoring Failures | **AU-2** Event Logging, **AU-3** Content of Audit Records, **AU-12** Audit Record Generation | **SOX** (material weakness) |
| OVERRIDE_FLAG no audit | **A01** Broken Access Control, **A09** Logging/Monitoring | **AU-2** Event Logging, **AC-6** Least Privilege | **SOX** (material weakness) |
| Fraud scoring 24h+ behind | **A04** Insecure Design | **SI-4** System Monitoring, **RA-3** Risk Assessment | **BSA/AML** (suspicious activity monitoring) |
| Interest calc off-by-one-cent | **A04** Insecure Design | **SI-6** Security and Privacy Function Verification | **SOX** (financial accuracy) |
| Overdraft fee timing error | **A04** Insecure Design | **SI-6** Verification | **EFTA/Reg E** (consumer protection) |
| No incident response contacts | **A09** Logging/Monitoring Failures | **IR-1** IR Policy, **IR-2** IR Training, **IR-5** IR Monitoring | SOX, BSA/AML |
| No change management process | **A04** Insecure Design | **CM-3** Config Change Control, **CM-4** Impact Analysis | SOX (IT general controls) |
| Compliance not informed of AI/PII | **A04** Insecure Design | **PM-9** Risk Mgmt Strategy, **PL-4** Rules of Behavior | **GLBA** (Safeguards Rule), potential breach notification |

**Gap Analysis:** This bucket represents the most severe governance failures. The complete absence of audit logging (AU-2, AU-3, AU-12) for financial operations that include fee exemptions, password resets, and arbitrary SQL execution constitutes a probable SOX material weakness. Incident response capability (IR-1 through IR-5) is nonexistent — no contacts, no procedures, no monitoring. Change management (CM-3/CM-4) is absent. The 24-hour fraud scoring lag directly undermines BSA/AML suspicious activity reporting requirements.

**CIS Controls v8 (delegated):** CIS 8 (Audit Log Management), CIS 17 (Incident Response Management). Full mapping requires Researcher Subagent delegation.

---

### 3.7 Messaging & Integration

**Applicable Standards:**

| Finding | OWASP 2025 | NIST 800-53 | Regulatory |
|---------|-----------|-------------|-----------|
| FTP credential submission (plaintext) | **A02** Cryptographic Failures | **SC-8** Transmission Confidentiality, **IA-5** Authenticator Mgmt | GLBA, SOX |
| Static bridge token bypasses CSRF | **A01** Broken Access Control | **AC-3** Access Enforcement, **SC-23** Session Authenticity | **EFTA/Reg E** (transfer authorization) |
| Divergent fraud detection logic | **A04** Insecure Design | **SI-6** Verification, **CM-3** Change Control | BSA/AML (inconsistent monitoring) |
| Duplicated fraud memo regex | **A04** Insecure Design | **CM-3** Change Control | — |
| SOAP service silently fails | **A04** Insecure Design | **SI-17** Fail-Safe Procedures, **SI-11** Error Handling | — |

**Gap Analysis:** The static bridge token (A01) allows any holder to initiate financial transfers bypassing CSRF protection — a direct EFTA/Reg E concern for transfer authorization integrity. Divergent fraud detection implementations with different thresholds create BSA/AML coverage gaps. The silently failing SOAP service (SI-17) means errors in a decommissioned integration are being swallowed, potentially masking data integrity issues.

**CIS Controls v8 (delegated):** CIS 9 (Email and Web Browser Protections), CIS 13 (Network Monitoring and Defense). Full mapping requires Researcher Subagent delegation.

---

### 3.8 AI/ML Components (RAI-Enabled)

**Applicable Standards:**

| Finding | OWASP LLM 2025 | NIST AI RMF 1.0 | NIST 800-53 | Regulatory |
|---------|----------------|-----------------|-------------|-----------|
| PII sent to OpenAI unredacted | **LLM06** Sensitive Info Disclosure | **MP-4** (risk of data exposure), **MS-2.5** (privacy evaluation) | SC-7, SI-12 | **GLBA** (NPI to third party) |
| No prompt input sanitization | **LLM01** Prompt Injection | **MS-2.6** (security evaluation) | SI-10 | — |
| No output validation from LLM | **LLM02** Insecure Output Handling | **MS-2.6** (security evaluation) | SI-10 | — |
| No human oversight of categorization | **LLM08** Excessive Agency | **GV-1** (governance policies), **MN-4** (escalation) | AC-6 | SOX (automated financial decisions) |
| Categorization accuracy unverified | **LLM09** Overreliance | **MS-2** (system evaluation), **MN-3** (monitoring) | SI-6 | BSA/AML (category accuracy for SAR) |
| Deprecated model (text-davinci-003) | **LLM05** Supply Chain | **MS-1** (risk metrics) | SA-22 | — |
| OpenAI API key hardcoded | **LLM05** Supply Chain | **GV-1** (governance) | SC-12 | GLBA (key management) |
| No AI governance or compliance review | **LLM08** Excessive Agency | **GV-1** (policies), **GV-3** (workforce), **MP-5** (impact) | PM-9 | **GLBA** (Safeguards Rule) |

**Gap Analysis:** The AI categorizer violates six of the OWASP LLM Top 10 categories. There is zero AI governance (NIST AI RMF GV-1 absent), no privacy evaluation (MS-2.5 absent), no security evaluation (MS-2.6 absent), and no monitoring of AI system behavior (MN-3 absent). The transmission of unredacted PII (including SSNs) to a third-party LLM without compliance review is the single most urgent GLBA concern in the entire system.

---

### 3.9 Compliance Gap Matrix

This matrix maps finding categories to banking regulatory requirements. **Bold** entries indicate probable violations requiring immediate remediation or disclosure.

| Regulation | Requirement | Violated By | Severity |
|-----------|-------------|-------------|----------|
| **SOX** | Internal controls over financial reporting | OVERRIDE_FLAG bypasses balance/fraud checks without audit trail | **Material Weakness** |
| **SOX** | Audit trail for financial transactions | No audit logging for admin actions (password resets, overrides, arbitrary SQL) | **Material Weakness** |
| **SOX** | IT General Controls (ITGC) | No CI/CD, no change management, no security testing, no access controls on admin | **Significant Deficiency** |
| **SOX** | Accuracy of financial calculations | Interest off-by-one-cent (0.3% error), overdraft fee timing error | **Deficiency** |
| **SOX** | Separation of duties | Shared admin credentials, single DB account for all services | **Significant Deficiency** |
| | | | |
| **GLBA** | Safeguards Rule — protect customer NPI | PII (SSN, names, account numbers) sent unredacted to OpenAI | **Probable Violation** |
| **GLBA** | Safeguards Rule — encryption | SSN stored plaintext, no encryption at rest, no TLS between services | **Probable Violation** |
| **GLBA** | Safeguards Rule — access controls | Admin console unauthenticated, shared credentials, no MFA | **Probable Violation** |
| **GLBA** | Safeguards Rule — key management | Hardcoded credentials in 6+ source files, API keys in source, no rotation | **Probable Violation** |
| **GLBA** | Risk assessment program | No documented security assessment, no vulnerability management | **Probable Violation** |
| | | | |
| **BSA/AML** | Suspicious Activity Monitoring | Fraud scoring 24h+ behind real-time transactions | **Probable Gap** |
| **BSA/AML** | Consistent monitoring controls | Divergent fraud detection logic between Spring and Python services | **Deficiency** |
| **BSA/AML** | Transaction categorization accuracy | AI categorizer accuracy unverified, deprecated model, no human oversight | **Deficiency** |
| **BSA/AML** | Record retention and reporting | No centralized logging, 240GB unrotated log, no SIEM | **Probable Gap** |
| | | | |
| **EFTA/Reg E** | Transfer authorization | Static bridge token allows CSRF bypass on financial transfers | **Probable Violation** |
| **EFTA/Reg E** | Consumer liability limits | OVERRIDE_FLAG bypasses balance checks; no dispute resolution audit trail | **Deficiency** |
| **EFTA/Reg E** | Overdraft fee accuracy | Charges on posting date not clearing date; requires manual reversals | **Deficiency** |
| **EFTA/Reg E** | Error resolution procedures | No incident response procedures; alert contacts defunct | **Deficiency** |

---

### 3.10 OWASP Coverage Heat Map

This shows which OWASP Top 10 (2025) categories are violated per bucket. **X** = violations present.

| OWASP Category | Identity | Data | Network | App | Infra | Ops | Messaging | AI/ML |
|---------------|----------|------|---------|-----|-------|-----|-----------|-------|
| A01 Broken Access Control | **X** | **X** | **X** | **X** | | | **X** | |
| A02 Cryptographic Failures | **X** | **X** | **X** | | | | **X** | |
| A03 Injection | **X** | **X** | | **X** | | | | |
| A04 Insecure Design | | **X** | | **X** | **X** | **X** | **X** | |
| A05 Security Misconfiguration | | **X** | **X** | | **X** | | | |
| A06 Vulnerable Components | | | | **X** | **X** | | | |
| A07 Auth Failures | **X** | | | **X** | | | | |
| A08 Software/Data Integrity | | | | | **X** | | | |
| A09 Logging/Monitoring Failures | | | | | **X** | **X** | | |
| A10 SSRF | | | | | | | | |

**Coverage:** 9 of 10 OWASP categories violated. Only A10 (SSRF) has no direct findings, though the AI categorizer's server-side calls to OpenAI represent a latent A10 surface if URL parameters become user-controllable.

---

### 3.11 NIST 800-53 Control Family Gap Summary

| Priority | Family | Status | Key Gaps |
|----------|--------|--------|----------|
| High | AC (Access Control) | **FAILED** | No least privilege, no account management, broken access enforcement |
| High | AU (Audit) | **FAILED** | No audit logging, no audit review, no retention policy |
| High | IA (Identification/Auth) | **FAILED** | MD5 hashing, no MFA, hardcoded credentials, no credential rotation |
| High | SC (System/Comms Protection) | **FAILED** | No encryption at rest or in transit, no key management, no boundary protection |
| High | SI (System/Info Integrity) | **FAILED** | No input validation, no patching, no integrity monitoring |
| Medium | AT (Awareness/Training) | **UNKNOWN** | No evidence of security training program |
| Medium | CA (Assessment/Monitoring) | **FAILED** | No security assessments, no continuous monitoring |
| Medium | CM (Configuration Mgmt) | **FAILED** | No baselines, no change control, no software inventory |
| Medium | CP (Contingency Planning) | **FAILED** | No backup verification, no recovery procedures documented |
| Medium | IR (Incident Response) | **FAILED** | No IR plan, no contacts, no procedures |
| Medium | MA (Maintenance) | **FAILED** | 487+ days without patching on batch server |
| Medium | MP (Media Protection) | **FAILED** | No media sanitization, PII in unprotected logs |
| Medium | RA (Risk Assessment) | **FAILED** | No documented risk assessments, no vulnerability scanning |
| Medium | SA (System Acquisition) | **FAILED** | No secure SDLC, no dependency governance, no third-party assessment |
| Lower | PL (Planning) | **FAILED** | No security plan (until this assessment) |
| Lower | PM (Program Mgmt) | **FAILED** | No enterprise security program |

**Result:** All 16 assessed NIST 800-53 control families are in FAILED state. This represents a systemic absence of security controls rather than isolated gaps.

---

### 3.12 WAF/CAF Findings

**Status:** Requires Researcher Subagent delegation.

Microsoft Well-Architected Framework (WAF) and Cloud Adoption Framework (CAF) mappings require runtime lookup via Researcher Subagent (`runSubagent` or `task` tool). These tools are not currently enabled. Key WAF pillars that require assessment:

- **Security Pillar:** Identity, network, data, application, and operational security controls
- **Reliability Pillar:** Disaster recovery, backup, and failover (all absent)
- **Operational Excellence Pillar:** CI/CD, monitoring, and incident response (all absent)
- **CAF Security Baseline:** Azure-specific security controls for deployed infrastructure

> Enable `runSubagent` or `task` tool to complete WAF/CAF alignment assessment.

---

## Phase 3 Status: ✅ Complete

Standards mapping complete across all seven operational buckets plus AI/ML components. Key findings:

- **9 of 10** OWASP Top 10 (2025) categories violated across the system
- **6 of 10** OWASP LLM Top 10 categories violated by the AI categorizer
- **All 16** assessed NIST 800-53 control families in FAILED state
- **4 of 4** NIST AI RMF core functions have gaps (Govern, Map, Measure, Manage)
- **2 probable SOX material weaknesses** identified (audit trail, OVERRIDE_FLAG)
- **5 probable GLBA Safeguards Rule violations** identified
- **2 probable BSA/AML gaps** identified
- **1 probable EFTA/Reg E violation** identified (transfer authorization)

Ready to advance to Phase 4 (Security Model / STRIDE Analysis).

---

## Phase 4: Security Model — STRIDE Analysis

**Status:** ✅ Complete
**Methodology:** STRIDE per operational bucket with ML STRIDE extensions for AI/ML components
**Risk Matrix:** Likelihood (H/M/L) × Impact (H/M/L) → Critical / High / Medium / Low
**Total Threats Identified:** 69

---

### 4.0 Data Flow Diagram

```mermaid
graph TB
    subgraph "Trust Boundary: Internet (Untrusted)"
        Browser["Web Browser"]
        MobileApp["Mobile App"]
    end

    subgraph "Trust Boundary: DMZ (Semi-Trusted)"
        WebStruts["Web App<br/>Struts 1.x / Java 1.4"]
        WebSpring["Web App<br/>Spring 2.5 / Java 8"]
        MobileAPI["Mobile API<br/>Node.js 8 / Express"]
    end

    subgraph "Trust Boundary: Internal Network (Trusted)"
        subgraph "Batch Server (487+ days unpatched)"
            BatchOrch["Batch Orchestrator<br/>Bash / cron"]
            AICat["AI Categorizer<br/>Flask / tmux (jbao)"]
        end
        FraudSvc["Fraud Service<br/>Python 3.6"]
        AdminConsole["Admin Console<br/>Servlet (NO AUTH)"]
    end

    subgraph "Trust Boundary: Data Tier"
        DB2Primary["DB2 Primary<br/>(WEBAPP_RW)"]
        DB2Replica["DB2 Replica<br/>(15-min stale)"]
    end

    subgraph "Trust Boundary: Mainframe (Legacy)"
        COBOL["COBOL Ledger<br/>DLYBAL01"]
    end

    subgraph "Trust Boundary: External SaaS"
        OpenAI["OpenAI API<br/>text-davinci-003"]
    end

    %% Browser flows
    Browser -- "HTTPS (assumed)" --> WebStruts
    Browser -- "HTTPS (assumed)" --> WebSpring
    Browser -- "HTTPS (assumed)" --> AdminConsole

    %% Mobile flows
    MobileApp -- "HTTPS + JWT<br/>(no expiry)" --> MobileAPI

    %% DMZ to internal
    WebStruts -- "JDBC (no TLS)<br/>SQL concat" --> DB2Primary
    WebSpring -- "JDBC (no TLS)" --> DB2Primary
    MobileAPI -- "ODBC (no TLS)<br/>SQL concat (V1)" --> DB2Primary
    MobileAPI -- "HTTP + static token<br/>(CSRF bypass)" --> WebSpring

    %% Internal flows
    BatchOrch -- "FTP (plaintext creds)" --> COBOL
    BatchOrch -- "Stored procs" --> DB2Primary
    BatchOrch -- "HTTP localhost" --> FraudSvc
    BatchOrch -- "HTTP localhost" --> AICat
    FraudSvc -- "ODBC (no TLS)" --> DB2Replica
    FraudSvc -- "ODBC (no TLS)" --> DB2Primary
    AICat -- "HTTPS<br/>(hardcoded API key,<br/>unredacted PII)" --> OpenAI
    AICat -- "ODBC (no TLS)" --> DB2Primary
    AdminConsole -- "JDBC (no TLS)<br/>arbitrary SQL" --> DB2Primary

    %% Threat annotations
    style AdminConsole fill:#ff4444,color:#fff
    style AICat fill:#ff8800,color:#fff
    style COBOL fill:#ff8800,color:#fff
    style OpenAI fill:#ff4444,color:#fff
```

**Legend:**
- 🔴 Red = Critical threat surface (no authentication or PII leakage)
- 🟠 Orange = High threat surface (legacy/unmanaged components)
- Dashed connections = unencrypted channels
- All DB2 connections use shared credential `WEBAPP_RW / Spring2019!`

**Trust Boundary Violations:**
1. **DMZ → Data Tier:** No TLS, no parameterized queries, shared credentials
2. **Internal → External SaaS:** Unredacted PII crosses boundary to OpenAI
3. **Internal → Mainframe:** Plaintext FTP with hardcoded credentials
4. **Internet → Internal:** Admin console reachable without authentication on failover LB
5. **DMZ → DMZ:** Static bridge token allows mobile API to bypass CSRF on Spring

---

### 4.1 Identity & Authentication (IAM)

**STRIDE Priority Order:** Spoofing → Elevation of Privilege → Repudiation

| ID | STRIDE | Description | Component | Likelihood | Impact | Risk | Mitigation | Standards |
|----|--------|-------------|-----------|------------|--------|------|------------|-----------|
| T-IAM-001 | Spoofing | SQL injection bypasses V1 web authentication — attacker crafts `' OR 1=1 --` to authenticate as any user | LoginAction.java | High | High | **Critical** | Parameterized queries, remove V1 auth path | OWASP A03, NIST SI-10, IA-5 |
| T-IAM-002 | Spoofing | SQL injection bypasses V1 mobile authentication — same string concatenation pattern in Node.js fallback | server.js | High | High | **Critical** | Parameterized queries, remove V1 fallback | OWASP A03, NIST SI-10, IA-5 |
| T-IAM-003 | Spoofing | MD5 password hash cracking — ~14K user hashes crackable in minutes with commodity hardware; rainbow tables available | LoginAction.java | High | High | **Critical** | Migrate all users to bcrypt/Argon2, force password reset | OWASP A02, NIST IA-5(1), SC-13 |
| T-IAM-004 | Spoofing | JWT token forgery — hardcoded secret `fs-mobile-2014-derek-was-here` allows attacker to mint valid tokens for any user | server.js | High | High | **Critical** | Rotate to random secret in vault, add `exp` claim, implement token revocation | OWASP A02, NIST SC-12, IA-5 |
| T-IAM-005 | Spoofing | Admin console accessible without authentication — IP allowlist only on LB-1, failover LB-2 has no restriction | AdminConsoleServlet.java | High | High | **Critical** | Implement strong authentication, remove IP-only reliance, add MFA | OWASP A01, NIST AC-3, AC-6 |
| T-IAM-006 | Spoofing | Shared admin credentials never rotated — `branch-admin / b4Ranch01!` shared since 2014, no individual accountability | AdminConsoleServlet.java | High | Medium | **High** | Individual admin accounts with MFA, credential rotation policy | OWASP A07, NIST AC-2, IA-2 |
| T-IAM-007 | Elevation of Privilege | AuthFilter excludes /admin/* and /api/* — critical paths receive no session validation | AuthFilter.java | High | High | **Critical** | Extend AuthFilter to cover all paths, implement default-deny | OWASP A01, NIST AC-3 |
| T-IAM-008 | Elevation of Privilege | AuthFilter bypass via file extension — any URI ending in .css/.js/.gif bypasses auth including `/admin/secret.css` | AuthFilter.java | Medium | Medium | **Medium** | Validate full path before extension check, use allowlist for static resources | OWASP A01, NIST AC-3, SI-10 |
| T-IAM-009 | Elevation of Privilege | IDOR — authenticated user can access any account by changing account ID in request; no ownership verification | AuthFilter.java | High | High | **Critical** | Implement resource-level authorization checks, bind sessions to account scope | OWASP A01, NIST AC-3, AC-4 |
| T-IAM-010 | Spoofing | No MFA on any path — credential stuffing/phishing yields full account access with no second factor challenge | server.js | High | Medium | **High** | Implement MFA for all users, adaptive auth for high-risk transactions | OWASP A07, NIST IA-2(1), IA-2(2) |
| T-IAM-011 | Repudiation | No audit logging for admin authentication or actions — password resets, override changes, and arbitrary SQL queries unlogged | AdminConsoleServlet.java | High | High | **Critical** | Implement comprehensive admin audit logging with tamper-proof storage | OWASP A09, NIST AU-2, AU-3, AU-12 |
| T-IAM-012 | Elevation of Privilege | Static bridge token enables CSRF bypass — any holder of `MOBILE_BRIDGE_TOKEN` can initiate financial transfers bypassing CSRF protection | TransferController.java | High | High | **Critical** | Replace static token with per-request HMAC, implement mutual TLS for service-to-service | OWASP A01, NIST AC-3, SC-23 |
| T-IAM-013 | Spoofing | JWT tokens never expire — stolen tokens grant permanent access; device unenrollment does not revoke tokens | server.js | Medium | High | **High** | Add `exp` claim (15-60 min), implement refresh token rotation, server-side revocation list | OWASP A07, NIST AC-12, IA-5 |

**Bucket Summary:** 13 threats — 9 Critical, 3 High, 1 Medium. Identity is the most compromised bucket. Every authentication mechanism has at least one bypass. The combination of SQL injection auth bypass + no MFA + hardcoded JWT secret means an attacker can gain persistent, unfettered access to any account including admin.

---

### 4.2 Data Protection (DAT)

**STRIDE Priority Order:** Information Disclosure → Tampering → Repudiation

| ID | STRIDE | Description | Component | Likelihood | Impact | Risk | Mitigation | Standards |
|----|--------|-------------|-----------|------------|--------|------|------------|-----------|
| T-DAT-001 | Info Disclosure | PII (SSN, names, account numbers, transaction details) sent unredacted to OpenAI — third-party LLM receives customer NPI in violation of GLBA | app.py | High | High | **Critical** | Implement PII redaction pipeline before LLM calls, data classification, DLP controls | OWASP A02, LLM06, NIST SC-7, SI-12 |
| T-DAT-002 | Info Disclosure | OpenAI API key hardcoded in source — `sk-proj-Xx7K...` committed to repo, enables unauthorized API usage and billing | app.py | High | High | **Critical** | Move to Azure Key Vault, rotate immediately, add secret scanning pre-commit hooks | OWASP A02, LLM05, NIST SC-12, SC-28 |
| T-DAT-003 | Info Disclosure | Database credentials hardcoded in 6+ source files — `WEBAPP_RW / Spring2019!` in Java, Node.js, Python, and Bash | Multiple | High | High | **Critical** | Migrate all credentials to Azure Key Vault, implement managed identity where possible | OWASP A02, A05, NIST SC-12, IA-5 |
| T-DAT-004 | Info Disclosure | SSN stored as plaintext VARCHAR(11) — no column-level encryption, no tokenization, no masking | 01_schema.sql | High | High | **Critical** | Implement column-level encryption or tokenization for SSN/TIN, apply data masking for non-privileged access | OWASP A02, NIST SC-28, MP-4 |
| T-DAT-005 | Info Disclosure | No encryption at rest for PII columns — DOB, account numbers, transaction data all stored in cleartext | DB2 | Medium | High | **High** | Enable TDE or column-level encryption, implement key management lifecycle | OWASP A02, NIST SC-28 |
| T-DAT-006 | Info Disclosure | FTP credentials transmitted in plaintext — `batchsubmit / B4tch_Submit_2011` visible to any network observer | run_nightly.sh | High | High | **Critical** | Replace FTP with SFTP/SCP, move credentials to vault, implement certificate-based auth | OWASP A02, NIST SC-8, SC-12 |
| T-DAT-007 | Tampering | Arbitrary SQL execution via admin console — `runQuery` action executes user-supplied SQL with trivially bypassed SELECT check | AdminConsoleServlet.java | High | High | **Critical** | Remove arbitrary SQL capability, implement read-only parameterized reports, role-based access | OWASP A03, NIST SI-10, AC-6 |
| T-DAT-008 | Tampering | Single shared DB credential allows unrestricted write access — all services use `WEBAPP_RW` with full read/write, no least privilege | Multiple | High | High | **Critical** | Create per-service DB accounts with minimal required permissions, implement connection pooling with separate creds | OWASP A01, NIST AC-6, AC-2 |
| T-DAT-009 | Info Disclosure | Admin console dumps full customer records without masking — `SELECT * FROM CUSTOMER_MASTER` returns SSN, DOB, all PII | AdminConsoleServlet.java | High | High | **Critical** | Implement data masking, column-level access controls, remove `SELECT *` patterns | OWASP A01, NIST AC-3, MP-6 |
| T-DAT-010 | Repudiation | No data access audit trail — queries against customer data (including bulk exports) are not logged; no forensic capability | DB2 | High | High | **Critical** | Implement database activity monitoring (DAM), log all data access, integrate with SIEM | OWASP A09, NIST AU-2, AU-3, AU-12 |

**Bucket Summary:** 10 threats — 9 Critical, 1 High. Data protection is in total failure. There are zero encryption controls (at rest or in transit), zero data access logging, and active PII exfiltration to a third-party LLM. The shared credential model means any compromised service grants full database access.

---

### 4.3 Network Security (NET)

**STRIDE Priority Order:** Information Disclosure → Tampering → Denial of Service

| ID | STRIDE | Description | Component | Likelihood | Impact | Risk | Mitigation | Standards |
|----|--------|-------------|-----------|------------|--------|------|------------|-----------|
| T-NET-001 | Info Disclosure | No TLS on inter-service communication — JDBC/ODBC connections transmit credentials and financial data in cleartext between all tiers | Multiple | High | High | **Critical** | Enable TLS on all DB connections, enforce TLS 1.2+ minimum, implement certificate management | OWASP A02, NIST SC-8, SC-23 |
| T-NET-002 | Info Disclosure | Plaintext FTP to mainframe — JCL submission and batch data transferred unencrypted with inline credentials | run_nightly.sh | High | High | **Critical** | Replace FTP with SFTP or MQ-based secure file transfer, implement certificate auth | OWASP A02, NIST SC-8, SC-12 |
| T-NET-003 | Info Disclosure | Internal infrastructure hostname exposed in source — `corebank-prd-01.firststreet.local` aids attacker reconnaissance | BankConstants.java | Low | Medium | **Low** | Move connection strings to configuration/vault, scrub hostnames from source | OWASP A05, NIST CM-7, SC-7 |
| T-NET-004 | Tampering | No network segmentation — public-facing mobile API connects directly to production DB with no intermediary gateway or firewall | server.js → DB2 | High | High | **Critical** | Implement network segmentation (NSGs/VNets), deploy API gateway, restrict DB access to backend tier only | OWASP A04, A05, NIST SC-7, AC-4 |
| T-NET-005 | Denial of Service | No WAF or DDoS protection on public-facing services — web apps and mobile API exposed without rate limiting or traffic filtering | Web/API tier | Medium | High | **High** | Deploy Azure WAF, implement rate limiting, enable DDoS Protection Standard | OWASP A05, NIST SC-7, SC-5 |
| T-NET-006 | Spoofing | Admin console reachable on failover LB without IP restriction — LB-2 does not enforce allowlist, making admin publicly accessible during failover | AdminConsoleServlet.java | High | High | **Critical** | Implement application-level authentication (not network-only), apply IP restrictions on both LBs, move admin to private VNet | OWASP A01, A05, NIST AC-3, SC-7 |
| T-NET-007 | Tampering | AI categorizer runs on same host as batch with no container isolation — compromised AI service can access batch credentials and mainframe FTP | run_nightly.sh / app.py | Medium | Medium | **Medium** | Containerize services with separate network namespaces, implement least-privilege networking | OWASP A05, NIST SC-7, CM-2 |

**Bucket Summary:** 7 threats — 4 Critical, 1 High, 1 Medium, 1 Low. The network architecture has no defense-in-depth. A single compromised DMZ service grants direct database access. All inter-service communication is unencrypted.

---

### 4.4 Application Security (APP)

**STRIDE Priority Order:** Tampering → Information Disclosure → Elevation of Privilege

| ID | STRIDE | Description | Component | Likelihood | Impact | Risk | Mitigation | Standards |
|----|--------|-------------|-----------|------------|--------|------|------------|-----------|
| T-APP-001 | Tampering | SQL injection in AdminConsoleServlet — 3 vectors: `dumpCustomer` (string concat), `dumpAccount` (string concat), `runQuery` (arbitrary SQL with trivial bypass) | AdminConsoleServlet.java | High | High | **Critical** | Convert all queries to parameterized statements, remove `runQuery` capability entirely | OWASP A03, NIST SI-10, SA-11 |
| T-APP-002 | Tampering | SQL injection in V1 web login — `"WHERE USERNAME = '" + username + "'"` enables authentication bypass and data exfiltration | LoginAction.java | High | High | **Critical** | Convert to parameterized queries, deprecate V1 login path | OWASP A03, NIST SI-10 |
| T-APP-003 | Tampering | SQL injection in V1 mobile login — identical pattern in Node.js `"WHERE USERNAME = '" + username + "'"` | server.js | High | High | **Critical** | Convert to parameterized queries, deprecate V1 fallback | OWASP A03, NIST SI-10 |
| T-APP-004 | Tampering | SQL injection in admin password reset — `resetPassword` uses string concatenation for UPDATE statement | AdminConsoleServlet.java | High | Medium | **High** | Parameterized queries, require re-authentication for password resets | OWASP A03, NIST SI-10 |
| T-APP-005 | Tampering | SQL injection in admin override flip — `flipOverride` uses string concat for UPDATE on OVERRIDE_FLAG, enabling fee manipulation | AdminConsoleServlet.java | High | High | **Critical** | Parameterized queries, implement approval workflow for override changes | OWASP A03, NIST SI-10, AC-6 |
| T-APP-006 | Info Disclosure | Reflected XSS in transfer error — `amountStr` reflected in error view without output encoding | TransferController.java | Medium | Medium | **Medium** | Implement output encoding (OWASP Encoder), enable Content-Security-Policy headers | OWASP A03, NIST SI-10 |
| T-APP-007 | Tampering | 47 CVEs in mobile-api dependencies — 8 critical, 12 high severity in Express 4.13, lodash, moment, and other outdated npm packages | package.json | High | High | **Critical** | Update Node.js to LTS, update all dependencies, implement automated dependency scanning (Dependabot/Snyk) | OWASP A06, NIST SI-2, SA-22 |
| T-APP-008 | Elevation of Privilege | OVERRIDE_FLAG bypasses balance verification AND fraud detection — ~340 accounts with flag set, no audit trail, no approval workflow | TransferController.java | High | High | **Critical** | Remove flag or implement dual-approval workflow with audit logging, reconcile all 340 accounts | OWASP A01, A04, NIST AC-3, AC-6, AU-2 |
| T-APP-009 | Denial of Service | Thread-unsafe static SimpleDateFormat — concurrent thread access causes data corruption in date formatting under load | Utils.java | Low | Medium | **Low** | Use DateTimeFormatter (thread-safe) or ThreadLocal wrapper | OWASP A04, NIST SI-16 |
| T-APP-010 | Spoofing | No password complexity validation — passwords accepted without length/complexity requirements, enabling weak credential attacks | LoginAction.java | Medium | Medium | **Medium** | Implement NIST 800-63B password policy (min 8 chars, breached password check, no complexity rules) | OWASP A07, NIST IA-5(1) |

**Bucket Summary:** 10 threats — 6 Critical, 1 High, 2 Medium, 1 Low. SQL injection is systemic (5 distinct vectors). The OVERRIDE_FLAG is a SOX material weakness — it bypasses financial controls on ~340 accounts with zero audit trail.

---

### 4.5 Infrastructure & DevOps (INF)

**STRIDE Priority Order:** Tampering → Denial of Service → Elevation of Privilege

| ID | STRIDE | Description | Component | Likelihood | Impact | Risk | Mitigation | Standards |
|----|--------|-------------|-----------|------------|--------|------|------------|-----------|
| T-INF-001 | Tampering | No CI/CD pipeline — code changes go directly to production without build, test, review, or security gates | Multiple | High | High | **Critical** | Implement CI/CD with branch protection, required reviews, SAST/DAST gates, and automated deployment | OWASP A08, NIST SA-10, CM-3 |
| T-INF-002 | Info Disclosure | No secret scanning — credentials committed across 6+ files with no pre-commit hooks, no CI scanning, no alerting | Multiple | High | High | **Critical** | Enable GitHub secret scanning, add pre-commit hooks (gitleaks/trufflehog), rotate all exposed secrets | OWASP A05, NIST SA-11, RA-5 |
| T-INF-003 | Elevation of Privilege | AI categorizer running as departed intern's user (jbao) in unmanaged tmux session — 487 days uptime, no process management | run_nightly.sh / app.py | High | High | **Critical** | Containerize with managed identity, implement proper process management (systemd/k8s), disable stale user account | OWASP A05, NIST CM-2, CM-7 |
| T-INF-004 | Denial of Service | 240GB unrotated log file — disk space exhaustion will cause mobile API outage when volume fills | server.js | Medium | High | **High** | Implement log rotation (logrotate), centralize logs to Azure Monitor, set disk space alerts | OWASP A09, NIST AU-4, AU-5 |
| T-INF-005 | Tampering | No automated testing or security gates — no unit tests (functional mocha test is dead code), no SAST/DAST, no pen testing | Multiple | High | Medium | **High** | Implement test suite, integrate SAST (CodeQL/Semgrep), schedule DAST scans, annual pen test | OWASP A08, NIST SA-11 |
| T-INF-006 | Denial of Service | Batch continues on failure — no `set -e`, failed interest accrual or fraud scoring does not halt batch; downstream processes run on corrupted data | run_nightly.sh | Medium | High | **High** | Add `set -e`, implement step-level error handling with halt-on-critical-failure, alert on batch failures | OWASP A04, NIST SI-17, CP-10 |
| T-INF-007 | Elevation of Privilege | System Python without virtualenv — package conflicts or supply chain attack on system packages affects all Python services | run_nightly.sh | Low | Medium | **Low** | Use virtual environments or containerization, pin dependency versions, use private PyPI mirror | OWASP A06, NIST CM-2, SA-22 |
| T-INF-008 | Denial of Service | Batch server 487+ days without patching — accumulation of unpatched kernel and OS vulnerabilities, known exploit availability increases over time | Batch server | High | High | **Critical** | Implement patching cadence (monthly), use Azure Update Manager, schedule maintenance windows | OWASP A06, NIST SI-2, MA-2 |

**Bucket Summary:** 8 threats — 4 Critical, 3 High, 1 Low. The complete absence of CI/CD, testing, and patching means the development and deployment lifecycle has zero security controls. The 487-day unpatched server is a ticking clock for remote exploitation.

---

### 4.6 Operations & Governance (OPS)

**STRIDE Priority Order:** Repudiation → Tampering → Information Disclosure

| ID | STRIDE | Description | Component | Likelihood | Impact | Risk | Mitigation | Standards |
|----|--------|-------------|-----------|------------|--------|------|------------|-----------|
| T-OPS-001 | Repudiation | No audit trail for admin actions — password resets, override flag changes, arbitrary SQL, bulk PII exports all unlogged; SOX material weakness | AdminConsoleServlet.java | High | High | **Critical** | Implement admin action audit logging with tamper-proof storage, integrate with SIEM, establish retention policy per SOX | OWASP A09, NIST AU-2, AU-3, AU-12 |
| T-OPS-002 | Repudiation | OVERRIDE_FLAG changes unlogged — fee exemptions on ~340 accounts with no record of who set the flag or when; SOX material weakness | sp_assess_overdraft_fees.sql | High | High | **Critical** | Add audit trigger on OVERRIDE_FLAG changes, implement approval workflow, reconcile all existing overrides | OWASP A01, A09, NIST AU-2, AC-6 |
| T-OPS-003 | Info Disclosure | Fraud scoring 24h+ behind real-time — reads from 15-min stale replica + overnight batch = suspicious transactions not flagged for 24h+ | fraud_score.py | High | High | **Critical** | Implement near-real-time fraud scoring (event-driven or streaming), reduce replica lag, upgrade model weights | BSA/AML, NIST SI-4, RA-3 |
| T-OPS-004 | Tampering | Interest calculation off-by-one-cent — 0.3% error rate causes financial inaccuracy requiring monthly manual reconciliation | sp_calc_interest_v3.sql | Medium | Medium | **Medium** | Fix rounding logic (ROUND HALF EVEN per GAAP), implement automated reconciliation checks | NIST SI-6, SOX |
| T-OPS-005 | Denial of Service | No incident response contacts or procedures — on-call DBA left 2022, alert emails bounce, no escalation path exists | run_nightly.sh | High | High | **Critical** | Establish IR plan, assign on-call rotation, configure working alert channels (PagerDuty/OpsGenie), conduct tabletop exercises | NIST IR-1, IR-2, IR-5 |
| T-OPS-006 | Tampering | No change management process — JIRAs open 5-9 years (INFOSEC-401, INFOSEC-201), no evidence of security review gating deployments | Multiple | High | Medium | **High** | Implement change advisory board (CAB), require security review for changes to auth/financial/data components | NIST CM-3, CM-4, SOX ITGC |
| T-OPS-007 | Repudiation | Compliance not informed of AI/PII exposure — "Compliance has not been told this exists" per source comments; potential GLBA violation unreported | app.py | High | High | **Critical** | Immediate compliance notification, GLBA incident assessment, implement AI governance review process | NIST PM-9, PL-4, GLBA Safeguards Rule |
| T-OPS-008 | Tampering | Overdraft fee timing error — charges on posting date instead of clearing date, causing incorrect customer charges requiring manual reversals | sp_assess_overdraft_fees.sql | Medium | Medium | **Medium** | Fix timing logic to use clearing date, implement automated fee reversal for affected accounts | NIST SI-6, EFTA/Reg E |

**Bucket Summary:** 8 threats — 5 Critical, 1 High, 2 Medium. Operations has the highest concentration of regulatory violations. Two probable SOX material weaknesses (T-OPS-001, T-OPS-002), one BSA/AML gap (T-OPS-003), and one unreported GLBA incident (T-OPS-007).

---

### 4.7 Messaging & Integration (MSG)

**STRIDE Priority Order:** Spoofing → Tampering → Repudiation

| ID | STRIDE | Description | Component | Likelihood | Impact | Risk | Mitigation | Standards |
|----|--------|-------------|-----------|------------|--------|------|------------|-----------|
| T-MSG-001 | Info Disclosure | Plaintext FTP credential submission — mainframe login credentials `batchsubmit / B4tch_Submit_2011` sent in cleartext, capturable by network observer | run_nightly.sh | High | High | **Critical** | Replace FTP with SFTP/SCP, use certificate-based auth, move credentials to vault | OWASP A02, NIST SC-8, IA-5 |
| T-MSG-002 | Spoofing | Static bridge token allows CSRF bypass on financial transfers — any holder of `MOBILE_BRIDGE_TOKEN` can initiate transfers without CSRF validation | TransferController.java / server.js | High | High | **Critical** | Replace with per-request signed tokens (HMAC), implement mutual TLS for service-to-service, add transaction signing | OWASP A01, NIST AC-3, SC-23, EFTA/Reg E |
| T-MSG-003 | Tampering | Divergent fraud detection logic — Spring and Python services implement different rules and thresholds, creating gaps in coverage | TransferController.java / fraud_score.py | Medium | High | **High** | Consolidate fraud detection into single service, implement shared rule engine, version control rules | BSA/AML, NIST SI-6, CM-3 |
| T-MSG-004 | Denial of Service | SOAP service silently fails — decommissioned 2018 service returns errors that are swallowed; error returns "OK" masking potential data integrity issues | TransferController.java | Medium | Medium | **Medium** | Remove dead SOAP integration, implement circuit breaker pattern, log all integration failures | OWASP A04, NIST SI-17, SI-11 |
| T-MSG-005 | Repudiation | No logging of inter-service communication failures — integration errors between batch, fraud, AI categorizer, and mainframe are not recorded | Multiple | Medium | High | **High** | Implement structured logging for all service calls, centralize in SIEM, set alerting on failure patterns | OWASP A09, NIST AU-2, SI-4 |

**Bucket Summary:** 5 threats — 2 Critical, 2 High, 1 Medium. The static bridge token (T-MSG-002) is the highest-risk messaging threat — it directly undermines EFTA/Reg E transfer authorization requirements. Divergent fraud logic (T-MSG-003) creates BSA/AML coverage gaps.

---

### 4.8 AI/ML Components (AIML) — ML STRIDE Extensions

**STRIDE Priority Order:** Tampering → Information Disclosure → Elevation of Privilege
**ML STRIDE Matrix Applied:** Inference Endpoint model per security-model instructions

| ID | STRIDE | Description | Component | Likelihood | Impact | Risk | Mitigation | Standards |
|----|--------|-------------|-----------|------------|--------|------|------------|-----------|
| T-AIML-001 | Info Disclosure | PII leakage to third-party LLM — customer SSN, names, account numbers, transaction details sent unredacted to OpenAI; risk of training data memorization and cross-tenant leakage | app.py → OpenAI | High | High | **Critical** | Implement PII redaction/tokenization pipeline before LLM calls, use Azure OpenAI with data boundary guarantees, add DLP egress controls | LLM06, NIST AI RMF MS-2.5, SC-7, GLBA |
| T-AIML-002 | Tampering | No prompt input sanitization — transaction descriptions passed directly into LLM prompt; adversarial transaction descriptions could manipulate categorization output | app.py | High | High | **Critical** | Implement prompt input validation, sanitize user-controllable content, add output guardrails, use structured prompts with system/user separation | LLM01, NIST AI RMF MS-2.6, SI-10 |
| T-AIML-003 | Tampering | No output validation from LLM — categorization results written directly to DB2 without schema validation or sanity checks; malformed output corrupts financial data | app.py | High | Medium | **High** | Validate LLM output against category schema, implement retry/fallback logic, log anomalous outputs | LLM02, NIST AI RMF MS-2.6, SI-10 |
| T-AIML-004 | Elevation of Privilege | Prompt injection could bypass categorization logic — crafted transaction descriptions could instruct LLM to miscategorize, potentially masking fraudulent transactions | app.py | Medium | High | **High** | Implement content safety filters, separate system instructions from user content, add categorization confidence thresholds | LLM01, LLM08, NIST AI RMF GV-1 |
| T-AIML-005 | Repudiation | No logging of AI decisions or model version tracking — categorization results not attributable to specific model version, prompt template, or input; no audit trail for AI-driven financial decisions | app.py | High | High | **Critical** | Log all LLM inputs, outputs, model version, latency, and confidence scores; implement model registry; establish AI decision audit trail | LLM09, NIST AI RMF MN-3, AU-2 |
| T-AIML-006 | Denial of Service | No rate limiting on OpenAI API calls — unbounded transaction volume could exhaust API quota or generate excessive billing; no circuit breaker on API failures | app.py | Medium | High | **High** | Implement rate limiting, circuit breaker pattern, API budget alerts, queue-based processing with backpressure | LLM05, NIST AI RMF MS-1, SC-5 |
| T-AIML-007 | Spoofing | Deprecated model produces unreliable outputs — `text-davinci-003` is deprecated; model behavior may change or degrade without notice; outputs may not reflect current model capabilities | app.py | Medium | Medium | **Medium** | Migrate to supported model (GPT-4o), implement model performance monitoring, establish model upgrade lifecycle | LLM05, NIST AI RMF MS-2, SA-22 |
| T-AIML-008 | Info Disclosure | API key exposure enables unauthorized model access — hardcoded `sk-proj-Xx7K...` allows attacker to make arbitrary API calls, exfiltrate billing data, and potentially access fine-tuned model details | app.py | High | High | **Critical** | Rotate API key immediately, migrate to Azure Key Vault, use managed identity with Azure OpenAI, implement API key rotation policy | LLM05, NIST SC-12, AI RMF GV-1 |

**Bucket Summary:** 8 threats — 4 Critical, 3 High, 1 Medium. The AI categorizer has zero security controls — no input sanitization, no output validation, no logging, no rate limiting, and active PII leakage. T-AIML-001 (PII to OpenAI) and T-AIML-002 (prompt injection) are the highest priority because they represent both a GLBA violation and a financial data integrity risk.

---

### 4.9 Threat Summary

#### STRIDE Distribution

| STRIDE Category | Count | % of Total |
|----------------|-------|------------|
| Tampering | 18 | 26.1% |
| Information Disclosure | 17 | 24.6% |
| Spoofing | 11 | 15.9% |
| Elevation of Privilege | 10 | 14.5% |
| Repudiation | 7 | 10.1% |
| Denial of Service | 6 | 8.7% |
| **Total** | **69** | **100%** |

#### Risk Distribution

| Severity | Count | % of Total |
|----------|-------|------------|
| Critical | 43 | 62.3% |
| High | 17 | 24.6% |
| Medium | 7 | 10.1% |
| Low | 2 | 2.9% |
| **Total** | **69** | **100%** |

#### Top 10 Highest-Risk Threats

| Rank | ID | Bucket | STRIDE | Description | Risk | Regulatory |
|------|-----|--------|--------|-------------|------|------------|
| 1 | T-IAM-001 | Identity | Spoofing | SQL injection bypasses V1 web authentication | **Critical** | SOX, GLBA |
| 2 | T-DAT-001 | Data | Info Disclosure | PII (SSN) sent unredacted to OpenAI | **Critical** | **GLBA violation** |
| 3 | T-OPS-001 | Operations | Repudiation | No audit trail for admin actions | **Critical** | **SOX material weakness** |
| 4 | T-OPS-002 | Operations | Repudiation | OVERRIDE_FLAG changes unlogged | **Critical** | **SOX material weakness** |
| 5 | T-APP-008 | Application | EoP | OVERRIDE_FLAG bypasses balance + fraud checks | **Critical** | **SOX material weakness** |
| 6 | T-IAM-005 | Identity | Spoofing | Admin console has no authentication | **Critical** | SOX |
| 7 | T-AIML-002 | AI/ML | Tampering | No prompt input sanitization (prompt injection) | **Critical** | BSA/AML risk |
| 8 | T-DAT-007 | Data | Tampering | Arbitrary SQL execution via admin console | **Critical** | SOX, GLBA |
| 9 | T-NET-004 | Network | Tampering | No network segmentation — API direct to DB | **Critical** | GLBA |
| 10 | T-OPS-003 | Operations | Info Disclosure | Fraud scoring 24h+ behind real-time | **Critical** | **BSA/AML gap** |

#### Threats by Bucket

| Bucket | Critical | High | Medium | Low | Total |
|--------|----------|------|--------|-----|-------|
| Identity & Auth (IAM) | 9 | 3 | 1 | 0 | 13 |
| Data Protection (DAT) | 9 | 1 | 0 | 0 | 10 |
| Application Security (APP) | 6 | 1 | 2 | 1 | 10 |
| Operations & Governance (OPS) | 5 | 1 | 2 | 0 | 8 |
| Infrastructure & DevOps (INF) | 4 | 3 | 0 | 1 | 8 |
| AI/ML Components (AIML) | 4 | 3 | 1 | 0 | 8 |
| Network Security (NET) | 4 | 1 | 1 | 1 | 7 |
| Messaging & Integration (MSG) | 2 | 2 | 1 | 0 | 5 |
| **Total** | **43** | **15** | **8** | **3** | **69** |

#### Coverage Gaps

No STRIDE categories were left unassessed across buckets. All six STRIDE categories have identified threats. The lowest-coverage category is Denial of Service (6 threats / 8.7%), which reflects the assessment focus on confidentiality and integrity over availability — appropriate for a financial system where data breach and fraud are higher regulatory risks than downtime.

#### Regulatory Threat Summary

| Regulation | Critical Threats | Key Threat IDs |
|-----------|-----------------|----------------|
| SOX | 8 | T-OPS-001, T-OPS-002, T-APP-008, T-IAM-005, T-IAM-011, T-DAT-007, T-INF-001, T-OPS-006 |
| GLBA | 7 | T-DAT-001, T-DAT-003, T-DAT-004, T-DAT-006, T-DAT-009, T-OPS-007, T-NET-001 |
| BSA/AML | 3 | T-OPS-003, T-MSG-003, T-AIML-002 |
| EFTA/Reg E | 2 | T-MSG-002, T-OPS-008 |

---

## Phase 4 Status: ✅ Complete

STRIDE analysis complete across all seven operational buckets plus AI/ML components. Key findings:

- **69 threats** identified across 8 analysis areas
- **43 Critical** (62.3%), **15 High** (24.6%), **8 Medium** (10.1%), **3 Low** (2.9%)
- **Tampering** (18) and **Information Disclosure** (17) are the dominant threat categories
- **3 probable SOX material weaknesses** confirmed via STRIDE (T-OPS-001, T-OPS-002, T-APP-008)
- **1 probable GLBA violation** confirmed (T-DAT-001 — PII to OpenAI)
- **1 BSA/AML gap** confirmed (T-OPS-003 — fraud scoring lag)
- **Identity & Auth** and **Data Protection** are the most severely compromised buckets (9 Critical threats each)
- AI/ML components have **zero security controls** with 4 Critical threats including active PII exfiltration

Ready to advance to Phase 5 (Backlog Generation).
