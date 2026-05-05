<!-- markdownlint-disable-file -->

# Review Log — mobile-api Local Dev Startup

| Field              | Value                                                |
|--------------------|------------------------------------------------------|
| **Date**           | 2026-05-03                                           |
| **Related Plan**   | None (ad-hoc conversation-driven changes)            |
| **Changes Log**    | None (derived from `git diff HEAD`)                  |
| **Research**       | None                                                 |
| **Changed Files**  | `mobile-api/package.json`, `mobile-api/server.js`    |
| **Overall Status** | ✅ Resolved                                         |

## Change Summary

Three targeted modifications to unblock `npm start` on Windows + Node.js v24:

1. **Removed `ibm_db@2.0.1`** from `package.json` — version unavailable on npm, requires DB2 client libraries.
2. **Replaced `bcrypt@0.8.5` with `bcryptjs@2.4.3`** — native C++ addon cannot compile on Node.js v24. `bcryptjs` is a pure-JS drop-in.
3. **Changed log file path** from hardcoded `/var/log/firststreet/mobile-api.log` to `process.env.LOG_FILE || './mobile-api.log'`.
4. **Added `ibm_db` try/catch stub** in `server.js` — provides mock `open()` that returns an error callback.

## Severity Summary

| Severity | Count |
|----------|-------|
| Critical | 0     |
| Major    | 1     |
| Minor    | 3     |
| Total    | 4     |

## Findings

### [Major] IV-002: ibm_db stub only mocks `open()` — codebase uses `openSync()`

**Evidence:** `mobile-api/server.js` line 26 defines the stub with only `open()`. However, `server.js` lines 107 and 196 call `ibmdb.openSync()`. When any authenticated endpoint is hit, the server will crash with `TypeError: ibmdb.openSync is not a function`.

**Impact:** The server starts, but ANY request to a DB-backed endpoint (`/api/v1/login`, `/api/v1/accounts/:id/balance`, `/api/v1/transfer`) will throw an unhandled TypeError and crash the process (no global error handler).

**Recommendation:** Add `openSync` to the stub that throws a descriptive error:

```js
ibmdb = {
  open: function(connStr, cb) { cb(new Error('ibm_db not installed')); },
  openSync: function() { throw new Error('ibm_db not installed - DB2 unavailable'); }
};
```

This allows the existing try/catch blocks around DB calls to catch the error gracefully and return `500` responses instead of crashing.

---

### [Minor] IV-004: Changes are not self-documenting as dev-only

**Evidence:** All three change points in `package.json` and `server.js`.

**Impact:** Risk of accidentally committing local dev shims to a shared branch. Low risk in a teaching repo, but teaches a pattern worth noting.

**Recommendation:** Add inline comments or use a local git branch/stash.

---

### [Minor] IV-005: Log path fallback uses CWD-relative path

**Evidence:** `mobile-api/server.js` line 66 — `process.env.LOG_FILE || './mobile-api.log'`.

**Impact:** If started from a different working directory (e.g., `node mobile-api/server.js` from repo root), log file lands in an unexpected location. Harmless when using `npm start` from within `mobile-api/`.

**Recommendation:** Consider `path.join(__dirname, 'mobile-api.log')` for predictable behavior. Current approach is acceptable.

---

### [Minor] IV-006: `routes/accounts.js` still has direct `require('ibm_db')` (line 25)

**Evidence:** `mobile-api/routes/accounts.js` line 25: `var ibmdb = require('ibm_db');`

**Impact:** **None at runtime** — verified that `server.js` does NOT require or mount `routes/accounts.js`. The file comments confirm it is dead code kept only for a mocha test. However, running `npm test` would fail if the test requires this file.

**Recommendation:** No action needed for the `npm start` goal. Note for future: if tests are run, this file will need the same treatment.

## Validation Commands

| Command        | Result  | Notes                                                    |
|----------------|---------|----------------------------------------------------------|
| `npm install`  | ✅ Pass | 176 packages installed; 44 vulnerabilities (expected)    |
| `npm start`    | ✅ Pass | Server listening on port 3000 with ibm_db warning        |
| `get_errors`   | ✅ Pass | No lint/compile errors in `server.js` or `package.json`  |
| `npm test`     | ⏭ Skip | Not executed — mocha tests require DB2 connectivity      |
| `npm run lint` | ⏭ Skip | Lint script is a no-op (`echo 'TODO: add eslint'`)       |

## Dismissed Findings

### IV-001 (originally Critical → Dismissed): `routes/accounts.js` requires `ibm_db`

Initially flagged as a startup blocker. Verified via `grep` that `server.js` does NOT require `routes/accounts.js` — the file is dead code (confirmed by its own comments at lines 11–22). No impact on `npm start`.

### IV-003 (originally Major → Not applicable): `bcryptjs` performance difference

`bcryptjs` is ~30% slower than native `bcrypt`. Irrelevant for local development. The teaching repo will never see production traffic.

## Follow-Up Recommendations

### From Review (discovered during review)

1. **Fix IV-002**: Add `openSync` to the ibm_db stub so DB-backed endpoints return 500 errors instead of crashing the process.
2. **Consider**: A project-level `local-dev-setup` script or `.env` file to document the required modifications for local development.

### Deferred (out of scope — intentional teaching vulnerabilities)

These are NOT review findings. They are pre-existing intentional issues in the teaching repo:

- Hardcoded JWT secret, DB credentials, and API keys throughout the codebase
- SQL injection in V1 login fallback (`server.js` line 137)
- No token expiration on JWTs
- 44 npm vulnerabilities from outdated dependencies
