<!-- markdownlint-disable-file -->
# Planning Log: FirstStreet Bank System v2 — Security Remediation and Modernization

## Discrepancy Log

Gaps and differences identified between research findings and the implementation plan.

### Unaddressed Research Items

* DR-01: PCI-DSS compliance audit
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 225-230)
  * Reason: Requires external compliance assessor and organizational mandate; beyond scope of code-level remediation
  * Impact: high

* DR-02: Henderson Rules Engine account number normalization
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 155-160)
  * Reason: Deep mainframe logic change requiring COBOL expertise and extensive regression testing across all 6 services
  * Impact: medium

* DR-03: Complete V1→V2 auth migration (eliminate MD5 path)
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 125-130)
  * Reason: Plan parameterizes V1 path but retains MD5 for existing users; full migration requires coordinated password reset campaign
  * Impact: medium

* DR-04: Replace mainframe FTP with SFTP/MQ
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 195-200)
  * Reason: Requires mainframe team coordination and JCL changes; outside scope of application-level security remediation
  * Impact: medium

* DR-05: Log rotation and centralized logging
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 210-215)
  * Reason: Infrastructure-level concern requiring operations team involvement; plan adds audit logging but not log management
  * Impact: low

* DR-06: AI categorizer PII compliance review
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 170-175)
  * Reason: Requires data privacy legal review and potentially ML model retraining; not a code-only fix
  * Impact: high (upgraded from medium — regulatory and legal exposure for a banking institution sending customer PII to third-party AI without compliance approval)

* DR-07: Database role separation (per-service credentials)
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 103-106)
  * Reason: Plan externalizes credentials (allowing rotation) but retains single shared credential initially; role separation requires DBA coordination
  * Impact: medium

* DR-08: Mobile API complete rewrite (Express → Fastify/modern framework)
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 140-145)
  * Reason: Too risky for single sprint; plan addresses immediate CVEs and auth hardening instead
  * Impact: low

* DR-09: CSRF bypass in TransferController not remediated
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 150-153) — Finding #8, HIGH severity
  * Reason: Plan externalizes the MOBILE_BRIDGE_TOKEN value (Step 3.3) but does not fix the CSRF bypass mechanism itself in TransferController. The static header check remains a valid CSRF bypass regardless of where the token value is stored.
  * Impact: high

* DR-10: Branch staff shared credential not rotated or individualized
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 108-110) — Finding #12, HIGH severity
  * Reason: Plan adds session-based auth to admin console (Phase 2) but retains the single shared branch-admin credential (`branch-admin / b4Ranch01!`). Individual staff accounts are not created.
  * Impact: high

* DR-11: Incorrect routing number and ACH host in BankConstants.java
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 103-106) — Critical data accuracy issue (wrong for 8 years)
  * Reason: Plan Step 3.2 modifies BankConstants.java for credential externalization but explicitly states "Non-credential constants (routing numbers, account formats, limits) remain as-is." The wrong routing number (021000021 vs actual 071904779) and wrong FED_ACH_HOST (ach.fednow.gov vs fedline-prod.frb.org) are not corrected.
  * Impact: high (incorrect banking identifiers could cause transaction routing failures)

* DR-12: Duplicate DataSource and connection pool deadlock
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 156-160) — applicationContext.xml and struts-config.xml have different pool configs causing deadlocks
  * Reason: Plan Step 3.6 modifies applicationContext.xml for credential placeholders but does not address the duplicate DataSource in struts-config.xml or the deadlock condition.
  * Impact: medium

* DR-13: Balance computation disagreement between web and mobile (JIRA-4471)
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 235-240) — Structural Inconsistencies table
  * Reason: Customer-facing bug with no plan coverage. Balance can show differently depending on which interface is used.
  * Impact: medium

* DR-14: Thread-unsafe SimpleDateFormat in Utils.java
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 112-115) — Causes sub-cent calculation errors and affects reconciliation delta thresholds
  * Reason: Plan does not address Utils.java. The thread-safety bug produces noise that raised the reconciliation threshold from $0.01 to $5, masking genuine discrepancies.
  * Impact: medium

