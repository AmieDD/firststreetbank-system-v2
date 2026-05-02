<!-- markdownlint-disable-file -->
<!-- markdown-table-prettify-ignore-start -->
# FirstStreet Core Banking Platform Modernization - Product Requirements Document (PRD)
Version 0.1 | Status Draft | Owner TBD | Team Platform Engineering | Target TBD | Lifecycle Discovery

## Progress Tracker
| Phase | Done | Gaps | Updated |
|-------|------|------|---------|
| Context | ✅ | None | 2026-05-02 |
| Problem & Users | ✅ | Persona validation | 2026-05-02 |
| Scope | Partial | Priority boundaries | 2026-05-02 |
| Requirements | Partial | NFR targets, acceptance criteria | 2026-05-02 |
| Metrics & Risks | Partial | Baselines needed | 2026-05-02 |
| Operationalization | ❌ | Full section | — |
| Finalization | ❌ | Full section | — |
Unresolved Critical Questions: 8 | TBDs: 12

## 1. Executive Summary
### Context
FirstStreet Savings & Loan operates a core retail banking platform that has evolved over 25+ years across five distinct technology generations (COBOL/1998, Java/Struts/2004, Spring/2009, Node.js/2014, Python+Flask/2019-2023). The platform serves online banking (web), mobile banking, back-office branch tooling, and automated fraud detection for retail customers.

The system currently has no assigned owner, outdated documentation, hardcoded credentials throughout, security vulnerabilities at every tier, and operational procedures that rely on tribal knowledge from staff who have left the organization.

### Core Opportunity
Modernize the FirstStreet banking platform to eliminate critical security vulnerabilities, establish operational reliability, achieve regulatory compliance, and create a maintainable architecture that can be safely evolved by the current (and future) engineering team.

### Goals
| Goal ID | Statement | Type | Baseline | Target | Timeframe | Priority |
|---------|-----------|------|----------|--------|-----------|----------|
| G-001 | Eliminate all hardcoded credentials from source control | Security | 5+ hardcoded secrets | 0 secrets in code | TBD | P0 - Critical |
| G-002 | Achieve 99.9% uptime for customer-facing services | Reliability | Unknown (no SLI/SLO) | 99.9% monthly | TBD | P0 - Critical |
| G-003 | Reduce mean-time-to-detect (MTTD) for fraud from ~24h to <15 min | Business | ~24 hours | <15 minutes | TBD | P1 - High |
| G-004 | Establish automated CI/CD pipeline with security scanning | Engineering | Manual deploys, no CI | Automated pipeline | TBD | P1 - High |
| G-005 | Remediate PII data exposure to third-party APIs (OpenAI) | Compliance | Uncontrolled PII flow | Zero PII to external APIs | TBD | P0 - Critical |
| G-006 | Consolidate authentication to a single, secure mechanism | Security | 3+ auth paths, hardcoded JWT | Centralized auth service | TBD | P1 - High |
| G-007 | Establish observability (logging, metrics, alerting) | Operations | No monitoring, 240GB log files | Structured observability | TBD | P1 - High |
| G-008 | Assign platform ownership and establish on-call rotation | Organizational | No owner, stale pager | Clear RACI, working on-call | TBD | P0 - Critical |

### Objectives (Optional)
| Objective | Key Result | Priority | Owner |
|-----------|------------|----------|-------|
| Secure the platform | Zero hardcoded secrets; all auth via secrets manager | P0 | TBD |
| Stabilize operations | Documented runbook matches reality; working alerting | P0 | TBD |
| Enable real-time fraud | Fraud scoring latency <15 min for 95th percentile | P1 | TBD |
| Modernize architecture | Service boundaries defined; database per service roadmap | P2 | TBD |

## 2. Problem Definition
### Current Situation
The FirstStreet platform is a production banking system with the following critical deficiencies:

- **No ownership**: The last documented owner (Mike Donnelly) left in 2022. No replacement was assigned.
- **Hardcoded secrets**: JWT secrets, database credentials (`WEBAPP_RW` / `Spring2019!`), and API keys (OpenAI) are committed to source control.
- **Security vulnerabilities**: SQL injection vectors, missing CSRF protection, outdated dependencies (lodash 4.11.2, Node 8), cleartext credential storage.
- **Compliance exposure**: PII (customer names, account numbers) sent to OpenAI without consent/disclosure; GDPR/CCPA implications unassessed.
- **Operational fragility**: Nightly batch fails silently; alerting routes to disconnected phone numbers; log files grow to 240GB causing OOM kills.
- **Architecture drift**: 5 technology stacks sharing one database user; no service contracts; balance calculations differ between web and mobile.
- **Documentation decay**: Runbook last verified accurate in 2014; schema file does not match production; architecture diagram missing 4 components.

