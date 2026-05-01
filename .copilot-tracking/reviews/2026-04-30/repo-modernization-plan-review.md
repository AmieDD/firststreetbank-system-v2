<!-- markdownlint-disable-file -->
# Review Log: FirstStreet Bank System v2 — Security Remediation and Modernization

## Metadata

| Field | Value |
|-------|-------|
| Review Date | 2026-04-30 |
| Plan Path | .copilot-tracking/plans/2026-04-30/repo-modernization-plan.instructions.md |
| Changes Log | .copilot-tracking/changes/2026-04-30/repo-modernization-changes.md |
| Research | .copilot-tracking/research/2026-04-30/repo-technical-assessment-research.md |
| Reviewer | Task Reviewer (automated) |

## Validation Summary

| Category | Critical | Major | Minor |
|----------|----------|-------|-------|
| RPI Validation | 0 | 1 | 4 |
| Implementation Quality | 1 | 1 | 3 |
| **Total** | **1** | **2** | **7** |

## Phase Validation Status

| Phase | Description | Status | Notes |
|-------|-------------|--------|-------|
| 1 | SQL Injection Fix | PASS | SELECT fixed; UPDATE injection deferred (acknowledged) |
| 2 | Admin Console Auth | PASS | Session gate + audit + SELECT restriction |
| 3 | Credential Removal | PASS | All 7 files externalized, fail-fast |
| 4 | Auth & Token Hardening | PASS | IDOR, JWT expiry, XSS fix, npm updates |
| 5 | Lifecycle Foundations | PASS | ADRs, CI, README, runbook, dead code removed |
| 6 | Fraud Consolidation | PASS | JSON config, Flask endpoint, service calls |
| 7 | Validation | PASS | Syntax checks pass, no credential exposure |

## RPI Validation Findings

### Source: `.copilot-tracking/reviews/rpi/2026-04-30/repo-modernization-plan-001-validation.md`

| # | Severity | Phase | Finding |
|---|----------|-------|---------|
| 1 | Major | 1 | **LoginAction.java UPDATE statements still use string concatenation** (lines 131, 154). Same user-controlled `username` variable. Deferred but represents residual SQL injection risk. |
| 2 | Minor | 2 | Admin helper methods (`dumpCustomer`, `dumpAccount`, `resetPassword`) still use string concatenation for SQL. Mitigated by auth gate but still injectable by authenticated admins. |
| 3 | Minor | 3 | `BankConstants.DB_URL` fallback default includes hostname `corebank-prd-01.firststreet.local` — leaks internal infrastructure naming in source. |

### Source: `.copilot-tracking/reviews/rpi/2026-04-30/repo-modernization-plan-004-validation.md`

| # | Severity | Phase | Finding |
|---|----------|-------|---------|
| 4 | Minor | 4 | `AuthFilter.verifyAccountOwnership()` fails open on DB error (returns `true`). Acceptable for availability but should be monitored. |
| 5 | Minor | 4 | `express-session` (1.13.0) and `cookie-parser` (1.4.1) remain at old pinned versions. |

## Implementation Quality Findings

| # | Severity | Category | File | Finding | Recommendation |
|---|----------|----------|------|---------|----------------|
| Q1 | Critical | Security | mobile-api/server.js:157 | **V1 login SQL injection in mobile-api** — `"WHERE USERNAME = '" + username + "' AND PASSWORD_HASH = '" + md5 + "'"` uses string concatenation with user input. This was NOT addressed by the plan (plan Phase 1 only covers LoginAction.java). | Parameterize to `WHERE USERNAME = ? AND PASSWORD_HASH = ?` with bind parameters. |
| Q2 | Major | Resource Mgmt | AuthFilter.java:111-113 | `verifyAccountOwnership()` opens a new JDBC connection per request via `DriverManager.getConnection()`. On ~90 req/s this creates connection churn. No connection pooling. | Use JNDI DataSource or connection pool. Note: this is a pre-existing pattern but now called more frequently. |
| Q3 | Minor | Security | AdminConsoleServlet.java:185-189 | `resetPassword()` still uses `Statement.executeUpdate()` with string-concatenated username. Authenticated-only but injectable. | Convert to PreparedStatement. |
| Q4 | Minor | Error Handling | TransferController.java:281-316 | `checkFraudService()` fail-open pattern has no timeout configured for HTTP connection. Could block indefinitely on hung service. | Add connection/read timeout (e.g., 5s). |
| Q5 | Minor | Configuration | ci.yml:30 | `pip-audit -r requirements.txt || true` for ai-categorizer silently passes even on critical findings. | Remove `|| true` or change to `--audit-level=critical`. |

## Validation Commands

| Command | Target | Result |
|---------|--------|--------|
| `node --check server.js` | mobile-api/server.js | PASS |
| `python -c "import ast; ast.parse(...)"` | fraud_score.py | PASS |
| `python -c "import ast; ast.parse(...)"` | fraud_api.py | PASS |
| `python -c "import ast; ast.parse(...)"` | ai-categorizer/app.py | PASS |
| `bash -n run_nightly.sh` | batch/run_nightly.sh | PASS |
| `python -c "import yaml; yaml.safe_load(...)"` | .github/workflows/ci.yml | PASS |
| `python -c "import json; json.load(...)"` | fraud_patterns.json | PASS |
| `python -c "import json; json.load(...)"` | mobile-api/package.json | PASS |
| `grep` credential scan | All source files | PASS (no hardcoded credentials found) |
| VS Code diagnostics | server.js, fraud_api.py, fraud_score.py | No errors |

**Java compilation**: Not validated (no Java SDK available in environment). Requires CI pipeline execution.

## Missing Work / Deviations

### Items Plan Explicitly Deferred

1. LoginAction.java UPDATE statement SQL injection (lines 131, 154)
2. AdminConsoleServlet helper method SQL injection (dumpCustomer, dumpAccount, resetPassword)
3. Weight re-tuning for fraud scoring model

### Items Not Covered by Plan (Discovered During Review)

1. **Critical: mobile-api/server.js V1 login SQL injection (line 157)** — The plan only fixes LoginAction.java's V1 path. The mobile-api has an identical vulnerability in its own V1 login fallback.
2. AuthFilter opens new DB connection per request (performance concern at scale)
3. No HTTP timeout on fraud service calls from TransferController or mobile-api
4. CI workflow silently passes ai-categorizer audit failures

## Follow-Up Recommendations

### Immediate (before production deployment)

1. **Fix mobile-api V1 login SQL injection** (Critical — same class of vulnerability the plan was designed to remediate, missed in mobile-api path)

### Short-term (within next sprint)

2. Parameterize LoginAction.java UPDATE statements (lines 131, 154)
3. Parameterize AdminConsoleServlet helper methods
4. Add HTTP timeouts to fraud service calls (TransferController + mobile-api)
5. Remove `|| true` from ci.yml ai-categorizer scan

### Medium-term (follow-on work)

6. Connection pooling for AuthFilter IDOR checks
7. Update `express-session` and `cookie-parser` to current versions
8. Remove legacy token fallback after 2026-07-30
9. Replace deprecated `request` npm package

## Overall Status

**⚠️ Needs Rework** — 1 critical finding (mobile-api V1 login SQL injection at server.js:157) requires remediation before production deployment. All plan items were correctly implemented, but an equivalent vulnerability in a sibling service was missed from scope.