* DR-15: AI categorizer deprecated model and API
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 85-90) — Uses `text-davinci-003` (deprecated) and `openai.Completion.create` (removed API)
  * Reason: Plan Step 3.5 externalizes the API key but does not address the deprecated model or API calls. Service will fail when OpenAI fully removes legacy endpoints.
  * Impact: medium (service is already failing ~50% at month-end per research)

* DR-16: Batch alerting to departed employee
  * Source: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 70-72) — Pager alerts route to a tire shop since 2022
  * Reason: Plan Step 5.4 updates runbook.md to remove departed employee references, but the actual alert destination in run_nightly.sh is not modified.
  * Impact: low (operational, not security)

* DR-17: Non-existent test file referenced in implementation details
  * Source: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Step 5.5) — references `mobile-api/test/accounts.test.js`
  * Reason: File does not exist in workspace. Research states "a mocha test imports it" but no test directory or test file exists in mobile-api/. Step 5.5 implementation guidance needs correction.
  * Impact: low (plan step will need adjustment during execution but is not blocked)

### Plan Deviations from Research

* DD-01: Retained MD5 V1 auth path (parameterized)
  * Research recommends: Eliminate MD5 entirely, force bcrypt migration
  * Plan implements: Parameterize V1 query, retain MD5 comparison with `needsBcryptUpgrade` flag
  * Rationale: Cannot force password resets on all V1 users simultaneously in a live banking system; parameterization eliminates injection while preserving continuity

* DD-02: Fail-open fraud service timeouts
  * Research recommends: Conservative approach (block suspicious transactions)
  * Plan implements: Fail-open with logging when fraud service is unreachable
  * Rationale: Blocking legitimate transfers due to infrastructure issues is unacceptable for a bank; logging enables monitoring while preserving customer experience

* DD-03: Phase 5 lifecycle items included in security plan
  * Research recommends: Separate security from lifecycle concerns
  * Plan implements: CI pipeline and documentation updates in same plan as security fixes
  * Rationale: CI pipeline with dependency scanning directly supports security posture; documentation accuracy prevents operational security errors

* DD-04: Token migration grace period (90 days)
  * Research recommends: Immediate token invalidation with rotation
  * Plan implements: 90-day grace period accepting legacy tokens
  * Rationale: Mobile banking app cannot force all users to update simultaneously; grace period prevents mass service disruption

* DD-05: Fraud scoring weight re-tuning omitted from consolidation phase
  * Research recommends: Retrain/re-evaluate scoring weights (last tuned 2019 against 4,300 transactions, acknowledged as "essentially noise above ~70")
  * Plan implements: Consolidation of fraud patterns and real-time endpoint (Phase 6) without weight adjustment
  * Rationale: Weight re-tuning requires historical labeled data and data science expertise; consolidation enables future re-tuning by establishing single service entry point. However, continuing with known-noisy weights means the consolidated service has the same detection quality issues as the batch-only approach.

## Implementation Paths Considered

### Selected: Incremental Strangler-Fig with Security-First Prioritization

* Approach: Fix critical security vulnerabilities first (P0), then harden authorization (P1), then improve lifecycle foundations and consolidate duplicated logic. Each phase is independently deployable.
* Rationale: Live banking system with regulatory constraints cannot tolerate downtime from a Big Bang approach. Incremental changes allow validation at each step.
* Evidence: .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md (Lines 238-250)

### IP-01: Full System Rewrite

* Approach: Rewrite all 6 services in modern frameworks (Spring Boot 3, Next.js, FastAPI) with clean architecture from scratch.
* Trade-offs: Highest long-term quality, but 12-18 month timeline, requires parallel running of old and new systems, regulatory re-certification of new system
* Rejection rationale: Unacceptable risk for live banking system; SQL injection and unauthenticated admin console cannot wait 12+ months

### IP-02: Patch-Only (Minimal Changes)

* Approach: Only fix the 4 critical OWASP findings (SQL injection, admin auth, credentials, IDOR). No lifecycle improvements.
* Trade-offs: Fastest to implement (2-3 days), minimal regression risk. Leaves technical debt, documentation, CI, and fraud duplication unaddressed.
* Rejection rationale: Missed opportunity to establish engineering foundations (CI, ADRs, documentation); fraud duplication creates ongoing divergence risk; no mechanism to prevent future credential hardcoding