### Problem Statement
The FirstStreet banking platform presents unacceptable risk to the organization across security, compliance, operational reliability, and maintainability dimensions. Without intervention, the platform faces regulatory action (PII exposure), data breach (hardcoded secrets), customer impact (silent batch failures), and engineering paralysis (no ownership, no CI/CD, no tests).

### Root Causes
* Accumulated 25 years of technical debt with no dedicated modernization investment
* Staff attrition without knowledge transfer (3+ key personnel departed without replacement)
* "Ship it" culture overriding security/compliance review (AI categorizer incident, 2023)
* Shared database credentials across all services prevent isolation and least-privilege
* No automated testing, CI/CD, or deployment guardrails

### Impact of Inaction
* **Regulatory**: PII flowing to OpenAI without disclosure; potential GLBA/CCPA violations
* **Security**: Hardcoded credentials in public-adjacent source control; single compromised secret exposes entire platform
* **Financial**: Fraud detection lag of 24h+ leaves institution exposed; overdraft fee logic may be non-compliant
* **Operational**: Next silent batch failure could produce incorrect customer statements or duplicate interest postings
* **Organizational**: Platform is unmaintainable; new hires cannot safely make changes without tribal knowledge

## 3. Users & Personas
| Persona | Goals | Pain Points | Impact |
|---------|-------|------------|--------|
| Retail Banking Customer (web) | View balances, transfer funds, pay bills | Balance discrepancies between web and mobile; no 2FA | High — primary revenue source |
| Retail Banking Customer (mobile) | Quick balance checks, mobile deposit | Expired device tokens; inconsistent balances | High — fastest-growing channel |
| Branch Operations Staff | Process transactions, manage accounts, handle exceptions | Admin console lacks audit trail; password resets incomplete | Medium — compliance dependency |
| Fraud Review Analyst | Review flagged transactions, clear false positives | Scores are 24h stale; threshold drift means noise >70 | High — loss prevention |
| Platform Engineer / Developer | Deploy changes safely, debug production issues | No CI/CD; no tests; hardcoded everything; no docs | Critical — all change flows through them |
| Compliance / Risk Officer | Ensure regulatory adherence, audit readiness | PII exposure unknown; KYC data handling undocumented | Critical — regulatory risk |
| Operations / SRE | Monitor platform health, respond to incidents | Dead alerting, no observability, 240GB log files | Critical — reliability dependency |

## 4. Scope
### In Scope
* Credential externalization (secrets manager adoption across all 5 services)
* Authentication consolidation (single auth mechanism, JWT rotation, token expiry)
* PII remediation (remove PII flow to OpenAI; implement data masking)
* Observability foundation (structured logging, health checks, alerting)
* Runbook modernization (align documentation with actual system behavior)
* CI/CD pipeline establishment (build, test, scan, deploy)
* Fraud service real-time path (enable the existing `fraudBridge` bean)
* Database credential isolation (per-service DB users with least-privilege)

### Out of Scope (justify if empty)
* Full COBOL mainframe replacement (separate multi-year initiative)
* Complete Java/Struts to modern framework rewrite (phase 2+)
* Mobile app native UI redesign (separate product initiative)
* Customer-facing feature additions (stabilize before extending)
* Database engine migration away from DB2 (infrastructure initiative)

### Assumptions
* The organization will fund a dedicated platform modernization team
* Access to production infrastructure for credential rotation is available
* A secrets management solution (e.g., HashiCorp Vault, Azure Key Vault) is approved
* Regulatory counsel is available to assess PII exposure remediation priority
* The existing `fraudBridge` bean in Spring can be enabled with configuration-only changes

### Constraints
* Must maintain 24/7 banking operations during migration (zero-downtime requirement)
* COBOL mainframe communication via FTP/JCL cannot be changed (mainframe team dependency)
* Legacy Java module requires Java 1.4 (cannot upgrade without rewrite)
* Shared `WEBAPP_RW` database user is embedded in COBOL — credential split requires mainframe coordination
* No existing test suite — changes carry high regression risk

## 5. Product Overview
### Value Proposition
A secure, observable, and maintainable banking platform that protects customer data, enables safe engineering velocity, satisfies regulatory requirements, and positions the organization for future capability delivery.

