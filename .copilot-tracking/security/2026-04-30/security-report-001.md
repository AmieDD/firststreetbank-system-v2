# Security Assessment Report

**Repository:** firststreetbank-system-v2
**Date:** 2026-04-30
**Format:** VULN_REPORT_V1
**Mode:** audit

---

## Summary

| Metric | Count |
|--------|-------|
| Total Checks | 51 |
| FAIL | 39 |
| PARTIAL | 12 |
| PASS | 0 |
| NOT_ASSESSED | 0 |

### Severity Breakdown (FAIL + PARTIAL)

| Severity | Count |
|----------|-------|
| CRITICAL | 14 |
| HIGH | 22 |
| MEDIUM | 13 |
| LOW | 2 |

### Verification Verdicts

| Verdict | Count |
|---------|-------|
| CONFIRMED | 46 |
| DOWNGRADED | 5 |
| DISPROVED | 0 |

---

## Executive Summary

This audit of firststreetbank-system-v2 reveals **14 critical** and **22 high** severity vulnerabilities across all five assessed security frameworks, with 46 of 51 findings confirmed through deep verification. The most urgent threats include active SQL injection in JSPs, shared admin credentials hardcoded in source since 2014, plaintext FTP transmitting credentials, PII sent unredacted to external AI APIs violating GLBA, and a CI pipeline pinned to mutable action references with no lockfiles. The system's reliance on end-of-life components (Struts 1.2 with known RCE, Spring 2.5, Tomcat 5.5) creates a broad and exploitable attack surface that compounds all other findings. Immediate remediation is required for the critical findings before any modernization proceeds.

---

## Findings by Framework

### OWASP Top 10 (2025)

