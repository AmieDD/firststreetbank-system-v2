# FirstStreet Operations Runbook

**Version:** 2.0  
**Last reviewed:** 2026-05-01  
**Companion document:** [README.md](README.md)

---

## Table of Contents

1. [Infrastructure Summary](#infrastructure-summary)
2. [Daily Checks](#daily-checks)
3. [Weekly Checks](#weekly-checks)
4. [Nightly Batch Monitoring](#nightly-batch-monitoring)
5. [Alert Response Procedures](#alert-response-procedures)
6. [Service Restart Procedures](#service-restart-procedures)
7. [Special Accounts and Compliance Notes](#special-accounts-and-compliance-notes)
8. [Emergency Contacts](#emergency-contacts)

---

## Infrastructure Summary

| Host | Role | Services |
|------|------|----------|
| `corebank-prd-01.firststreet.local` | DB2 primary | Core banking database (port 50000) |
| `corebank-rep-01.firststreet.local` | DB2 replica | Read replica (~15-minute lag) |
| `corebank-mf.firststreet.local` | IBM z/Series mainframe | COBOL programs (DLYBAL01) |
| `batch-srv-01` | Batch server | Nightly batch orchestrator, fraud-service, ai-categorizer (port 5001) |
| `prod-mob-01` | Mobile API server | Node.js mobile API (pm2) |
| Web app server | Web app | Tomcat 5.5, Struts/Spring WAR |
| LB-1 | Primary load balancer | IP allowlist for `/admin/*` |
| LB-2 | Failover load balancer | Does NOT enforce `/admin/*` IP allowlist |

**Shared credential:** All application components use DB2 user `WEBAPP_RW`.

---

## Daily Checks

Perform these checks each morning by 08:30 Central.

### 1. Verify Nightly Batch Completion

**Log location:** `/var/log/firststreet/nightly/YYYYMMDD.log` on `batch-srv-01`

```bash
ssh batch-srv-01
tail -5 /var/log/firststreet/nightly/$(date +%Y%m%d).log
```

**Expected:** Log ends with `===== nightly batch complete (exit=0) =====`

| Exit Code | Meaning | Action |
|-----------|---------|--------|
| 0 | All steps succeeded | No action needed |
| 1 | One or more non-critical steps failed (interest, fraud, or categorizer) | Review log for `WARNING:` lines. Check which step failed. See [Nightly Batch Monitoring](#nightly-batch-monitoring). |
| 2 | Statement generation failed | **Escalate immediately.** Compliance impact. See [ALERT-001](#alert-001-nightly-batch-did-not-complete-by-0600). |

### 2. Check Exception Report Delivery

The nightly batch sends failure alerts to `ops@firststreet.com`.

**Known issue:** This mailbox bounces. Check the bounce queue instead:

```bash
ssh mail-relay-01
ls -la /var/mail/bounces/ | tail -5
```

Review any bounced messages from the previous night for batch failure
notifications.

### 3. Verify Mobile API Health

```bash
curl -s http://mobile-api.firststreet.local/health
```

**Expected:** HTTP 200 with JSON response.

If unresponsive, see [Mobile API Restart](#mobile-api).

### 4. Verify AI Categorizer Health

The AI categorizer has no DNS entry. It runs on `batch-srv-01`, port 5001.

```bash
curl -s http://batch-srv-01:5001/health
```

**Expected:** `{"status": "ok", "service": "ai-categorizer", "version": "0.1.0-intern"}`

If unresponsive, see [AI Categorizer Restart](#ai-categorizer).

---

## Weekly Checks

Perform these checks every Monday morning.

### 1. Review BAL-EXCEPT Report

The DLYBAL01 program writes balance discrepancies to the BAL-EXCEPT file.

**Threshold for review:** Exceptions with delta greater than $5.00.

**Context:** The `SimpleDateFormat` thread-safety bug in `Utils.java` generates
approximately 200 spurious sub-cent exceptions per week. These can be safely
ignored. Investigate any exception with `|BX-DIFFERENCE| > $5.00`.

### 2. Review OVERRIDE_FLAG Account Count

Run the following query to verify the override account count:

```sql
SELECT COUNT(*) FROM ACCOUNT WHERE OVERRIDE_FLAG = 'Y';
```

**Expected:** Approximately 340. This count has been stable since 2019.

If the count changes significantly (more than ±10), notify compliance before
investigating. Do not modify OVERRIDE_FLAG values without compliance approval.

### 3. Check Mobile API Log File Size

```bash
ssh prod-mob-01
ls -lh /var/log/firststreet/mobile-api.log
```

If the log file exceeds 100 GB, schedule a truncation during a low-traffic
window. See [ALERT-002](#alert-002-mobile-api-returning-500s) for the
truncation procedure.

### 4. Check DB2 Replica Lag

```bash
ssh batch-srv-01
db2 connect to COREBANK user WEBAPP_RW using 'Spring2019!'
db2 "SELECT CURRENT TIMESTAMP FROM SYSIBM.SYSDUMMY1"
```

Compare the timestamp with the primary. If lag exceeds 1 hour, the fraud
service will produce no scores (the 24-hour lookback window may find zero
transactions on a lagging replica).

---

## Nightly Batch Monitoring

### Step-by-Step Failure Diagnosis

If the batch log shows `WARNING` or `ERROR` entries, identify which step failed.

#### Step 1: DLYBAL01 (COBOL Reconciliation)

**Symptom:** Log does not show `DLYBAL01 complete` within 1 hour of batch start.

**Diagnosis:**

```bash
# Check if the marker file was dropped
ls -la /var/firststreet/bridge/dlybal01.done

# Check if the JCL was submitted
grep -i dlybal /var/log/firststreet/nightly/$(date +%Y%m%d).log
```

**Common causes:**

- Mainframe batch queue is backed up. Contact DataCorp.
- FTP submission failed. Check network connectivity to `corebank-mf.firststreet.local`.
- The marker file was already present from a previous run (stale file). Remove it
  and resubmit.

**Recovery:** If DLYBAL01 needs to be rerun, call `CLEANUP-DLYBAL` first. Do
not run DLYBAL01 more than once per day without cleanup.

#### Step 2: SP_CALC_INTEREST_v3 (Interest Accrual)

**Symptom:** Log shows `WARNING: interest accrual failed`.

**Diagnosis:**

```bash
ssh batch-srv-01
ps -ef | grep db2
```

**If a DB2 process is still running:** Let it finish. Do not kill it.
`SP_CALC_INTEREST_v3` does not handle partial completion. If killed mid-run,
customers will receive double interest the next day because the procedure will
reprocess accounts it already processed.

**If no DB2 process is running:** The procedure failed. Check the batch log for
the DB2 error code. Common causes:

- DB2 connection cap reached (100 connections for `WEBAPP_RW`).
- Lock contention with the web app during high-traffic hours.
- Corrupt data on a specific account (the procedure silently swallows per-account
  errors; a batch-level failure indicates a systemic issue).

**Recovery:** The procedure can be rerun for the same date. It skips accounts
where `LAST_INTEREST_DATE = P_AS_OF_DATE` (already processed today).

```bash
db2 connect to COREBANK user WEBAPP_RW using 'Spring2019!'
db2 "CALL SP_CALC_INTEREST_v3 (CURRENT DATE, NULL, NULL, 'N', ?, ?, ?)"
db2 connect reset
```

#### Step 3: Fraud Scoring (Python)

**Symptom:** Log shows `WARNING: fraud scoring failed`.

**Diagnosis:**

```bash
grep -i fraud /var/log/firststreet/nightly/$(date +%Y%m%d).log
```

**Common causes:**

- The DB2 replica is more than 24 hours behind primary. The fraud service looks
  back 24 hours from `now()`. If the replica lag exceeds 24 hours, it finds zero
  transactions to score.
- The AI categorizer on the same box (`batch-srv-01`) has consumed all available
  memory (OOM-kill). Check:

  ```bash
  dmesg | grep -i oom | tail -5
  ```

- Python 3.6 is no longer receiving security updates. Rare SSL/TLS failures when
  connecting to DB2 over newer TLS versions.

**Recovery:** Rerun manually:

```bash
cd /opt/firststreet/fraud-service
python3 fraud_score.py
```

The service will score transactions from the last 24 hours. There is no catch-up
mechanism for missed days.

#### Step 4: AI Categorizer

**Symptom:** The batch log shows the curl output (or nothing—the result is not
checked).

This step fails approximately 50% of the time at month-end due to OpenAI rate
limiting. Transactions that fail categorization will have `CATEGORY_CD = NULL`.
This is considered normal.

**Recovery:** If the Flask service is down, see
[AI Categorizer Restart](#ai-categorizer). After the service is restored,
manually trigger the batch:

```bash
curl -s -X POST http://localhost:5001/categorize-batch --max-time 1800
```

#### Step 5: Statement Generation

**Symptom:** Log shows `ERROR: statement generation failed`.

This is the only step that sets `EXIT_STATUS=2`. Statement generation failure
has compliance implications.

**Diagnosis:** Check the Java stack trace in the batch log. Common causes:

- Stale JDBC connections (the statement generator uses the legacy web app
  classpath, including the Commons DBCP pool with `testOnBorrow=false`).
- The `TEMP_STMT_2009` table has grown too large.
- Disk full on the statement output directory.

**Recovery:** Statement generation is the only step that can be safely rerun
independently:

```bash
java -cp "/opt/firststreet/web-legacy/WEB-INF/lib/*:/opt/firststreet/web-legacy/WEB-INF/classes" \
     com.firststreet.batch.StatementGenerator
```

---

## Alert Response Procedures

### ALERT-001: Nightly Batch Did Not Complete by 06:00

**Severity:** High

1. SSH to `batch-srv-01`.
2. Check the batch log:

   ```bash
   cat /var/log/firststreet/nightly/$(date +%Y%m%d).log
   ```

3. Identify which step is still running or failed:

   ```bash
   ps -ef | grep -E "db2|python3|java|curl" | grep -v grep
   ```

4. **If `SP_CALC_INTEREST_v3` is still running:** Let it finish. Do not kill it.
   Killing it causes double interest on the next run.

5. **If no batch process is running:** The batch died silently. Check which step
   completed last in the log. Manually run remaining steps starting from the
   failed step, preserving the original order.

6. **If statement generation (step 5) is the failure:** This is the highest
   priority. Rerun it immediately. Notify compliance if statements will be
   delayed.

**Note:** The alert email is sent to `ops@firststreet.com`, which bounces.

### ALERT-002: Mobile API Returning 500s

**Severity:** High

1. Check if the server ran out of memory due to the unrotated log file:

   ```bash
   ssh prod-mob-01
   ls -lh /var/log/firststreet/mobile-api.log
   df -h /var/log
   ```

2. If the log file is consuming significant disk space, truncate it:

   ```bash
   truncate -s 0 /var/log/firststreet/mobile-api.log
   ```

3. Restart the mobile API:

   ```bash
   pm2 restart mobile-api
   ```

4. If still failing, check DB2 connection availability:

   ```bash
   db2 connect to COREBANK user WEBAPP_RW using 'Spring2019!'
   db2 "SELECT COUNT(*) FROM SYSIBM.SYSDUMMY1"
   db2 connect reset
   ```

   The `WEBAPP_RW` user has a connection cap of 100. The mobile API has been
   known to leak connections. If the cap is reached, other services (including
   the web app) will also fail.

5. Check pm2 status and error logs:

   ```bash
   pm2 status
   pm2 logs mobile-api --lines 50
   ```

### ALERT-003: Fraud Scores Are All Zero

**Severity:** Medium

1. Check if the AI categorizer OOM-killed the fraud service on `batch-srv-01`:

   ```bash
   dmesg | grep -i oom | tail -10
   ```

2. Check the nightly batch log for the fraud scoring step:

   ```bash
   grep -A5 "fraud scoring" /var/log/firststreet/nightly/$(date +%Y%m%d).log
   ```

3. If the log shows `WARNING: fraud scoring failed`, the most common cause is
   the DB2 replica being more than 24 hours behind primary. When the replica
   lags, the `since` lookback window finds zero new transactions.

4. Verify replica lag (see [Weekly Checks](#4-check-db2-replica-lag)).

5. If the fraud service itself needs a rerun:

   ```bash
   cd /opt/firststreet/fraud-service
   python3 fraud_score.py
   ```

### ALERT-004: Henderson Account Issues

**Severity:** High (compliance-sensitive)

**Account:** CUST_ID 1247 (Robert Henderson), ACCT_ID 100004  
**Account type:** Premium Money Market (`MM-PREM`)

**STOP. Do not modify anything on this account without speaking to compliance
first.**

Henderson's account has the `OVERRIDE_FLAG` set per a 2011 compliance ruling.
Multiple system behaviors are explicitly different for this account:

| System | Behavior |
|--------|----------|
| SP_CALC_INTEREST_v3 | Interest accrual is **doubled** (2x normal rate) |
| SP_ASSESS_OVERDRAFT_FEES | Exempt from all overdraft fees |
| TransferController | Bypasses insufficient-balance check |
| fraud_score.py | Fraud score reduced by 40 points |
| DLYBAL01 | Exempt from balance exception reporting |

If the customer reports an incorrect interest amount, verify it is exactly 2x
the normal accrual. This is intentional.

If the customer has been flagged by the fraud service despite the override,
verify:

1. `OVERRIDE_FLAG = 'Y'` on ACCT_ID 100004.
2. The `WEIGHTS['override_account']` entry in `fraud_score.py` is `-40.0`.

---

## Service Restart Procedures

### Mobile API

**Host:** `prod-mob-01`

```bash
ssh prod-mob-01
pm2 restart mobile-api
pm2 status
```

If pm2 is not running:

```bash
cd /opt/firststreet/mobile-api
NODE_ENV=production node server.js &
```

### AI Categorizer

**Host:** `batch-srv-01`, port 5001  
**Process owner:** User `jbao` (departed 2023)  
**Runtime:** Flask dev server in tmux

```bash
ssh batch-srv-01

# Check if the tmux session is still alive
tmux list-sessions | grep -i cat

# If the session exists, attach and check
tmux attach -t <session-name>
# Ctrl-C to stop if needed, then restart:
# cd /opt/firststreet/ai-categorizer
# python3 app.py
# Ctrl-B, D to detach

# If the tmux session is gone, start a new one:
tmux new-session -d -s categorizer
tmux send-keys -t categorizer 'cd /opt/firststreet/ai-categorizer && python3 app.py' Enter
```

**Note:** The service runs with `debug=True` and `host='0.0.0.0'`. No
authentication. Do not expose to the public internet.

### Web Application (Tomcat)

Restart procedures are host-specific. The web app runs on Tomcat 5.5. Standard
Tomcat restart:

```bash
$CATALINA_HOME/bin/shutdown.sh
sleep 10
$CATALINA_HOME/bin/startup.sh
```

The WAR is not rebuilt on deploy. The production WAR is:
`\\fileshare\releases\firststreet-web-2.4.7-LAST_GOOD.war`

---

## Special Accounts and Compliance Notes

### OVERRIDE_FLAG Accounts (~340)

These accounts have special treatment across all system components. Do not
add or remove the flag without compliance approval.

### GRANDFATHERED Product Code (~12 accounts)

Accounts with product code `GRANDFATHERED` are exempt from all overdraft fees.
These were the bank's first ~12 depositors (2004). Most account holders are
deceased but the accounts remain flagged.

### Customer Deduplication

Do not attempt automated customer deduplication. The last attempt in 2014
corrupted production data. Known duplicates (e.g., CUST_ID 10003 and 10004,
"Patricia O'Brien" / "Pat OBrien") are tracked manually.

### System Admin Customer (CUST_ID 1)

CUST_ID 1 is a system bootstrap account (`System Admin`). It exists in
production. It has been flagged for removal but has not been removed.

### Customer Type 'X'

Customer type code 'X' exists in production data (from the 1998 conversion)
but is not defined in the `LOOKUP_CODE` table. Do not reclassify without
understanding the downstream impact.

---

## Emergency Contacts

| Role | Contact | Notes |
|------|---------|-------|
| COBOL / mainframe vendor | DataCorp Mainframe Services | $400/hr. PO renewed annually. |
| Fraud service | Jin Liu | Only remaining technical owner. |
| Engineering (P1 escalation) | Engineering management | Will assign ad-hoc for P1 incidents. |
| Compliance | Compliance department | Required before any OVERRIDE_FLAG, Henderson, or GRANDFATHERED changes. |

**Known defunct contacts:**

- On-call DBA pager routes to Mike Donnelly's old number (tire shop in Decatur).
  Do not call.
- `ops@firststreet.com` mailbox bounces. Check `mail-relay-01:/var/mail/bounces`
  instead.
4. If the issue is a transfer being blocked: clear the block manually
   via the admin console (`/admin/?action=override`) but **document the
   reason** in the override reason field. Compliance reviews these
   monthly.

## 4. Manual interventions

### 4.1 Resetting a customer password

> **The runbook says:** use the self-service portal at
> `/customer/forgot-password.do`.
>
> **For accounts where that fails** (about 30% of accounts because they
> are still on USER_LOGIN V1, the MD5 table, which has no email reset):
> use the admin console at `/admin/?action=resetpw`. Note this resets
> only the V1 hash. If the customer is also in V2, the V2 password is
> unchanged. If both passwords work, this is "expected".

### 4.2 Closing an account

> **The runbook says:** set `STATUS_CD = 'C'` and `CLOSED_DATE`.
>
> **The actual procedure:**
> 1. Set STATUS_CD = 'C'.
> 2. Set CLOSED_DATE.
> 3. **Do not** set RECORD_STATUS = 'I' on the customer. Multiple
>    reports query CUSTOMER_MASTER with `WHERE RECORD_STATUS = 'A'` and
>    will silently exclude the customer's other accounts.
> 4. **Do not** delete the USER_LOGIN row. The mobile-api will then
>    attempt to insert a new MOBILE_AUTH on next login (since the
>    DEVICE_ID still works) and create a phantom auth record.
> 5. Email retail-ops@ to verify on next-day report.

### 4.3 Force-running interest

> Do not. Tell the customer it will appear tomorrow.
>
> If you absolutely must: `CALL SP_CALC_INTEREST_v3(CURRENT DATE,
> :ACCT_ID, NULL, 'N', ?, ?, ?)`. Watch for off-by-one cent errors.
> Document any manual posting in the GL adjustment journal.

## 5. Escalation contacts

| Area | Contact | Status |
|------|---------|--------|
| Mainframe (COBOL/JCL) | DataCorp Mainframe Services | $400/hr |
| Database (DB2) | (vacant) | Try posting in #help-database |
| Web app | (vacant) | Eng will assign on P1 |
| Mobile app | (vacant) | Eng will assign on P1 |
| Fraud service | Jin Liu | Slack DM |
| AI categorizer | (vacant) | Has been since Aug 2023 |
| Compliance | Patricia Yoon | Always available |
| Network/LB | Network team | ServiceNow |

---

*This runbook is a "wish list" interpretation of how operations are
supposed to work. Operations as actually conducted are described
inline above. When in doubt, ask in #ops-questions on Slack.*