### Differentiators (Optional)
* Phased modernization approach — deliver security improvements without full rewrite
* Leverage existing investments (fraudBridge, Spring controllers) rather than rebuild
* Operational stabilization as a prerequisite to feature development

### UX / UI (Conditional)
No customer-facing UX changes in initial scope. Internal tooling (admin console, monitoring dashboards) are in scope. | UX Status: Not started

## 6. Functional Requirements
| FR ID | Title | Description | Goals | Personas | Priority | Acceptance | Notes |
|-------|-------|------------|-------|----------|----------|-----------|-------|
| FR-001 | Secrets Externalization | Move all hardcoded credentials (JWT secret, DB passwords, OpenAI key) to a secrets manager with rotation support | G-001 | Platform Engineer | P0 | Zero secrets in source; automated rotation verified | 5+ locations identified |
| FR-002 | Per-Service Database Users | Create dedicated DB users per service with minimum required privileges | G-001, G-006 | Platform Engineer, SRE | P1 | Each service uses unique credentials; WEBAPP_RW deprecated | Requires mainframe coordination for COBOL |
| FR-003 | JWT Token Rotation | Implement JWT key rotation with configurable expiry; deprecate static secret | G-006 | Customer (mobile), Platform Engineer | P0 | Tokens expire; rotation does not cause outages | Current token: never expires |
| FR-004 | PII Masking for AI Categorizer | Strip or mask customer PII before sending transaction descriptions to OpenAI | G-005 | Compliance Officer, Customer | P0 | Zero PII in API payloads; audit log of masking | Currently sends raw descriptions |
| FR-005 | Real-Time Fraud Scoring | Enable synchronous fraud scoring via the existing fraudBridge bean in Spring | G-003 | Fraud Analyst, Customer | P1 | Fraud scores available within 15 min of transaction | Bean exists but `FEATURE_FRAUD_REALTIME=false` |
| FR-006 | Structured Logging | Replace unstructured file logging with structured (JSON) log output across all services | G-007 | SRE, Platform Engineer | P1 | All services emit JSON logs; log rotation configured | Current: 240GB unrotated files |
| FR-007 | Health Check Standardization | Implement `/health` endpoints on all services with dependency checks | G-002, G-007 | SRE | P1 | All 5 services have health endpoints; automated monitoring | AI categorizer has no DNS entry |
| FR-008 | Alerting Modernization | Replace dead pager routing with functional alerting (PagerDuty, OpsGenie, or equivalent) | G-002, G-008 | SRE | P0 | Alerts reach on-call within 5 min; no dead routes | Current: routes to tire shop |
| FR-009 | CI/CD Pipeline | Establish automated build, test, security scan, and deploy pipeline | G-004 | Platform Engineer | P1 | All commits trigger pipeline; security scan gates deployment | No existing CI/CD |
| FR-010 | Runbook Alignment | Rewrite operations runbook to match actual system behavior and contacts | G-008 | SRE, Operations | P1 | Runbook verified against production; quarterly review cadence | Last verified: 2014 |
| FR-011 | SQL Injection Remediation | Replace all string-concatenated SQL queries with parameterized queries | G-001 | Platform Engineer, Customer | P0 | Zero string-concat SQL; validated by SAST scan | mobile-api has mixed patterns |
| FR-012 | Dependency Updates | Update critical vulnerable dependencies (lodash, Node.js runtime, etc.) | G-004 | Platform Engineer | P1 | No known critical CVEs in dependency tree | lodash 4.11.2 → 4.17.x+; Node 8 → LTS |

### Feature Hierarchy (Optional)
```plain
Platform Modernization
├── Security Hardening (P0)
│   ├── FR-001 Secrets Externalization
│   ├── FR-003 JWT Token Rotation
│   ├── FR-004 PII Masking
│   └── FR-011 SQL Injection Remediation
├── Operational Stability (P0-P1)
│   ├── FR-006 Structured Logging
│   ├── FR-007 Health Checks
│   ├── FR-008 Alerting Modernization
│   └── FR-010 Runbook Alignment
├── Engineering Enablement (P1)
│   ├── FR-002 Per-Service DB Users
│   ├── FR-009 CI/CD Pipeline
│   └── FR-012 Dependency Updates
└── Capability Enhancement (P1)
    └── FR-005 Real-Time Fraud Scoring
```

