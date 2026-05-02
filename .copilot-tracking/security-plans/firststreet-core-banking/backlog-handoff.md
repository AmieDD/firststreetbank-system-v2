# Security Backlog Handoff — FirstStreet Core Banking

**Project:** FirstStreet Savings & Loan Core Banking Platform  
**Generated:** 2026-05-02  
**Target:** GitHub Issues (AmieDD/firststreetbank-system-v2)  
**Autonomy Tier:** Partial (review before creation)  
**Phase 4 Source:** 60 threats across 8 operational buckets  
**Consolidation:** 33 issues (9 grouped, 24 individual)

---

## Executive Summary

| Metric | Value |
|--------|-------|
| Total Issues | 33 |
| Wave 1 (0-30 days) | 15 issues — 40 Critical threats |
| Wave 2 (30-90 days) | 8 issues — 16 High threats + 4 Critical infrastructure |
| Wave 3 (90-180 days) | 10 issues — 11 Medium + 2 Low threats |
| Grouped Issues | 9 (covering 36 threats with overlapping remediation) |
| Individual Issues | 24 |
| Estimated Total Effort | ~40-60 engineering weeks |

### Risk Distribution

| Severity | Threats | Issues | Wave |
|----------|---------|--------|------|
| Critical | 32 | 15 | Wave 1 |
| High | 15 | 8 | Wave 2 |
| Medium | 11 | 8 | Wave 3 |
| Low | 2 | 2 | Wave 3 |

### Regulatory Urgency

| Regulation | Impacted Threats | Status |
|-----------|-----------------|--------|
| GLBA (Financial Privacy) | T-DAT-001, T-DAT-002, T-AML-002 | **VIOLATION** — PII exposed to third-party AI |
| SOX (Financial Controls) | T-OPS-004, T-APP-005, T-OPS-001 | **VIOLATION** — No audit trail, no logging |
| PCI DSS (if applicable) | T-DAT-003-008, T-NET-001, T-DAT-007 | **VIOLATION** — Plaintext creds, no encryption |
| FFIEC Guidelines | T-IAM-002, T-IAM-005, T-IAM-006 | **VIOLATION** — Weak auth, no MFA |
| BSA/AML | T-OPS-004, T-MSG-003 | **AT RISK** — No audit, stale fraud data |

---

## Wave 1: Immediate (0-30 days) — Critical Exploit Vectors

### {{SEC-TEMP-1}} [CRITICAL] Remediate SQL Injection Across All Entry Points

```yaml
---
threat_id: T-IAM-001, T-APP-001, T-APP-002, T-APP-003
stride_category: Spoofing, Tampering, Elevation of Privilege
risk_level: Critical
risk_score: 25 (max)
bucket: application-security, identity-auth
standards: [OWASP A03:2021, NIST SI-10, NIST SI-16, CIS 16.2]
effort: L (1-2 weeks)
---
```

**Labels:** `security`, `critical`, `application-security`, `identity-auth`, `OWASP-A03-Injection`, `cia:confidentiality`, `cia:integrity`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: Eliminate SQL Injection Vulnerabilities

**Threats:**
- T-IAM-001 / T-APP-001: SQL injection in `LoginAction.java` V1 authentication path — full database compromise via login form
- T-APP-002: Arbitrary SQL execution in `AdminConsoleServlet.java` — unrestricted query capability
- T-APP-003: SQL injection in `mobile-api/routes/accounts.js` — account data exfiltration

**Affected Components:**
- `web-legacy/src/main/java/com/firststreet/web/LoginAction.java`
- `web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java`
- `mobile-api/routes/accounts.js`

**Regulatory Impact:** SOX, GLBA, FFIEC — unauthorized data access and financial manipulation

### Implementation

1. Replace all string concatenation in SQL queries with parameterized prepared statements
2. `LoginAction.java`: Convert `"SELECT * FROM USER_LOGIN WHERE USER_ID='" + userId + "'"` to `PreparedStatement` with bind parameters
3. `AdminConsoleServlet.java`: Remove arbitrary SQL execution capability entirely; replace with pre-defined, parameterized stored procedure calls
4. `accounts.js`: Use parameterized queries via the database driver (e.g., `db.query('SELECT ... WHERE id = ?', [accountId])`)
5. Implement an allowlist-based input validation layer for all user-supplied identifiers
6. Add SQL injection detection to WAF rules (see {{SEC-TEMP-15}} for WAF)

### Acceptance Criteria

- [ ] Zero string-concatenated SQL queries in `LoginAction.java`, `AdminConsoleServlet.java`, `accounts.js`
- [ ] All database queries use parameterized statements or ORM
- [ ] `AdminConsoleServlet` no longer accepts arbitrary SQL input
- [ ] Automated SAST scan passes with no SQL injection findings
- [ ] Penetration test confirms SQLi vectors are eliminated
- [ ] Integration tests verify authentication and account queries function correctly

---

### {{SEC-TEMP-2}} [CRITICAL] Implement Centralized Secret Management

```yaml
---
threat_id: T-DAT-003, T-DAT-004, T-DAT-005, T-DAT-006, T-DAT-008, T-IAM-004, T-DAT-009, T-MSG-002
stride_category: Information Disclosure, Spoofing, Tampering
risk_level: Critical
risk_score: 25 (max)
bucket: data-protection, identity-auth, messaging-integration
standards: [OWASP A02:2021, OWASP A05:2021, NIST SC-12, NIST SC-28, NIST IA-5, CIS 3.11]
effort: XL (2-4 weeks)
---
```

**Labels:** `security`, `critical`, `data-protection`, `identity-auth`, `OWASP-A02-Cryptographic-Failures`, `cia:confidentiality`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: Centralized Secret Management with Azure Key Vault

**Threats:**
- T-DAT-003: Hardcoded credentials in `BankConstants.java` (DB username/password, BRIDGE_TOKEN)
- T-DAT-004: Hardcoded credentials in `server.js` (DB connection string, JWT_SECRET)
- T-DAT-005: Hardcoded credentials in `fraud_score.py` (DB connection)
- T-DAT-006: OpenAI API key committed to source in `app.py`
- T-DAT-008: FTP credentials plaintext in `run_nightly.sh`
- T-IAM-004: JWT signing secret hardcoded in source
- T-DAT-009: No key/credential rotation capability
- T-MSG-002: Static bridge token with no rotation

**Affected Components:**
- `web-legacy/src/main/java/com/firststreet/web/BankConstants.java`
- `mobile-api/server.js`
- `fraud-service/fraud_score.py`
- `ai-categorizer/app.py`
- `batch/run_nightly.sh`

**Regulatory Impact:** PCI DSS Req 3.5/6.5, GLBA safeguards, SOX IT controls — exposed credentials enable unauthorized system access

### Implementation

1. Deploy Azure Key Vault with RBAC access policies
2. Migrate all hardcoded credentials to Key Vault secrets:
   - DB connection strings (3 services)
   - JWT signing secret
   - OpenAI API key
   - FTP/SFTP credentials
   - Bridge token
3. Configure managed identities for each service to access Key Vault
4. Implement automatic rotation policies (90-day max for all secrets)
5. Remove all plaintext credentials from source code
6. Add pre-commit hooks to prevent future credential commits
7. Rotate ALL existing credentials immediately (assume compromised)
8. Enable Key Vault audit logging

### Acceptance Criteria

- [ ] Zero hardcoded credentials in source code (verified by secret scanning)
- [ ] All services authenticate to Key Vault via managed identity
- [ ] Automatic rotation policy configured for all secrets (≤90 days)
- [ ] Key Vault audit logging enabled and forwarding to SIEM
- [ ] Pre-commit secret scanning hook active on all branches
- [ ] All previously exposed credentials rotated and old values invalidated
- [ ] Services function correctly with Key Vault-sourced secrets

---

### {{SEC-TEMP-3}} [CRITICAL] Add Authentication to Admin Console

