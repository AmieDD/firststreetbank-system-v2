---
applyTo: '.copilot-tracking/changes/2026-04-30/review-findings-remediation-changes.md'
---
<!-- markdownlint-disable-file -->
# Implementation Plan: Review Findings Remediation

## Overview

Address all findings from the automated review at `.copilot-tracking/reviews/2026-04-30/repo-modernization-plan-review.md`. Fixes 1 critical, 2 major, and 5 minor findings identified during post-implementation validation.

## Objectives

### User Requirements

* Fix all SQL injection vulnerabilities identified across mobile-api, LoginAction, and AdminConsoleServlet
* Add HTTP timeouts to fraud service calls
* Fix CI configuration that silently swallows audit failures

## Context Summary

### Project Files

* mobile-api/server.js - V1 login SQL injection (line 157) — Critical
* web-legacy/src/main/java/com/firststreet/web/LoginAction.java - UPDATE SQL injection (lines 131, 154) — Major
* web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java - Helper method SQL injection — Minor
* web-spring/src/main/java/com/firststreet/spring/TransferController.java - No HTTP timeout on fraud call — Minor
* .github/workflows/ci.yml - Silent audit pass — Minor

### References

* .copilot-tracking/reviews/2026-04-30/repo-modernization-plan-review.md - Source of findings

## Implementation Checklist

### [x] Implementation Phase 1: Critical — mobile-api V1 Login SQL Injection

<!-- parallelizable: true -->

* [x] Step 1.1: Parameterize V1 login query in mobile-api/server.js
  * Details: .copilot-tracking/details/2026-04-30/review-findings-remediation-details.md (Lines 5-25)

### [x] Implementation Phase 2: Major — LoginAction UPDATE SQL Injection

<!-- parallelizable: true -->

* [x] Step 2.1: Parameterize UPDATE statements in LoginAction.java (lines 131, 154)
  * Details: .copilot-tracking/details/2026-04-30/review-findings-remediation-details.md (Lines 27-55)

### [x] Implementation Phase 3: Minor — AdminConsoleServlet Helper SQL Injection

<!-- parallelizable: true -->

* [x] Step 3.1: Parameterize dumpCustomer, dumpAccount, resetPassword, and flipOverride methods
  * Details: .copilot-tracking/details/2026-04-30/review-findings-remediation-details.md (Lines 57-100)

### [x] Implementation Phase 4: Minor — Fraud Service Call Timeouts (N/A)

<!-- parallelizable: true -->

* [x] Step 4.1: Verified — TransferController already has 2000ms connect/read timeout
* [x] Step 4.2: Verified — mobile-api already has 2000ms timeout on fraud call

### [x] Implementation Phase 5: Minor — CI Configuration Fix

<!-- parallelizable: true -->

* [x] Step 5.1: Remove `|| true` from ci.yml ai-categorizer audit
  * Details: .copilot-tracking/details/2026-04-30/review-findings-remediation-details.md (Lines 137-145)

## Dependencies

* None — all phases are independent and parallelizable

## Success Criteria

* No SQL string concatenation with user input remains in login paths
* All admin helper queries use PreparedStatement
* Fraud service HTTP calls have explicit timeouts (5 seconds)
* CI pipeline fails on ai-categorizer audit critical findings
