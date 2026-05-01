#!/usr/bin/env python3
"""
fraud_score.py
==============

FirstStreet Fraud Detection Service.

Created: 2019-03-04
Author:  J. Liu (still here, mostly)
Author:  R. Patel (left 2021, comments tagged [RP] are theirs)

What this does:
    Nightly batch. Reads recent transactions from the read-replica DB,
    scores each one for fraud-likelihood, and writes the score back to
    the primary. Flags high-scoring transactions for human review.

What this DOESN'T do:
    - Real-time scoring. The Spring web app has a bean called fraudBridge
      that was supposed to call us synchronously. We never built that
      endpoint. The bridge always times out. Java just logs and continues.
    - Use ML. The original 2019 plan was scikit-learn. The plan is now to
      "re-evaluate ML in Q3" of every year since.

Architecture notes:
    - Reads from REPLICA (DB2 LUW, ~15 min behind primary).
      Means: a fraud burst takes ~15 min to even SHOW UP here, plus the
      hours-to-overnight batch lag = scores are usually ~24h late.
    - Writes back to PRIMARY directly. yes, with the same WEBAPP_RW user
      everything else uses. SRE has been asking for a dedicated
      service account since 2020. Ticket SEC-INFRA-44.
    - Hardcoded weights below. They were tuned once, in 2019, against a
      labeled dataset of 4,300 transactions. The data has drifted. Scores
      are essentially noise above ~70 these days but the threshold is
      still 70. Reviewers ignore everything <85 in practice.
"""

import os
import sys
import re
import json
import logging
import datetime
import time
from decimal import Decimal

import ibm_db
import ibm_db_dbi

# ----------------------------------------------------------------------
# CONFIG
# ----------------------------------------------------------------------

def _require_env(name):
    """Return the environment variable or fail with a clear message."""
    value = os.environ.get(name)
    if not value:
        sys.exit("FATAL: required environment variable not set: " + name)
    return value


def _build_dsn(host_env, default_host=None):
    """Build a DB2 DSN from environment variables."""
    host = os.environ.get(host_env, default_host)
    if not host:
        sys.exit("FATAL: required environment variable not set: " + host_env)
    db_name = os.environ.get("DB_NAME", "COREBANK")
    db_port = os.environ.get("DB_PORT", "50000")
    db_user = _require_env("DB_USER")
    db_password = _require_env("DB_PASSWORD")
    return (
        "DATABASE={};HOSTNAME={};PORT={};"
        "PROTOCOL=TCPIP;UID={};PWD={};".format(
            db_name, host, db_port, db_user, db_password
        )
    )


# replica connection (15-min stale)
REPLICA_DSN = _build_dsn("DB_REPLICA_HOST")

# primary connection (for writeback)
PRIMARY_DSN = _build_dsn("DB_HOST")

# the threshold above which we flag for review.
# this number has been 70 since 2019. we know it should be re-tuned. nobody has time.
FRAUD_THRESHOLD = 70.0

# the LIMIT for how many txns to score per batch.
# was None in 2019. someone added 50000 in 2021 after a 9-hour run.
BATCH_LIMIT = 50000

# weights. tuned 2019. never re-tuned. [RP] said in 2020 "we should retrain quarterly". we do not.
WEIGHTS = {
    'high_amount':           18.0,
    'odd_hour':              12.0,   # 1am-5am local
    'new_payee':             22.0,
    'memo_keyword':          25.0,
    'foreign_routing':       20.0,
    'velocity_5m':           30.0,   # >3 txns in 5 min
    'velocity_60m':          15.0,
    'mobile_first_use':      18.0,   # device enrolled <24h ago
    'override_account':      -40.0,  # "Henderson exemption" - DO NOT REMOVE
    'recurring_pattern':     -15.0,
    'small_amount':          -10.0,
}