```yaml
---
threat_id: T-IAM-006
stride_category: Spoofing, Elevation of Privilege
risk_level: Critical
risk_score: 25
bucket: identity-auth
standards: [OWASP A01:2021, OWASP A07:2021, NIST AC-3, NIST IA-2, CIS 6.2]
effort: M (3-5 days)
---
```

**Labels:** `security`, `critical`, `identity-auth`, `OWASP-A01-Broken-Access-Control`, `OWASP-A07-Auth-Failures`, `cia:confidentiality`, `cia:integrity`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: Admin Console Authentication & Authorization

**Threat:** T-IAM-006 — `AdminConsoleServlet.java` has no authentication check, allowing anyone with network access to execute arbitrary database queries with full administrative privileges.

**Affected Components:**
- `web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java`
- `web-legacy/src/main/java/com/firststreet/web/AuthFilter.java`

**Regulatory Impact:** SOX Section 404, FFIEC — unrestricted admin access violates segregation of duties

### Implementation

1. **Immediate:** Disable the admin console in production (remove servlet mapping or set IP allowlist)
2. Add authentication enforcement in `AuthFilter.java` for `/admin/*` paths
3. Implement role-based access control requiring `ADMIN` role
4. Add MFA requirement for admin operations
5. Log all admin console access attempts
6. Remove arbitrary SQL execution capability (replace with pre-built admin functions)

### Acceptance Criteria

- [ ] Admin console requires authenticated session with ADMIN role
- [ ] MFA enforced for admin access
- [ ] All admin access attempts logged with user identity, timestamp, action
- [ ] Arbitrary SQL execution removed; only pre-defined operations available
- [ ] Unauthorized access returns 403/401 (verified by penetration test)
- [ ] IP allowlist configured for admin paths

---

### {{SEC-TEMP-4}} [CRITICAL] Implement PII Protection & Data Classification

```yaml
---
threat_id: T-DAT-001, T-DAT-002, T-AML-002
stride_category: Information Disclosure
risk_level: Critical
risk_score: 25 (max)
bucket: data-protection, ai-ml
standards: [OWASP A02:2021, OWASP A04:2021, NIST SC-28, NIST MP-6, NIST SI-12, CIS 3.7]
effort: XL (2-4 weeks)
---
```

**Labels:** `security`, `critical`, `data-protection`, `ai-ml`, `OWASP-A02-Cryptographic-Failures`, `cia:confidentiality`, `cia:privacy`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: PII Protection, Tokenization & AI Data Redaction

**Threats:**
- T-DAT-001: PII (customer names, SSNs, account numbers, transaction details) sent unredacted to OpenAI API
- T-DAT-002: SSNs stored as plaintext in `CUST_SSN` column (schema `01_schema.sql`)
- T-AML-002: PII exfiltration possible via crafted prompts to the AI categorizer

**Affected Components:**
- `ai-categorizer/app.py`
- `db/schema/01_schema.sql`
- All components reading/writing SSN data

**Regulatory Impact:** GLBA §501(b) safeguards rule, state privacy laws, potential data breach notification — active PII exposure to third-party AI service

### Implementation

1. **Immediate:** Implement PII redaction/tokenization layer before OpenAI API calls in `app.py`
   - Strip SSNs, names, account numbers before sending to LLM
   - Use placeholder tokens that map back to real values post-response
2. Encrypt SSN column at rest using AES-256 (application-level encryption or TDE)
3. Implement column-level access controls for SSN data
4. Create data classification schema (Public, Internal, Confidential, Restricted)
5. Add DLP monitoring for PII in outbound API calls
6. Implement audit logging for all PII access

### Acceptance Criteria

- [ ] Zero PII transmitted to OpenAI API (verified by request logging/inspection)
- [ ] SSN column encrypted at rest with AES-256
- [ ] Data classification labels applied to all database tables
- [ ] DLP rules block PII in outbound API calls
- [ ] Audit trail for all PII access operations
- [ ] Penetration test confirms no PII leakage via prompt injection

---

### {{SEC-TEMP-5}} [CRITICAL] Replace MD5 Password Hashing

```yaml
---
threat_id: T-IAM-002
stride_category: Spoofing
risk_level: Critical
risk_score: 20
bucket: identity-auth
standards: [OWASP A02:2021, OWASP A07:2021, NIST IA-5(1), CIS 4.4]
effort: M (3-5 days)
---
```

**Labels:** `security`, `critical`, `identity-auth`, `OWASP-A02-Cryptographic-Failures`, `OWASP-A07-Auth-Failures`, `cia:confidentiality`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: Migrate ~14,000 Users from MD5 to bcrypt/Argon2

**Threat:** T-IAM-002 — `USER_LOGIN` table uses unsalted MD5 hashes. MD5 is trivially crackable (billions of attempts/second on commodity hardware). All 14,000 user passwords are effectively compromised.

**Affected Components:**
- `web-legacy/src/main/java/com/firststreet/web/Utils.java` (MD5 hashing utility)
- `db/schema/01_schema.sql` (USER_LOGIN table)
- Authentication logic in `LoginAction.java`

**Regulatory Impact:** FFIEC Authentication Guidance, NIST SP 800-63B — inadequate credential storage

### Implementation

1. Add bcrypt (cost factor ≥12) or Argon2id hashing library
2. Implement transparent migration: on successful MD5 login, rehash with bcrypt and update stored hash
3. Add password hash version column to differentiate MD5 vs bcrypt records
4. After migration period (60 days), force password reset for remaining MD5 users
5. Remove MD5 hashing code path after full migration
6. Enforce minimum password length of 12 characters during migration

### Acceptance Criteria

- [ ] New passwords hashed with bcrypt (cost ≥12) or Argon2id
- [ ] Transparent rehash on login implemented and tested
- [ ] Migration tracking shows progress toward 100% bcrypt
- [ ] MD5 code path removed after migration complete
- [ ] No unsalted hashes remain in database after 60-day window

---

### {{SEC-TEMP-6}} [CRITICAL] Implement JWT Expiration & Token Management

```yaml
---
threat_id: T-IAM-003
stride_category: Spoofing
risk_level: Critical
risk_score: 20
bucket: identity-auth
standards: [OWASP A07:2021, NIST IA-5, NIST SC-23, CIS 4.3]
effort: M (3-5 days)
---
```

**Labels:** `security`, `critical`, `identity-auth`, `OWASP-A07-Auth-Failures`, `cia:confidentiality`, `cia:integrity`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: JWT Expiration, Refresh Tokens & Revocation

**Threat:** T-IAM-003 — JWT tokens issued by `mobile-api/server.js` never expire. A stolen token grants permanent access to the victim's account.

**Affected Components:**
- `mobile-api/server.js` (token issuance)
- Mobile API authentication middleware

**Regulatory Impact:** FFIEC session management guidance — infinite session tokens violate least privilege

### Implementation

1. Set JWT `exp` claim to 15 minutes for access tokens
2. Implement refresh token flow with 7-day expiration (stored server-side)
3. Add token revocation list (Redis or database-backed) for logout/compromise
4. Invalidate all existing tokens upon deployment (force re-authentication)
5. Implement token rotation on refresh (issue new refresh token, invalidate old)
6. Add `jti` (JWT ID) claim for revocation tracking

### Acceptance Criteria

- [ ] Access tokens expire after 15 minutes
- [ ] Refresh tokens expire after 7 days with server-side storage
- [ ] Token revocation functional (logout invalidates tokens)
- [ ] All pre-existing infinite tokens invalidated
- [ ] Token refresh issues new refresh token and invalidates previous
- [ ] Automated tests verify expiration enforcement

---

### {{SEC-TEMP-7}} [CRITICAL] Replace Plaintext FTP with Secure File Transfer

```yaml
---
threat_id: T-NET-001
stride_category: Information Disclosure, Tampering
risk_level: Critical
risk_score: 25
bucket: network-security, messaging-integration
standards: [OWASP A02:2021, NIST SC-8, NIST SC-8(1), CIS 3.10]
effort: M (3-5 days)
---
```

