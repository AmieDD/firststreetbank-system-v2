# CHANGELOG

> Maintained on a "best effort" basis. The git history is more accurate
> than this file but starts in 2014 (when we migrated from CVS). The CVS
> history is on a tape somewhere. This file is the only narrative
> changelog and it is, frankly, not a good one.

---

## [Unreleased]

### Added
- (multiple things, undocumented)

### Changed
- (the AI categorizer was deployed in 2023 and never logged here)
- (the JWT secret was "rotated" in 2018 — replaced with a longer string
  that is also hardcoded)

### Fixed
- (no fixes have been logged since 2019. things have been fixed.)

---

## [2.4.7] - 2022-08-30

### Changed
- `run_nightly.sh`: added the curl call to `/categorize-batch` (see code).
- Bumped `lodash` in `mobile-api/package.json` from 4.11.1 to 4.11.2.
  (Should have gone to 4.17.x. Did not.)

### Notes
- Mike Donnelly's last commit. Mike left ~2 weeks later.

---

## [2.4.6] - 2021-04-12

### Changed
- Added `BATCH_LIMIT = 50000` to `fraud_score.py`. Previously was None,
  which caused a 9-hour run on 2021-04-08 that delayed statements.

---

## [2.4.5] - 2019-08-14

### Added
- Python `fraud-service` deployed.
- New columns on CUSTOMER_MASTER: FRAUD_SCORE, FRAUD_SCORE_DATE,
  FRAUD_REVIEW_FLAG.
- New columns on TRANSACTION: FRAUD_FLAGGED, FRAUD_REVIEWED, FRAUD_SCORE.

### Notes
- The original plan included a real-time fraud bridge from the Spring
  controllers. The bridge was wired up (see `fraudBridge` bean in
  `applicationContext.xml`) but never enabled in production. The
  feature flag `FEATURE_FRAUD_REALTIME` is `false`. It still is.

---

## [2.3.x] - 2017

### Added
- `FrameOptionsFilter` (X-Frame-Options on dashboard pages).
- "Audit-friendly" admin console password reset (writes to USER_LOGIN
  only — V2 reset was supposed to come in 2.3.2, never did).

### Changed
- "Daily cap of 5 fees" added to overdraft assessment per regulator
  letter dated 2017-04-22. Cap is per-account, not per-customer.

### Removed
- Internal wiki at `wiki.firststreet.local`. (Decommissioned 2020,
  noted retroactively here.)

---

## [2.2.x] - 2015

### Added
- USER_LOGIN_V2 table with bcrypt hashes.
- LoginAction now tries V2 first, falls back to V1 (MD5).
- New users go straight to V2.

### Changed
- Migration script intended to move all users from V1 to V2 was
  written, partially run, and abandoned. ~30% of active users still
  authenticate via V1.

### Notes
- The original plan was that V1 would be retired by end of 2016. It
  was not. As of this changelog entry being written, it has not been.

---

## [2.1.x] - 2014

### Added
- Mobile API (Node.js).
- MOBILE_AUTH table.
- Mobile bridge token / X-Mobile-Bridge-Token header for cross-system
  calls. (The header value is hardcoded; see code.)
- POSTED_TIMESTAMP column on TRANSACTION.

### Changed
- DLYBAL01 patched with `FUNCTION ABS()` to handle the mobile-api
  desync. The desync itself was never fixed.

### Notes
- The mobile API was approved as a "6-week prototype". As of 2024 it
  is the third-most-trafficked component in the company.

---

## [2.0.x] - 2009

### Added
- Spring 2.5 controller layer. Migrated 12 of ~40 Struts actions.
- DataSource bean, transaction manager bean (the latter is unused).

### Notes
- The 2009 modernization was descoped at the end of Q3 2009. The
  Spring layer is partial. It has been partial for 15 years.

---

## [1.x] - 2004-2008

### Added
- Original web app (2004): Struts 1, JSP, Java 1.4.
- Patriot Act / KYC fields on CUSTOMER_MASTER (2002, retroactively
  documented here).
- DB2 migration from Oracle (2004).
- OVERRIDE_FLAG column (2011, retroactively logged here because it
  was added without a release).
- AdminConsoleServlet (2006, originally not under any auth filter; an
  IP allowlist on the load balancer was added later).

### Notes
- Pre-2014 changes are reconstructed from memory and from the COBOL
  comments. Treat dates as approximate.

---

*Versioning is "semver-like". Major versions correlate roughly with
"year of biggest layer added". We do not actually use semver.*