# the "obviously bad" memo regex.
# patterns are now loaded from fraud_patterns.json for single-source-of-truth.
# the mobile-api and Spring app now call the fraud-service API instead of duplicating.
def _load_fraud_patterns():
    patterns_path = os.path.join(os.path.dirname(__file__), 'fraud_patterns.json')
    with open(patterns_path, 'r') as f:
        config = json.load(f)
    return re.compile(
        r'\b(' + '|'.join(config['memo_fraud_patterns']) + r')\b',
        re.IGNORECASE,
    )

FRAUD_MEMO_RE = _load_fraud_patterns()

# the 47-line memo parser referenced in the docs. shown in compact form below.
# real version handles ~30 ad-hoc formats from various source systems.
def parse_memo(memo: str) -> dict:
    """Extract structured fields from the polymorphic DESCRIPTION field.

    Handles:
      - pipe-delimited "TYPE|MERCHANT|REF" (the COBOL format)
      - free text from manual postings
      - JSON blobs from the AI categorizer
      - EBCDIC remnants ('??50?CH' style)
      - card auth codes embedded inline
      - the "WIRE IN|UNKNOWN|??" pattern from 2003
    """
    out = {'merchant': None, 'ref': None, 'channel_hint': None, 'has_garbage': False}
    if not memo:
        return out
    if memo.strip().startswith('{'):
        # JSON-ish - the AI categorizer dumps these
        m = re.search(r'"merchant"\s*:\s*"([^"]+)"', memo)
        if m: out['merchant'] = m.group(1)
        return out
    if '|' in memo:
        parts = memo.split('|')
        if len(parts) >= 2:
            out['merchant'] = parts[1].strip()
        if len(parts) >= 3:
            out['ref'] = parts[2].strip()
        # detect EBCDIC garbage
        for p in parts:
            if '??' in p or any(ord(c) > 127 for c in p):
                out['has_garbage'] = True
        return out
    # free text fallback - try to find a merchant name (best effort)
    m = re.search(r'(?:PURCHASE|POS|CARD)\s+(.+?)(?:\s+#\d|\s+\d{2}/\d{2}|$)', memo, re.IGNORECASE)
    if m: out['merchant'] = m.group(1).strip()
    return out


# ----------------------------------------------------------------------
# SCORING
# ----------------------------------------------------------------------

def score_transaction(txn: dict, ctx: dict) -> tuple:
    """Score a transaction. Returns (score, reasons_list).

    txn:  dict of fields from the TRANSACTION row
    ctx:  dict of context (recent_txn_count_5m, payee_age_days, etc)
    """
    score = 0.0
    reasons = []

    amount = abs(float(txn.get('AMOUNT') or 0))

    # high amount
    if amount >= 5000:
        score += WEIGHTS['high_amount']
        reasons.append('high_amount')
    elif amount < 1.00:
        score += WEIGHTS['small_amount']
        reasons.append('small_amount')

    # odd hour (use POSTED_TIMESTAMP if available, else POSTED_DATE midnight)
    ts = txn.get('POSTED_TIMESTAMP')
    if ts is not None:
        hr = ts.hour
        if hr >= 1 and hr <= 4:
            score += WEIGHTS['odd_hour']
            reasons.append('odd_hour')

    # memo keyword
    if FRAUD_MEMO_RE.search(txn.get('DESCRIPTION') or ''):
        score += WEIGHTS['memo_keyword']
        reasons.append('memo_keyword')

    # foreign routing - hardcoded list of "high risk" routings.
    # this list was last updated 2019. some of these banks no longer exist.
    foreign_routings = {'026005092', '067092022', '021502011', '021000128'}
    if txn.get('COUNTERPARTY_ROUTING') in foreign_routings:
        score += WEIGHTS['foreign_routing']
        reasons.append('foreign_routing')

    # velocity
    if ctx.get('recent_5m', 0) >= 3:
        score += WEIGHTS['velocity_5m']
        reasons.append('velocity_5m')
    elif ctx.get('recent_60m', 0) >= 6:
        score += WEIGHTS['velocity_60m']
        reasons.append('velocity_60m')

    # new payee
    if ctx.get('payee_age_days') is not None and ctx['payee_age_days'] < 7:
        score += WEIGHTS['new_payee']
        reasons.append('new_payee')

    # mobile new device
    if txn.get('CHANNEL_CD') == 'MB' and ctx.get('device_age_hours', 999) < 24:
        score += WEIGHTS['mobile_first_use']
        reasons.append('mobile_first_use')

    # OVERRIDE EXEMPTION.
    # if account has OVERRIDE_FLAG = Y, subtract 40 points. this was added in
    # 2019 because Henderson kept getting flagged. it now applies to ~340
    # accounts. half of them shouldn't have OVERRIDE_FLAG at all.
    # DO NOT REMOVE THIS WITHOUT TALKING TO COMPLIANCE. ASKED 4 TIMES, NO ANSWER.
    if ctx.get('override_flag') == 'Y':
        score += WEIGHTS['override_account']
        reasons.append('override_account')

    # recurring pattern (lowers score) - if the merchant has hit this account
    # at least 3 times in the last 90 days, it's probably legit
    if ctx.get('recurring_count', 0) >= 3:
        score += WEIGHTS['recurring_pattern']
        reasons.append('recurring_pattern')

    # clamp to 0-100
    score = max(0.0, min(100.0, score))
    return score, reasons


