<!-- markdownlint-disable-file -->
# Release Changes: FirstStreet Bank System v2 — Security Remediation and Modernization

**Related Plan**: repo-modernization-plan.instructions.md
**Implementation Date**: 2026-04-30

## Summary

Remediate critical security vulnerabilities, externalize credentials, establish engineering lifecycle foundations, and begin architectural modernization of a multi-language banking monorepo.

## Changes

### Added

* docs/adr/0001-record-architecture-decisions.md - ADR template and meta-decision record
* docs/adr/0002-credential-externalization.md - Documents credential externalization approach
* docs/adr/0003-strangler-fig-modernization.md - Documents strangler fig modernization strategy
* .github/workflows/ci.yml - GitHub Actions CI pipeline (npm audit, pip-audit, secrets scan)
* fraud-service/fraud_patterns.json - Shared fraud pattern configuration (single source of truth)
* fraud-service/fraud_api.py - Real-time HTTP fraud scoring endpoint (Flask)

### Modified

* web-legacy/src/main/java/com/firststreet/web/LoginAction.java - Parameterized V1 SQL query with PreparedStatement, moved MD5 comparison to app code
* web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java - Added session-based auth gate, audit logging, query validation hardening
* web-legacy/src/main/java/com/firststreet/web/BankConstants.java - Externalized DB credentials via getRequiredProperty() helper
* mobile-api/server.js - Replaced hardcoded JWT_SECRET, DB_CONN_STRING, MOBILE_BRIDGE_TOKEN with env var lookups
* mobile-api/routes/accounts.js - Removed hardcoded credentials (bonus discovery)
* fraud-service/fraud_score.py - Replaced hardcoded DSN strings with _build_dsn() env var helper
* ai-categorizer/app.py - Externalized OPENAI_API_KEY and DB_DSN to environment variables
* web-spring/src/main/java/com/firststreet/spring/applicationContext.xml - Added PropertyPlaceholderConfigurer, replaced credentials with placeholders
* batch/run_nightly.sh - Replaced FTP and DB credentials with env vars, added fail-fast checks
* .env.example - Replaced real credentials with placeholder format
* ai-categorizer/.env.example - Replaced real credentials with placeholder format

* web-legacy/src/main/java/com/firststreet/web/AuthFilter.java - Added IDOR protection with verifyAccountOwnership helper using PreparedStatement
* web-spring/src/main/java/com/firststreet/spring/TransferController.java - Fixed reflected XSS, replaced inline fraud with HTTP service call
* mobile-api/package.json - Updated 8 dependencies to resolve critical CVEs, removed deprecated packages
* fraud-service/fraud_score.py - Replaced hardcoded regex with JSON-loaded patterns, added score_transaction_api()
* fraud-service/requirements.txt - Added flask>=3.0.0
* docs/README.md - Full rewrite documenting actual 6-component architecture
* docs/runbook.md - Consolidated contradictions into single source of truth

### Removed

* mobile-api/routes/accounts.js - Dead code removed
* mobile-api/routes/ - Empty directory removed

## Additional or Deviating Changes

* mobile-api/routes/accounts.js also contained hardcoded credentials — remediated during Phase 3 credential sweep even though it is dead code (removed in Phase 5)
* Phase 1 noted UPDATE statements in LoginAction.java (lines 129, 153) still use string concatenation — deferred to follow-on work
* Phase 2 noted SQL injection in admin helper methods (dumpCustomer, dumpAccount, etc.) — deferred to follow-on work
* AdminConsoleServlet.java has pre-existing package/directory mismatch (declares `com.firststreet.web.admin`, resides in `com/firststreet/web/`) — not introduced by our changes

## Release Summary

**Total files affected: 22** (8 added, 12 modified, 2 removed)

### Files Created
* docs/adr/0001-record-architecture-decisions.md - ADR template
* docs/adr/0002-credential-externalization.md - Credential decision record
* docs/adr/0003-strangler-fig-modernization.md - Modernization strategy record
* .github/workflows/ci.yml - CI security scan pipeline
* fraud-service/fraud_patterns.json - Shared fraud pattern config
* fraud-service/fraud_api.py - Real-time fraud scoring HTTP endpoint

### Files Modified
* web-legacy/src/main/java/com/firststreet/web/LoginAction.java - SQL injection fix
* web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java - Auth, audit, hardening
* web-legacy/src/main/java/com/firststreet/web/BankConstants.java - Credential externalization
* web-legacy/src/main/java/com/firststreet/web/AuthFilter.java - IDOR protection
* web-spring/src/main/java/com/firststreet/spring/TransferController.java - XSS fix, fraud service integration
* web-spring/src/main/java/com/firststreet/spring/applicationContext.xml - Property placeholders
* mobile-api/server.js - Credential externalization, JWT expiration, fraud service call
* mobile-api/package.json - Dependency updates (8 critical CVEs resolved)
* fraud-service/fraud_score.py - Pattern loading from JSON, API function
* fraud-service/requirements.txt - Added Flask
* ai-categorizer/app.py - Credential externalization
* batch/run_nightly.sh - Credential externalization
* .env.example - Replaced real credentials with placeholders
* ai-categorizer/.env.example - Replaced real credentials with placeholders
* docs/README.md - Full architecture rewrite
* docs/runbook.md - Consolidated to single source of truth

### Files Removed
* mobile-api/routes/accounts.js - Dead code
* mobile-api/routes/ - Empty directory

### Deployment Notes
* All services now require environment variables for credentials (see .env.example for list)
* Fraud service must run as persistent HTTP process (port 5001) for real-time scoring
* JWT tokens now expire (30 days default); legacy tokens accepted until 2026-07-30 (TOKEN_MIGRATION_CUTOFF)
* Credential rotation required for all values exposed in git history