**Labels:** `security`, `critical`, `network-security`, `OWASP-A02-Cryptographic-Failures`, `cia:confidentiality`, `cia:integrity`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: Migrate FTP to SFTP/SCP for Mainframe Communication

**Threat:** T-NET-001 — `batch/run_nightly.sh` uses plaintext FTP to transfer financial batch files to/from the mainframe. Credentials and financial data traverse the network unencrypted.

**Affected Components:**
- `batch/run_nightly.sh`

**Regulatory Impact:** PCI DSS Req 4.1, GLBA safeguards — unencrypted transmission of financial data

### Implementation

1. Replace FTP commands with SFTP/SCP using SSH key authentication
2. Configure SSH key pair (Ed25519) for batch service identity
3. Store private key in Azure Key Vault (see {{SEC-TEMP-2}})
4. Enable SFTP audit logging on mainframe endpoint
5. Remove FTP service/port from network access rules
6. Implement file integrity verification (checksums) post-transfer

### Acceptance Criteria

- [ ] All file transfers use SFTP or SCP (no plaintext FTP)
- [ ] SSH key authentication replaces password-based FTP login
- [ ] FTP port (21) blocked at network level
- [ ] File integrity verified post-transfer via checksums
- [ ] Batch job functions correctly with SFTP
- [ ] Transfer audit logs captured

**Dependency:** {{SEC-TEMP-2}} (Key Vault for SSH key storage)

---

### {{SEC-TEMP-8}} [CRITICAL] Implement CSRF Protection

```yaml
---
threat_id: T-IAM-008, T-APP-004
stride_category: Tampering
risk_level: Critical
risk_score: 20
bucket: application-security, identity-auth
standards: [OWASP A01:2021, NIST SC-23, CIS 16.6]
effort: M (3-5 days)
---
```

**Labels:** `security`, `critical`, `application-security`, `identity-auth`, `OWASP-A01-Broken-Access-Control`, `cia:integrity`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: CSRF Token Implementation & Bridge Token Replacement

**Threats:**
- T-IAM-008: Static `BRIDGE_TOKEN` in `BankConstants.java` used for inter-service auth doubles as a CSRF bypass — token is predictable and never rotates
- T-APP-004: `TransferController.java` processes fund transfers without CSRF validation — attackers can initiate unauthorized transfers

**Affected Components:**
- `web-legacy/src/main/java/com/firststreet/web/BankConstants.java`
- `web-spring/src/main/java/com/firststreet/spring/TransferController.java`
- Inter-service communication bridge

**Regulatory Impact:** SOX, EFTA/Reg E — unauthorized fund transfers constitute financial fraud

### Implementation

1. Implement per-session CSRF tokens (synchronized token pattern) for all state-changing operations
2. Add CSRF validation to `TransferController.java` transfer endpoint
3. Replace static `BRIDGE_TOKEN` with short-lived, signed service-to-service tokens (JWT or mTLS)
4. Set `SameSite=Strict` on all session cookies
5. Add `Origin` and `Referer` header validation as defense-in-depth
6. Implement double-submit cookie pattern for API endpoints

### Acceptance Criteria

- [ ] All state-changing forms include CSRF tokens
- [ ] Transfer endpoint rejects requests without valid CSRF token
- [ ] Static BRIDGE_TOKEN removed; replaced with rotating service credentials
- [ ] SameSite=Strict set on session cookies
- [ ] Automated tests verify CSRF protection on all POST/PUT/DELETE endpoints
- [ ] Penetration test confirms CSRF attacks fail

---

### {{SEC-TEMP-9}} [CRITICAL] Implement Comprehensive Audit Trail

```yaml
---
threat_id: T-OPS-004
stride_category: Repudiation
risk_level: Critical
risk_score: 25
bucket: operations-governance
standards: [OWASP A09:2021, NIST AU-2, NIST AU-3, NIST AU-12, CIS 8.5]
effort: L (1-2 weeks)
---
```

**Labels:** `security`, `critical`, `operations-governance`, `OWASP-A09-Logging-Monitoring`, `cia:integrity`, `cia:privacy`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: Audit Trail for Admin Operations & OVERRIDE_FLAG

**Threat:** T-OPS-004 — The `OVERRIDE_FLAG` in `sp_assess_overdraft_fees.sql` exempts accounts from overdraft fees with zero audit trail. Admin console operations are unlogged. No forensic capability exists for regulatory investigations.

**Affected Components:**
- `db/procs/sp_assess_overdraft_fees.sql`
- `web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java`
- All administrative operations

**Regulatory Impact:** SOX Section 302/404 — officers must certify internal controls; FFIEC audit requirements — inability to reconstruct administrative actions

### Implementation

1. Create immutable audit log table with: timestamp, user_id, action, target_entity, old_value, new_value, source_ip
2. Log all OVERRIDE_FLAG changes with business justification requirement
3. Log all admin console operations (query, update, delete)
4. Implement write-once storage (append-only, no UPDATE/DELETE on audit table)
5. Forward audit events to centralized SIEM (see {{SEC-TEMP-17}})
6. Add alerting for suspicious patterns (bulk overrides, off-hours admin access)
7. Require dual-approval for OVERRIDE_FLAG changes

### Acceptance Criteria

- [ ] All OVERRIDE_FLAG changes logged with user, timestamp, justification
- [ ] All admin operations logged immutably
- [ ] Audit table is append-only (no UPDATE/DELETE permissions)
- [ ] Alerts fire on suspicious admin patterns
- [ ] Dual-approval workflow for fee overrides
- [ ] 7-year audit log retention configured (SOX requirement)
- [ ] Regulatory audit can reconstruct all admin actions from logs

---

### {{SEC-TEMP-10}} [CRITICAL] Emergency Patch Unpatched Server

```yaml
---
threat_id: T-INF-005
stride_category: Elevation of Privilege
risk_level: Critical
risk_score: 20
bucket: infrastructure-devops
standards: [OWASP A06:2021, NIST SI-2, NIST CM-3, CIS 7.4]
effort: M (3-5 days)
---
```

**Labels:** `security`, `critical`, `infrastructure-devops`, `OWASP-A06-Vulnerable-Components`, `cia:confidentiality`, `cia:integrity`, `cia:availability`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: Emergency Server Patching (487+ Days Overdue)

**Threat:** T-INF-005 — Production server has not been patched in 487+ days. Known CVEs with public exploits likely affect the operating system and runtime environments.

**Affected Components:**
- Production server infrastructure (all services)

**Regulatory Impact:** FFIEC IT Examination Handbook — patch management is a fundamental control requirement

### Implementation

1. **Immediate:** Inventory current OS and runtime versions, identify critical CVEs
2. Schedule emergency maintenance window for OS patching
3. Patch operating system to current security baseline
4. Update runtime environments (Node.js 8 → LTS, Python 3.6 → supported version, Java)
5. Establish monthly patch cycle going forward
6. Implement automated vulnerability scanning (Azure Defender or equivalent)

### Acceptance Criteria

- [ ] All critical and high CVEs patched within 72 hours of this issue
- [ ] OS at current security patch level
- [ ] Monthly patching schedule established and documented
- [ ] Automated vulnerability scanning enabled
- [ ] Patch compliance report generated weekly
- [ ] Rollback plan documented and tested

---

### {{SEC-TEMP-11}} [CRITICAL] Remediate 47 CVEs in Mobile API Dependencies

```yaml
---
threat_id: T-APP-008
stride_category: varies (Tampering, EoP, Info Disclosure)
risk_level: Critical
risk_score: 20
bucket: application-security
standards: [OWASP A06:2021, NIST SI-2, NIST SA-11, CIS 16.4]
effort: L (1-2 weeks)
---
```

**Labels:** `security`, `critical`, `application-security`, `OWASP-A06-Vulnerable-Components`, `cia:confidentiality`, `cia:integrity`, `cia:availability`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: Dependency Vulnerability Remediation

**Threat:** T-APP-008 — `mobile-api/package.json` has 47 known vulnerabilities (12 high, 8 critical) in its dependency tree. Node.js 8 is end-of-life.

