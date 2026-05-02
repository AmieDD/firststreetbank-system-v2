# SSSC Backlog — firststreet-platform-modernization

**Date:** 2026-05-02
**Repository:** AmieDD/firststreetbank-system-v2
**Format:** GitHub Issues
**Autonomy Tier:** Partial (review before creation)

---

## WI-SSSC-001 · [P2] Enable Branch Protection on main

**Scorecard Check:** Branch-Protection (#2) | **Risk:** High
**Effort:** S | **Adoption Type:** Platform config
**Prerequisite:** None

```yaml
---
scorecard_check: Branch-Protection
risk_level: High
adoption_type: platform-config
effort: S
standards: [Branch-Protection, SLSA-L2]
---
```

### Description

Configure GitHub branch protection rules on `main` to prevent unreviewed and untested code from merging. This is a foundational control that enables all subsequent CI/CD and code review improvements.

### Adoption Steps

1. Navigate to repository Settings → Branches → Add branch protection rule for `main`
2. Enable "Require a pull request before merging" with 1 required reviewer
3. Enable "Require status checks to pass before merging" (add CI checks once WI-SSSC-007 is complete)
4. Enable "Require signed commits" (prepare for Sigstore adoption)
5. Enable "Do not allow bypassing the above settings"

### Acceptance Criteria

- [ ] `main` branch requires at least 1 PR review before merge
- [ ] Direct pushes to `main` are blocked
- [ ] Status checks are required (once CI is in place)
- [ ] Signed commits are required

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `branch-protection`, `platform-config`, `tier-1`
- Milestone: Tier 1 — Quick Wins

---

## WI-SSSC-002 · [P2] Add CODEOWNERS for Code Review Enforcement

**Scorecard Check:** Code-Review (#5) | **Risk:** High
**Effort:** S | **Adoption Type:** Platform config
**Prerequisite:** WI-SSSC-001

```yaml
---
scorecard_check: Code-Review
risk_level: High
adoption_type: platform-config
effort: S
standards: [Code-Review]
---
```

### Description

Create a `CODEOWNERS` file mapping each service directory to responsible team members. Combined with branch protection (WI-SSSC-001), this ensures every PR is reviewed by the appropriate code owner.

### Adoption Steps

1. Create `.github/CODEOWNERS` with ownership mappings per service directory
2. Map `mobile-api/` to the Node.js team
3. Map `fraud-service/` to the Python/data team
4. Map `ai-categorizer/` to the AI/ML team
5. Map `batch/` and `core-cobol/` to the platform/mainframe team
6. Map `web-legacy/` to the Java team
7. Enable "Require review from Code Owners" in branch protection settings

### Acceptance Criteria

- [ ] `.github/CODEOWNERS` exists with all 6 service directories mapped
- [ ] PRs touching a service directory require approval from the mapped owner
- [ ] Branch protection enforces code owner review

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `code-review`, `platform-config`, `tier-1`
- Milestone: Tier 1 — Quick Wins

---

## WI-SSSC-003 · [P2] Configure Dependabot for npm and pip

**Scorecard Check:** Dependency-Update-Tool (#8) | **Risk:** High
**Effort:** S | **Adoption Type:** Workflow copy/modify
**Prerequisite:** None

```yaml
---
scorecard_check: Dependency-Update-Tool
risk_level: High
adoption_type: workflow-copy-modify
effort: S
standards: [Dependency-Update-Tool]
---
```

### Description

Add Dependabot configuration to automatically create PRs for outdated and vulnerable dependencies in both npm (mobile-api) and pip (fraud-service) ecosystems.

### Adoption Steps

1. Create `.github/dependabot.yml`
2. Configure `npm` ecosystem for `mobile-api/` directory with weekly schedule
3. Configure `pip` ecosystem for `fraud-service/` directory with weekly schedule
4. Set open PR limit to 10 per ecosystem
5. Add labels: `dependencies`, `supply-chain`

### Acceptance Criteria

- [ ] `.github/dependabot.yml` exists with npm and pip ecosystems configured
- [ ] Dependabot creates PRs for outdated dependencies within 1 week
- [ ] PRs are labeled correctly for triage

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `dependency-update-tool`, `workflow-copy-modify`, `tier-1`
- Milestone: Tier 1 — Quick Wins

---

## WI-SSSC-004 · [P2] Remediate Known Vulnerability Backlog and Enable Scanning

**Scorecard Check:** Vulnerabilities (#19) | **Risk:** High
**Effort:** M | **Adoption Type:** Reusable workflow
**Prerequisite:** WI-SSSC-003

```yaml
---
scorecard_check: Vulnerabilities
risk_level: High
adoption_type: reusable-workflow
effort: M
standards: [Vulnerabilities]
---
```

### Description

Address the 47 known npm CVEs (12 high, 8 critical) and establish automated vulnerability scanning in CI. This is the highest-impact security improvement for the current codebase.

### Adoption Steps

1. Run `npm audit` in `mobile-api/` and triage findings by severity
2. Update critical dependencies: `lodash` 4.11.2 → 4.17.21+, `jsonwebtoken` 5.7.0 → 9.x, `express` 4.13.4 → 4.21.x
3. Run `pip-audit` against `fraud-service/requirements.txt`
4. Add `dependency-review.yml` GitHub Actions workflow for PR-time dependency analysis
5. Add `pip-audit.yml` workflow for Python vulnerability scanning on PRs and pushes
6. Enable Dependabot security alerts in repository settings

### Sub-tasks

- [ ] **WI-SSSC-004a**: Triage and update critical npm dependencies (lodash, jsonwebtoken, express)
- [ ] **WI-SSSC-004b**: Triage and update high-severity npm dependencies
- [ ] **WI-SSSC-004c**: Run pip-audit and remediate Python dependency findings
- [ ] **WI-SSSC-004d**: Add `dependency-review.yml` workflow
- [ ] **WI-SSSC-004e**: Add `pip-audit.yml` workflow
- [ ] **WI-SSSC-004f**: Enable Dependabot security alerts

### Acceptance Criteria

- [ ] Zero critical CVEs in npm dependency tree
- [ ] Zero high CVEs in npm dependency tree (or documented exceptions)
- [ ] pip-audit returns clean for fraud-service
- [ ] PR-time dependency review blocks introduction of new vulnerabilities
- [ ] Python vulnerability scanning runs on every push

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `vulnerabilities`, `reusable-workflow`, `tier-2`
- Milestone: Tier 2 — CI/CD + Scanning

---

## WI-SSSC-005 · [P2] Implement Sigstore Signing and Build Provenance

**Scorecard Check:** Signed-Releases (#17) | **Risk:** High
**Effort:** L | **Adoption Type:** Workflow copy/modify
**Prerequisite:** WI-SSSC-007

```yaml
---
scorecard_check: Signed-Releases
risk_level: High
adoption_type: workflow-copy-modify
effort: L
standards: [Signed-Releases, SLSA-L1, SLSA-L2]
---
```

### Description

Implement Sigstore keyless signing for release tags and build provenance attestation. This advances the repository from SLSA L0 to L2 when combined with GitHub Actions hosted builds.

### Sub-tasks

- [ ] **WI-SSSC-005a**: Configure gitsign for keyless commit/tag signing
- [ ] **WI-SSSC-005b**: Add `actions/attest-build-provenance` to release workflow
- [ ] **WI-SSSC-005c**: Verify provenance is attached to release artifacts
- [ ] **WI-SSSC-005d**: Document signing verification process in SECURITY.md
- [ ] **WI-SSSC-005e**: Validate SLSA L2 compliance with `slsa-verifier`

### Acceptance Criteria

- [ ] Release tags are signed via Sigstore (keyless OIDC)
- [ ] Build provenance attestation attached to every release
- [ ] Provenance verifiable with `slsa-verifier`
- [ ] SLSA L2 requirements met (hosted build + signed provenance)

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `signed-releases`, `workflow-copy-modify`, `tier-4`
- Milestone: Tier 4 — Advanced Controls

---

## WI-SSSC-006 · [P2] Enforce Least-Privilege Workflow Permissions

**Scorecard Check:** Token-Permissions (#18) | **Risk:** High
**Effort:** M | **Adoption Type:** Workflow + script
**Prerequisite:** WI-SSSC-007

```yaml
---
scorecard_check: Token-Permissions
risk_level: High
adoption_type: workflow-script
effort: M
standards: [Token-Permissions]
---
```

### Description

Add explicit least-privilege `permissions:` blocks to all GitHub Actions workflows and implement automated validation via `Test-WorkflowPermissions.ps1`.

### Adoption Steps

1. Set repository-level default token permissions to "Read repository contents" in Settings → Actions → General
2. Add explicit `permissions:` block to every workflow file with minimum required scopes
3. Add `Test-WorkflowPermissions.ps1` to the repository
4. Add a CI step to run the permissions audit on workflow file changes

### Acceptance Criteria

- [ ] Repository default token permissions set to read-only
- [ ] Every workflow file has an explicit `permissions:` block
- [ ] `Test-WorkflowPermissions.ps1` passes with no violations
- [ ] CI fails if a workflow is added without explicit permissions

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `token-permissions`, `workflow-script`, `tier-3`
- Milestone: Tier 3 — Pipeline Hardening

---

## WI-SSSC-007 · [P4] Establish CI/CD Pipeline with Tests

**Scorecard Check:** CI-Tests (#3) | **Risk:** Low
**Effort:** M | **Adoption Type:** Reusable workflow
**Prerequisite:** None

```yaml
---
scorecard_check: CI-Tests
risk_level: Low
adoption_type: reusable-workflow
effort: M
standards: [CI-Tests, SLSA-L1]
---
```

### Description

Create a GitHub Actions CI workflow that runs existing tests on every PR. This is a prerequisite for SAST, dependency review, and all other CI-based supply chain controls.

### Adoption Steps

1. Create `.github/workflows/ci.yml` triggered on `pull_request` and `push` to `main`
2. Add job for `mobile-api`: install npm dependencies, run `npm test`
3. Add job for `fraud-service`: install pip dependencies, run Python tests (if any exist)
4. Add job for `ai-categorizer`: syntax check `app.py`
5. Set `permissions: contents: read` (least-privilege)

### Acceptance Criteria

- [ ] CI workflow runs on every PR to `main`
- [ ] CI workflow runs on every push to `main`
- [ ] mobile-api tests execute successfully (or fail explicitly)
- [ ] Workflow uses least-privilege permissions

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `ci-tests`, `reusable-workflow`, `tier-2`
- Milestone: Tier 2 — CI/CD + Scanning

---

## WI-SSSC-008 · [P3] Add CodeQL SAST Scanning

**Scorecard Check:** SAST (#14) | **Risk:** Medium
**Effort:** M | **Adoption Type:** Reusable workflow
**Prerequisite:** WI-SSSC-007

```yaml
---
scorecard_check: SAST
risk_level: Medium
adoption_type: reusable-workflow
effort: M
standards: [SAST]
---
```

### Description

Add GitHub CodeQL analysis workflow to scan JavaScript (mobile-api), Python (fraud-service, ai-categorizer), and Java (web-legacy) for security vulnerabilities on every PR.

### Adoption Steps

1. Create `.github/workflows/codeql-analysis.yml`
2. Configure CodeQL for `javascript`, `python`, and `java` languages
3. Run on `pull_request` to `main` and on schedule (weekly)
4. Set `permissions: security-events: write, contents: read`
5. Review initial findings and create issues for critical/high results

### Acceptance Criteria

- [ ] CodeQL runs on every PR scanning JS, Python, and Java
- [ ] CodeQL runs on weekly schedule
- [ ] No critical findings remain unaddressed after initial triage
- [ ] Results visible in GitHub Security tab

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `sast`, `reusable-workflow`, `tier-2`
- Milestone: Tier 2 — CI/CD + Scanning

---

## WI-SSSC-009 · [P3] Generate and Pin Dependency Lockfiles

**Scorecard Check:** Pinned-Dependencies (#13) | **Risk:** Medium
**Effort:** M | **Adoption Type:** Workflow + script
**Prerequisite:** WI-SSSC-003

```yaml
---
scorecard_check: Pinned-Dependencies
risk_level: Medium
adoption_type: workflow-script
effort: M
standards: [Pinned-Dependencies]
---
```

### Description

Generate lockfiles for all package managers and enforce SHA pinning for all GitHub Actions references. Prevents supply chain attacks via dependency confusion and compromised action versions.

### Adoption Steps

1. Run `npm install --package-lock-only` in `mobile-api/` to generate `package-lock.json`
2. Run `pip freeze > requirements-lock.txt` in `fraud-service/` for a full lock
3. SHA-pin all Actions in workflow files (use `Update-ActionSHAPinning.ps1` after workflows are created)
4. Add `dependency-pinning-scan.yml` workflow with `Test-DependencyPinning.ps1`
5. Commit lockfiles to repository

### Acceptance Criteria

- [ ] `mobile-api/package-lock.json` exists and is committed
- [ ] `fraud-service/requirements-lock.txt` exists and is committed
- [ ] All GitHub Actions references use SHA pins (not tags)
- [ ] `Test-DependencyPinning.ps1` passes in CI

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `pinned-dependencies`, `workflow-script`, `tier-3`
- Milestone: Tier 3 — Pipeline Hardening

---

## WI-SSSC-010 · [P3] Generate SBOM per Release

**Scorecard Check:** SBOM (#15) | **Risk:** Medium
**Effort:** M | **Adoption Type:** Workflow copy/modify
**Prerequisite:** WI-SSSC-005

```yaml
---
scorecard_check: SBOM
risk_level: Medium
adoption_type: workflow-copy-modify
effort: M
standards: [SBOM, NTIA-minimum-elements]
---
```

### Description

Generate an SPDX-JSON Software Bill of Materials for every release, covering all npm and pip dependencies. Attach to release artifacts and produce SBOM attestation.

### Adoption Steps

1. Add `anchore/sbom-action` to the release workflow
2. Configure SPDX-JSON output format
3. Attach SBOM to GitHub Release artifacts
4. Add SBOM attestation via `actions/attest`
5. Verify NTIA minimum elements: supplier, component name, version, unique ID, dependency relationship, author, timestamp

### Acceptance Criteria

- [ ] SPDX-JSON SBOM generated for every release
- [ ] SBOM attached to release artifacts
- [ ] SBOM attestation produced via `actions/attest`
- [ ] NTIA minimum elements present and verified

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `sbom`, `workflow-copy-modify`, `tier-4`
- Milestone: Tier 4 — Advanced Controls

---

## WI-SSSC-011 · [P3] Create SECURITY.md

**Scorecard Check:** Security-Policy (#16) | **Risk:** Medium
**Effort:** S | **Adoption Type:** Platform config
**Prerequisite:** None

```yaml
---
scorecard_check: Security-Policy
risk_level: Medium
adoption_type: platform-config
effort: S
standards: [Security-Policy]
---
```

### Description

Create a `SECURITY.md` file documenting the vulnerability reporting process, expected response timeline, and scope of the security policy.

### Adoption Steps

1. Create `SECURITY.md` in repository root
2. Include: reporting email/contact, expected acknowledgment timeline (48h), expected resolution timeline (90 days), scope (all services), out of scope (COBOL mainframe)
3. Link from README.md

### Acceptance Criteria

- [ ] `SECURITY.md` exists at repository root
- [ ] Contains vulnerability reporting process
- [ ] Contains response timeline commitments
- [ ] Linked from README.md

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `security-policy`, `platform-config`, `tier-1`
- Milestone: Tier 1 — Quick Wins

---

## WI-SSSC-012 · [P4] Add LICENSE File

**Scorecard Check:** License (#10) | **Risk:** Low
**Effort:** S | **Adoption Type:** Platform config
**Prerequisite:** None

```yaml
---
scorecard_check: License
risk_level: Low
adoption_type: platform-config
effort: S
standards: [License]
---
```

### Description

Add a LICENSE file with an SPDX-compatible identifier to establish clear licensing terms.

### Adoption Steps

1. Determine appropriate license with legal team
2. Create `LICENSE` file in repository root with SPDX header
3. Verify GitHub detects the license type

### Acceptance Criteria

- [ ] `LICENSE` file exists at repository root
- [ ] Contains valid SPDX-compatible license identifier
- [ ] GitHub displays license in repository sidebar

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `license`, `platform-config`, `tier-1`
- Milestone: Tier 1 — Quick Wins

---

## WI-SSSC-013 · [P4] Enroll in OpenSSF Best Practices Badge

**Scorecard Check:** CII-Best-Practices (#4) | **Risk:** Low
**Effort:** M | **Adoption Type:** Platform config
**Prerequisite:** WI-SSSC-011, WI-SSSC-012, WI-SSSC-007

```yaml
---
scorecard_check: CII-Best-Practices
risk_level: Low
adoption_type: platform-config
effort: M
standards: [CII-Best-Practices]
---
```

### Description

Create a GOVERNANCE.md document and enroll the project in the OpenSSF Best Practices Badge program at bestpractices.dev. Target Passing tier initially.

### Sub-tasks

- [ ] **WI-SSSC-013a**: Create `GOVERNANCE.md` with project governance model
- [ ] **WI-SSSC-013b**: Enroll at bestpractices.dev and complete Passing tier questionnaire
- [ ] **WI-SSSC-013c**: Add badge to README.md
- [ ] **WI-SSSC-013d**: Document gap list for Silver tier as future work

### Acceptance Criteria

- [ ] `GOVERNANCE.md` exists with governance model documented
- [ ] Project enrolled at bestpractices.dev
- [ ] Passing tier criteria satisfied (or gaps documented with timeline)
- [ ] Badge displayed in README.md

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `cii-best-practices`, `platform-config`, `tier-4`
- Milestone: Tier 4 — Advanced Controls

---

## WI-SSSC-014 · [P3] Implement release-please for Automated Releases

**Scorecard Check:** Packaging (#12) | **Risk:** Medium
**Effort:** M | **Adoption Type:** Workflow copy/modify
**Prerequisite:** WI-SSSC-007

```yaml
---
scorecard_check: Packaging
risk_level: Medium
adoption_type: workflow-copy-modify
effort: M
standards: [Packaging]
---
```

### Description

Replace manual deployment with automated release management using release-please. Adopt conventional commits to generate changelogs and version bumps automatically.

### Adoption Steps

1. Add `.github/workflows/release-please.yml`
2. Configure release-please for the repository's release strategy
3. Adopt conventional commit format for all future commits
4. Configure release-please to trigger the signing and SBOM workflows (WI-SSSC-005, WI-SSSC-010)

### Acceptance Criteria

- [ ] release-please workflow runs on push to `main`
- [ ] Release PRs are auto-generated with changelog
- [ ] Merging a release PR creates a GitHub Release
- [ ] Conventional commit format documented in CONTRIBUTING.md

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `packaging`, `workflow-copy-modify`, `tier-4`
- Milestone: Tier 4 — Advanced Controls

---

## WI-SSSC-015 · [P3] Implement Fuzzing for Critical Paths

**Scorecard Check:** Fuzzing (#9) | **Risk:** Medium
**Effort:** L | **Adoption Type:** New capability
**Prerequisite:** WI-SSSC-007, WI-SSSC-008

```yaml
---
scorecard_check: Fuzzing
risk_level: Medium
adoption_type: new-capability
effort: L
standards: [Fuzzing]
---
```

### Description

Establish fuzzing infrastructure for critical transaction processing and fraud scoring paths. Target mobile-api request parsing and fraud-service scoring logic.

### Sub-tasks

- [ ] **WI-SSSC-015a**: Evaluate ClusterFuzzLite vs. custom fuzzing harness for Node.js and Python
- [ ] **WI-SSSC-015b**: Create fuzz targets for mobile-api transaction endpoints
- [ ] **WI-SSSC-015c**: Create fuzz targets for fraud-service scoring logic
- [ ] **WI-SSSC-015d**: Add fuzzing workflow to CI (nightly schedule)
- [ ] **WI-SSSC-015e**: Triage initial fuzzing findings

### Acceptance Criteria

- [ ] Fuzz targets exist for mobile-api and fraud-service critical paths
- [ ] Fuzzing runs on nightly schedule in CI
- [ ] Findings triaged within vulnerability SLA

### GitHub Mapping

- Labels: `supply-chain`, `ossf`, `fuzzing`, `new-capability`, `tier-5`
- Milestone: Tier 5 — Future State

---

## Milestone Summary

| Milestone | Work Items | Total Effort |
|-----------|-----------|-------------|
| Tier 1 — Quick Wins | WI-SSSC-001, 002, 003, 011, 012 | 5×S |
| Tier 2 — CI/CD + Scanning | WI-SSSC-004, 007, 008 | 3×M |
| Tier 3 — Pipeline Hardening | WI-SSSC-006, 009 | 2×M |
| Tier 4 — Advanced Controls | WI-SSSC-005, 010, 013, 014 | 1×L + 3×M |
| Tier 5 — Future State | WI-SSSC-015 | 1×L |
