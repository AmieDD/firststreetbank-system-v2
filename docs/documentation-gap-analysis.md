# Documentation Gap Analysis

**Repository:** firststreetbank-system-v2  
**Analysis Date:** 2026-05-02  
**Scope:** All source components vs. existing docs (README.md, runbook.md, CHANGELOG.md)

---

## Summary

| Severity | Count | Description |
|----------|-------|-------------|
| Critical | 4 | Security/compliance gaps that pose immediate risk |
| High | 4 | Operational gaps that would block incident response |
| Medium | 3 | Knowledge gaps that slow onboarding |
| Low | 1 | Dead code/cleanup items |

---

## Critical Gaps

### GAP-01: AdminConsoleServlet — Unauthenticated Admin Interface

| Field | Detail |
|-------|--------|
| **Component** | `web-legacy/src/.../AdminConsoleServlet.java` |
| **What's Missing** | No documentation of the `/admin/*` endpoint's existence, capabilities, or access controls |
| **Capabilities** | Customer record dump by CUST_ID, account dump by ACCT_ID, arbitrary SELECT execution, V1 password reset, OVERRIDE_FLAG toggle (no audit) |
| **Access Control** | No code-level auth; relies on LB IP allowlist. Shared credentials: `branch-admin / b4Ranch01!` |
| **Known Defect** | LB-2 does not enforce the allowlist — failover exposes the console to the internet |
| **Impact** | Security, Compliance, Ops |
| **Suggested Doc** | Dedicated security-sensitive ops page (restricted distribution). Immediate remediation ticket. |

### GAP-02: AuthFilter Bypass Rules

| Field | Detail |
|-------|--------|
| **Component** | `web-legacy/src/.../AuthFilter.java` |
| **What's Missing** | No documentation of which URL patterns skip authentication |
| **Bypassed Paths** | `/admin/*` (unfiltered), `/api/*` (mobile JWT), `/reports/*` (shared sessions), static resources (`.css`, `.js`, `.gif`, `.png`, `.ico`, `.jpg`) |
| **Impact** | Security, New Dev |
| **Suggested Doc** | Auth architecture doc with a path-by-path matrix showing which auth mechanism (if any) protects each route. |

### GAP-03: Mobile-API JWT and Injection Vulnerabilities

| Field | Detail |
|-------|--------|
| **Component** | `mobile-api/server.js` |
| **What's Missing** | No documentation of JWT implementation, token lifecycle, or known vulnerabilities |
| **Details** | Hardcoded signing secret (`fs-mobile-2014-derek-was-here`), device tokens never expire, SQL injection via string concatenation in some queries, regex-based fraud check maintained independently of `fraud-service`, 50 MB body parser limit |
| **Impact** | Security, Compliance, New Dev |
| **Suggested Doc** | Security review findings doc + remediation plan. Rotation procedure for the JWT secret. |

### GAP-04: AI Categorizer PII Exposure

| Field | Detail |
|-------|--------|
| **Component** | `ai-categorizer/app.py` |
| **What's Missing** | No documentation that customer PII (names, account numbers) is sent to an external API (OpenAI) |
| **Operational Issues** | Runs in tmux as departed user `jbao`, ~50% failure rate at month-end (rate limits), no health check, no monitoring, category list diverges from `LOOKUP_CODE` reference data |
| **Impact** | Compliance (data residency/privacy), Ops, Security |
| **Suggested Doc** | Data-flow diagram showing PII egress. Compliance sign-off record. Ops runbook entry with restart procedure. |

---

## High Gaps

### GAP-05: SP_ASSESS_OVERDRAFT_FEES Business Logic

| Field | Detail |
|-------|--------|
| **Component** | `db/procs/sp_assess_overdraft_fees.sql` |
| **What's Missing** | No documentation of regulatory cap (5 fees/day), GRANDFATHERED exemption (~12 accounts), or OVERRIDE_FLAG exemption |
| **Discrepancy** | `run_nightly.sh` header claims to call this proc but does not. Actual invocation mechanism is undocumented. |
| **Impact** | Ops, Compliance (regulatory fee cap), New Dev |
| **Suggested Doc** | Business-rules doc per stored proc. Nightly batch sequence diagram showing actual call chain. |

### GAP-06: Dual Authentication System (V1/V2)

| Field | Detail |
|-------|--------|
| **Component** | `db/schema/01_schema.sql` (USER_LOGIN table), `AdminConsoleServlet.java` |
| **What's Missing** | No operational doc explaining two hash schemes coexist: MD5 (V1, 2004, ~14,000 customers) and bcrypt (V2, 2015+) |
| **Risks** | AdminConsole only resets V1 passwords. Migration was abandoned. No procedure for identifying which scheme a user is on. |
| **Impact** | Security, Ops, New Dev |
| **Suggested Doc** | Auth system architecture doc. Migration status and risk acceptance record. |

### GAP-07: COBOL Bridge Mechanism

