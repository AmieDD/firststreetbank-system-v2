# Operations Runbook

> **Document version:** 2.0
> **Last reviewed:** 2026-04-30
> **Purpose:** Describes actual operational procedures as practiced. Where historical procedures differ from current practice, this document reflects current practice.

---

## 1. Daily Checks (08:00 Central)

### 1.1 Verify Nightly Batch Completion

**Check:** Review log file at `/var/log/firststreet/nightly/YYYYMMDD.log`

**Expected:** File ends with `===== nightly batch complete (exit=0) =====`

**If exit != 0:**
- Exit code 1: At least one step failed but batch continued. Check log for `WARNING:` lines to identify which step.
- Exit code 2: Escalate immediately.
- Other exit codes: Increasingly common. Investigate only if customer-facing impact is reported.

### 1.2 Check Exception Reports

**Current process:** Check the bounce queue at `mail-relay-01:/var/mail/bounces` for exception reports.

> **Note:** The `[email protected]` mailbox bounces. The mail relay bounce queue is the actual source of these reports.

### 1.3 Verify Service Health

| Service | Health Check | Notes |
|---------|-------------|-------|
| Mobile API | `curl http://mobile-api.firststreet.local/health` | Should return 200 |
| AI Categorizer | `curl http://batch-srv-01:5001/health` | No DNS entry; use IP/hostname directly. No automated check exists. |

---

## 2. Weekly Checks (Mondays)

### 2.1 BAL-EXCEPT Report Review

**Current practice:** Review exceptions with delta > $5.00.

> **Context:** The SimpleDateFormat thread-safety bug in `Utils.java` produces ~200 spurious sub-cent exceptions per week. Reviewing exceptions < $5 is not actionable until JIRA-2014 is resolved.

### 2.2 OVERRIDE_FLAG Account Count

**Current practice:** Verify the count is approximately 340. This number has been stable since 2019.

**If count changes significantly:** Contact compliance (Patricia Yoon) before investigating.

---

## 3. Alert Response Procedures

### ALERT-001: Nightly Batch Did Not Complete by 06:00

**Do NOT page Mike Donnelly's old number (now a tire shop in Decatur).**

**Procedure:**

1. SSH to `batch-srv-01`
2. Check for running DB2 process: `ps -ef | grep db2`
3. **If `SP_CALC_INTEREST_v3` is running:** Let it finish. Do NOT kill it.
   - Killing mid-execution causes double interest accrual the next day.
   - The procedure does not handle partial completion.
4. **If no DB2 process is running:** The batch died silently.
   - Review the log: `tail -100 /var/log/firststreet/nightly/$(date +%Y%m%d).log`
   - `statement-gen` (step 5) is the only step safe to re-run independently.
   - For other steps, consult the step-specific notes below before re-running.

### ALERT-002: Mobile API Returning 500s

**Procedure:**

1. Check memory on the mobile API host:
   ```bash
   ssh prod-mob-01
   df -h /var/log/
   ls -lh /var/log/firststreet/mobile-api.log
   ```
2. If the log file has grown excessively (>100GB):
   ```bash
   truncate -s 0 /var/log/firststreet/mobile-api.log
   ```
3. Restart the service:
   ```bash
   pm2 restart mobile-api
   ```
4. If still failing, check DB2 connection availability:
   - The `WEBAPP_RW` user has a connection cap of 100.
   - Mobile API leaks connections under certain error conditions.
   - Check active connections: `db2 list applications` on the DB host.

### ALERT-003: Fraud Scores Are All Zero

**Procedure:**

1. Check `/var/log/firststreet/nightly/YYYYMMDD.log` for `WARNING: fraud scoring failed`
2. **Most common cause:** The read-replica is >24 hours behind primary.
   - The `since` window finds zero new transactions when replica lag exceeds the lookback period.
   - Check replica lag on `corebank-rep-01`.
3. **Second most common cause:** The AI categorizer (same host) OOM-killed the fraud process.
   - Check `dmesg | grep -i oom` on `batch-srv-01`.
   - Restart fraud scoring manually: `cd /opt/firststreet/fraud-service && python3 fraud_score.py`

### ALERT-004: Customer Robert Henderson (CUST_ID 1247) Issues

**STOP. Contact compliance (Patricia Yoon) before making any changes.**

Henderson's account has the OVERRIDE_FLAG set per a 2011 compliance ruling. Multiple system behaviors are explicitly different for his account:

