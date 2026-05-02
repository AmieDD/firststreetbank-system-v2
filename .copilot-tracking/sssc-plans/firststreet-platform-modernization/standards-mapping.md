# Standards Mapping: firststreet-platform-modernization

**Date:** 2026-05-02
**Repository:** AmieDD/firststreetbank-system-v2

## Scorecard Summary

- Estimated overall score: **1/10**
- Checks at maximum: **0/20**
- Checks with gaps: **18/20** (2 informational/passing)

## Scorecard Detail

| # | Check | Risk | Est. Score | Current State | Available Implementation | Gap |
|---|-------|------|-----------|---------------|------------------------|-----|
| 1 | Binary-Artifacts | High | 10/10 | No committed binaries detected | N/A (already passing) | None |
| 2 | Branch-Protection | High | 0/10 | No branch protection rules configured | GitHub branch ruleset | Enable required reviews, status checks, signed commits |
| 3 | CI-Tests | Low | 0/10 | No CI workflows; `npm test` defined but no pipeline | GitHub Actions CI workflow | Create CI workflow with test execution on PRs |
| 4 | CII-Best-Practices | Low | 0/10 | No badge enrollment; no GOVERNANCE.md | Badge enrollment + GOVERNANCE.md | Enroll in OpenSSF Best Practices Badge program |
| 5 | Code-Review | High | 0/10 | No CODEOWNERS; no required PR reviews | CODEOWNERS + branch protection | Add CODEOWNERS; require PR reviews |
| 6 | Contributors | Low | 3/10 | 2 unique contributors | N/A (informational) | Organic growth; no direct action |
| 7 | Dangerous-Workflow | Critical | 10/10 | No workflows exist (no dangerous patterns possible) | Workflow permissions audit (future) | Maintain when workflows are added |
| 8 | Dependency-Update-Tool | High | 0/10 | No Dependabot or Renovate config | dependabot.yml for npm + pip | Add `.github/dependabot.yml` |
| 9 | Fuzzing | Medium | 0/10 | No fuzzing infrastructure | OSS-Fuzz or ClusterFuzzLite | Add fuzzing for critical paths (P2) |
| 10 | License | Low | 0/10 | No LICENSE file | Add LICENSE with SPDX identifier | Create LICENSE file |
| 11 | Maintained | High | 3/10 | 4 commits in past year; low activity | N/A (organic) | Increase commit cadence through modernization work |
| 12 | Packaging | Medium | 0/10 | No published packages | release-please + npm publish | Establish release pipeline |
| 13 | Pinned-Dependencies | Medium | 0/10 | No lockfiles; no SHA-pinned actions | dependency-pinning-scan.yml + lockfiles | Generate lockfiles; SHA-pin all future Actions |
| 14 | SAST | Medium | 0/10 | No CodeQL, Semgrep, or other SAST | CodeQL workflow | Add CodeQL scanning workflow |
| 15 | SBOM | Medium | 0/10 | No SBOM generation | anchore/sbom-action (SPDX-JSON) | Add SBOM generation to release pipeline |
| 16 | Security-Policy | Medium | 0/10 | No SECURITY.md | SECURITY.md template | Create SECURITY.md with reporting process |
| 17 | Signed-Releases | High | 0/10 | No signing or attestation | gitsign + actions/attest-build-provenance | Implement Sigstore signing |
| 18 | Token-Permissions | High | N/A | No workflows to audit | Test-WorkflowPermissions.ps1 | Enforce least-privilege when workflows are added |
| 19 | Vulnerabilities | High | 0/10 | 47 npm CVEs (12 high, 8 critical); no scanning | pip-audit + dependency-review + Dependabot alerts | Enable dependency scanning; remediate known CVEs |
| 20 | Webhooks | Critical | 10/10 | No webhooks configured (no insecure webhooks) | N/A (already passing) | Maintain when webhooks are added |

## SLSA Assessment

- **Current level:** Build L0 (no build system, no provenance)
- **Target level:** Build L2 (hosted build platform with signed provenance)
- Steps to advance:
  1. **L0 → L1:** Establish GitHub Actions CI/CD pipeline; add `actions/attest-build-provenance` to produce provenance
  2. **L1 → L2:** Verify builds run on GitHub-hosted runners (hosted platform); enable Sigstore provenance signing; ensure provenance is distributed with artifacts

## Best Practices Badge

- **Current readiness:** Not enrolled (would fail Passing tier)
- Missing criteria for **Passing** (67 criteria):
  - ❌ LICENSE file
  - ❌ CONTRIBUTING guide
  - ❌ Automated build system (CI)
  - ❌ Automated test suite in CI
  - ❌ SECURITY.md with vulnerability reporting process
  - ❌ Static analysis in CI (SAST)
  - ❌ Documented governance
  - ❌ Version control for all source files (partial — no lockfiles)
- Missing criteria for **Silver**:
  - All Passing gaps plus: GOVERNANCE.md, code coverage, reproducible builds, signed releases
- Missing criteria for **Gold**:
  - All Silver gaps plus: formal verification, independent security audits, advanced threat modeling

## Sigstore Maturity

- **Current level:** Not adopted
- Path to adoption:
  1. **Basic:** Add `actions/attest-build-provenance` to CI pipeline
  2. **Intermediate:** Add SBOM attestation via `actions/attest`
  3. **Advanced:** Enable gitsign for tag signing + build provenance + SBOM attestation + verification workflow

## SBOM Compliance

- **Format:** None
- **Generator:** None
- **Distribution:** None
- **NTIA compliant:** No
- Path to compliance:
  1. Generate `package-lock.json` and `pip freeze` output as dependency manifests
  2. Add `anchore/sbom-action` to CI producing SPDX-JSON
  3. Attach SBOM to release artifacts
  4. Verify NTIA minimum elements (supplier, component name, version, unique ID, dependency relationship, author, timestamp)
