---
applyTo: '.copilot-tracking/changes/2026-04-30/repo-modernization-changes.md'
---
<!-- markdownlint-disable-file -->
# Implementation Plan: FirstStreet Bank System v2 — Security Remediation and Modernization

## Overview

Remediate critical security vulnerabilities, externalize credentials, establish engineering lifecycle foundations, and begin incremental architectural modernization of a 22-year-old multi-language banking monorepo.

## Objectives

### User Requirements

* Remediate all P0 security findings (SQL injection, exposed secrets, unauthenticated admin) — Source: Research Priority Matrix, Security Findings #1-#6
* Externalize hardcoded credentials from source into environment variables — Source: Research Scenario 1, Finding #3
* Establish CI/CD pipeline with dependency scanning — Source: Research Lifecycle Assessment, Fragmentation Point #1
* Consolidate fragmented fraud detection into unified service — Source: Research Scenario 4, Duplicated Logic #1/#3
* Unify authentication/authorization model — Source: Research Scenario 3, Findings #6-#8
* Document architecture as-is and target state — Source: User requirement for lifecycle coherence

### Derived Objectives

* Remove dead code (`routes/accounts.js`) to reduce maintenance surface — Derived from: Research finding that dead code misleads test coverage
* Update npm dependencies to resolve 8 critical CVEs — Derived from: Research Finding #13, P1 priority
* Create Architecture Decision Records (ADRs) folder — Derived from: Research lifecycle assessment showing no ADRs exist
* Establish runbook accuracy verification process — Derived from: Research showing all runbook procedures differ from reality
* Address PII-to-OpenAI compliance gap — Derived from: Research Finding #10, regulatory risk

## Context Summary

### Project Files

* web-legacy/src/main/java/com/firststreet/web/LoginAction.java - SQL injection vulnerability in V1 auth path
* web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java - Unauthenticated admin console with arbitrary SQL
* web-legacy/src/main/java/com/firststreet/web/AuthFilter.java - Missing authorization (IDOR)
* web-legacy/src/main/java/com/firststreet/web/BankConstants.java - Hardcoded credentials (847 references)
* web-spring/src/main/java/com/firststreet/spring/TransferController.java - CSRF bypass, XSS, duplicate fraud
* web-spring/src/main/java/com/firststreet/spring/applicationContext.xml - Hardcoded credentials, stale connections
* mobile-api/server.js - Hardcoded JWT secret, DB creds, non-expiring tokens
* mobile-api/routes/accounts.js - Dead code (duplicates server.js)
* mobile-api/package.json - 47 vulnerabilities (8 critical)
* fraud-service/fraud_score.py - Hardcoded credentials, copy-pasted regex
* ai-categorizer/app.py - Hardcoded OpenAI key, PII exposure
* batch/run_nightly.sh - Hardcoded FTP credentials, alerting to departed employee
* .env.example - Contains production credentials, loaded by nothing
* db/procs/sp_calc_interest_v3.sql - Interest calculation with known bugs
* db/procs/sp_assess_overdraft_fees.sql - Overdraft logic with compliance gaps
* docs/README.md - Outdated (last meaningful update 2019)
* docs/runbook.md - Self-contradicting (last verified 2014)

### References

* .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md - Primary research document

### Standards References

* OWASP Top 10 2021 — Security vulnerability classification
* PCI-DSS — Payment card industry data security standard (banking context)

## Implementation Checklist

### [x] Implementation Phase 1: P0 Security — SQL Injection Fix

<!-- parallelizable: true -->

* [x] Step 1.1: Parameterize V1 login SQL query in LoginAction.java
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 17-47)
* [x] Step 1.2: Validate fix compiles and V1 auth path still functions
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 49-58)

### [x] Implementation Phase 2: P0 Security — Admin Console Authentication

<!-- parallelizable: true -->

* [x] Step 2.1: Add session-based authentication check to AdminConsoleServlet
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 62-97)
* [x] Step 2.2: Add audit logging for all admin actions
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 99-118)
* [x] Step 2.3: Restrict admin to authenticated branch staff with role check
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 120-135)

### [x] Implementation Phase 3: P0 Security — Credential Removal from Source

<!-- parallelizable: true -->

