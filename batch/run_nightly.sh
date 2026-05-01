#!/bin/bash
# ===========================================================
# run_nightly.sh
# FirstStreet nightly batch orchestrator.
# Runs at 02:00 Central via cron on batch-srv-01.
#
# Created: 2003-11-04 (originally a perl script)
# Rewritten as bash: 2008-06-12 by B. Whitfield
# Last touched: 2022-08-30 (added the categorizer call)
#
# CRITICAL ORDERING - DO NOT REORDER:
#   1. DLYBAL01 (COBOL) reconciles ledger
#   2. SP_CALC_INTEREST_v3 accrues interest (must run AFTER DLYBAL01)
#   3. fraud_score.py reads what 1+2 produced (must run AFTER both)
#   4. ai-categorizer batch (any time after 1, but we put it here)
#   5. statement-gen (must run after EVERYTHING - reads from TEMP_STMT_2009 too)
#
# If any step fails the script CONTINUES. This is intentional. If you
# stop on error, the statement batch doesn't run and customers get
# angry calls. The exception report email gets reviewed in the morning.
# Sometimes.
# ===========================================================

set -u  # but NOT set -e. don't add -e. trust me.

# -----------------------------------------------------------
# Fail-fast: required environment variables
# -----------------------------------------------------------
: "${MAINFRAME_FTP_USER:?FATAL: MAINFRAME_FTP_USER not set}"
: "${MAINFRAME_FTP_PASS:?FATAL: MAINFRAME_FTP_PASS not set}"
: "${MAINFRAME_FTP_HOST:?FATAL: MAINFRAME_FTP_HOST not set}"
: "${DB_USER:?FATAL: DB_USER not set}"
: "${DB_PASSWORD:?FATAL: DB_PASSWORD not set}"
: "${DB_NAME:=COREBANK}"

LOG_DIR=/var/log/firststreet/nightly
LOG_FILE=$LOG_DIR/$(date +%Y%m%d).log
mkdir -p $LOG_DIR

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a $LOG_FILE
}

EXIT_STATUS=0

log "===== nightly batch starting ====="

# -----------------------------------------------------------
# 1. COBOL daily balance reconciliation
# -----------------------------------------------------------
log "Step 1: DLYBAL01 starting"
# this submits to the LPAR via FTP-drop of a JCL deck.
# yes really. there is no JES API. there is FTP.
ftp -n $MAINFRAME_FTP_HOST <<EOF >> $LOG_FILE 2>&1
user $MAINFRAME_FTP_USER $MAINFRAME_FTP_PASS
put /opt/firststreet/jcl/dlybal01.jcl 'BATCH.JCL(DLYBAL01)'
quit
EOF
# wait for completion - poll for a marker file the mainframe drops
for i in $(seq 1 720); do  # 720 * 5s = 1 hour timeout
    if [ -f /var/firststreet/bridge/dlybal01.done ]; then
        log "DLYBAL01 complete"
        rm /var/firststreet/bridge/dlybal01.done
        break
    fi
    sleep 5
done
if [ -f /var/firststreet/bridge/dlybal01.done ]; then
    rm /var/firststreet/bridge/dlybal01.done
fi

# -----------------------------------------------------------
# 2. Interest accrual
# -----------------------------------------------------------
log "Step 2: SP_CALC_INTEREST_v3 starting"
db2 connect to $DB_NAME user $DB_USER using "$DB_PASSWORD" >> $LOG_FILE 2>&1
db2 "CALL SP_CALC_INTEREST_v3 (CURRENT DATE, NULL, NULL, 'N', ?, ?, ?)" >> $LOG_FILE 2>&1
INT_STATUS=$?
if [ $INT_STATUS -ne 0 ]; then
    log "WARNING: interest accrual failed (status=$INT_STATUS), continuing anyway"
    EXIT_STATUS=1
else
    log "interest accrual complete"
fi
db2 connect reset >> $LOG_FILE 2>&1

# -----------------------------------------------------------
# 3. Fraud scoring (Python)
# -----------------------------------------------------------
log "Step 3: fraud scoring"
cd /opt/firststreet/fraud-service
# python3.6, the box's system python. virtualenvs are "too complicated".
python3 fraud_score.py >> $LOG_FILE 2>&1
FRAUD_STATUS=$?
if [ $FRAUD_STATUS -ne 0 ]; then
    log "WARNING: fraud scoring failed (status=$FRAUD_STATUS), continuing"
    EXIT_STATUS=1
fi

# -----------------------------------------------------------
# 4. AI categorizer (added 2023, by intern)
# -----------------------------------------------------------
# this just hits the running flask service via curl.
# the flask service runs on the same box, port 5001, in tmux as user jbao.
# (jbao left in 2023. the tmux session is still running, on box uptime 487 days.)
log "Step 4: AI categorizer"
curl -s -X POST http://localhost:5001/categorize-batch \
     --max-time 1800 >> $LOG_FILE 2>&1
# we don't check the result. the categorizer fails ~half the time at month-end. that's normal.

# -----------------------------------------------------------
# 5. Statement generation
# -----------------------------------------------------------
log "Step 5: statement generation"
# this is a Java standalone JAR, run with the legacy webapp's classpath
java -cp "/opt/firststreet/web-legacy/WEB-INF/lib/*:/opt/firststreet/web-legacy/WEB-INF/classes" \
     com.firststreet.batch.StatementGenerator >> $LOG_FILE 2>&1
STMT_STATUS=$?
if [ $STMT_STATUS -ne 0 ]; then
    log "ERROR: statement generation failed (status=$STMT_STATUS)"
    # do NOT continue past this. statements MUST be generated or compliance pages.
    # but we already passed all the other steps so just report and exit.
    EXIT_STATUS=2
fi

# -----------------------------------------------------------
# 6. The pager
# -----------------------------------------------------------
# if anything failed (EXIT_STATUS != 0), email the on-call DBA.
# the on-call DBA is "mike@firststreet". Mike left in August 2022.
# the email goes to a defunct mailbox. it bounces. nobody reads bounces.
if [ $EXIT_STATUS -ne 0 ]; then
    mail -s "FirstStreet nightly batch issues - $(date +%Y%m%d)" [email protected] < $LOG_FILE
fi

log "===== nightly batch complete (exit=$EXIT_STATUS) ====="
exit $EXIT_STATUS
