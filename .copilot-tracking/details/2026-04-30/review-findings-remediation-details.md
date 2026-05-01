<!-- markdownlint-disable-file -->
# Implementation Details: Review Findings Remediation

## Phase 1: Critical — mobile-api V1 Login SQL Injection

### Step 1.1: Parameterize V1 login query in server.js

**File**: mobile-api/server.js (around line 155-158)

**Current code** (vulnerable):
```javascript
var v1Rows = conn.querySync(
    "SELECT USER_ID, CUST_ID, LOCKED_FLAG FROM USER_LOGIN " +
    "WHERE USERNAME = '" + username + "' AND PASSWORD_HASH = '" + md5 + "'"
);
```

**Fix**: Use parameterized query with bind parameters:
```javascript
var v1Rows = conn.querySync(
    "SELECT USER_ID, CUST_ID, LOCKED_FLAG FROM USER_LOGIN " +
    "WHERE USERNAME = ? AND PASSWORD_HASH = ?",
    [username, md5]
);
```

The `ibm_db` querySync method supports parameterized queries with `?` placeholders and array of values.

## Phase 2: Major — LoginAction UPDATE SQL Injection

### Step 2.1: Parameterize UPDATE statements in LoginAction.java

**File**: web-legacy/src/main/java/com/firststreet/web/LoginAction.java

**Current code at line ~129-132** (success path):
```java
Statement upd = conn.createStatement();
upd.executeUpdate("UPDATE USER_LOGIN SET LAST_LOGIN = CURRENT_TIMESTAMP, "
                + "FAILED_ATTEMPTS = 0 WHERE USERNAME = '" + username + "'");
upd.close();
```

**Fix**:
```java
PreparedStatement upd = conn.prepareStatement(
    "UPDATE USER_LOGIN SET LAST_LOGIN = CURRENT_TIMESTAMP, "
    + "FAILED_ATTEMPTS = 0 WHERE USERNAME = ?");
upd.setString(1, username);
upd.executeUpdate();
upd.close();
```

**Current code at line ~152-154** (failure path):
```java
Statement fa = conn.createStatement();
fa.executeUpdate("UPDATE USER_LOGIN SET FAILED_ATTEMPTS = FAILED_ATTEMPTS + 1 "
               + "WHERE USERNAME = '" + username + "'");
fa.close();
```

**Fix**:
```java
PreparedStatement fa = conn.prepareStatement(
    "UPDATE USER_LOGIN SET FAILED_ATTEMPTS = FAILED_ATTEMPTS + 1 "
    + "WHERE USERNAME = ?");
fa.setString(1, username);
fa.executeUpdate();
fa.close();
```

## Phase 3: Minor — AdminConsoleServlet Helper SQL Injection

### Step 3.1: Parameterize helper methods

**File**: web-legacy/src/main/java/com/firststreet/web/AdminConsoleServlet.java

**dumpCustomer** — Current:
```java
Statement s = c.createStatement();
ResultSet r = s.executeQuery("SELECT * FROM CUSTOMER_MASTER WHERE CUST_ID = " + id);
```

Fix:
```java
PreparedStatement s = c.prepareStatement("SELECT * FROM CUSTOMER_MASTER WHERE CUST_ID = ?");
s.setLong(1, Long.parseLong(id));
ResultSet r = s.executeQuery();
```

**dumpAccount** — Current:
```java
Statement s = c.createStatement();
ResultSet r = s.executeQuery("SELECT * FROM ACCOUNT WHERE ACCT_ID = " + id);
```

Fix:
```java
PreparedStatement s = c.prepareStatement("SELECT * FROM ACCOUNT WHERE ACCT_ID = ?");
s.setLong(1, Long.parseLong(id));
ResultSet r = s.executeQuery();
```

**resetPassword** — Current:
```java
Statement s = c.createStatement();
int n = s.executeUpdate(
    "UPDATE USER_LOGIN SET PASSWORD_HASH = '" + sb + "', "
    + "PASSWORD_CHANGED = CURRENT DATE, FAILED_ATTEMPTS = 0, LOCKED_FLAG = 'N' "
    + "WHERE USERNAME = '" + username + "'");
```

Fix:
```java
PreparedStatement s = c.prepareStatement(
    "UPDATE USER_LOGIN SET PASSWORD_HASH = ?, "
    + "PASSWORD_CHANGED = CURRENT DATE, FAILED_ATTEMPTS = 0, LOCKED_FLAG = 'N' "
    + "WHERE USERNAME = ?");
s.setString(1, sb.toString());
s.setString(2, username);
int n = s.executeUpdate();
```

## Phase 4: Minor — Fraud Service Call Timeouts

### Step 4.1: Add timeout to TransferController.checkFraudService()

**File**: web-spring/src/main/java/com/firststreet/spring/TransferController.java

In the `checkFraudService()` method, set connection and read timeouts on the HttpURLConnection:
```java
HttpURLConnection conn = (HttpURLConnection) url.openConnection();
conn.setConnectTimeout(5000);  // 5 seconds
conn.setReadTimeout(5000);     // 5 seconds
```

### Step 4.2: Add timeout to mobile-api fraud service call

**File**: mobile-api/server.js

In the `checkFraudService()` function, add timeout option to the HTTP request options:
```javascript
var options = {
    ...existing options...,
    timeout: 5000  // 5 seconds
};
```

Also handle the timeout event on the request object.

## Phase 5: Minor — CI Configuration Fix

### Step 5.1: Remove `|| true` from ci.yml

**File**: .github/workflows/ci.yml (line 30)

**Current**:
```yaml
cd ai-categorizer && pip-audit -r requirements.txt || true
```

**Fix**:
```yaml
cd ai-categorizer && pip-audit -r requirements.txt --desc
```

Remove `|| true` so failures are reported. Add `--desc` for better error descriptions.