## 7. Non-Functional Requirements
| NFR ID | Category | Requirement | Metric/Target | Priority | Validation | Notes |
|--------|----------|------------|--------------|----------|-----------|-------|
| NFR-001 | Security | No secrets in source control | 0 hardcoded credentials | P0 | SAST scan + manual review | Currently 5+ |
| NFR-002 | Security | All database connections use least-privilege accounts | Per-service credentials; no shared admin | P1 | Credential audit | Currently 1 shared user |
| NFR-003 | Performance | Mobile API response time < 500ms p95 | 500ms p95 | P1 | Load test | No current baseline |
| NFR-004 | Reliability | Platform uptime 99.9% monthly | ≤43 min unplanned downtime/month | P1 | SLI dashboard | No current measurement |
| NFR-005 | Scalability | Mobile API handles 10x current peak traffic | TBD requests/sec | P2 | Load test | Connection pooling needed |
| NFR-006 | Security | OWASP Top 10 compliance | Zero critical/high findings | P0 | Annual pen test + SAST | SQL injection present |
| NFR-007 | Observability | Mean-time-to-detect < 5 min for service degradation | 5 min MTTD | P1 | Incident drill | Currently no detection |
| NFR-008 | Maintainability | All services have automated test coverage > 60% | 60% line coverage | P2 | CI pipeline metrics | Currently 0% |
| NFR-009 | Compliance | Zero PII transmitted to external APIs without masking | 0 PII fields in external payloads | P0 | Data flow audit | AI categorizer violation |
| NFR-010 | Reliability | Nightly batch completes with exit=0 or triggers immediate alert | 100% alerting for failures | P0 | Alert verification | Currently silent failures |
| NFR-011 | Security | Authentication tokens expire within 24 hours | Max token lifetime: 24h | P1 | Auth service config | Currently: never expire |
| NFR-012 | Accessibility | Admin console meets WCAG 2.1 AA | AA compliance | P2 | Accessibility audit | Not currently assessed |

Categories: Performance, Reliability, Scalability, Security, Privacy, Accessibility, Observability, Maintainability.

## 8. Data & Analytics (Conditional)
### Inputs
- Customer transaction data (TRANSACTION table via DB2)
- Customer PII (CUSTOMER_MASTER table)
- External fraud signals (currently none; future integration point)
- OpenAI API responses (transaction categorization)

### Outputs / Events
- Fraud scores (written to TRANSACTION.FRAUD_SCORE, CUSTOMER_MASTER.FRAUD_SCORE)
- Transaction categories (written to TRANSACTION.CATEGORY_CD)
- Customer statements (generated by nightly batch)
- Override/exception flags (OVERRIDE_FLAG accounts)

### Instrumentation Plan
| Event | Trigger | Payload | Purpose | Owner |
|-------|---------|--------|---------|-------|
| auth.login.success | Successful auth | user_id, channel, timestamp | Security audit | TBD |
| auth.login.failure | Failed auth | user_id, channel, reason, ip | Threat detection | TBD |
| fraud.score.computed | Fraud run completes | transaction_count, avg_score, flagged_count | Operational health | TBD |
| batch.step.complete | Each nightly step | step_name, duration_ms, exit_code | Batch monitoring | TBD |
| batch.step.failure | Nightly step fails | step_name, error, elapsed_ms | Incident alerting | TBD |
| pii.external.request | Data sent externally | service_name, masked_field_count, destination | Compliance audit | TBD |

### Metrics & Success Criteria
| Metric | Type | Baseline | Target | Window | Source |
|--------|------|----------|--------|--------|--------|
| Hardcoded secrets count | Security | 5+ | 0 | Continuous | SAST scan |
| Mean fraud detection latency | Business | ~24 hours | <15 minutes | Rolling 7d | Fraud service logs |
| Platform uptime | Reliability | Unknown | 99.9% | Monthly | Health checks |
| Incident MTTD | Operations | Unknown (hours+) | <5 minutes | Per incident | Alert timestamps |
| Nightly batch success rate | Reliability | Unknown | >99% | Monthly | Batch logs |
| PII exposure incidents | Compliance | Ongoing | 0 | Monthly | Data flow audit |