### IP-03: Component-by-Component Replacement

* Approach: Replace entire components one at a time (mobile-api first, then Spring, then legacy)
* Trade-offs: Each component gets full modern treatment; allows team to specialize per component
* Rejection rationale: Doesn't address cross-cutting concerns (shared credentials, duplicated fraud logic); SQL injection in legacy persists until that component's turn arrives

## Suggested Follow-On Work

Items identified during planning that fall outside current scope.

* WI-01: Force V1→bcrypt password migration — Conduct a coordinated password reset campaign for all remaining V1 (MD5) users (high)
  * Source: Research Finding #1 and DD-01
  * Dependency: Phase 1 completion (parameterized queries in place)

* WI-02: Database role separation — Create per-service DB accounts with minimum-privilege grants (high)
  * Source: DR-07, Research credential analysis
  * Dependency: Phase 3 completion (credentials externalized to env vars)

* WI-03: PCI-DSS gap analysis and remediation — Engage qualified assessor for formal compliance review (high)
  * Source: DR-01
  * Dependency: Phases 1-4 completion (security baseline established)

* WI-04: Token migration cutoff enforcement — After 90-day grace period, disable legacy token acceptance (medium)
  * Source: DD-04
  * Dependency: Phase 4 Step 4.2 deployed for 90 days

* WI-05: Henderson Rules Engine normalization — Unify account number format across all services (medium)
  * Source: DR-02
  * Dependency: Full understanding of COBOL account format logic

* WI-06: Mainframe FTP→SFTP/MQ replacement — Secure file transfer to mainframe (medium)
  * Source: DR-04
  * Dependency: Mainframe team availability and JCL modification support

* WI-07: AI categorizer PII compliance review — Legal and technical review of data sent to OpenAI API (medium)
  * Source: DR-06
  * Dependency: None (can proceed independently)

* WI-08: Centralized logging infrastructure — Deploy ELK/Loki stack, configure log rotation, aggregate across services (low)
  * Source: DR-05
  * Dependency: Phase 2 (audit logging established, needs aggregation)

* WI-09: Mobile API framework modernization — Migrate from Express 4 to modern framework with TypeScript (low)
  * Source: DR-08
  * Dependency: Phase 4 completion (current security fixes in place)

* WI-10: CSRF protection fix in TransferController — Replace static header check with proper CSRF token generation/validation (high)
  * Source: DR-09
  * Dependency: Phase 3 Step 3.3 (MOBILE_BRIDGE_TOKEN externalized)

* WI-11: Individual branch staff accounts — Replace shared branch-admin credential with per-staff authentication (high)
  * Source: DR-10
  * Dependency: Phase 2 completion (session auth and audit logging in place)

* WI-12: Correct routing number and ACH host — Fix 8-year-old incorrect constants in BankConstants.java (high)
  * Source: DR-11
  * Dependency: None (requires business confirmation of correct values before change)

* WI-13: AI categorizer model upgrade — Migrate from deprecated text-davinci-003 to gpt-3.5-turbo with chat completions API (medium)
  * Source: DR-15
  * Dependency: Phase 3 Step 3.5 (API key externalized)

* WI-14: DataSource deadlock resolution — Remove duplicate DataSource in struts-config.xml or align pool parameters (medium)
  * Source: DR-12
  * Dependency: None (investigation needed into which config is authoritative)

* WI-15: Fix balance computation disagreement — Resolve web vs mobile balance display discrepancy (JIRA-4471) (medium)
  * Source: DR-13
  * Dependency: Henderson normalization investigation (WI-05)

* WI-16: Fix thread-unsafe SimpleDateFormat — Make date formatting thread-safe to eliminate sub-cent calculation errors (medium)
  * Source: DR-14
  * Dependency: None

* WI-17: Fix batch alerting destination — Update run_nightly.sh pager alert routing to active on-call staff (low)
  * Source: DR-16
  * Dependency: Identify current on-call rotation owner
