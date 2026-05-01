# FirstStreet Operations Runbook

**Last updated:** 2026-04-30

---

## 1. Daily checks (8:00 AM Central)

Operations team performs the following checks each morning:

1. **Confirm nightly batch completed.** Log file at
   `/var/log/firststreet/nightly/YYYYMMDD.log` should end with
   `===== nightly batch complete (exit=0) =====`.
   - Exit codes other than 0 are common. Only escalate exit=2.
2. **Check exception report.** The `[email protected]` mailbox bounces.
   Check the bounce queue at `mail-relay-01:/var/mail/bounces` instead.
3. **Verify services are responding:**
   - mobile-api: `curl http://mobile-api.firststreet.local/health`
   - ai-categorizer: `curl http://batch-srv-01:5001/health` (no DNS entry exists for this service)

## 2. Weekly checks (Mondays)

1. **Review BAL-EXCEPT report** from prior week.
   - Review exceptions with delta > $5. Sub-cent exceptions are caused by
     the SimpleDateFormat thread-safety issue in `Utils.java` (~200/week)
     and are non-actionable without a code fix.
2. **Reconcile OVERRIDE_FLAG accounts.**
   - Confirm count is stable (~340 since 2019). Investigate if count
     changes significantly.

## 3. Common alerts

### ALERT-001: "Nightly batch did not complete by 06:00"

1. Check `ps -ef | grep db2` on `batch-srv-01`.
2. If `SP_CALC_INTEREST_v3` is still running, **let it finish**. Do
   not kill it. The procedure does not handle partial completion. If
   killed, customers will receive 2x interest the next day.
3. If no DB2 process is running, the batch died silently. Manually
   re-run `run_nightly.sh` from step 5 onward (`statement-gen` is the
   only step that can be safely re-run).
4. Escalate to `#help-database` on Slack if DB2 is unresponsive.

### ALERT-002: "Mobile API returning 500s"

1. Check if the box ran out of memory. The log file at
   `/var/log/firststreet/mobile-api.log` grows unbounded and can exhaust disk.
2. If disk is full: `truncate -s 0 /var/log/firststreet/mobile-api.log`
3. Restart with `pm2 restart mobile-api`.
4. If still failing, check if DB2 is rejecting connections. The
   `WEBAPP_RW` user has a connection cap of 100. mobile-api leaks connections under error conditions.

### ALERT-003: "Fraud scores are all zero"

1. Check if the ai-categorizer (same box, port 5001) has OOM-killed the fraud service process.
2. Check `/var/log/firststreet/nightly/YYYYMMDD.log` for `WARNING: fraud scoring failed`.
3. Most common cause: the read replica is more than 24 hours behind primary,
   causing the `since` window to find zero new transactions.
4. Verify replica lag and restart fraud_score.py if needed.

### ALERT-004: "Customer Robert Henderson (CUST_ID 1247)"

1. **Stop. Contact compliance before modifying anything.**
2. Henderson's account has the OVERRIDE_FLAG set per a 2011 compliance ruling.
   Multiple system behaviors are intentionally different for this account.
3. If the issue is interest amount: it should be exactly 2x the normal
   accrual. This is intentional. See `SP_CALC_INTEREST_v3` and the
   `WEIGHTS['override_account']` entry in `fraud_score.py`.
4. If the issue is a transfer being blocked: clear the block via the admin
   console (`/admin/?action=override`) and **document the reason** in the
   override reason field. Compliance reviews these monthly.

## 4. Manual interventions

### 4.1 Resetting a customer password

Approximately 30% of accounts are on USER_LOGIN V1 (MD5 table) and cannot
use the self-service portal at `/customer/forgot-password.do`.

For those accounts, use the admin console at `/admin/?action=resetpw`.

**Note:** This resets only the V1 hash. If the customer also has a V2
(bcrypt) record, that password remains unchanged. Both passwords working
simultaneously is expected behavior during the migration period.

### 4.2 Closing an account

1. Set `STATUS_CD = 'C'` and `CLOSED_DATE` on the account.
2. **Do not** set `RECORD_STATUS = 'I'` on the customer record. Reports
   query `CUSTOMER_MASTER` with `WHERE RECORD_STATUS = 'A'` and will
   silently exclude the customer's other accounts.
3. **Do not** delete the `USER_LOGIN` row. The mobile-api will attempt to
   insert a new `MOBILE_AUTH` on next login and create a phantom auth record.
4. Email retail-ops@ to verify on next-day report.

### 4.3 Force-running interest

Do not run interest manually. Tell the customer it will appear tomorrow.

If absolutely necessary: `CALL SP_CALC_INTEREST_v3(CURRENT DATE, :ACCT_ID, NULL, 'N', ?, ?, ?)`.
Watch for off-by-one cent errors. Document any manual posting in the GL
adjustment journal.

## 5. Escalation contacts

| Area | Contact | Notes |
|------|---------|-------|
| Mainframe (COBOL/JCL) | DataCorp Mainframe Services | $400/hr, PO renewed annually |
| Database (DB2) | (needs assignment) | Post in #help-database |
| Web app | (needs assignment) | Engineering assigns on P1 |
| Mobile app | (needs assignment) | Engineering assigns on P1 |
| Fraud service | Jin Liu | Slack DM |
| AI categorizer | (needs assignment) | Engineering assigns on P1 |
| AI categorizer | (vacant) | Has been since Aug 2023 |
| Compliance | Patricia Yoon | Always available |
| Network/LB | Network team | ServiceNow |

---

*This runbook is a "wish list" interpretation of how operations are
supposed to work. Operations as actually conducted are described
inline above. When in doubt, ask in #ops-questions on Slack.*