**Affected Components:**
- `mobile-api/package.json`
- Node.js runtime (v8 — EOL)

**Regulatory Impact:** FFIEC, SOX IT controls — running known vulnerable software in production financial systems

### Implementation

1. Run `npm audit` to generate full vulnerability report
2. Update Node.js from v8 to current LTS (v20+)
3. Update Express from 4.13 to latest 4.x
4. Resolve all critical and high severity vulnerabilities
5. Replace unmaintained dependencies with actively maintained alternatives
6. Enable Dependabot/Renovate for automated dependency updates
7. Add `npm audit` to CI/CD gate (see {{SEC-TEMP-16}})

### Acceptance Criteria

- [ ] Node.js upgraded to current LTS version
- [ ] Zero critical or high vulnerabilities in `npm audit`
- [ ] All dependencies on actively maintained versions
- [ ] Dependabot/Renovate configured for automated PRs
- [ ] CI/CD blocks merges with critical dependency vulnerabilities
- [ ] Regression tests pass on updated dependencies

---

### {{SEC-TEMP-12}} [CRITICAL] Secure AI/ML Pipeline

```yaml
---
threat_id: T-AML-001, T-AML-003, T-AML-004
stride_category: Tampering, Information Disclosure, Denial of Service
risk_level: Critical
risk_score: 20-25
bucket: ai-ml
standards: [OWASP A03:2021, OWASP A04:2021, NIST SI-10, NIST SC-7, CIS 13.4]
rai-principle: reliability and safety, privacy and security
rai-phase: security-plan
rai-priority: P1
effort: L (1-2 weeks)
---
```

**Labels:** `security`, `critical`, `ai-ml`, `OWASP-A03-Injection`, `cia:integrity`, `cia:confidentiality`, `cia:availability`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: AI/ML Pipeline Security Controls

**Threats:**
- T-AML-001: Prompt injection — malicious transaction descriptions manipulate LLM categorization behavior
- T-AML-003: No output validation — LLM responses accepted without sanitization, potential for injection into downstream systems
- T-AML-004: Unmonitored external API dependency on OpenAI — no circuit breaker, no fallback, no usage monitoring

**Affected Components:**
- `ai-categorizer/app.py`

**Regulatory Impact:** BSA/AML — manipulated categorization could mask fraudulent transactions; GLBA — AI processing of customer data

### Implementation

1. **Input Sanitization:** Implement prompt injection defenses:
   - Sanitize transaction descriptions before inclusion in prompts
   - Use structured prompt templates that isolate user data from instructions
   - Implement input length limits and character filtering
2. **Output Validation:**
   - Validate LLM responses against expected schema (valid category list)
   - Reject and flag responses that don't match expected output format
   - Implement confidence thresholds — route low-confidence results to human review
3. **API Resilience:**
   - Add circuit breaker pattern for OpenAI API calls
   - Implement fallback categorization (rule-based) when API is unavailable
   - Add request/response logging (with PII redacted — see {{SEC-TEMP-4}})
   - Monitor API usage, latency, error rates
   - Set spending limits/alerts on OpenAI account

### Acceptance Criteria

- [ ] Prompt injection test suite passes (adversarial inputs rejected)
- [ ] LLM output validated against category allowlist before use
- [ ] Circuit breaker triggers after 3 consecutive API failures
- [ ] Fallback categorization operational when API unavailable
- [ ] API usage monitoring with alerts on anomalies
- [ ] Low-confidence categorizations routed to human review queue

**Note:** Full RAI assessment recommended after security plan completion. See Phase 6 handoff.

---

### {{SEC-TEMP-13}} [CRITICAL] Eliminate Shared Database Account

```yaml
---
threat_id: T-IAM-007
stride_category: Elevation of Privilege
risk_level: Critical
risk_score: 20
bucket: identity-auth
standards: [OWASP A01:2021, NIST AC-6, NIST AC-6(1), CIS 6.8]
effort: L (1-2 weeks)
---
```

**Labels:** `security`, `critical`, `identity-auth`, `OWASP-A01-Broken-Access-Control`, `cia:confidentiality`, `cia:integrity`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: Implement Least-Privilege Database Accounts

**Threat:** T-IAM-007 — All application components share a single `WEBAPP_RW` database account with broad read/write permissions. Compromise of any component grants access to all data.

**Affected Components:**
- `web-legacy/src/main/java/com/firststreet/web/BankConstants.java`
- `mobile-api/server.js`
- `fraud-service/fraud_score.py`
- `ai-categorizer/app.py`

**Regulatory Impact:** SOX segregation of duties, FFIEC least privilege — shared accounts prevent attribution and violate least privilege

### Implementation

1. Create per-service database accounts with minimum required permissions:
   - `svc_weblegacy`: SELECT/INSERT/UPDATE on specific tables
   - `svc_mobileapi`: SELECT/INSERT on account tables, no admin tables
   - `svc_fraud`: SELECT-only on transaction/account tables
   - `svc_aicategorizer`: SELECT on transaction tables only
   - `svc_batch`: Specific stored procedure EXECUTE permissions
2. Remove `WEBAPP_RW` shared account
3. Apply column-level restrictions (e.g., fraud service cannot read SSN)
4. Use managed identities where possible (Azure AD integration)
5. Implement connection pooling per service identity

### Acceptance Criteria

- [ ] Each service has dedicated database account with minimum permissions
- [ ] Shared `WEBAPP_RW` account disabled/removed
- [ ] Column-level access controls prevent cross-service data leakage
- [ ] All services function correctly with restricted accounts
- [ ] Database access audit trail shows per-service attribution
- [ ] Permission matrix documented and reviewed quarterly

---

### {{SEC-TEMP-14}} [CRITICAL] Enable Encryption at Rest

```yaml
---
threat_id: T-DAT-007
stride_category: Information Disclosure
risk_level: Critical
risk_score: 20
bucket: data-protection
standards: [OWASP A02:2021, NIST SC-28, NIST SC-28(1), CIS 3.11]
effort: M (3-5 days)
---
```

**Labels:** `security`, `critical`, `data-protection`, `OWASP-A02-Cryptographic-Failures`, `cia:confidentiality`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: Database & Storage Encryption at Rest

**Threat:** T-DAT-007 — Financial data, PII, and credentials stored without encryption at rest. Physical media theft or backup exposure reveals all data in plaintext.

**Affected Components:**
- DB2 database (all tables)
- Backup storage
- Log files

**Regulatory Impact:** PCI DSS Req 3.4, GLBA safeguards rule — encryption at rest is a baseline requirement for financial data

### Implementation

1. Enable Azure Transparent Data Encryption (TDE) for the database
2. Configure Azure Storage encryption (AES-256) for all storage accounts
3. Enable encryption for backup storage
4. Use customer-managed keys (CMK) stored in Azure Key Vault
5. Encrypt log files containing sensitive data
6. Verify encryption status across all data stores

### Acceptance Criteria

- [ ] TDE enabled on production database
- [ ] All Azure Storage accounts encrypted with CMK
- [ ] Backup encryption verified
- [ ] Customer-managed keys stored in Key Vault with rotation
- [ ] Encryption status audit report generated
- [ ] No plaintext sensitive data at rest (verified by security scan)

**Dependency:** {{SEC-TEMP-2}} (Key Vault for CMK storage)

---

### {{SEC-TEMP-15}} [CRITICAL] Implement Input Validation on Financial Amounts

```yaml
---
threat_id: T-APP-005
stride_category: Tampering
risk_level: Critical
risk_score: 20
bucket: application-security
standards: [OWASP A03:2021, OWASP A04:2021, NIST SI-10, CIS 16.2]
effort: S (1-3 days)
---
```

**Labels:** `security`, `critical`, `application-security`, `OWASP-A03-Injection`, `cia:integrity`, `wave-1`  
**Milestone:** Wave 1 — Immediate (0-30 days)

## Security Control: Financial Amount Input Validation

