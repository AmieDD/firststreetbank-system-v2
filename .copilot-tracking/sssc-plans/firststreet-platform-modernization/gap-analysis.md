# Gap Analysis — firststreet-platform-modernization

**Date:** 2026-05-02
**Repository:** AmieDD/firststreetbank-system-v2

## Summary

- Total gaps: 17 (3 checks already passing, 3 organic/N/A, 1 deferred until workflows exist)
- Critical: 0 gaps (both Critical checks currently passing)
- High: 8 gaps
- Medium: 6 gaps
- Low: 3 gaps
- Reusable workflow adoption: 3
- Workflow copy/modify: 3
- Workflow + script: 2
- Platform config: 6
- New capability: 1
- N/A (organic): 2

## Gap Table

| Gap | Scorecard Check | Risk | Current State | Target State | Adoption Type | Effort | Workflow/Script Reference |
|-----|----------------|------|---------------|--------------|---------------|--------|--------------------------|
| No branch protection rules | Branch-Protection (#2) | High | No rules configured | Required reviews + status checks + signed commits | Platform config | S | GitHub branch ruleset settings |
| No code ownership enforcement | Code-Review (#5) | High | No CODEOWNERS; no required reviews | CODEOWNERS file + required PR reviews | Platform config | S | CODEOWNERS template |
| No dependency update automation | Dependency-Update-Tool (#8) | High | No Dependabot or Renovate | Dependabot for npm + pip ecosystems | Workflow copy/modify | S | `.github/dependabot.yml` |
| No dependency pinning | Pinned-Dependencies (#13) | Medium | No lockfiles; caret ranges in npm | `package-lock.json` + `requirements.txt` pins + SHA-pinned Actions | Workflow + script | M | dependency-pinning-scan.yml + Test-DependencyPinning.ps1 |
| No SAST scanning | SAST (#14) | Medium | No CodeQL or any SAST | CodeQL scanning on PRs and pushes | Reusable workflow | M | CodeQL workflow (codeql-analysis.yml) |
| No SBOM generation | SBOM (#15) | Medium | No SBOM tooling | SPDX-JSON SBOM per release | Workflow copy/modify | M | anchore/sbom-action |
| No security policy | Security-Policy (#16) | Medium | No SECURITY.md | SECURITY.md with vulnerability reporting process | Platform config | S | SECURITY.md template |
| No release signing or attestation | Signed-Releases (#17) | High | No signing; no attestation | Sigstore keyless signing + build provenance attestation | Workflow copy/modify | L | gitsign + actions/attest-build-provenance |
| No workflow token hardening | Token-Permissions (#18) | High | No workflows to audit | Least-privilege permissions on all workflows | Workflow + script | M | Test-WorkflowPermissions.ps1 |
| 47 npm CVEs unaddressed; no scanning | Vulnerabilities (#19) | High | 12 high + 8 critical CVEs; no scanning pipeline | Dependency review on PRs + pip-audit + Dependabot alerts | Reusable workflow | M | dependency-review.yml + pip-audit.yml |
| No CI/CD pipeline with tests | CI-Tests (#3) | Low | `npm test` defined; no CI pipeline | GitHub Actions CI running tests on PRs | Reusable workflow | M | CI workflow (pr-validation.yml) |
| No Best Practices badge enrollment | CII-Best-Practices (#4) | Low | No GOVERNANCE.md; not enrolled | Badge enrollment + GOVERNANCE.md | Platform config | M | GOVERNANCE.md template + bestpractices.dev enrollment |
| No LICENSE file | License (#10) | Low | No LICENSE file | LICENSE with SPDX-compatible identifier | Platform config | S | LICENSE template |
| No fuzzing infrastructure | Fuzzing (#9) | Medium | No fuzzing | ClusterFuzzLite or custom harness for critical paths | New capability | L | ClusterFuzzLite (external) |
| No automated release management | Packaging (#12) | Medium | Manual deploys; no published packages | release-please for automated releases | Workflow copy/modify | M | release-please pipeline |
| 2 contributors; low activity | Contributors (#6) | Low | 2 unique contributors | Organic growth | N/A (organic) | — | N/A |
| Low commit cadence | Maintained (#11) | High | 4 commits in past year | Organic improvement via modernization | N/A (organic) | — | N/A |

## Adoption Recommendations

### Tier 1 — Quick Wins (S effort, Platform Config)

Deploy these first to establish foundational supply chain hygiene:

1. **Branch-Protection**: Enable required reviews (1+ reviewer), require status checks to pass, enable signed commits via GitHub repository settings.
2. **Code-Review**: Create `CODEOWNERS` file mapping service directories to team members. Enable "require review from code owners" in branch protection.
3. **Security-Policy**: Create `SECURITY.md` with a vulnerability disclosure process (email, expected response time, scope).
4. **License**: Add a `LICENSE` file with an appropriate SPDX identifier.
5. **Dependabot**: Add `.github/dependabot.yml` configured for `npm` (mobile-api) and `pip` (fraud-service) ecosystems with weekly update schedule.

### Tier 2 — Reusable Workflow Adoption (M effort)

Establish CI/CD and scanning pipelines:

6. **CI-Tests**: Create a GitHub Actions workflow that runs `npm test` for mobile-api and Python tests for fraud-service on every PR.
7. **SAST (CodeQL)**: Add CodeQL analysis workflow scanning JavaScript, Python, and Java.
8. **Vulnerabilities**: Add `dependency-review.yml` for PR-time dependency change analysis and `pip-audit.yml` for Python vulnerability scanning.

### Tier 3 — Workflow + Script Adoption (M effort)

Harden the new CI/CD pipeline:

9. **Pinned-Dependencies**: Generate `package-lock.json`; add `dependency-pinning-scan.yml` with `Test-DependencyPinning.ps1` to enforce SHA pinning on all Actions.
10. **Token-Permissions**: Add `Test-WorkflowPermissions.ps1` to validate least-privilege `permissions:` blocks on all workflows.

### Tier 4 — Advanced Supply Chain Controls (L effort)

Build provenance and release integrity:

11. **Signed-Releases**: Implement Sigstore keyless signing via gitsign for tags; add `actions/attest-build-provenance` to release workflow.
12. **SBOM**: Add `anchore/sbom-action` to release pipeline producing SPDX-JSON; attach to releases; add SBOM attestation via `actions/attest`.
13. **CII-Best-Practices**: Create `GOVERNANCE.md`; enroll in OpenSSF Best Practices Badge program at bestpractices.dev.
14. **Release Management**: Implement release-please for conventional-commit-driven automated releases.

### Tier 5 — Future State (L+ effort)

15. **Fuzzing**: Evaluate ClusterFuzzLite for critical transaction processing paths in mobile-api and fraud-service. Lower priority given current maturity level.

### Scorecard Projection

| Milestone | Est. Score | Checks Improved |
|-----------|-----------|-----------------|
| Current | ~1/10 | 3 passing (Binary-Artifacts, Dangerous-Workflow, Webhooks) |
| After Tier 1 | ~3/10 | +5 (Branch-Protection, Code-Review, Security-Policy, License, Dependency-Update-Tool) |
| After Tier 2 | ~5/10 | +3 (CI-Tests, SAST, Vulnerabilities) |
| After Tier 3 | ~6/10 | +2 (Pinned-Dependencies, Token-Permissions) |
| After Tier 4 | ~8/10 | +4 (Signed-Releases, SBOM, CII-Best-Practices, Packaging) |
| After Tier 5 | ~9/10 | +1 (Fuzzing) |
