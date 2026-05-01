<!-- markdownlint-disable-file -->
# Release Changes: Review Findings Remediation

**Related Plan**: review-findings-remediation-plan.instructions.md
**Implementation Date**: 2026-04-30

## Summary

Addresses all actionable findings from the automated post-implementation review. Fixes 1 critical SQL injection in mobile-api, 1 major SQL injection in LoginAction, 2 minor SQL injection sets in AdminConsoleServlet, and 1 minor CI configuration issue. Phase 4 (fraud service timeouts) required no changes as timeouts were already implemented during the original plan.

## Changes

### Modified

* mobile-api/server.js - Parameterized V1 login query (line ~157): replaced string concatenation `"WHERE USERNAME = '" + username + "'"` with bind-parameter query `WHERE USERNAME = ? AND PASSWORD_HASH = ?`
* web-legacy/src/main/java/com/firststreet/web/LoginAction.java - Converted both UPDATE statements (success: LAST_LOGIN, failure: FAILED_ATTEMPTS) from `Statement` with string concatenation to `PreparedStatement` with `setString()` bind parameters
* web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java - Parameterized all 4 helper methods (`dumpCustomer`, `dumpAccount`, `resetPassword`, `flipOverride`) using `PreparedStatement`; added `import java.sql.PreparedStatement`
* .github/workflows/ci.yml - Removed `|| true` from ai-categorizer pip-audit command; replaced with `--desc` flag so audit failures properly fail the CI pipeline

## Additional or Deviating Changes

* Phase 4 (Fraud Service Timeouts) — No code changes applied
  * TransferController.java already had `conn.setConnectTimeout(2000)` and `conn.setReadTimeout(2000)` from original Phase 6 implementation
  * mobile-api/server.js fraud call already had `timeout: 2000` option configured
  * Finding Q4 in the review was incorrect — timeouts were already present
* AdminConsoleServlet `flipOverride` method was also parameterized (not listed in review finding Q3 but same pattern)
  * Ensures complete remediation of all injectable helper methods in the file

## Release Summary

Total files affected: 4 (all modified, none added or removed)

| File | Type | Purpose |
|------|------|---------|
| mobile-api/server.js | Modified | Critical SQL injection fix in V1 login endpoint |
| web-legacy/.../LoginAction.java | Modified | Major SQL injection fix in both UPDATE statements |
| web-legacy/.../AdminConsoleServlet.java | Modified | Minor SQL injection fix in 4 admin helper methods + import |
| .github/workflows/ci.yml | Modified | CI hardening — audit failures now break the build |

Deployment notes: No infrastructure changes, no dependency updates, no schema changes. All fixes are code-level parameterization and configuration corrections. Safe to deploy independently.