**Threat:** T-APP-005 — Transfer and transaction amounts have no server-side validation. Negative amounts, zero-cent exploitation, integer overflow, and absurd values can manipulate account balances.

**Affected Components:**
- `web-spring/src/main/java/com/firststreet/spring/TransferController.java`
- `mobile-api/routes/accounts.js`
- `db/procs/sp_calc_interest_v3.sql`

**Regulatory Impact:** EFTA/Reg E, SOX financial controls — invalid transactions undermine financial integrity

### Implementation

1. Implement server-side validation for all financial amount fields:
   - Positive amounts only (reject ≤ 0)
   - Maximum single transaction limit (configurable)
   - Decimal precision enforcement (2 decimal places for USD)
   - Reject non-numeric input
2. Add validation at stored procedure level as defense-in-depth
3. Implement daily cumulative transfer limits per account
4. Add transaction anomaly detection for unusual amounts
5. Return generic error messages (no internal details)

### Acceptance Criteria

- [ ] All financial endpoints reject negative, zero, and overflow amounts
- [ ] Maximum transaction limits enforced
- [ ] Decimal precision validated (exactly 2 places)
- [ ] Database-level constraints as backup validation
- [ ] Transaction limits configurable per account type
- [ ] Automated tests cover boundary conditions

---

## Wave 2: Short-Term (30-90 days) — Infrastructure & High-Severity

### {{SEC-TEMP-16}} [CRITICAL] Establish CI/CD Pipeline with Security Gates

```yaml
---
threat_id: T-INF-001, T-INF-002, T-INF-003, T-INF-004
stride_category: Tampering, Information Disclosure
risk_level: Critical
risk_score: 20
bucket: infrastructure-devops
standards: [OWASP A08:2021, NIST SA-11, NIST SA-15, NIST CM-3, CIS 16.1]
effort: XL (2-4 weeks)
---
```

**Labels:** `security`, `critical`, `infrastructure-devops`, `OWASP-A08-Integrity-Failures`, `cia:integrity`, `wave-2`  
**Milestone:** Wave 2 — Short-term (30-90 days)

## Security Control: CI/CD Pipeline with Integrated Security Scanning

**Threats:**
- T-INF-001: No CI/CD pipeline — manual deployments, no gates, no reproducibility
- T-INF-002: No secret scanning — credentials persist in repository history
- T-INF-003: No dependency scanning — vulnerable libraries ship to production
- T-INF-004: Unreproducible builds — no build manifest, no artifact verification

**Affected Components:**
- All source code repositories
- Build and deployment process (currently manual)

**Regulatory Impact:** SOX IT General Controls — change management and code integrity requirements

### Implementation

1. **GitHub Actions Pipeline:**
   - Build, test, and deploy pipeline for each service
   - Required status checks before merge
   - Environment-based deployment approvals
2. **Security Gates:**
   - GitHub Advanced Security secret scanning on push
   - Dependabot/Renovate for dependency vulnerability alerts
   - SAST (CodeQL or Semgrep) on pull requests
   - Container image scanning (if containerized)
   - License compliance checking
3. **Build Integrity:**
   - Pinned dependency versions (lock files)
   - Signed commits required
   - Build artifacts signed and stored in secure registry
   - SBOM generation per build
4. **Branch Protection:**
   - Require PR reviews
   - Require passing security scans
   - No direct push to main/production

### Acceptance Criteria

- [ ] All services have CI/CD pipelines in GitHub Actions
- [ ] Secret scanning blocks PRs with detected credentials
- [ ] Dependency scanning alerts on High/Critical vulnerabilities
- [ ] SAST runs on every PR with findings blocking merge
- [ ] Build artifacts are reproducible and signed
- [ ] SBOM generated for each release
- [ ] Branch protection rules enforced on production branches

---

### {{SEC-TEMP-17}} [CRITICAL] Implement Centralized Logging, Monitoring & Incident Response

```yaml
---
threat_id: T-OPS-001, T-OPS-002, T-OPS-003
stride_category: Repudiation, Denial of Service
risk_level: Critical
risk_score: 20
bucket: operations-governance
standards: [OWASP A09:2021, NIST AU-6, NIST IR-4, NIST SI-4, CIS 8.1, CIS 8.2]
effort: XL (2-4 weeks)
---
```

**Labels:** `security`, `critical`, `operations-governance`, `OWASP-A09-Logging-Monitoring`, `cia:integrity`, `cia:availability`, `wave-2`  
**Milestone:** Wave 2 — Short-term (30-90 days)

## Security Control: Centralized Logging, Monitoring & Incident Response Plan

**Threats:**
- T-OPS-001: No centralized logging — events scattered across individual servers, no correlation capability
- T-OPS-002: No monitoring or alerting — outages and breaches go undetected
- T-OPS-003: No incident response plan — no defined procedures for security events

**Affected Components:**
- All services (web-legacy, web-spring, mobile-api, fraud-service, ai-categorizer, batch)
- Infrastructure (servers, databases, network)

**Regulatory Impact:** SOX, FFIEC, GLBA — logging and monitoring are fundamental regulatory requirements

### Implementation

1. **Centralized Logging (Azure Monitor + Log Analytics):**
   - Deploy log collection agents to all services
   - Structured logging format (JSON) across all applications
   - Centralize application logs, access logs, security events, database audit logs
   - 90-day hot retention, 7-year cold retention (SOX)
2. **Monitoring & Alerting (Azure Monitor + Application Insights):**
   - Health probes for all services
   - Alert on: failed logins (>5/min), privilege escalation, data exfil patterns
   - Dashboard for security KPIs
   - On-call rotation with escalation procedures
3. **Incident Response Plan:**
   - Define IR team roles and responsibilities
   - Classification matrix (P1-P4 incidents)
   - Playbooks for: data breach, account compromise, DDoS, insider threat
   - Communication templates (regulatory notification, customer notification)
   - Quarterly tabletop exercises

### Acceptance Criteria

- [ ] All services forward structured logs to central Log Analytics workspace
- [ ] Security alerts configured and tested (failed auth, suspicious patterns)
- [ ] Dashboard operational with real-time security metrics
- [ ] IR plan documented, reviewed, and approved by management
- [ ] On-call rotation established with <15min response SLA for P1
- [ ] Quarterly IR drill scheduled
- [ ] 7-year log retention configured for compliance

---

### {{SEC-TEMP-18}} [HIGH] Implement Authentication Hardening

```yaml
---
threat_id: T-IAM-005, T-IAM-009, T-IAM-010, T-IAM-011
stride_category: Spoofing
risk_level: High
risk_score: 12-15
bucket: identity-auth
standards: [OWASP A07:2021, NIST IA-2(1), NIST AC-7, NIST IA-5(1), CIS 4.1, CIS 4.5]
effort: L (1-2 weeks)
---
```

**Labels:** `security`, `high`, `identity-auth`, `OWASP-A07-Auth-Failures`, `cia:confidentiality`, `wave-2`  
**Milestone:** Wave 2 — Short-term (30-90 days)

## Security Control: MFA, Session Management, Lockout & Password Policy

**Threats:**
- T-IAM-005: No multi-factor authentication (single factor = password only)
- T-IAM-009: No session invalidation (sessions persist indefinitely after logout)
- T-IAM-010: No account lockout (unlimited brute-force attempts)
- T-IAM-011: No password complexity requirements (any string accepted)

**Affected Components:**
- `web-legacy/src/main/java/com/firststreet/web/LoginAction.java`
- `mobile-api/server.js`
- Session management across all web tiers

**Regulatory Impact:** FFIEC Authentication Guidance (2021) — MFA required for internet-based financial services

### Implementation

1. **MFA:** Integrate TOTP-based MFA (Azure AD/Entra ID or TOTP app)
2. **Session Management:** Implement server-side session store; invalidate on logout, password change, and inactivity (15 min)
3. **Account Lockout:** Lock after 5 failed attempts for 30 minutes; alert security team after 3 lockouts
4. **Password Policy:** Minimum 12 characters, block common passwords (NIST 800-63B approach — length over complexity)

