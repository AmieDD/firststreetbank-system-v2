<!-- markdownlint-disable-file -->
# Planning Log: Review Findings Remediation

**Related Plan**: review-findings-remediation-plan.instructions.md

## Discrepancy Log

Gaps and deviations identified during implementation.

### Implementation Deviations

* DD-01: Phase 4 (Fraud Service Timeouts) — No changes needed
  * Plan specifies: Add connection/read timeout to TransferController.checkFraudService() and mobile-api fraud call
  * Implementation differs: No code changes applied; timeouts already exist (2000ms in both files)
  * Rationale: Review finding Q4 was incorrect. The original Phase 6 implementation already added `conn.setConnectTimeout(2000)` / `conn.setReadTimeout(2000)` to TransferController and `timeout: 2000` to mobile-api. Verified by reading the source.

* DD-02: AdminConsoleServlet `flipOverride` method also parameterized
  * Plan specifies: Parameterize dumpCustomer, dumpAccount, resetPassword
  * Implementation differs: Also parameterized `flipOverride` (4 methods total)
  * Rationale: Same vulnerable pattern existed in flipOverride. Comprehensive fix preferred over partial.

## Suggested Follow-On Work

Items identified during implementation that fall outside current scope.

* WI-01: AuthFilter connection pooling — Replace `DriverManager.getConnection()` per-request pattern with JNDI DataSource or connection pool (Major)
  * Source: Review finding Q2
  * Dependency: Requires web.xml DataSource configuration and container-level pool setup

* WI-02: BankConstants.DB_URL fallback default leaks internal hostname — Remove or obfuscate `corebank-prd-01.firststreet.local` from source (Minor)
  * Source: RPI Finding #3
  * Dependency: None

* WI-03: AuthFilter.verifyAccountOwnership() fail-open on DB error — Add monitoring/alerting (Minor)
  * Source: RPI Finding #4
  * Dependency: Monitoring infrastructure

* WI-04: Update express-session (1.13.0) and cookie-parser (1.4.1) to latest (Minor)
  * Source: RPI Finding #5
  * Dependency: Regression testing against mobile-api routes

## User Decisions

No user decisions were required during this implementation.