| Field | Detail |
|-------|--------|
| **Component** | `core-cobol/DLYBAL01.CBL`, `web-spring/src/.../applicationContext.xml` (CobolBridgeServiceImpl bean) |
| **What's Missing** | No ops documentation of the FTP-to-mainframe integration, JCL deck drops, or marker file polling (`/var/firststreet/bridge/`) |
| **Impact** | Ops (on-call would not know how to diagnose bridge failures), New Dev |
| **Suggested Doc** | Integration architecture diagram. Runbook section with health checks, marker file locations, and failure recovery steps. |

### GAP-08: Henderson Exemption — System-Wide Impact

| Field | Detail |
|-------|--------|
| **Component** | Cross-cutting: `db/seed/seed_data.sql`, `fraud-service/fraud_score.py`, `sp_assess_overdraft_fees.sql`, `sp_calc_interest_v3.sql` |
| **What's Missing** | Runbook ALERT-004 mentions Henderson but does not document the full scope: CUST_ID 1247 hardcoded with RISK_OVERRIDE, -40 fraud score weight, overdraft fee exemption, 2x interest rate |
| **Impact** | Compliance, Ops, Audit |
| **Suggested Doc** | Single-source "override accounts" reference listing all code paths affected. Compliance justification record. |

---

## Medium Gaps

### GAP-09: TransferController (web-spring) Behavior

| Field | Detail |
|-------|--------|
| **Component** | `web-spring/src/.../TransferController.java` |
| **What's Missing** | No documentation of `/transfers/internal` endpoint, its CSRF protection (absent on Struts side), `X-Mobile-Bridge-Token` header bypass, inline fraud check (duplicates Python service), or dead SOAP call (errors swallowed) |
| **Impact** | New Dev (would not know two fraud checks exist), Ops (silent SOAP failures) |
| **Suggested Doc** | Component-level README for web-spring. Fraud-check architecture showing all duplication. |

### GAP-10: Database Schema Operational Details

| Field | Detail |
|-------|--------|
| **Component** | `db/schema/01_schema.sql` |
| **What's Missing** | No summary of: ACCOUNT_HOLDER joint-ownership table (mobile-api only shows PRIMARY), three balance fields (LEDGER/AVAILABLE/CURRENT) that can disagree, TRANSACTION table size (2.4B rows, monthly partitions), interest rate format ambiguity (decimal vs percent for accounts opened before 2005), FK constraints disabled since 2007, missing EMAIL index causing full table scans |
| **Impact** | New Dev, Performance (missing index), Data integrity |
| **Suggested Doc** | Data dictionary with field semantics. Known-issues section for the schema. Performance notes for common queries. |

### GAP-11: Feature Flags and Dead Wiring

| Field | Detail |
|-------|--------|
| **Component** | `web-legacy/src/.../BankConstants.java`, `web-spring/src/.../applicationContext.xml` |
| **What's Missing** | No documentation of `FEATURE_FRAUD_REALTIME` (always false since 2017) or the `fraudBridge` bean (wired but never activated) |
| **Impact** | New Dev (would waste time investigating dead paths) |
| **Suggested Doc** | Feature-flag inventory with status. Cleanup tickets for dead code. |

---

## Low Gaps

### GAP-12: Dead Routes in mobile-api/routes/accounts.js

| Field | Detail |
|-------|--------|
| **Component** | `mobile-api/routes/accounts.js` |
| **What's Missing** | File contains endpoints NOT mounted in production. Exists solely because mocha tests reference it. Live duplicates exist in `server.js`. Neither location is documented. |
| **Impact** | New Dev (confusion about which code is live) |
| **Suggested Doc** | Comment header in file explaining status. Cleanup ticket to consolidate. |

---

## Recommended Actions

### Immediate (Security/Compliance)

1. **Restrict AdminConsoleServlet access** — Document and remediate. File security incident if LB-2 failover exposure is confirmed.
2. **Rotate mobile JWT secret** — Document rotation procedure.
3. **Assess PII egress** — Compliance review of AI Categorizer sending data to OpenAI.
4. **Document auth bypass paths** — Publish path-auth matrix internally.

### Short-Term (Operational Resilience)

5. **COBOL bridge runbook section** — On-call cannot diagnose bridge failures today.
6. **Overdraft fee proc documentation** — Regulatory cap is a compliance requirement with no paper trail.
7. **Henderson exemption single-source doc** — Auditors need one place to see full impact.
8. **Dual-auth system doc** — Password reset procedures are incomplete without this.

### Medium-Term (Onboarding/Maintainability)

9. **Data dictionary** — Schema semantics, known issues, performance notes.
10. **Component READMEs** — Each service folder gets a brief doc covering endpoints, dependencies, and known issues.
11. **Feature-flag inventory** — List all flags with current state and owner.
12. **Dead-code cleanup tickets** — `routes/accounts.js`, `fraudBridge` bean, `FEATURE_FRAUD_REALTIME`.

---

## Cross-Cutting Themes

| Theme | Affected Gaps | Root Cause |
|-------|---------------|------------|
| Security controls undocumented | 01, 02, 03, 04 | No security architecture doc exists |
| Business logic in code only | 05, 08, 10 | No business-rules reference beyond code comments |
| Duplicate implementations | 03, 09, 12 | No component ownership model |
| Dead/abandoned code | 06, 11, 12 | No deprecation process |
| Ops blind spots | 04, 07, 08 | Runbook covers only 4 alerts; no integration diagram |