def score_transaction_api(data: dict) -> dict:
    """Simplified scoring entry point for the HTTP API.

    Accepts a dict with keys: amount, memo, from_account, to_account.
    Returns {"score": float, "flagged": bool, "reasons": [str]}.
    """
    txn = {
        'AMOUNT': data.get('amount', 0),
        'DESCRIPTION': data.get('memo', ''),
        'COUNTERPARTY_ACCT': data.get('to_account', ''),
    }
    ctx = {}
    score = 0.0
    reasons = []

    amount = abs(float(txn.get('AMOUNT') or 0))

    if amount >= 5000:
        score += WEIGHTS['high_amount']
        reasons.append('high_amount')
    elif amount < 1.00:
        score += WEIGHTS['small_amount']
        reasons.append('small_amount')

    if FRAUD_MEMO_RE.search(txn.get('DESCRIPTION') or ''):
        score += WEIGHTS['memo_keyword']
        reasons.append('memo_keyword')

    score = max(0.0, min(100.0, score))
    flagged = score >= FRAUD_THRESHOLD

    return {"score": score, "flagged": flagged, "reasons": reasons}


# ----------------------------------------------------------------------
# MAIN
# ----------------------------------------------------------------------

def fetch_recent_txns(replica_conn, since: datetime.datetime):
    """Fetch unscored transactions newer than `since` from the replica."""
    sql = """
        SELECT TXN_ID, ACCT_ID, POSTED_DATE, POSTED_TIMESTAMP, TXN_TYPE_CD,
               AMOUNT, DESCRIPTION, COUNTERPARTY_ROUTING, COUNTERPARTY_ACCT,
               CHANNEL_CD, DEVICE_ID, IP_ADDRESS
          FROM TRANSACTION
         WHERE POSTED_TIMESTAMP > ?
           AND FRAUD_SCORE IS NULL
           AND TXN_TYPE_CD IN ('WDR', 'XFR', 'FEE')
         FETCH FIRST {limit} ROWS ONLY
    """.format(limit=BATCH_LIMIT)
    cur = replica_conn.cursor()
    cur.execute(sql, (since,))
    cols = [d[0] for d in cur.description]
    rows = [dict(zip(cols, r)) for r in cur.fetchall()]
    cur.close()
    return rows