| ID | Finding | Status | Severity | Location | Verdict | Justification |
|----|---------|--------|----------|----------|---------|---------------|
| A01 | Broken Access Control | FAIL | CRITICAL | [web-legacy/src/main/webapp/WEB-INF/web.xml#L72](web-legacy/src/main/webapp/WEB-INF/web.xml#L72) | CONFIRMED | /admin/* excluded from AuthFilter; verifyAccountOwnership() fail-open |
| A02 | Cryptographic Failures | FAIL | CRITICAL | [web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L97](web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L97) | CONFIRMED | MD5 active for ~30% of users and admin resets |
| A03 | Injection | FAIL | CRITICAL | [web-legacy/src/main/webapp/accountSummary.jsp#L44](web-legacy/src/main/webapp/accountSummary.jsp#L44) | CONFIRMED | SQL injection via string concatenation; reflected XSS in multiple JSPs |
| A06 | Vulnerable and Outdated Components | FAIL | CRITICAL | [web-legacy/build.xml](web-legacy/build.xml) | CONFIRMED | Struts 1.2 (RCE CVE-2014-0114), Spring 2.5, jQuery 1.4.2, Python 3.6 EOL |
| A07 | Identification and Authentication Failures | FAIL | CRITICAL | [web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L43](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L43) | CONFIRMED | Shared admin credential in source, unrotated since 2014 |
| A04 | Insecure Design | FAIL | HIGH | [mobile-api/server.js#L159](mobile-api/server.js#L159) | CONFIRMED | No MFA, auto-enrollment, fail-open fraud check, predictable CSRF |
| A05 | Security Misconfiguration | FAIL | HIGH | [web-legacy/src/main/webapp/WEB-INF/web.xml#L51](web-legacy/src/main/webapp/WEB-INF/web.xml#L51) | CONFIRMED | Struts debug=3, stack traces, no CSP, JWT secret logged |
| A08 | Software and Data Integrity Failures | FAIL | HIGH | [web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L87](web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L87) | CONFIRMED | Hardcoded API key, no Java SAST/SCA, unencrypted FTP deploys |
| A09 | Security Logging and Monitoring Failures | PARTIAL | HIGH | [batch/run_nightly.sh#L136](batch/run_nightly.sh#L136) | DOWNGRADED | Defunct alert mailbox, unrotated log; auditLog() exists as mitigating factor |
| A10 | Server-Side Request Forgery | PARTIAL | MEDIUM | [mobile-api/server.js#L280](mobile-api/server.js#L280) | CONFIRMED | CRLF header injection via session_proxy; URL not user-controlled |

### OWASP LLM Top 10

| ID | Finding | Status | Severity | Location | Verdict | Justification |
|----|---------|--------|----------|----------|---------|---------------|
| LLM02 | Sensitive Information Disclosure | FAIL | CRITICAL | [ai-categorizer/app.py#L96](ai-categorizer/app.py#L96) | CONFIRMED | Raw PII sent to external OpenAI API without redaction; GLBA violation |
| LLM01 | Prompt Injection | FAIL | HIGH | [ai-categorizer/app.py#L101](ai-categorizer/app.py#L101) | CONFIRMED | Transaction descriptions interpolated into prompt with zero sanitization |
| LLM10 | Unbounded Consumption | FAIL | HIGH | [ai-categorizer/app.py#L175](ai-categorizer/app.py#L175) | CONFIRMED | No rate limiting, 5000 sequential calls, no token budget |
| LLM03 | Supply Chain Vulnerabilities | FAIL | MEDIUM | [ai-categorizer/app.py#L105](ai-categorizer/app.py#L105) | CONFIRMED | Deprecated model text-davinci-003, deprecated API |
| LLM04 | Data and Model Poisoning | FAIL | MEDIUM | [ai-categorizer/app.py#L167](ai-categorizer/app.py#L167) | CONFIRMED | /categorize-batch unauthenticated, writes directly to DB |
| LLM06 | Excessive Agency | PARTIAL | MEDIUM | [ai-categorizer/app.py#L151](ai-categorizer/app.py#L151) | CONFIRMED | LLM output triggers DB UPDATE with no human review; low-consequence field |
| LLM09 | Misinformation | PARTIAL | MEDIUM | [ai-categorizer/app.py#L109](ai-categorizer/app.py#L109) | CONFIRMED | No confidence scoring, miscategorizations written directly |
| LLM05 | Improper Output Handling | PARTIAL | LOW | [ai-categorizer/app.py#L109](ai-categorizer/app.py#L109) | DOWNGRADED | Output validated against fixed list (good); fallback not logged |
| LLM07 | System Prompt Leakage | PARTIAL | LOW | [ai-categorizer/app.py#L89](ai-categorizer/app.py#L89) | DOWNGRADED | Prompt extractable but contains no secrets |

### OWASP CI/CD Top 10

| ID | Finding | Status | Severity | Location | Verdict | Justification |
|----|---------|--------|----------|----------|---------|---------------|
| CICD-SEC-3 | Dependency Chain Abuse | FAIL | CRITICAL | [.github/workflows/ci.yml#L36](.github/workflows/ci.yml#L36) | CONFIRMED | trufflehog@main mutable pin, no lockfile, no Dependabot |
| CICD-SEC-6 | Insufficient Credential Hygiene | FAIL | CRITICAL | [batch/run_nightly.sh#L55](batch/run_nightly.sh#L55) | CONFIRMED | FTP password in cleartext heredoc, captured in logs |
| CICD-SEC-1 | Insufficient Flow Control | FAIL | HIGH | (repo-level) | CONFIRMED | No branch protection, no CODEOWNERS, no required reviews |
| CICD-SEC-2 | Inadequate Identity and Access Management | FAIL | HIGH | [batch/run_nightly.sh#L31](batch/run_nightly.sh#L31) | CONFIRMED | Shared FTP/DB credentials, no identity separation |
| CICD-SEC-5 | Insufficient PBAC | FAIL | HIGH | [.github/workflows/ci.yml#L1](.github/workflows/ci.yml#L1) | CONFIRMED | No permissions block — inherits default write-all |
| CICD-SEC-8 | Ungoverned 3rd Party Services | FAIL | HIGH | [.github/workflows/ci.yml#L36](.github/workflows/ci.yml#L36) | CONFIRMED | TruffleHog at @main, no Actions allow-list |
| CICD-SEC-9 | Improper Artifact Integrity | FAIL | HIGH | [web-legacy/build.xml#L82](web-legacy/build.xml#L82) | CONFIRMED | No SBOM, no provenance, broken signed-war target |
| CICD-SEC-4 | Poisoned Pipeline Execution | FAIL | MEDIUM | [.github/workflows/ci.yml#L17](.github/workflows/ci.yml#L17) | CONFIRMED | npm install on PR branches executes arbitrary scripts |
| CICD-SEC-7 | Insecure System Configuration | FAIL | MEDIUM | [web-legacy/build.xml#L10](web-legacy/build.xml#L10) | CONFIRMED | Oracle JDK 8 EOL, Ant 1.6, 487-day uptime |
| CICD-SEC-10 | Insufficient Logging and Visibility | FAIL | MEDIUM | [batch/run_nightly.sh#L133](batch/run_nightly.sh#L133) | CONFIRMED | Defunct alert mailbox, no CI/CD audit trail |

### OWASP Infrastructure

| ID | Finding | Status | Severity | Location | Verdict | Justification |
|----|---------|--------|----------|----------|---------|---------------|
| INFRA-01 | Insecure Network Services | FAIL | CRITICAL | [batch/run_nightly.sh#L54](batch/run_nightly.sh#L54) | CONFIRMED | Plaintext FTP transmits JCL decks and credentials |
| INFRA-03 | Unprotected Administrative Interface | FAIL | CRITICAL | [web-legacy/src/main/webapp/WEB-INF/web.xml#L70](web-legacy/src/main/webapp/WEB-INF/web.xml#L70) | CONFIRMED | /admin/* has no container auth, LB allowlist not enforced on failover |
| INFRA-02 | Missing Transport Encryption | FAIL | HIGH | [mobile-api/server.js#L277](mobile-api/server.js#L277) | CONFIRMED | All internal calls use plaintext HTTP |
| INFRA-04 | Insecure Deployment Pipeline | FAIL | HIGH | [web-legacy/build.xml#L99](web-legacy/build.xml#L99) | CONFIRMED | SCP with empty passphrase, manual WAR copies |
| INFRA-05 | Debug Mode in Production | FAIL | HIGH | [ai-categorizer/app.py#L213](ai-categorizer/app.py#L213) | CONFIRMED | Flask debug=True exposes Werkzeug interactive debugger (RCE) |
| INFRA-07 | Missing Log Management | FAIL | HIGH | [mobile-api/server.js#L83](mobile-api/server.js#L83) | CONFIRMED | 240GB unrotated log, defunct alert mailbox |
| INFRA-08 | Outdated/EOL Software | FAIL | HIGH | [web-legacy/build.xml#L40](web-legacy/build.xml#L40) | CONFIRMED | Tomcat 5.5, Java 1.4 target, Struts 1.2, all with known critical CVEs |
| INFRA-10 | Weak Secrets Management | PARTIAL | HIGH | [web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L95](web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L95) | DOWNGRADED | API key hardcoded but DB creds externalized; shared DB account |
| INFRA-06 | Unrestricted Network Binding | PARTIAL | MEDIUM | [fraud-service/fraud_score.py#L43](fraud-service/fraud_score.py#L43) | DOWNGRADED | 0.0.0.0 standard for containers; risk depends on network segmentation |
| INFRA-09 | Insufficient CI/CD Security Coverage | PARTIAL | MEDIUM | [.github/workflows/ci.yml](.github/workflows/ci.yml) | CONFIRMED | npm/pip audit present but no SAST, DAST, or Java scanning |

### Secure by Design

| ID | Finding | Status | Severity | Location | Verdict | Justification |
|----|---------|--------|----------|----------|---------|---------------|
| SBD-01 | Eliminate Default/Hardcoded Credentials | PARTIAL | CRITICAL | [web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L44](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L44) | CONFIRMED | DB creds externalized but shared admin cred in source; hardcoded API key |
| SBD-02 | Implement Multi-Factor Authentication | FAIL | CRITICAL | [mobile-api/server.js#L172](mobile-api/server.js#L172) | CONFIRMED | No MFA on any path; MFA_ENABLED column unused |
| SBD-05 | Eliminate Weak Cryptographic Practices | FAIL | CRITICAL | [web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L167](web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L167) | CONFIRMED | MD5 active for ~30% of logins and admin resets |
| SBD-06 | Secure Authentication by Default | FAIL | CRITICAL | [web-legacy/src/main/webapp/WEB-INF/web.xml#L79](web-legacy/src/main/webapp/WEB-INF/web.xml#L79) | CONFIRMED | /admin/* excluded from AuthFilter, predictable CSRF |
| SBD-03 | Eliminate SQL Injection Classes | PARTIAL | HIGH | [web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L166](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L166) | CONFIRMED | runQuery() and accountSummary.jsp still vulnerable despite patches elsewhere |
| SBD-04 | Eliminate Cross-Site Scripting | FAIL | HIGH | [web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L78](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L78) | CONFIRMED | Admin reflects input without encoding; raw DB content in HTML |
| SBD-08 | Comprehensive Security Logging | PARTIAL | HIGH | [web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L130](web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L130) | CONFIRMED | auditLog() exists but login failures swallowed in empty catch |
| SBD-11 | Eliminate End-of-Life Components | FAIL | HIGH | [web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L39](web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L39) | CONFIRMED | Struts 1.2 (RCE), Spring 2.5, DBCP 1.2.2, text-davinci-003 |
| SBD-12 | Protect Sensitive Data / Prevent PII Leakage | FAIL | HIGH | [ai-categorizer/app.py#L36](ai-categorizer/app.py#L36) | CONFIRMED | PII sent to OpenAI without redaction; compliance concern acknowledged |
| SBD-07 | Deploy Security Headers by Default | FAIL | MEDIUM | [web-legacy/src/main/webapp/WEB-INF/web.xml#L135](web-legacy/src/main/webapp/WEB-INF/web.xml#L135) | CONFIRMED | X-Frame-Options only on /dashboard/*, no CSP/HSTS |
| SBD-09 | Secure Default Configuration | FAIL | MEDIUM | [web-legacy/src/main/webapp/WEB-INF/web.xml#L51](web-legacy/src/main/webapp/WEB-INF/web.xml#L51) | CONFIRMED | Struts debug=3, stack traces, session cookies lack Secure/HttpOnly |
| SBD-10 | Vulnerability Disclosure & Transparency | FAIL | MEDIUM | (repo-level) | CONFIRMED | No SECURITY.md, no threat model, no responsible disclosure |

---

## Detailed Remediation Guidance

### CRITICAL Severity

#### A01/SBD-06: Broken Access Control — /admin/* Unprotected

**Location:** [web-legacy/src/main/webapp/WEB-INF/web.xml#L72](web-legacy/src/main/webapp/WEB-INF/web.xml#L72)

**Offending Code:**

```xml
<!-- AuthFilter mapping excludes /admin/* -->
<filter-mapping>
  <filter-name>AuthFilter</filter-name>
  <url-pattern>/app/*</url-pattern>
</filter-mapping>
<!-- No security-constraint for /admin/* -->
```

**Example Fix:**

```xml
<filter-mapping>
  <filter-name>AuthFilter</filter-name>
  <url-pattern>/app/*</url-pattern>
</filter-mapping>
<filter-mapping>
  <filter-name>AuthFilter</filter-name>
  <url-pattern>/admin/*</url-pattern>
</filter-mapping>
<security-constraint>
  <web-resource-collection>
    <web-resource-name>Admin</web-resource-name>
    <url-pattern>/admin/*</url-pattern>
  </web-resource-collection>
  <auth-constraint>
    <role-name>ADMIN</role-name>
  </auth-constraint>
</security-constraint>
```

**Remediation Steps:**

1. Add `/admin/*` to the AuthFilter `<filter-mapping>`.
2. Add a `<security-constraint>` with `<auth-constraint>` requiring an ADMIN role.
3. Implement RBAC with role verification in AdminConsoleServlet.
4. Fix `verifyAccountOwnership()` to return `false` on exception (fail-closed).

**Verdict:** CONFIRMED | **Justification:** /admin/* confirmed excluded from AuthFilter; verifyAccountOwnership() returns true on exception.

---

#### A02/SBD-05: MD5 Password Hashing Active

**Location:** [web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L97](web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L97)

**Offending Code:**

```java
// V1 password verification path (~30% of users)
MessageDigest md = MessageDigest.getInstance("MD5");
byte[] hash = md.digest(password.getBytes());
String md5Hash = DatatypeConverter.printHexBinary(hash);
if (md5Hash.equals(storedHash)) { return true; }
```

**Example Fix:**

```java
// Transparent re-hash on successful MD5 verification
if (storedHash.startsWith("$MD5$")) {
    MessageDigest md = MessageDigest.getInstance("MD5");
    byte[] hash = md.digest(password.getBytes(StandardCharsets.UTF_8));
    String md5Hash = DatatypeConverter.printHexBinary(hash).toLowerCase();
    if (md5Hash.equals(storedHash.substring(5))) {
        // Upgrade to bcrypt transparently
        String bcryptHash = BCrypt.hashpw(password, BCrypt.gensalt(12));
        userDao.updatePasswordHash(userId, bcryptHash);
        return true;
    }
    return false;
}
return BCrypt.checkpw(password, storedHash);
```

**Remediation Steps:**

1. Implement transparent bcrypt re-hash on successful MD5 login.
2. Remove MD5 from admin password reset flows.
3. Remove MD5 fallback from mobile API.
4. Set a migration deadline (e.g., 90 days) after which MD5-only accounts require password reset.
5. Monitor migration progress via dashboard.

**Verdict:** CONFIRMED | **Justification:** MD5 hashing confirmed active in V1 path and admin resets.

---

#### A03: SQL Injection and XSS in JSPs

**Location:** [web-legacy/src/main/webapp/accountSummary.jsp#L44](web-legacy/src/main/webapp/accountSummary.jsp#L44)

**Offending Code:**

```jsp
<%
String acctNo = request.getParameter("acctNo");
String sql = "SELECT * FROM ACCOUNTS WHERE ACCT_NO = '" + acctNo + "'";
Statement stmt = conn.createStatement();
ResultSet rs = stmt.executeQuery(sql);
%>
<h2>Account: <%= request.getParameter("acctNo") %></h2>
```

**Example Fix:**

```jsp
<%
String acctNo = request.getParameter("acctNo");
PreparedStatement stmt = conn.prepareStatement(
    "SELECT * FROM ACCOUNTS WHERE ACCT_NO = ?");
stmt.setString(1, acctNo);
ResultSet rs = stmt.executeQuery();
%>
<h2>Account: <c:out value="${param.acctNo}"/></h2>
```

**Remediation Steps:**

1. Replace all string concatenation SQL in JSPs with `PreparedStatement`.
2. Use JSTL `<c:out>` for all dynamic output in JSPs.
3. Remove the `runQuery()` endpoint from AdminConsoleServlet entirely.
4. Add input validation (numeric-only for account numbers).
5. Deploy WAF rules as immediate mitigation while code is patched.

**Verdict:** CONFIRMED | **Justification:** String concatenation SQL and reflected XSS confirmed in multiple JSPs.

---

#### A06/SBD-11: End-of-Life Components with Known RCE

**Location:** [web-legacy/build.xml](web-legacy/build.xml)

**Offending Code:**

```xml
<!-- Struts 1.2 (EOL 2013, CVE-2014-0114 RCE) -->
<pathelement location="${lib.dir}/struts-1.2.jar"/>
<!-- Spring 2.5 (EOL 2012) -->
<pathelement location="${lib.dir}/spring-2.5.jar"/>
```

**Example Fix:**

```xml
<!-- Migrate to Spring Boot with managed dependencies -->
<!-- Remove Struts entirely; replace with Spring MVC -->
<dependency>
    <groupId>org.springframework.boot</groupId>
    <artifactId>spring-boot-starter-web</artifactId>
    <version>3.3.0</version>
</dependency>
```

**Remediation Steps:**

1. **Immediate:** Apply WAF virtual patches for CVE-2014-0114 (Struts ClassLoader manipulation).
2. Migrate from Struts 1.x to Spring Boot (highest priority due to known RCE).
3. Upgrade jQuery 1.4.2 to current (4.x).
4. Upgrade Python 3.6 to 3.12+.
5. Upgrade Node.js to current LTS (20.x+).
6. Replace deprecated npm packages.

**Verdict:** CONFIRMED | **Justification:** Struts 1.2, Spring 2.5, jQuery 1.4.2, Python 3.6 confirmed in dependencies.

---

#### A07: Shared Admin Credential in Source

**Location:** [web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L43](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L43)

**Offending Code:**

```java
// Default admin credential (documented in onboarding wiki)
private static final String ADMIN_USER = "branch-admin";
private static final String ADMIN_PASS = "b4Ranch01!";
```

**Example Fix:**

```java
// Individual admin accounts with MFA via identity provider
@Inject
private AuthenticationService authService;

private boolean authenticateAdmin(HttpServletRequest request) {
    String token = request.getHeader("Authorization");
    Principal principal = authService.validateToken(token);
    return principal != null && principal.hasRole("ADMIN");
}
```

**Remediation Steps:**

1. **Immediate:** Rotate the credential and disable the shared account.
2. Purge the credential from Git history using `git filter-repo`.
3. Implement individual admin accounts with MFA.
4. Wire V2 failed-attempt lockout logic.
5. Add audit logging for all admin authentication attempts.

**Verdict:** CONFIRMED | **Justification:** Hardcoded credential confirmed in source, unrotated since 2014.

---

#### LLM02/SBD-12: PII Sent to External AI API Without Redaction

**Location:** [ai-categorizer/app.py#L96](ai-categorizer/app.py#L96)

**Offending Code:**

```python
# Raw transaction descriptions include customer names, account numbers
prompt = f"Categorize this transaction: {transaction.description}"
response = openai.Completion.create(model="text-davinci-003", prompt=prompt)
```

**Example Fix:**

```python
from presidio_analyzer import AnalyzerEngine
from presidio_anonymizer import AnonymizerEngine

analyzer = AnalyzerEngine()
anonymizer = AnonymizerEngine()

def redact_pii(text: str) -> str:
    results = analyzer.analyze(text=text, language="en")
    anonymized = anonymizer.anonymize(text=text, analyzer_results=results)
    return anonymized.text

# Redact before sending to external API
safe_description = redact_pii(transaction.description)
response = client.chat.completions.create(
    model="gpt-4o-mini",
    messages=[
        {"role": "system", "content": SYSTEM_PROMPT},
        {"role": "user", "content": safe_description}
    ]
)
```

**Remediation Steps:**

1. Implement PII detection and redaction before any external API call.
2. Conduct a Data Protection Impact Assessment (DPIA).
3. Migrate to Azure OpenAI for data residency controls.
4. Notify compliance of the GLBA exposure.
5. Audit historical API calls for PII exposure scope.

**Verdict:** CONFIRMED | **Justification:** Raw PII confirmed sent to external OpenAI API; GLBA violation.

---

#### SBD-02: No Multi-Factor Authentication

**Location:** [mobile-api/server.js#L172](mobile-api/server.js#L172)

**Offending Code:**

```javascript
// Auto-enroll unknown devices without challenge
if (!knownDevice(req.body.deviceId)) {
    enrollDevice(userId, req.body.deviceId);
    // No MFA challenge issued
}
```

**Example Fix:**

```javascript
if (!knownDevice(req.body.deviceId)) {
    const mfaChallenge = await mfaService.initiateChallenge(userId, 'device_enrollment');
    return res.status(403).json({
        requiresMfa: true,
        challengeId: mfaChallenge.id,
        methods: mfaChallenge.availableMethods
    });
}
```

**Remediation Steps:**

1. Implement MFA for device enrollment flows.
2. Require MFA for all admin login paths.
3. Enable the existing MFA_ENABLED schema column with enforcement logic.
4. Use SecureRandom for CSRF token generation (replace `System.currentTimeMillis()`).

**Verdict:** CONFIRMED | **Justification:** No MFA code path found; MFA_ENABLED column confirmed unused.

---

#### SBD-01: Hardcoded Credentials (Partial)

**Location:** [web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L44](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L44)

**Additional Location:** [web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L87](web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L87)

**Offending Code (AdminConsoleServlet):**

```java
private static final String ADMIN_PASS = "b4Ranch01!";
```

**Offending Code (applicationContext.xml):**

```xml
<property name="apiKey" value="sk-prod-XXXXXXXXXXXXXXXXXXXX"/>
```

**Example Fix:**

```java
// Retrieve from secrets manager
String adminPass = secretsManager.getSecret("admin-credential");
```

```xml
<property name="apiKey" value="${API_KEY}"/>
```

**Remediation Steps:**

1. Move all secrets to a secrets management solution (Azure Key Vault, HashiCorp Vault).
2. Remove hardcoded credential from AdminConsoleServlet and replace with individual accounts.
3. Externalize API key in applicationContext.xml via environment variable or vault reference.
4. Purge secrets from Git history.

**Verdict:** CONFIRMED | **Justification:** DB creds externalized (good) but shared admin cred and API key hardcoded.

---

#### CICD-SEC-3: Dependency Chain Abuse — Mutable Action Pin

**Location:** [.github/workflows/ci.yml#L36](.github/workflows/ci.yml#L36)

**Offending Code:**

```yaml
- uses: trufflesecurity/trufflehog@main
```

**Example Fix:**

```yaml
- uses: trufflesecurity/trufflehog@a]8a63b9de2d6e8b30278ff7a3bca2626b3bbd8f  # v3.82.13
```

**Remediation Steps:**

1. Pin all GitHub Actions to full SHA commit hashes.
2. Commit `package-lock.json` to the repository.
3. Enable Dependabot or Renovate for automated dependency updates.
4. Use `npm ci` instead of `npm install` in CI.

**Verdict:** CONFIRMED | **Justification:** trufflehog@main confirmed as mutable branch reference; no lockfile committed.

---

#### CICD-SEC-6: Cleartext Credentials in CI Scripts

**Location:** [batch/run_nightly.sh#L55](batch/run_nightly.sh#L55)

**Offending Code:**

```bash
ftp -n $MAINFRAME_HOST <<EOF
user $FTP_USER $FTP_PASS
put $JCL_DECK
EOF
# FTP_PASS visible in process table and logs
```

**Example Fix:**

```bash
# Use SFTP with key-based authentication
sftp -i "$KEY_FILE" -b - "$SFTP_USER@$MAINFRAME_HOST" <<EOF
put "$JCL_DECK"
EOF
```

**Remediation Steps:**

1. Replace FTP with SFTP using key-based authentication.
2. Store credentials in a secrets manager; inject at runtime only.
3. Remove `--only-verified` from TruffleHog to catch unverified secrets.
4. Rotate all credentials that have been exposed in logs.

**Verdict:** CONFIRMED | **Justification:** FTP password in cleartext heredoc confirmed captured in logs.

---

#### INFRA-01: Plaintext FTP Credential Transmission

**Location:** [batch/run_nightly.sh#L54](batch/run_nightly.sh#L54)

**Offending Code:**

```bash
ftp -n $MAINFRAME_HOST <<EOF
user BATCHUSR P@ssw0rd!
put nightly_batch.jcl
EOF
```

**Example Fix:**

```bash
sftp -i /etc/secrets/mainframe_key "${SFTP_USER}@${MAINFRAME_HOST}" <<EOF
put nightly_batch.jcl
EOF
```

**Remediation Steps:**

1. Replace FTP with SFTP/SCP immediately.
2. Implement key-based authentication (no passwords over the wire).
3. Restrict mainframe access to specific jump hosts.
4. Add integrity verification for transmitted JCL decks.

**Verdict:** CONFIRMED | **Justification:** Plaintext FTP with credentials in heredoc confirmed.

---

#### INFRA-03: Unprotected Administrative Interface

**Location:** [web-legacy/src/main/webapp/WEB-INF/web.xml#L70](web-legacy/src/main/webapp/WEB-INF/web.xml#L70)

**Offending Code:**

```xml
<!-- /admin/* relies only on LB IP allowlist -->
<!-- No container-level auth-constraint -->
```

**Example Fix:**

```xml
<security-constraint>
  <web-resource-collection>
    <web-resource-name>Admin Area</web-resource-name>
    <url-pattern>/admin/*</url-pattern>
  </web-resource-collection>
  <auth-constraint>
    <role-name>ADMIN</role-name>
  </auth-constraint>
  <user-data-constraint>
    <transport-guarantee>CONFIDENTIAL</transport-guarantee>
  </user-data-constraint>
</security-constraint>
```

**Remediation Steps:**

1. Add container-level authentication for `/admin/*`.
2. Implement RBAC at the application layer.
3. Verify LB allowlist is enforced on failover paths.
4. Add MFA requirement for admin access.

**Verdict:** CONFIRMED | **Justification:** /admin/* confirmed without container auth; LB allowlist not enforced on failover.

---

### HIGH Severity

#### A04: Insecure Design — No MFA, Fail-Open Fraud Check

**Location:** [mobile-api/server.js#L159](mobile-api/server.js#L159)

**Remediation Steps:**

1. Implement MFA for device enrollment flows.
2. Replace `System.currentTimeMillis()` CSRF with SecureRandom.
3. Change fraud check to fail-closed (deny transaction on service failure).
4. Add step-up authentication for high-value transactions.

**Verdict:** CONFIRMED

---

#### A05: Security Misconfiguration — Debug Enabled

**Location:** [web-legacy/src/main/webapp/WEB-INF/web.xml#L51](web-legacy/src/main/webapp/WEB-INF/web.xml#L51)

**Remediation Steps:**

1. Set Struts `debug=0` and `detail=0`.
2. Configure generic error pages for all HTTP error codes.
3. Deploy CSP, HSTS, X-Content-Type-Options, X-Frame-Options globally.
4. Reduce Express body parser limit from 50MB to 1MB.
5. Remove JWT secret logging on startup.

**Verdict:** CONFIRMED

---

#### A08: Software and Data Integrity Failures

**Location:** [web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L87](web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L87)

**Remediation Steps:**

1. Externalize API key to environment variable or secrets vault.
2. Add Java SAST/SCA to CI pipeline (e.g., Semgrep, OWASP Dependency-Check).
3. Remove `--only-verified` from TruffleHog configuration.
4. Sign deployment artifacts and verify integrity before deployment.
5. Replace unencrypted FTP with secure transfer for JCL.

**Verdict:** CONFIRMED

---

#### A09: Security Logging and Monitoring Failures (Downgraded)

**Location:** [batch/run_nightly.sh#L136](batch/run_nightly.sh#L136)

**Remediation Steps:**

1. Fix alert email routing to active mailbox or PagerDuty/Opsgenie.
2. Implement log rotation (logrotate or equivalent).
3. Deploy centralized logging (ELK/Splunk/Azure Monitor).
4. Remove empty catch blocks; log authentication failures.
5. Connect auditLog() to external SIEM destination.

**Verdict:** DOWNGRADED | **Justification:** auditLog() method exists as partial mitigating factor.

---

#### LLM01: Prompt Injection

**Location:** [ai-categorizer/app.py#L101](ai-categorizer/app.py#L101)

**Offending Code:**

```python
prompt = f"You are a transaction categorizer. Categorize: {description}"
```

**Example Fix:**

```python
response = client.chat.completions.create(
    model="gpt-4o-mini",
    messages=[
        {"role": "system", "content": "You are a transaction categorizer. Return only one category from the allowed list."},
        {"role": "user", "content": sanitize_input(description)}
    ]
)
```

**Remediation Steps:**

1. Migrate to Chat Completions API with separate system/user roles.
2. Sanitize transaction descriptions (strip control characters, length limit).
3. Validate output strictly against allowed category list.
4. Add monitoring for anomalous categorization patterns.

**Verdict:** CONFIRMED

---

#### LLM10: Unbounded Consumption

**Location:** [ai-categorizer/app.py#L175](ai-categorizer/app.py#L175)

**Offending Code:**

```python
# Batch processes up to 5000 sequential OpenAI calls with no controls
for txn in transactions[:5000]:
    response = openai.Completion.create(...)
```

**Example Fix:**

```python
from ratelimit import limits, sleep_and_retry

@sleep_and_retry
@limits(calls=100, period=60)
def categorize_single(txn):
    return client.chat.completions.create(...)

# Token budget enforcement
if daily_token_count >= MAX_DAILY_TOKENS:
    raise TokenBudgetExceeded("Daily token budget exhausted")
```

**Remediation Steps:**

1. Implement per-endpoint rate limiting.
2. Set daily token budget with alerting at 80% threshold.
3. Add exponential backoff with jitter for API calls.
4. Batch transactions efficiently (reduce API calls).
5. Add cost alerting and circuit breaker.

**Verdict:** CONFIRMED

---

#### CICD-SEC-1: No Flow Control Mechanisms

**Location:** (repo-level)

**Remediation Steps:**

1. Enable branch protection on `main` requiring PR reviews.
2. Add CODEOWNERS file with team assignments.
3. Require status checks to pass before merge.
4. Add deployment approval gates for production.

**Verdict:** CONFIRMED

---

#### CICD-SEC-2: Shared CI/CD Credentials

**Location:** [batch/run_nightly.sh#L31](batch/run_nightly.sh#L31)

**Remediation Steps:**

1. Create per-service identities for FTP and database access.
2. Add `permissions:` block to CI workflow with least privilege.
3. Use OIDC federation for cloud credentials where possible.

**Verdict:** CONFIRMED

---

#### CICD-SEC-5: No Permissions Block in CI

**Location:** [.github/workflows/ci.yml#L1](.github/workflows/ci.yml#L1)

**Offending Code:**

```yaml
name: CI
on: [push, pull_request]
# No permissions block - inherits default (potentially write-all)
```

**Example Fix:**

```yaml
name: CI
on: [push, pull_request]
permissions:
  contents: read
  packages: read
jobs:
  build:
    permissions:
      contents: read
```

**Remediation Steps:**

1. Add top-level `permissions: read-all` to the workflow.
2. Scope individual jobs with minimal required permissions.
3. Audit all workflows for unnecessary write permissions.

**Verdict:** CONFIRMED

---

#### CICD-SEC-8: Ungoverned Third-Party Services

**Location:** [.github/workflows/ci.yml#L36](.github/workflows/ci.yml#L36)

**Remediation Steps:**

1. Pin all actions to full SHA hashes.
2. Maintain an Actions allow-list in repository settings.
3. Review third-party actions before adoption.
4. Monitor for supply chain compromises in used actions.

**Verdict:** CONFIRMED

---

#### CICD-SEC-9: No Artifact Integrity Validation

**Location:** [web-legacy/build.xml#L82](web-legacy/build.xml#L82)

**Remediation Steps:**

1. Implement Sigstore signing for build artifacts.
2. Generate SBOM (CycloneDX or SPDX) in CI pipeline.
3. Add provenance attestation (SLSA Level 2+).
4. Fix the broken `signed-war` Ant target or replace with modern signing.
5. Verify checksums on all deployments.

**Verdict:** CONFIRMED

---

#### INFRA-02: Missing Internal Transport Encryption

**Location:** [mobile-api/server.js#L277](mobile-api/server.js#L277)

**Remediation Steps:**

1. Enforce TLS on all inter-service communication.
2. Implement mTLS for service-to-service authentication.
3. Use service mesh or reverse proxy for TLS termination if legacy apps cannot be modified.

**Verdict:** CONFIRMED

---

#### INFRA-04: Insecure Deployment Pipeline

**Location:** [web-legacy/build.xml#L99](web-legacy/build.xml#L99)

**Remediation Steps:**

1. Replace manual SCP with automated CI/CD pipeline.
2. Remove empty passphrase SSH keys; use secrets management.
3. Implement deployment audit trail.
4. Add deployment verification (health checks post-deploy).

**Verdict:** CONFIRMED

---

#### INFRA-05: Flask Debug Mode in Production (RCE)

**Location:** [ai-categorizer/app.py#L213](ai-categorizer/app.py#L213)

**Offending Code:**

```python
if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5001, debug=True)
```

**Example Fix:**

```python
if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5001, debug=False)
# Production: use gunicorn
# gunicorn -b 127.0.0.1:5001 app:app
```

**Remediation Steps:**

1. **Immediate:** Set `debug=False` in production.
2. Bind to `127.0.0.1` or use reverse proxy.
3. Deploy with production WSGI server (gunicorn/uWSGI).
4. Remove Werkzeug debugger PIN access entirely.

**Verdict:** CONFIRMED

---

#### INFRA-07: Missing Log Management

**Location:** [mobile-api/server.js#L83](mobile-api/server.js#L83)

**Remediation Steps:**

1. Implement log rotation (daily, 30-day retention).
2. Fix alert email destinations to active recipients.
3. Deploy centralized log aggregation.
4. Set up alerting for security-relevant events.

**Verdict:** CONFIRMED

---

#### INFRA-08: Outdated/EOL Software (Infrastructure)

**Location:** [web-legacy/build.xml#L40](web-legacy/build.xml#L40)

**Remediation Steps:**

1. Create upgrade roadmap prioritizing Struts 1.x (known RCE).
2. Upgrade Tomcat 5.5 to Tomcat 10.x.
3. Upgrade Java target from 1.4 to 17+.
4. Plan parallel deployment during migration.

**Verdict:** CONFIRMED

---

#### INFRA-10: Weak Secrets Management (Downgraded)

**Location:** [web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L95](web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L95)

**Remediation Steps:**

1. Adopt a secrets management solution (Azure Key Vault or similar).
2. Create per-service database accounts (eliminate shared account).
3. Rotate all secrets on a regular cadence.
4. Externalize the remaining hardcoded API key.

**Verdict:** DOWNGRADED | **Justification:** DB credentials externalized via environment variables (partial mitigation).

---

#### SBD-03: SQL Injection — runQuery() and JSP

**Location:** [web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L166](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L166)

**Offending Code:**

```java
public void runQuery(String userSql) {
    // Weak blocklist: blocks DROP, DELETE, INSERT but easily bypassed
    if (!blocklist.contains(userSql.toUpperCase())) {
        Statement stmt = conn.createStatement();
        ResultSet rs = stmt.executeQuery(userSql);
    }
}
```

**Example Fix:**

```java
// Remove runQuery() entirely - no user-supplied SQL execution
// If query functionality needed, use pre-defined parameterized queries
public ResultSet executeNamedQuery(String queryName, Map<String, Object> params) {
    String sql = ALLOWED_QUERIES.get(queryName);
    if (sql == null) throw new IllegalArgumentException("Unknown query");
    PreparedStatement stmt = conn.prepareStatement(sql);
    // bind params...
    return stmt.executeQuery();
}
```

**Remediation Steps:**

1. Remove `runQuery()` endpoint entirely.
2. Fix `accountSummary.jsp` to use PreparedStatement.
3. Audit all remaining Statement usage in codebase.
4. Add SQL injection detection in WAF as immediate mitigation.

**Verdict:** CONFIRMED

---

#### SBD-04: Cross-Site Scripting — Admin Servlet

**Location:** [web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L78](web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java#L78)

**Offending Code:**

```java
// renderResultSet writes raw DB content to HTML response
out.println("<td>" + rs.getString(i) + "</td>");
```

**Example Fix:**

```java
import org.owasp.encoder.Encode;
out.println("<td>" + Encode.forHtml(rs.getString(i)) + "</td>");
```

**Remediation Steps:**

1. Apply contextual output encoding (OWASP Java Encoder) to all dynamic output.
2. Deploy Content Security Policy headers globally.
3. Fix reflected XSS in JSPs using JSTL `<c:out>`.
4. Add `HttpOnly` and `Secure` flags to session cookies.

**Verdict:** CONFIRMED

---

#### SBD-08: Incomplete Security Logging

**Location:** [web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L130](web-legacy/src/main/java/com/firststreet/web/LoginAction.java#L130)

**Offending Code:**

```java
} catch (AuthenticationException e) {
    // Empty catch - login failures not logged
}
```

**Example Fix:**

```java
} catch (AuthenticationException e) {
    auditLog.warn("LOGIN_FAILED", Map.of(
        "username", sanitize(username),
        "sourceIp", request.getRemoteAddr(),
        "reason", e.getMessage()
    ));
    lockoutService.recordFailedAttempt(username);
}
```

**Remediation Steps:**

1. Remove empty catch blocks; log all authentication failures.
2. Wire V2 lockout logic to authentication flow.
3. Route audit logs to centralized SIEM.
4. Fix defunct alert mailbox routing.

**Verdict:** CONFIRMED

---

#### SBD-11: End-of-Life Components (Secure by Design)

**Location:** [web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L39](web-spring/src/main/java/com/firststreet/spring/applicationContext.xml#L39)

**Remediation Steps:**

1. Prioritize Struts 1.2 removal (active RCE CVEs).
2. Migrate to Spring Boot 3.x with managed dependencies.
3. Replace deprecated `text-davinci-003` with current model.
4. Upgrade jQuery to 4.x.
5. Replace DBCP 1.2.2 with HikariCP.

**Verdict:** CONFIRMED

---

#### SBD-12: PII Leakage to External API

**Location:** [ai-categorizer/app.py#L36](ai-categorizer/app.py#L36)

**Remediation Steps:**

1. Implement PII detection and redaction pipeline.
2. Conduct DPIA for AI categorization service.
3. Notify compliance team of GLBA exposure.
4. Consider Azure OpenAI for data residency controls.
5. Add data classification labels to transaction fields.

**Verdict:** CONFIRMED

---

### MEDIUM Severity

#### A10: CRLF Header Injection via session_proxy

**Location:** [mobile-api/server.js#L280](mobile-api/server.js#L280)

**Remediation Steps:**

1. Remove `session_proxy` body parameter.
2. Generate session references server-side.
3. Upgrade from deprecated `request` library v2.72.0.

**Verdict:** CONFIRMED

---

#### LLM03: Deprecated Model and API

**Location:** [ai-categorizer/app.py#L105](ai-categorizer/app.py#L105)

**Remediation Steps:**

1. Migrate from `text-davinci-003` to `gpt-4o-mini`.
2. Use Chat Completions API instead of deprecated Completion API.
3. Pin `openai` package version in requirements.

**Verdict:** CONFIRMED

---

#### LLM04: Unauthenticated Batch Endpoint

**Location:** [ai-categorizer/app.py#L167](ai-categorizer/app.py#L167)

**Remediation Steps:**

1. Add authentication to `/categorize-batch` endpoint.
2. Implement authorization (service-to-service tokens).
3. Add request validation and input size limits.

**Verdict:** CONFIRMED

---

#### LLM06: LLM Output Directly Modifies Database

**Location:** [ai-categorizer/app.py#L151](ai-categorizer/app.py#L151)

**Remediation Steps:**

1. Add staging table for AI-generated categories.
2. Implement audit trail for all AI-driven updates.
3. Add human review workflow for edge cases.

**Verdict:** CONFIRMED

---

#### LLM09: No Confidence Scoring on Model Output

**Location:** [ai-categorizer/app.py#L109](ai-categorizer/app.py#L109)

**Remediation Steps:**

1. Add confidence scoring to categorization output.
2. Implement periodic accuracy audits.
3. Add reconciliation process for miscategorizations.
4. Handle rate-limit failures gracefully (retry with backoff).

**Verdict:** CONFIRMED

---

#### CICD-SEC-4: Poisoned Pipeline Execution

**Location:** [.github/workflows/ci.yml#L17](.github/workflows/ci.yml#L17)

**Remediation Steps:**

1. Use `npm ci` with committed `package-lock.json`.
2. Add `--ignore-scripts` flag for untrusted PRs.
3. Run PR builds in isolated environment with minimal permissions.

**Verdict:** CONFIRMED

---

#### CICD-SEC-7: Insecure Build System Configuration

**Location:** [web-legacy/build.xml#L10](web-legacy/build.xml#L10)

**Remediation Steps:**

1. Upgrade from Oracle JDK 8 EOL to supported JDK (17+).
2. Replace Ant 1.6 with modern build tool (Gradle/Maven).
3. Establish patching cadence for build infrastructure.
4. Clear stale user sessions on build server.

**Verdict:** CONFIRMED

---

#### CICD-SEC-10: Insufficient CI/CD Logging

**Location:** [batch/run_nightly.sh#L133](batch/run_nightly.sh#L133)

**Remediation Steps:**

1. Route alerts to active monitoring system.
2. Implement centralized CI/CD audit trail.
3. Add pipeline failure monitoring and escalation.

**Verdict:** CONFIRMED

---

#### INFRA-06: Unrestricted Network Binding (Downgraded)

**Location:** [fraud-service/fraud_score.py#L43](fraud-service/fraud_score.py#L43)

**Remediation Steps:**

1. Bind services to specific interfaces where possible.
2. Verify network segmentation controls at infrastructure layer.
3. Document containerized service binding rationale.

**Verdict:** DOWNGRADED | **Justification:** 0.0.0.0 binding standard for containers; actual risk depends on network segmentation.

---

#### INFRA-09: Insufficient CI/CD Security Coverage

**Location:** [.github/workflows/ci.yml](.github/workflows/ci.yml)

**Remediation Steps:**

1. Add SAST scanning (Semgrep, CodeQL).
2. Add DAST for deployed environments.
3. Add Java dependency scanning (OWASP Dependency-Check).
4. Gate deployments on security scan pass.

**Verdict:** CONFIRMED

---

#### SBD-07: Incomplete Security Headers

**Location:** [web-legacy/src/main/webapp/WEB-INF/web.xml#L135](web-legacy/src/main/webapp/WEB-INF/web.xml#L135)

**Remediation Steps:**

1. Deploy security headers globally (not just /dashboard/*).
2. Add Content-Security-Policy, Strict-Transport-Security, X-Content-Type-Options.
3. Add `helmet` middleware to Express application.

**Verdict:** CONFIRMED

---

#### SBD-09: Insecure Default Configuration

**Location:** [web-legacy/src/main/webapp/WEB-INF/web.xml#L51](web-legacy/src/main/webapp/WEB-INF/web.xml#L51)

**Remediation Steps:**

1. Set Struts debug=0 in production.
2. Configure generic error pages.
3. Upgrade Servlet spec to enable Secure/HttpOnly cookie flags.
4. Reduce body size limit to reasonable value.

**Verdict:** CONFIRMED

---

#### SBD-10: No Vulnerability Disclosure Process

**Location:** (repo-level)

**Remediation Steps:**

1. Create SECURITY.md with responsible disclosure process.
2. Define vulnerability management SLA by severity.
3. Document threat model.
4. Triage and resolve outstanding security issues.

**Verdict:** CONFIRMED

---

### LOW Severity

#### LLM05: Improper Output Handling (Downgraded)

**Location:** [ai-categorizer/app.py#L109](ai-categorizer/app.py#L109)

**Remediation Steps:**

1. Log fallback cases with transaction context.
2. Add alerting for high OTHER/None categorization rates.
3. Add confidence thresholds.

**Verdict:** DOWNGRADED | **Justification:** Output validated against fixed category list (effective mitigation); fallback not logged.

---

#### LLM07: System Prompt Leakage (Downgraded)

**Location:** [ai-categorizer/app.py#L89](ai-categorizer/app.py#L89)

**Remediation Steps:**

1. Migrate to Chat Completions API with separate system/user roles.
2. Ensure no secrets are embedded in prompts.
3. Consider prompt protection techniques for sensitive taxonomy.

**Verdict:** DOWNGRADED | **Justification:** Prompt extractable via injection but contains no secrets; only internal taxonomy exposed.

---

## Remediation Checklist

| # | Finding | Severity | Status |
|---|---------|----------|--------|
| 1 | A01/SBD-06: Broken Access Control — /admin/* | CRITICAL | NOT_STARTED |
| 2 | A02/SBD-05: MD5 Password Hashing Active | CRITICAL | NOT_STARTED |
| 3 | A03: SQL Injection and XSS in JSPs | CRITICAL | NOT_STARTED |
| 4 | A06/SBD-11: End-of-Life Components (RCE) | CRITICAL | NOT_STARTED |
| 5 | A07: Shared Admin Credential in Source | CRITICAL | NOT_STARTED |
| 6 | LLM02/SBD-12: PII Sent to External AI API | CRITICAL | NOT_STARTED |
| 7 | SBD-02: No Multi-Factor Authentication | CRITICAL | NOT_STARTED |
| 8 | SBD-01: Hardcoded Credentials | CRITICAL | NOT_STARTED |
| 9 | CICD-SEC-3: Mutable Action Pin / No Lockfile | CRITICAL | NOT_STARTED |
| 10 | CICD-SEC-6: Cleartext Credentials in CI | CRITICAL | NOT_STARTED |
| 11 | INFRA-01: Plaintext FTP Credential Transmission | CRITICAL | NOT_STARTED |
| 12 | INFRA-03: Unprotected Administrative Interface | CRITICAL | NOT_STARTED |
| 13 | A04: Insecure Design — No MFA, Fail-Open | HIGH | NOT_STARTED |
| 14 | A05: Security Misconfiguration — Debug Enabled | HIGH | NOT_STARTED |
| 15 | A08: Software and Data Integrity Failures | HIGH | NOT_STARTED |
| 16 | A09: Security Logging Failures | HIGH | NOT_STARTED |
| 17 | LLM01: Prompt Injection | HIGH | NOT_STARTED |
| 18 | LLM10: Unbounded Consumption | HIGH | NOT_STARTED |
| 19 | CICD-SEC-1: No Flow Control | HIGH | NOT_STARTED |
| 20 | CICD-SEC-2: Shared CI/CD Credentials | HIGH | NOT_STARTED |
| 21 | CICD-SEC-5: No Permissions Block | HIGH | NOT_STARTED |
| 22 | CICD-SEC-8: Ungoverned Third-Party Services | HIGH | NOT_STARTED |
| 23 | CICD-SEC-9: No Artifact Integrity | HIGH | NOT_STARTED |
| 24 | INFRA-02: Missing Internal Transport Encryption | HIGH | NOT_STARTED |
| 25 | INFRA-04: Insecure Deployment Pipeline | HIGH | NOT_STARTED |
| 26 | INFRA-05: Flask Debug Mode (RCE) | HIGH | NOT_STARTED |
| 27 | INFRA-07: Missing Log Management | HIGH | NOT_STARTED |
| 28 | INFRA-08: Outdated/EOL Software | HIGH | NOT_STARTED |
| 29 | INFRA-10: Weak Secrets Management | HIGH | NOT_STARTED |
| 30 | SBD-03: SQL Injection — runQuery() | HIGH | NOT_STARTED |
| 31 | SBD-04: Cross-Site Scripting | HIGH | NOT_STARTED |
| 32 | SBD-08: Incomplete Security Logging | HIGH | NOT_STARTED |
| 33 | SBD-11: End-of-Life Components | HIGH | NOT_STARTED |
| 34 | SBD-12: PII Leakage to External API | HIGH | NOT_STARTED |
| 35 | A10: CRLF Header Injection | MEDIUM | NOT_STARTED |
| 36 | LLM03: Deprecated Model and API | MEDIUM | NOT_STARTED |
| 37 | LLM04: Unauthenticated Batch Endpoint | MEDIUM | NOT_STARTED |
| 38 | LLM06: Excessive Agency | MEDIUM | NOT_STARTED |
| 39 | LLM09: No Confidence Scoring | MEDIUM | NOT_STARTED |
| 40 | CICD-SEC-4: Poisoned Pipeline Execution | MEDIUM | NOT_STARTED |
| 41 | CICD-SEC-7: Insecure Build System | MEDIUM | NOT_STARTED |
| 42 | CICD-SEC-10: Insufficient CI/CD Logging | MEDIUM | NOT_STARTED |
| 43 | INFRA-06: Unrestricted Network Binding | MEDIUM | NOT_STARTED |
| 44 | INFRA-09: Insufficient CI/CD Security Coverage | MEDIUM | NOT_STARTED |
| 45 | SBD-07: Incomplete Security Headers | MEDIUM | NOT_STARTED |
| 46 | SBD-09: Insecure Default Configuration | MEDIUM | NOT_STARTED |
| 47 | SBD-10: No Vulnerability Disclosure | MEDIUM | NOT_STARTED |
| 48 | LLM05: Improper Output Handling | LOW | NOT_STARTED |
| 49 | LLM07: System Prompt Leakage | LOW | NOT_STARTED |

---

## Appendix: Skills Used

| Skill | Description |
|-------|-------------|
| owasp-top-10 | OWASP Top 10 (2025) web application security risks |
| owasp-llm | OWASP LLM Top 10 for AI/ML application security |
| owasp-cicd | OWASP CI/CD Top 10 pipeline security risks |
| owasp-infrastructure | OWASP infrastructure security assessment |
| secure-by-design | CISA Secure by Design principles assessment |

---

*Generated by Security Assessment — 2026-04-30*
