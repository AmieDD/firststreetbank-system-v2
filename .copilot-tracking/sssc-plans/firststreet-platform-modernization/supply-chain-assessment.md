# Supply Chain Assessment — firststreet-platform-modernization

**Date:** 2026-05-02
**Entry Mode:** from-prd
**Repository:** AmieDD/firststreetbank-system-v2

## Summary

- Covered: 0/27
- Partial: 0/27
- Gap: 26/27
- N/A: 1/27

## Detailed Assessment

### hve-core Unique Capabilities

| # | Capability | Status | Evidence |
|---|-----------|--------|----------|
| 1 | pip-audit | ❌ Gap | No `.github/workflows/` directory; no pip-audit configuration |
| 2 | Action version consistency | ❌ Gap | No GitHub Actions workflows exist |
| 3 | Automated SHA pinning updates | ❌ Gap | No Actions to pin |
| 4 | Consolidated weekly security summary | ❌ Gap | No security scan workflows; Snyk dashboard exists but unused |
| 5 | Get-VerifiedDownload.ps1 | ❌ Gap | No verified download utility; `batch/run_nightly.sh` uses FTP without integrity checks |
| 6 | Security workflow orchestration | ❌ Gap | No CI/CD or security workflows |

### physical-ai-toolchain Unique Capabilities

| # | Capability | Status | Evidence |
|---|-----------|--------|----------|
| 7 | SBOM generation | ❌ Gap | No SBOM tooling; no `package-lock.json` or `pip freeze` artifact |
| 8 | Sigstore signing | ❌ Gap | No `.gitsign*` config; no signing workflow |
| 9 | DAST/ZAP | ❌ Gap | No DAST tooling |
| 10 | Dual attestation | ❌ Gap | No attestation workflows |
| 11 | Stale docs → issue | ❌ Gap | Docs stale (runbook verified 2014) with no automation to detect drift |
| 12 | OpenSSF Best Practices badge | ❌ Gap | No `GOVERNANCE.md` or badge enrollment |
| 13 | Dependabot security prefix enrichment | ❌ Gap | No Dependabot configuration |
| 14 | Comprehensive threat model | ❌ Gap | No threat model document |
| 15 | release-please pipeline | ❌ Gap | No automated release management; manual deploys only |
| 16 | Vulnerability SLA | ❌ Gap | No defined SLA; 47 npm vulnerabilities unaddressed per `package.json` comments |

### Shared Capabilities

| # | Capability | Status | Evidence |
|---|-----------|--------|----------|
| 17 | Dependency pinning | ❌ Gap | `package.json` uses caret ranges with no lockfile; `requirements.txt` uses `==` pins (pip only) |
| 18 | SHA staleness | ❌ Gap | No Actions to check |
| 19 | gitleaks | ❌ Gap | No secret scanning; hardcoded secrets confirmed in `server.js`, `app.py` |
| 20 | CodeQL | ❌ Gap | No CodeQL or SAST of any kind |
| 21 | Dependency review | ❌ Gap | No PR-time dependency review workflow |
| 22 | OpenSSF Scorecard | ❌ Gap | No Scorecard workflow |
| 23 | Workflow permissions | ➖ N/A | No workflows exist; relevant when CI/CD is established |
| 24 | Copyright headers | ❌ Gap | No copyright headers in source files |
| 25 | Dependabot | ❌ Gap | No `.github/dependabot.yml` |
| 26 | SECURITY.md | ❌ Gap | No security policy document |
| 27 | CODEOWNERS | ❌ Gap | No `CODEOWNERS` file; no ownership assigned per PRD |