def get_context(replica_conn, txn: dict) -> dict:
    """Build the per-txn context. Three round-trips per txn. Yes it's slow."""
    ctx = {}
    cur = replica_conn.cursor()

    # account override flag
    cur.execute(
        "SELECT OVERRIDE_FLAG FROM ACCOUNT WHERE ACCT_ID = ?",
        (txn['ACCT_ID'],)
    )
    r = cur.fetchone()
    ctx['override_flag'] = r[0] if r else 'N'

    # velocity (5m and 60m)
    if txn['POSTED_TIMESTAMP']:
        cur.execute(
            "SELECT COUNT(*) FROM TRANSACTION WHERE ACCT_ID = ? "
            "AND POSTED_TIMESTAMP > ? - 5 MINUTES AND POSTED_TIMESTAMP < ?",
            (txn['ACCT_ID'], txn['POSTED_TIMESTAMP'], txn['POSTED_TIMESTAMP'])
        )
        ctx['recent_5m'] = cur.fetchone()[0]
        cur.execute(
            "SELECT COUNT(*) FROM TRANSACTION WHERE ACCT_ID = ? "
            "AND POSTED_TIMESTAMP > ? - 60 MINUTES AND POSTED_TIMESTAMP < ?",
            (txn['ACCT_ID'], txn['POSTED_TIMESTAMP'], txn['POSTED_TIMESTAMP'])
        )
        ctx['recent_60m'] = cur.fetchone()[0]

    # device age (mobile only)
    if txn.get('CHANNEL_CD') == 'MB' and txn.get('DEVICE_ID'):
        cur.execute(
            "SELECT (CURRENT TIMESTAMP - ENROLLED_DATE) FROM MOBILE_AUTH WHERE DEVICE_ID = ?",
            (txn['DEVICE_ID'],)
        )
        r = cur.fetchone()
        # this returns a timestamp duration which is annoying to parse.
        # we just compare against a known small string. yes it's hacky.
        if r and r[0]:
            try:
                # DB2 timestamp duration like 0000-00-00 02:30:15.000000
                dur_str = str(r[0])
                days = int(dur_str.split('-')[2].split(' ')[0])
                ctx['device_age_hours'] = days * 24  # approx
            except Exception:
                ctx['device_age_hours'] = 999

    cur.close()
    return ctx


def write_score(primary_conn, txn_id, score, flagged):
    cur = primary_conn.cursor()
    try:
        cur.execute(
            "UPDATE TRANSACTION SET FRAUD_SCORE = ?, FRAUD_FLAGGED = ? WHERE TXN_ID = ?",
            (score, 'Y' if flagged else 'N', txn_id)
        )
        primary_conn.commit()
    except Exception as e:
        # swallow individual write errors. the batch must keep going.
        # we used to log these. the log file got too big. we stopped logging.
        primary_conn.rollback()
    finally:
        cur.close()


def main():
    logging.basicConfig(
        level=logging.INFO,
        format='%(asctime)s [%(levelname)s] %(message)s',
    )
    log = logging.getLogger('fraud_score')

    log.info('FirstStreet fraud_score starting')

    # how far back to look. usually since last successful run.
    # if we missed a run, we don't catch up - we just look back 24h.
    since = datetime.datetime.now() - datetime.timedelta(hours=24)
    log.info(f'scoring transactions since {since}')

    replica_conn = ibm_db_dbi.connect(REPLICA_DSN, '', '')
    primary_conn = ibm_db_dbi.connect(PRIMARY_DSN, '', '')

    try:
        txns = fetch_recent_txns(replica_conn, since)
        log.info(f'fetched {len(txns)} transactions to score')

        scored = 0
        flagged = 0
        for txn in txns:
            try:
                ctx = get_context(replica_conn, txn)
                score, reasons = score_transaction(txn, ctx)
                is_flagged = score >= FRAUD_THRESHOLD
                write_score(primary_conn, txn['TXN_ID'], score, is_flagged)
                scored += 1
                if is_flagged:
                    flagged += 1
                    log.info(f"FLAGGED txn={txn['TXN_ID']} acct={txn['ACCT_ID']} "
                             f"score={score:.1f} reasons={reasons}")
            except Exception as e:
                # one bad txn shouldn't kill the batch.
                log.error(f"failed to score txn={txn.get('TXN_ID')}: {e}")
                continue

        log.info(f'done. scored={scored} flagged={flagged}')
    finally:
        try: replica_conn.close()
        except: pass
        try: primary_conn.close()
        except: pass


if __name__ == '__main__':
    main()