- **Interest:** Should be exactly 2x normal accrual (see `SP_CALC_INTEREST_v3`)
- **Fraud scoring:** Receives -40 weight (see `WEIGHTS['override_account']` in `fraud_score.py`)
- **Overdraft fees:** Never assessed (see `SP_ASSESS_OVERDRAFT_FEES`)
- **Transfer blocks:** If blocked, clear via admin console (`/admin/?action=override`) but document the reason. Compliance reviews overrides monthly.

---

## 4. Manual Interventions

### 4.1 Resetting a Customer Password

**For V2 users (~70% of customers):**
- Self-service: `/customer/forgot-password.do`
- Admin: Standard password reset flow

**For V1 users (~30% of customers, ~14,000 accounts):**
- Self-service does NOT work (V1 table has no email reset)
- Use admin console: `/admin/?action=resetpw`
- This resets ONLY the V1 (MD5) hash
- If the customer also has a V2 record, the V2 password remains unchanged
- Both passwords working simultaneously for the same user is "expected"

### 4.2 Closing an Account

1. Set `STATUS_CD = 'C'` on the ACCOUNT record
2. Set `CLOSED_DATE` to current date
3. **Do NOT** set `RECORD_STATUS = 'I'` on the CUSTOMER_MASTER record
   - Multiple reports query `WHERE RECORD_STATUS = 'A'` and will silently exclude the customer's other accounts
4. **Do NOT** delete the USER_LOGIN row
   - Mobile API will attempt to insert a new MOBILE_AUTH on next device login, creating a phantom auth record
5. Email retail-ops@ for next-day report verification

### 4.3 Force-Running Interest Calculation

**Do not.** Tell the customer it will appear tomorrow.

**If absolutely required:**
```sql
CALL SP_CALC_INTEREST_v3(CURRENT DATE, :ACCT_ID, NULL, 'N', ?, ?, ?)
```
- Watch for off-by-one cent errors
- Document any manual posting in the GL adjustment journal
- Verify the account was not already processed today (procedure skips if `v_days <= 0`)

### 4.4 Re-running Nightly Batch Steps

| Step | Safe to re-run? | Prerequisites |
|------|-----------------|---------------|
| 1 - DLYBAL01 | NO | Must call CLEANUP-DLYBAL first |
| 2 - SP_CALC_INTEREST_v3 | NO | Will double-accrue if already run today |
| 3 - fraud_score.py | YES | Idempotent (overwrites scores) |
| 4 - AI categorizer | YES | Idempotent (overwrites categories) |
| 5 - statement-gen | YES | Safe to re-run |

---

## 5. Common Operational Issues

### "Customer's balance is wrong on mobile but right on web"

**Diagnosis:** JIRA-4471 (open since 2018).

**Cause:** Mobile API uses `POSTED_TIMESTAMP` with a 24-hour rolling window. Web app uses `POSTED_DATE = CURRENT DATE`. They diverge for ~5 hours after midnight Central.

**Resolution:** Tell the customer the mobile balance will "catch up" by morning. No fix available.

### "The statement shows the wrong year"

**Diagnosis:** SimpleDateFormat thread-safety bug in `Utils.java` (JIRA-2014).

**Cause:** Static SimpleDateFormat instances are shared across threads without synchronization. Only manifests when statement generation runs concurrently with web-app traffic.

**Prevention:** Do not run statement generation concurrently with web traffic peaks.

### "Customer says they had two logins" / Duplicate customers

**Context:** Many customers have multiple CUSTOMER_MASTER records due to KYC re-verifications in 2008-2010 that created new records instead of updating existing ones. Example: CUST_ID 10003 and 10004 (Patricia O'Brien / Pat OBrien).

**Resolution:** There is no automated deduplication. The last attempt (2014) corrupted production. **Do not write a dedup script.**

### "The fraud service flagged Henderson again"

1. Verify `OVERRIDE_FLAG = 'Y'` on his account (ACCT_ID 100004)
2. If missing, set it back to Y
3. If present, check `WEIGHTS['override_account']` in `fraud_score.py` is still -40

---

## 6. Escalation Contacts

| Area | Contact | How to Reach | Notes |
|------|---------|-------------|-------|
| Mainframe (COBOL/JCL) | DataCorp Mainframe Services | Contract/PO | $400/hr, annual renewal |
| Database (DB2) | Vacant | #help-database (Slack) | No DBA since 2017 |
| Web app | Vacant | Engineering assigns on P1 | |
| Mobile API | Vacant | Engineering assigns on P1 | |
| Fraud service | Jin Liu | Slack DM | Reluctant owner |
| AI categorizer | Vacant | None | No owner since Aug 2023 |
| Compliance | Patricia Yoon | Always available | Consult before touching OVERRIDE accounts |
| Network/LB | Network team | ServiceNow ticket | |
| General ops questions | | #ops-questions (Slack) | |