### Acceptance Criteria

- [ ] MFA enabled for all user accounts (enforced for admin, opt-in phase for customers)
- [ ] Sessions invalidate on logout and after 15-minute inactivity
- [ ] Account lockout triggers after 5 failed attempts
- [ ] Password minimum 12 characters, checked against breach corpus
- [ ] Brute-force alerts generated for security team

---

### {{SEC-TEMP-19}} [HIGH] Implement Network Security Hardening

```yaml
---
threat_id: T-NET-002, T-NET-003, T-NET-004, T-NET-005, T-NET-006
stride_category: Information Disclosure, Elevation of Privilege, Tampering, Repudiation
risk_level: High
risk_score: 8-16
bucket: network-security
standards: [OWASP A05:2021, NIST SC-7, NIST SC-8, NIST SI-4, CIS 12.2, CIS 13.1]
effort: XL (2-4 weeks)
---
```

**Labels:** `security`, `high`, `network-security`, `OWASP-A05-Security-Misconfiguration`, `cia:confidentiality`, `cia:integrity`, `cia:availability`, `wave-2`  
**Milestone:** Wave 2 — Short-term (30-90 days)

## Security Control: TLS, Segmentation, WAF, Private Endpoints & IDS

**Threats:**
- T-NET-002: No TLS between internal services — inter-service traffic is plaintext
- T-NET-003: No network segmentation — database accessible from all network zones
- T-NET-004: No Web Application Firewall — no L7 filtering
- T-NET-005: Database replica accessible without private endpoint
- T-NET-006: No intrusion detection/network monitoring

**Affected Components:**
- All inter-service communication paths
- Azure networking configuration
- Database network access

### Implementation

1. **TLS Everywhere:** Enforce TLS 1.2+ on all inter-service communication; deploy internal CA or use Azure-managed certificates
2. **Network Segmentation:** VNet with subnets (DMZ, app tier, data tier); NSG rules restricting cross-tier access
3. **WAF:** Deploy Azure WAF (Application Gateway or Front Door) with OWASP CRS ruleset
4. **Private Endpoints:** Configure Azure Private Endpoints for database access; disable public DB access
5. **IDS/IPS:** Enable Azure Network Watcher, NSG flow logs, Azure Firewall with threat intelligence

### Acceptance Criteria

- [ ] TLS 1.2+ enforced on all internal communication
- [ ] Network segmented into DMZ/app/data tiers with NSG rules
- [ ] WAF deployed with OWASP Core Rule Set enabled
- [ ] Database accessible only via private endpoints
- [ ] NSG flow logs and IDS alerts configured
- [ ] Network topology diagram updated

---

### {{SEC-TEMP-20}} [HIGH] Remediate XSS Vulnerabilities in JSP Pages

```yaml
---
threat_id: T-APP-006
stride_category: Information Disclosure
risk_level: High
risk_score: 15
bucket: application-security
standards: [OWASP A03:2021, NIST SI-10, CIS 16.5]
effort: M (3-5 days)
---
```

**Labels:** `security`, `high`, `application-security`, `OWASP-A03-Injection`, `cia:confidentiality`, `wave-2`  
**Milestone:** Wave 2 — Short-term (30-90 days)

## Security Control: XSS Remediation in Legacy JSP Pages

**Threat:** T-APP-006 — `accountSummary.jsp` and `login.jsp` output user-controlled data without encoding, enabling stored and reflected XSS attacks. Session cookies can be stolen.

**Affected Components:**
- `web-legacy/src/main/webapp/accountSummary.jsp`
- `web-legacy/src/main/webapp/login.jsp`
- Any JSP rendering user input

### Implementation

1. Apply JSTL `<c:out>` or `fn:escapeXml()` to all dynamic output in JSPs
2. Set `HttpOnly` and `Secure` flags on session cookies
3. Implement Content Security Policy headers (see {{SEC-TEMP-24}})
4. Add output encoding utility for non-JSP contexts
5. Scan all JSP files for unescaped `<%= %>` expressions

### Acceptance Criteria

- [ ] All dynamic output in JSPs uses proper encoding (`<c:out>` or equivalent)
- [ ] Zero unescaped `<%= %>` expressions with user data
- [ ] HttpOnly and Secure flags set on all cookies
- [ ] XSS scanner (ZAP/Burp) reports zero findings
- [ ] Regression tests verify page rendering with encoded output

---

### {{SEC-TEMP-21}} [HIGH] Implement Change Management Process

```yaml
---
threat_id: T-OPS-006
stride_category: Tampering
risk_level: High
risk_score: 12
bucket: operations-governance
standards: [NIST CM-3, NIST CM-5, CIS 4.1]
effort: M (3-5 days)
---
```

**Labels:** `security`, `high`, `operations-governance`, `cia:integrity`, `wave-2`  
**Milestone:** Wave 2 — Short-term (30-90 days)

## Security Control: Change Management Process

**Threat:** T-OPS-006 — No formal change management. Changes deploy directly to production without review, approval, or rollback capability.

### Implementation

1. Define change classification (Standard, Normal, Emergency)
2. Require PR approval for all code changes
3. Implement deployment approval gates (staging → production)
4. Maintain change log with rollback procedures
5. Post-deployment verification checklist

### Acceptance Criteria

- [ ] All production changes require documented approval
- [ ] Change log maintained for all deployments
- [ ] Rollback procedures documented and tested
- [ ] Emergency change process defined with post-incident review
- [ ] Monthly change advisory board reviews

---

### {{SEC-TEMP-22}} [HIGH] Implement Backup Verification & DR Testing

```yaml
---
threat_id: T-OPS-007
stride_category: Denial of Service
risk_level: High
risk_score: 15
bucket: operations-governance
standards: [NIST CP-9, NIST CP-10, CIS 11.1, CIS 11.4]
effort: M (3-5 days)
---
```

**Labels:** `security`, `high`, `operations-governance`, `cia:availability`, `wave-2`  
**Milestone:** Wave 2 — Short-term (30-90 days)

## Security Control: Backup Verification & Disaster Recovery Testing

**Threat:** T-OPS-007 — Backups exist but are never verified. Recovery capability is assumed but unproven. Data loss or corruption may go undetected until a restore is attempted.

### Implementation

1. Implement automated weekly backup restore tests to isolated environment
2. Verify data integrity post-restore (row counts, checksums)
3. Document RPO/RTO targets and measure actual recovery time
4. Test cross-region restore for DR scenarios
5. Alert on backup failures

### Acceptance Criteria

- [ ] Weekly automated backup restore verification
- [ ] RPO ≤ 1 hour, RTO ≤ 4 hours documented and tested
- [ ] Backup integrity verified via checksums
- [ ] DR test conducted quarterly with documented results
- [ ] Backup failure alerts operational

---

### {{SEC-TEMP-23}} [HIGH] Address Stale Fraud Detection Replica

```yaml
---
threat_id: T-MSG-003
stride_category: Tampering
risk_level: High
risk_score: 12
bucket: messaging-integration
standards: [NIST SI-4, NIST SI-7, CIS 13.6]
effort: M (3-5 days)
---
```

**Labels:** `security`, `high`, `messaging-integration`, `cia:integrity`, `wave-2`  
**Milestone:** Wave 2 — Short-term (30-90 days)

## Security Control: Reduce Fraud Detection Data Staleness

**Threat:** T-MSG-003 — Fraud detection service reads from a replica that is up to 15 minutes stale. Rapid sequential fraudulent transactions can evade detection within the staleness window.

**Affected Components:**
- `fraud-service/fraud_score.py`
- Database replication configuration

### Implementation

1. Reduce replica lag to <30 seconds (synchronous or near-synchronous replication)
2. Implement real-time event streaming for high-risk transaction signals
3. Add staleness monitoring with alerts when lag exceeds threshold
4. Implement velocity checks that query primary for suspicious patterns
5. Add transaction queuing when replica lag exceeds acceptable threshold