* [x] Step 3.1: Remove production credentials from .env.example (replace with placeholders)
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 139-158)
* [x] Step 3.2: Refactor BankConstants.java to read DB credentials from system properties
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 160-195)
* [x] Step 3.3: Refactor mobile-api/server.js to read credentials from environment
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 197-230)
* [x] Step 3.4: Refactor fraud-service/fraud_score.py to read credentials from environment
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 232-258)
* [x] Step 3.5: Refactor ai-categorizer/app.py to read credentials from environment
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 260-290)
* [x] Step 3.6: Refactor applicationContext.xml to use property placeholders
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 292-315)
* [x] Step 3.7: Refactor batch/run_nightly.sh to read credentials from environment
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 317-340)

### [x] Implementation Phase 4: P1 Security — Authorization and Token Hardening

<!-- parallelizable: false -->

* [x] Step 4.1: Add account ownership verification to AuthFilter
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 344-380)
* [x] Step 4.2: Add JWT expiration to mobile-api token generation
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 382-415)
* [x] Step 4.3: Fix reflected XSS in TransferController error view
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 417-435)
* [x] Step 4.4: Update npm dependencies to resolve critical CVEs
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 437-460)

### [x] Implementation Phase 5: Engineering Lifecycle Foundations

<!-- parallelizable: true -->

* [x] Step 5.1: Create ADR folder with initial decision records
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 464-505)
* [x] Step 5.2: Create GitHub Actions CI workflow (lint + dependency scan)
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 507-555)
* [x] Step 5.3: Update docs/README.md to reflect actual architecture
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 557-595)
* [x] Step 5.4: Update docs/runbook.md to remove contradictions
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 597-625)
* [x] Step 5.5: Remove dead code (routes/accounts.js) and update test
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 627-645)

### [x] Implementation Phase 6: Fraud Service Consolidation

<!-- parallelizable: false -->

* [x] Step 6.1: Extract shared fraud regex into configuration file
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 649-680)
* [x] Step 6.2: Add real-time HTTP scoring endpoint to fraud-service
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 682-720)
* [x] Step 6.3: Replace inline fraud check in TransferController with service call
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 722-750)
* [x] Step 6.4: Replace regex fraud check in mobile-api with service call
  * Details: .copilot-tracking/details/2026-04-30/repo-modernization-details.md (Lines 752-775)

### [x] Implementation Phase 7: Validation

<!-- parallelizable: false -->

* [x] Step 7.1: Run full project validation
  * Verify all Java compilation (Ant for legacy, Maven for Spring)
  * Verify Node.js starts without credential errors (with env vars set)
  * Verify Python services start without credential errors (with env vars set)
  * Run existing mocha tests
  * Run GitHub Actions workflow locally (act or equivalent)
* [x] Step 7.2: Fix minor validation issues
  * Iterate on compilation errors and configuration issues
  * Apply fixes directly when corrections are straightforward
* [x] Step 7.3: Report blocking issues
  * Document issues requiring additional research (e.g., mainframe FTP replacement)
  * Provide next steps for items deferred to future phases
  * Flag if credential rotation requires production coordination

## Planning Log

See .copilot-tracking/plans/logs/2026-04-30/repo-modernization-log.md for discrepancy tracking, implementation paths considered, and suggested follow-on work.

## Dependencies

* Java 1.4 SDK (legacy module compilation)
* Java 8 SDK (Spring module compilation)
* Apache Ant 1.6+ (legacy build)
* Maven 2.2.1+ (Spring build)
* Node.js 14+ (mobile-api; upgrading from 8)
* Python 3.6+ (fraud-service, ai-categorizer)
* GitHub Actions (CI/CD pipeline)
* Access to production environment for credential rotation coordination

## Success Criteria

* All P0 security findings resolved (SQL injection patched, admin console authenticated, credentials removed from source) — Traces to: Research Findings #1, #3, #4, #5
* All services read credentials from environment variables, not source code — Traces to: Research Scenario 1
* GitHub Actions CI pipeline runs on every push (lint + npm audit + dependency scan) — Traces to: Research Lifecycle Assessment
* Documentation reflects actual 6-component architecture — Traces to: Research Documentation vs Reality table
* Fraud detection has single source of truth for rule patterns — Traces to: Research Scenario 4, Duplicated Logic #1
* JWT tokens have configurable expiration with graceful migration — Traces to: Research Finding #7
* No critical npm CVEs remain — Traces to: Research Finding #13
* ADR folder established with initial architectural decisions documented — Traces to: Research Lifecycle Assessment
