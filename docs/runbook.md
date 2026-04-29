# FirstStreet Operations Runbook

**Document version:** 1.7
**Last reviewed:** 2017-08-22
**Last verified accurate:** 2014

> ⚠️ Sections of this runbook are known to disagree with current
> system behavior. Where the runbook and the code disagree, the
> code is what is running. This document is what we wish was
> running.

---

## 1. Daily checks (8:00 AM Central)

Operations team performs the following checks each morning:

1. Confirm the nightly batch completed. Log file at
   `/var/log/firststreet/nightly/YYYYMMDD.log` should end with
   `===== nightly batch complete (exit=0) =====`.
   - **Note:** exit codes other than 0 are increasingly common.
     Per current SOP, only escalate exit=2.
2. Check exception report email at `[email protected]`.
   - **Note:** this mailbox bounces. Check the bounce queue at
     `mail-relay-01:/var/mail/bounces` instead.
3. Verify mobile-api and ai-categorizer are responding to /health.
   - mobile-api: `curl http://mobile-api.firststreet.local/health`
   - ai-categorizer: ~~`curl http://ai-cat.firststreet.local/health`~~
     (the ai-categorizer DNS was never created. it runs on
     batch-srv-01 port 5001. there is no automated check.)

## 2. Weekly checks (Mondays)

1. Review BAL-EXCEPT report from prior week.
   - **The runbook says** to review every exception with a delta > $0.01.
   - **The actual practice** is to review only exceptions with delta > $5
     because the SimpleDateFormat thread-safety issue in Utils.java
     produces about 200 spurious sub-cent exceptions per week.
2. Reconcile the OVERRIDE_FLAG accounts.
   - **The runbook says** to verify each one against compliance ticket.
   - **The actual practice** is to skim the count and confirm it's
     "around 340". It's been around 340 since 2019.

## 3. Common alerts

### ALERT-001: "Nightly batch did not complete by 06:00"

**Runbook procedure:**
1. Page on-call DBA (Mike Donnelly, 555-0145).
2. ...

**Actual procedure:**
1. Mike left in 2022. The pager forwards to his old number, which is
   now a tire shop in Decatur. Do not call them again.
2. Check `ps -ef | grep db2` on `batch-srv-01`.
3. If a `SP_CALC_INTEREST_v3` is still running, **let it finish**. Do
   not kill it. The procedure does not handle partial completion. If
   you kill it, customers will receive 2x interest tomorrow.
4. If no DB2 process is running, the batch died silently. Manually
   re-run `run_nightly.sh` from step 5 onward (`statement-gen` is the
   only step that can be safely re-run).

### ALERT-002: "Mobile API returning 500s"

**Runbook procedure:**
1. Restart the mobile-api service.

**Actual procedure:**
1. Check if the box ran out of memory. The 240GB log file in
   `/var/log/firststreet/mobile-api.log` does that periodically.
2. `truncate -s 0 /var/log/firststreet/mobile-api.log` — yes really.
3. Restart with `pm2 restart mobile-api`.
4. If still failing, check if DB2 is rejecting connections. The
   `WEBAPP_RW` user has a connection cap of 100. mobile-api has been
   known to leak connections.

### ALERT-003: "Fraud scores are all zero"

**Runbook procedure:**
1. Check fraud_score.py logs.

**Actual procedure:**
1. The `OPENAI_API_KEY` in `ai-categorizer` may be revoked. (The fraud
   service does not use OpenAI, but the categorizer running on the same
   box can OOM-kill it. Yes really.)
2. Check `/var/log/firststreet/nightly/YYYYMMDD.log` for `WARNING:
   fraud scoring failed`. If present, the most common cause is the
   replica being more than 24 hours behind primary, which causes the
   `since` window to find zero new transactions.

### ALERT-004: "Customer Robert Henderson is locked out / flagged / disputing balance"

**Procedure:**
1. **Stop.** Do not modify anything until you have spoken to compliance.
2. Henderson's account (CUST_ID 1247) has the OVERRIDE_FLAG set with
   a 2011 compliance ruling. Multiple system behaviors are explicitly
   different for his account.
3. If the issue is interest amount: it should be exactly 2x the normal
   accrual. This is intentional. See `SP_CALC_INTEREST_v3` and the
   `WEIGHTS['override_account']` entry in `fraud_score.py`.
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