### Acceptance Criteria

- [ ] Replica lag consistently <30 seconds (monitored)
- [ ] Alerts fire when lag exceeds 60 seconds
- [ ] High-risk transactions query primary database
- [ ] Velocity checks operational for rapid sequential transactions
- [ ] Fraud detection SLA documented and monitored

---

## Wave 3: Medium-Term (90-180 days) — Hardening & Operational Improvements

### {{SEC-TEMP-24}} [MEDIUM] Implement Content Security Policy Headers

```yaml
---
threat_id: T-APP-007
stride_category: Information Disclosure
risk_level: Medium
risk_score: 8
bucket: application-security
standards: [OWASP A05:2021, NIST SI-10, CIS 16.5]
effort: S (1-3 days)
---
```

**Labels:** `security`, `medium`, `application-security`, `OWASP-A05-Security-Misconfiguration`, `cia:confidentiality`, `wave-3`  
**Milestone:** Wave 3 — Medium-term (90-180 days)

## Security Control: CSP & Security Headers

**Threat:** T-APP-007 — No Content-Security-Policy, X-Frame-Options, or other security headers. Enables XSS persistence, clickjacking, and MIME-sniffing attacks.

### Implementation

1. Deploy CSP header (start with report-only, then enforce)
2. Add: `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Strict-Transport-Security`
3. Configure CSP reporting endpoint to monitor violations
4. Iterate on CSP policy until no legitimate breakage

### Acceptance Criteria

- [ ] CSP header deployed in enforce mode
- [ ] X-Frame-Options, X-Content-Type-Options, HSTS headers present
- [ ] CSP violation reports monitored
- [ ] Security headers scanner (securityheaders.com) rates A or higher

---

### {{SEC-TEMP-25}} [MEDIUM] Implement Rate Limiting

```yaml
---
threat_id: T-APP-009
stride_category: Denial of Service
risk_level: Medium
risk_score: 10
bucket: application-security
standards: [NIST SC-5, CIS 13.8]
effort: S (1-3 days)
---
```

**Labels:** `security`, `medium`, `application-security`, `cia:availability`, `wave-3`  
**Milestone:** Wave 3 — Medium-term (90-180 days)

## Security Control: API Rate Limiting

**Threat:** T-APP-009 — No rate limiting on any endpoint. Enables brute-force attacks, credential stuffing, and resource exhaustion.

### Implementation

1. Implement rate limiting middleware (per-IP and per-user)
2. Configure limits: 100 req/min general, 5 req/min auth endpoints, 10 req/min transfers
3. Return 429 with Retry-After header
4. Implement progressive delays for repeated violations
5. Exempt health check and monitoring endpoints

### Acceptance Criteria

- [ ] Rate limiting active on all public endpoints
- [ ] Auth endpoints limited to 5 req/min per IP
- [ ] 429 responses include Retry-After header
- [ ] Rate limit bypass not possible via header manipulation
- [ ] Monitoring shows rate limit trigger events

---

### {{SEC-TEMP-26}} [MEDIUM] Implement Proper Error Handling

```yaml
---
threat_id: T-APP-010
stride_category: Information Disclosure
risk_level: Medium
risk_score: 6
bucket: application-security
standards: [OWASP A05:2021, NIST SI-11, CIS 16.10]
effort: S (1-3 days)
---
```

**Labels:** `security`, `medium`, `application-security`, `OWASP-A05-Security-Misconfiguration`, `cia:confidentiality`, `wave-3`  
**Milestone:** Wave 3 — Medium-term (90-180 days)

## Security Control: Secure Error Handling (No Stack Traces)

**Threat:** T-APP-010 — Production error pages expose full stack traces, internal paths, framework versions, and database details to end users.

### Implementation

1. Configure production error handlers to return generic error pages
2. Log full error details server-side only
3. Implement correlation IDs for error tracking without exposing internals
4. Remove debug mode/verbose error configurations from production
5. Custom error pages for 400, 401, 403, 404, 500

### Acceptance Criteria

- [ ] No stack traces visible in production HTTP responses
- [ ] Generic error pages for all error codes
- [ ] Correlation IDs link user-facing errors to server-side logs
- [ ] Debug mode disabled in all production configurations

---

### {{SEC-TEMP-27}} [MEDIUM] Implement Infrastructure-as-Code

```yaml
---
threat_id: T-INF-006
stride_category: Tampering
risk_level: Medium
risk_score: 8
bucket: infrastructure-devops
standards: [NIST CM-2, NIST CM-3, CIS 4.1]
effort: XL (2-4 weeks)
---
```

**Labels:** `security`, `medium`, `infrastructure-devops`, `cia:integrity`, `wave-3`  
**Milestone:** Wave 3 — Medium-term (90-180 days)

## Security Control: Infrastructure-as-Code (Bicep/Terraform)

**Threat:** T-INF-006 — Infrastructure is manually provisioned with no version control, drift detection, or reproducibility. Configuration drift introduces security gaps silently.

### Implementation

1. Define all Azure infrastructure in Bicep or Terraform
2. Store IaC in version control with PR review process
3. Implement drift detection (scheduled plan/diff)
4. Automate infrastructure deployment via CI/CD pipeline
5. Tag all resources with environment, owner, cost center

### Acceptance Criteria

- [ ] All production infrastructure defined in IaC
- [ ] IaC changes require PR approval
- [ ] Drift detection runs daily with alerts
- [ ] Infrastructure deployable from code in <1 hour
- [ ] No manual infrastructure changes in production

---

### {{SEC-TEMP-28}} [MEDIUM] Isolate AI Categorizer from Shared Infrastructure

```yaml
---
threat_id: T-INF-007
stride_category: Elevation of Privilege
risk_level: Medium
risk_score: 10
bucket: infrastructure-devops, ai-ml
standards: [NIST SC-7, NIST AC-4, CIS 12.8]
rai-principle: reliability and safety
rai-phase: security-plan
rai-priority: P3
effort: M (3-5 days)
---
```

**Labels:** `security`, `medium`, `infrastructure-devops`, `ai-ml`, `cia:confidentiality`, `cia:integrity`, `wave-3`  
**Milestone:** Wave 3 — Medium-term (90-180 days)

## Security Control: Containerize & Isolate AI Categorizer

**Threat:** T-INF-007 — AI transaction categorizer runs in a tmux session on shared infrastructure with access to all other service processes, filesystems, and credentials.

**Affected Components:**
- `ai-categorizer/app.py`
- Shared production server

### Implementation

1. Containerize AI categorizer (Docker with minimal base image)
2. Deploy to isolated Azure Container App or dedicated App Service
3. Remove from shared server
4. Implement network policies restricting AI categorizer to only required endpoints (OpenAI API, database read)
5. Run as non-root with read-only filesystem

### Acceptance Criteria

- [ ] AI categorizer runs in isolated container
- [ ] No access to other service filesystems or processes
- [ ] Network egress restricted to required endpoints only
- [ ] Running as non-root with read-only filesystem
- [ ] Health monitoring operational in new environment

---

### {{SEC-TEMP-29}} [MEDIUM] Update System Documentation

```yaml
---
threat_id: T-OPS-005
stride_category: varies
risk_level: Medium
risk_score: 8
bucket: operations-governance
standards: [NIST PL-2, NIST SA-5, CIS 16.1]
effort: L (1-2 weeks)
---
```

**Labels:** `security`, `medium`, `operations-governance`, `wave-3`  
**Milestone:** Wave 3 — Medium-term (90-180 days)

## Security Control: Update System Documentation from 2014

**Threat:** T-OPS-005 — System documentation last updated in 2014. Architecture, runbooks, and operational procedures do not reflect current system state. Incident responders and new team members lack accurate reference material.

### Implementation

1. Update architecture diagrams to reflect current system topology
2. Update runbook with current operational procedures
3. Document all integration points and data flows
4. Create security architecture document
5. Establish documentation review cadence (quarterly)

### Acceptance Criteria