## 9. Dependencies
| Dependency | Type | Criticality | Owner | Risk | Mitigation |
|-----------|------|------------|-------|------|-----------|
| DB2 Mainframe (COBOL) | Infrastructure | Critical | Mainframe team | FTP/JCL interface is fragile; credential change requires coordination | Coordinate credential rotation schedule |
| OpenAI API | External Service | Medium | AI/ML team (TBD) | Rate limits; PII exposure; cost | Implement proxy with masking and caching |
| Secrets Manager (TBD) | New Infrastructure | High | Platform Engineering | Must be selected, procured, deployed | Evaluate HashiCorp Vault, Azure Key Vault |
| CI/CD Platform (TBD) | New Infrastructure | High | Platform Engineering | Must be selected and configured | Evaluate GitHub Actions, Azure DevOps |
| Monitoring Platform (TBD) | New Infrastructure | High | SRE | Must be selected and configured | Evaluate Datadog, Azure Monitor, Grafana |
| Mainframe Team | Organizational | High | TBD | Coordination required for COBOL credential changes | Early engagement; phased approach |
| Compliance/Legal | Organizational | Critical | Legal | PII exposure assessment needed | Engage immediately for risk assessment |

## 10. Risks & Mitigations
| Risk ID | Description | Severity | Likelihood | Mitigation | Owner | Status |
|---------|-------------|---------|-----------|-----------|-------|--------|
| R-001 | Credential rotation causes production outage | High | Medium | Phased rotation with canary; rollback plan | TBD | Open |
| R-002 | COBOL batch incompatible with new DB credentials | High | Medium | Coordinate with mainframe team; test in staging | TBD | Open |
| R-003 | No test coverage means any change risks regression | High | High | Add integration tests for critical paths before changes | TBD | Open |
| R-004 | Regulatory action before PII remediation completes | Critical | Medium | Prioritize PII masking; engage legal immediately | TBD | Open |
| R-005 | Key person dependency — remaining staff may leave | High | Medium | Document all tribal knowledge; cross-train | TBD | Open |
| R-006 | Real-time fraud scoring impacts transaction latency | Medium | Medium | Circuit breaker pattern; async fallback | TBD | Open |
| R-007 | Budget/staffing not approved for modernization | Critical | Unknown | Executive briefing with risk quantification | TBD | Open |
| R-008 | Balance discrepancy between web/mobile worsens during migration | High | Low | Reconciliation checks before each phase | TBD | Open |

## 11. Privacy, Security & Compliance
### Data Classification
- **Highly Sensitive**: SSN, TIN, account numbers, balances, transaction history
- **Sensitive**: Customer names, addresses, phone numbers, email, DOB
- **Internal**: Fraud scores, risk ratings, system logs
- **Public**: None

### PII Handling
Currently non-compliant. PII (customer names, account numbers, merchant details) flows to OpenAI via the AI categorizer without masking, consent, or disclosure. Transaction descriptions sent in cleartext. No data processing agreement in place with OpenAI for banking PII.

### Threat Considerations
- **Credential Exposure**: Hardcoded credentials in source control (JWT secret, DB password, OpenAI key) — any repository access grants full system access
- **SQL Injection**: String-concatenated queries in mobile-api allow potential data exfiltration
- **Session Hijacking**: JWT tokens never expire; static secret means forged tokens possible
- **Insider Threat**: Single shared DB user means no audit trail per service
- **Supply Chain**: Outdated dependencies (lodash, Node.js 8) with known CVEs

### Regulatory / Compliance (Conditional)
| Regulation | Applicability | Action | Owner | Status |
|-----------|--------------|--------|-------|--------|
| GLBA (Gramm-Leach-Bliley) | Financial institution — mandatory | Assess PII safeguards; remediate AI categorizer | Compliance | Not started |
| CCPA/CPRA | California customers | Assess data sharing with OpenAI; disclosure requirements | Legal | Not started |
| PCI DSS | If card data in scope | Determine if transaction data includes card numbers | Compliance | Not assessed |
| SOX | Financial reporting integrity | Assess batch process controls; balance reconciliation | Audit | Not started |
| FFIEC Guidelines | Banking IT examination | Assess all security controls; prepare for examination | Compliance | Not started |

## 12. Operational Considerations
| Aspect | Requirement | Notes |
|--------|------------|-------|
| Deployment | Zero-downtime deployment for customer-facing services | Currently manual; no rollback capability |
| Rollback | Each phase must have documented rollback procedure | Credential rotation is particularly sensitive |
| Monitoring | All services emit health signals; central dashboard | Currently no monitoring exists |
| Alerting | Functional on-call rotation with <5 min alert delivery | Currently routes to disconnected number |
| Support | Tier 1/2/3 escalation path documented and tested | Currently no escalation path |
| Capacity Planning | Establish baseline traffic patterns and growth projections | No current metrics |

## 13. Rollout & Launch Plan
### Phases / Milestones
| Phase | Date | Gate Criteria | Owner |
|-------|------|--------------|-------|
| Phase 0: Assessment & Planning | TBD | Team formed; dependencies identified; risks assessed | TBD |
| Phase 1: Security Critical (P0) | TBD | Secrets externalized; PII masking active; SQL injection fixed | TBD |
| Phase 2: Operational Stability | TBD | Observability active; alerting functional; runbook current | TBD |
| Phase 3: Engineering Enablement | TBD | CI/CD active; per-service credentials; dependency updates | TBD |
| Phase 4: Capability Enhancement | TBD | Real-time fraud scoring; performance baselines established | TBD |

### Feature Flags (Conditional)
| Flag | Purpose | Default | Sunset Criteria |
|------|---------|--------|----------------|
| FEATURE_FRAUD_REALTIME | Enable synchronous fraud scoring in Spring controllers | false (existing) | Stable for 30 days in production |
| FEATURE_NEW_AUTH | Route auth through new consolidated service | false | Old auth fully deprecated |
| FEATURE_PII_MASKING | Enable PII stripping before external API calls | true (on deploy) | Permanent — no sunset |

### Communication Plan (Optional)
TBD — Requires stakeholder identification and regulatory counsel engagement.

## 14. Open Questions
| Q ID | Question | Owner | Deadline | Status |
|------|----------|-------|---------|--------|
| Q-001 | What secrets management solution has been approved (or can be)? | Platform Engineering | TBD | Open |
| Q-002 | Has legal assessed the PII exposure to OpenAI? What is the liability? | Legal/Compliance | TBD | Open |
| Q-003 | Is there budget/headcount for a dedicated modernization team? | Engineering Leadership | TBD | Open |
| Q-004 | What is the current actual uptime? (No monitoring exists) | SRE | TBD | Open |
| Q-005 | Can the mainframe team support credential rotation coordination? | Mainframe Team Lead | TBD | Open |
| Q-006 | What is the mobile API current peak traffic? | SRE | TBD | Open |
| Q-007 | Are there any in-progress regulatory examinations? | Compliance | TBD | Open |
| Q-008 | What is the organization's risk appetite for phased vs big-bang remediation? | CTO/CISO | TBD | Open |

## 15. Changelog
| Version | Date | Author | Summary | Type |
|---------|------|-------|---------|------|
| 0.1 | 2026-05-02 | PRD Builder (AI-assisted) | Initial draft from codebase analysis | Created |

## 16. References & Provenance
| Ref ID | Type | Source | Summary | Conflict Resolution |
|--------|------|--------|---------|--------------------|
| REF-001 | Codebase | docs/README.md | Platform architecture and component overview | — |
| REF-002 | Codebase | docs/runbook.md | Operational procedures (known stale since 2014) | Code takes precedence per runbook header |
| REF-003 | Codebase | CHANGELOG.md | Version history and known issues | — |
| REF-004 | Codebase | mobile-api/server.js | Mobile API implementation; hardcoded secrets identified | — |
| REF-005 | Codebase | fraud-service/fraud_score.py | Fraud scoring implementation; batch architecture | — |
| REF-006 | Codebase | ai-categorizer/app.py | AI categorizer; PII exposure; hardcoded OpenAI key | — |
| REF-007 | Codebase | db/schema/01_schema.sql | Database schema; data model; column history | — |
| REF-008 | Codebase | batch/run_nightly.sh | Nightly orchestration; failure handling; dependencies | — |

### Citation Usage
All findings in this PRD are derived from direct analysis of the repository source code, inline documentation, and operational runbooks. No external references were consulted.

## 17. Appendices (Optional)
### Glossary
| Term | Definition |
|------|-----------|
| COBOL Core Ledger | The mainframe COBOL component (DLYBAL01) that is the source of truth for all balances |
| fraudBridge | A Spring bean that was wired but never enabled for real-time fraud scoring |
| WEBAPP_RW | The shared database user used by all services (a key security risk) |
| OVERRIDE_FLAG | A compliance-mandated flag on specific accounts requiring special processing |
| Nightly Batch | The 5-step orchestration (run_nightly.sh) that processes daily banking operations |

### Additional Notes
- This PRD was generated from codebase analysis of the FirstStreet Savings & Loan synthetic brownfield teaching repository
- All credentials, names, SSNs, and company references in the repository are fictional
- Vulnerabilities identified are intentional teaching examples within the repository

Generated 2026-05-02 by PRD Builder (mode: codebase-analysis)
<!-- markdown-table-prettify-ignore-end -->