- [ ] Architecture diagrams reflect current state
- [ ] Runbook accurate and tested by operations team
- [ ] All integration points documented
- [ ] Quarterly documentation review scheduled
- [ ] New team members can onboard using current docs

---

### {{SEC-TEMP-30}} [MEDIUM] Implement SOAP Error Handling

```yaml
---
threat_id: T-MSG-001
stride_category: Repudiation
risk_level: Medium
risk_score: 8
bucket: messaging-integration
standards: [NIST AU-2, NIST SI-11, CIS 8.7]
effort: S (1-3 days)
---
```

**Labels:** `security`, `medium`, `messaging-integration`, `cia:integrity`, `wave-3`  
**Milestone:** Wave 3 — Medium-term (90-180 days)

## Security Control: SOAP Integration Error Handling & Logging

**Threat:** T-MSG-001 — Dead SOAP errors from mainframe integration are swallowed silently. Failed transactions may go unrecorded, creating data inconsistencies between systems.

### Implementation

1. Implement structured error handling for all SOAP responses
2. Log all SOAP faults with transaction context
3. Implement retry logic with exponential backoff
4. Alert on repeated SOAP failures
5. Create reconciliation process for detecting missed transactions

### Acceptance Criteria

- [ ] All SOAP errors logged with full context
- [ ] Retry logic with configurable attempts and backoff
- [ ] Alerts on SOAP failure rate exceeding threshold
- [ ] Reconciliation process detects and reports discrepancies

---

### {{SEC-TEMP-31}} [MEDIUM] Implement Circuit Breakers

```yaml
---
threat_id: T-MSG-004
stride_category: Denial of Service
risk_level: Medium
risk_score: 10
bucket: messaging-integration
standards: [NIST SC-5, NIST SI-17, CIS 13.8]
effort: M (3-5 days)
---
```

**Labels:** `security`, `medium`, `messaging-integration`, `cia:availability`, `wave-3`  
**Milestone:** Wave 3 — Medium-term (90-180 days)

## Security Control: Circuit Breaker Pattern for External Dependencies

**Threat:** T-MSG-004 — No circuit breakers on external service calls. Cascading failures propagate when downstream services (mainframe, OpenAI, DB replicas) become unavailable.

### Implementation

1. Implement circuit breaker pattern for: OpenAI API, mainframe SOAP, database connections
2. Configure thresholds: open after 5 failures in 60 seconds, half-open after 30 seconds
3. Implement fallback behavior for each circuit (graceful degradation)
4. Dashboard showing circuit breaker states
5. Alert on circuit breaker state transitions

### Acceptance Criteria

- [ ] Circuit breakers configured for all external dependencies
- [ ] Graceful degradation when circuits are open
- [ ] Dashboard shows real-time circuit state
- [ ] Alerts fire on circuit open events
- [ ] Load tests verify cascade prevention

---

### {{SEC-TEMP-32}} [LOW] Implement Request Size Limits

```yaml
---
threat_id: T-APP-011
stride_category: Denial of Service
risk_level: Low
risk_score: 4
bucket: application-security
standards: [NIST SC-5, CIS 13.8]
effort: XS (< 1 day)
---
```

**Labels:** `security`, `low`, `application-security`, `cia:availability`, `wave-3`  
**Milestone:** Wave 3 — Medium-term (90-180 days)

## Security Control: Request Size Limits

**Threat:** T-APP-011 — No request body size limits. Large payloads can exhaust memory and cause denial of service.

### Implementation

1. Configure max request body size (1MB for API, 10KB for auth endpoints)
2. Add at web server/reverse proxy level and application level
3. Return 413 Payload Too Large for oversized requests

### Acceptance Criteria

- [ ] Request size limits configured at reverse proxy and application level
- [ ] 413 response for oversized payloads
- [ ] Legitimate large requests (file uploads if any) have appropriate limits

---

### {{SEC-TEMP-33}} [LOW] Add Dead Letter Queue for Batch Processing

```yaml
---
threat_id: T-MSG-005
stride_category: Denial of Service
risk_level: Low
risk_score: 5
bucket: messaging-integration
standards: [NIST SC-5, NIST AU-2, CIS 8.7]
effort: S (1-3 days)
---
```

**Labels:** `security`, `low`, `messaging-integration`, `cia:availability`, `wave-3`  
**Milestone:** Wave 3 — Medium-term (90-180 days)

## Security Control: Dead Letter Queue for Batch Failures

**Threat:** T-MSG-005 — Failed batch records are lost with no recovery mechanism. Nightly batch (`run_nightly.sh`) has no error quarantine or replay capability.

**Affected Components:**
- `batch/run_nightly.sh`

### Implementation

1. Implement dead letter queue (Azure Service Bus DLQ or file-based quarantine)
2. Failed records written to DLQ with error context
3. Alert on DLQ depth exceeding threshold
4. Manual review and replay process for DLQ items
5. Daily DLQ depth monitoring

### Acceptance Criteria

- [ ] Failed batch records captured in dead letter queue
- [ ] Error context preserved for troubleshooting
- [ ] Alert on DLQ items pending >24 hours
- [ ] Replay mechanism for reprocessing failed items
- [ ] DLQ monitoring on operations dashboard

---

## Handoff Summary

### Issues by Wave

| Wave | Issues | Threats Covered | Effort Range |
|------|--------|-----------------|--------------|
| Wave 1 (0-30d) | 15 | 40 | 15-30 weeks |
| Wave 2 (30-90d) | 8 | 16 | 12-20 weeks |
| Wave 3 (90-180d) | 10 | 11 | 8-15 weeks |
| **Total** | **33** | **60** | **~40-60 weeks** |

### Issues by Operational Bucket

| Bucket | Issues | Threats |
|--------|--------|---------|
| Identity & Auth | 6 | 15 (11 individual + 4 in groups) |
| Data Protection | 4 | 12 (9 individual + 3 in groups) |
| Network Security | 2 | 6 |
| Application Security | 7 | 13 (11 individual + 2 in groups) |
| Infrastructure & DevOps | 4 | 8 (7 individual + 1 in groups) |
| Operations & Governance | 5 | 10 (7 individual + 3 in groups) |
| Messaging & Integration | 4 | 7 (5 individual + 2 in groups) |
| AI/ML | 2 | 7 (4 individual + 3 in groups) |

### Issues by STRIDE Category

| STRIDE | Issues Affected |
|--------|----------------|
| Spoofing | 8 |
| Tampering | 14 |
| Repudiation | 4 |
| Information Disclosure | 13 |
| Denial of Service | 7 |
| Elevation of Privilege | 7 |

### Dependency Graph

```
{{SEC-TEMP-2}}  (Secret Management)
  ├── {{SEC-TEMP-7}}  (SFTP — needs Key Vault for SSH keys)
  ├── {{SEC-TEMP-14}} (Encryption at Rest — needs Key Vault for CMK)
  └── {{SEC-TEMP-12}} (AI/ML Security — needs Key Vault for API key)

{{SEC-TEMP-16}} (CI/CD Pipeline)
  ├── {{SEC-TEMP-11}} (CVE remediation — needs CI gate)
  └── {{SEC-TEMP-21}} (Change Management — needs pipeline)

{{SEC-TEMP-17}} (Monitoring)
  └── {{SEC-TEMP-9}}  (Audit Trail — forwards to SIEM)
```

### RAI Handoff Note

AI/ML threats (T-AML-001 through T-AML-004) addressed in {{SEC-TEMP-12}} and {{SEC-TEMP-4}}. A full RAI assessment via the RAI Planner agent is recommended after security remediation begins. See Phase 6 for dispatch details.

---

## Next Steps

1. **Review this handoff** — Confirm issue groupings, priorities, and acceptance criteria
2. **Phase 6: Review & Handoff** — Final validation, then create selected issues in GitHub
3. **RAI Planner dispatch** — Recommended for AI/ML components after Wave 1 begins
4. **SSSC Planner dispatch** — Recommended for supply chain concerns (CI/CD, dependencies, build integrity)
