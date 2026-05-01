"""
app.py
======

FirstStreet AI Transaction Categorizer.

Created: 2023-04-12
Author:  intern (J. Bao, 2023 summer intern)
Maintained by: nobody

This is a Flask service that takes a transaction description and asks
GPT to categorize it into one of our standard categories. The result is
written back to TRANSACTION.CATEGORY_CD.

How it got here:
    The intern built it as a side project. It worked. The VP of Digital
    saw a demo, told the intern's manager to "ship it". The intern's
    manager said "it's not production ready". The VP said "ship it
    anyway". The intern left in August 2023. Nobody has touched it since.

Things that are wrong with this:
    1. The OpenAI API key is hardcoded below. Yes, the real one. Yes, in
       the repo. It's been rotated... once. In late 2023, after a leak.
       The replacement is also in this file.
    2. No rate limiting. We hit the OpenAI rate limit at month-end every
       month when statements process. The categorizer just silently fails
       half the time. Categories then come out NULL. Nobody noticed.
    3. The DB credentials are hardcoded. (Same ones as everything else.)
    4. Errors are caught and ignored. There is no monitoring.
    5. The list of categories was the intern's best guess. It does not
       match the categories the data team uses for reporting. There is a
       MAPPING table somewhere. We did not use it.
    6. PII goes to OpenAI. The transaction descriptions sometimes include
       customer names, account numbers, and merchant references. Compliance
       has not been told this exists.
"""

from flask import Flask, request, jsonify
import os
import json
import logging
import ibm_db_dbi
import openai

app = Flask(__name__)
logging.basicConfig(level=logging.INFO)
log = logging.getLogger('ai_categorizer')

# -----------------------------------------------------------------
# CONFIG
# -----------------------------------------------------------------
# OpenAI API key - read from environment variable.
OPENAI_API_KEY = os.environ.get("OPENAI_API_KEY")
if not OPENAI_API_KEY:
    log.error("FATAL: OPENAI_API_KEY environment variable not set")
    raise SystemExit("FATAL: OPENAI_API_KEY environment variable not set")

# DB connection - constructed from environment variables.
_db_host = os.environ.get("DB_HOST")
_db_port = os.environ.get("DB_PORT", "50000")
_db_name = os.environ.get("DB_NAME", "COREBANK")
_db_user = os.environ.get("DB_USER")
_db_password = os.environ.get("DB_PASSWORD")

if not _db_host or not _db_user or not _db_password:
    log.error("FATAL: DB_HOST, DB_USER, and DB_PASSWORD environment variables required")
    raise SystemExit("FATAL: DB_HOST, DB_USER, and DB_PASSWORD environment variables required")

DB_DSN = (
    "DATABASE={};HOSTNAME={};PORT={};"
    "PROTOCOL=TCPIP;UID={};PWD={};".format(
        _db_name, _db_host, _db_port, _db_user, _db_password
    )
)

# the intern's category list. authoritative within this app, nowhere else.
# the actual data team uses ~40 categories from the LOOKUP_CODE table. we don't.
CATEGORIES = [
    "GROCERY", "RESTAURANT", "GAS", "UTILITIES", "RENT", "SHOPPING",
    "ENTERTAINMENT", "TRAVEL", "HEALTHCARE", "INSURANCE", "TRANSFER",
    "PAYROLL", "ATM", "FEE", "INTEREST", "OTHER",
]

openai.api_key = OPENAI_API_KEY

# -----------------------------------------------------------------
# CATEGORIZATION
# -----------------------------------------------------------------

PROMPT_TEMPLATE = """You are a transaction categorizer for a US bank.
Given the transaction description below, classify it into EXACTLY ONE of these categories:
{categories}

Respond with ONLY the category name, no explanation.

Description: {description}
Category:"""

def categorize_one(description: str) -> str:
    """Ask GPT for a category. Returns one of CATEGORIES, or 'OTHER' on any failure."""
    try:
        # using the old completion API. yes, deprecated. yes, still works (mostly).
        # was never updated to the chat API.
        prompt = PROMPT_TEMPLATE.format(
            categories=", ".join(CATEGORIES),
            description=description,
        )
        resp = openai.Completion.create(
            model="text-davinci-003",   # this model is deprecated. it works "sometimes".
            prompt=prompt,
            max_tokens=10,
            temperature=0.0,
        )
        result = resp.choices[0].text.strip().upper()
        # the model often returns something not in our list. fall back to OTHER.
        if result not in CATEGORIES:
            log.warning(f"unexpected category '{result}' for desc '{description[:60]}'")
            return "OTHER"
        return result
    except openai.error.RateLimitError:
        # we hit this every month-end. we don't retry. txn stays NULL.
        return None
    except Exception as e:
        log.error(f"openai error: {e}")
        return None  # caller writes nothing on None


# -----------------------------------------------------------------
# ROUTES
# -----------------------------------------------------------------

@app.route('/categorize', methods=['POST'])
def categorize():
    """Categorize a single transaction. Called from... nobody, really.
    The intern hooked this up to a nightly batch script that lives in
    /opt/firststreet/scripts/categorize_yesterday.sh, owned by user 'jbao'
    (who left). The script still runs because cron doesn't care."""
    data = request.get_json(silent=True) or {}
    txn_id = data.get('txn_id')
    description = data.get('description')
    if not description:
        return jsonify({'error': 'no description'}), 400
    cat = categorize_one(description)
    if cat is None:
        return jsonify({'error': 'categorization failed', 'category': None}), 503
    if txn_id:
        try:
            conn = ibm_db_dbi.connect(DB_DSN, '', '')
            cur = conn.cursor()
            cur.execute(
                "UPDATE TRANSACTION SET CATEGORY_CD = ? WHERE TXN_ID = ?",
                (cat, txn_id)
            )
            conn.commit()
            cur.close()
            conn.close()
        except Exception as e:
            log.error(f"db write failed: {e}")
            # we don't tell the caller. they think we succeeded.
    return jsonify({'category': cat})


@app.route('/categorize-batch', methods=['POST'])
def categorize_batch():
    """Categorize all uncategorized transactions from yesterday.
    Called by the cron script. No auth. Yes, exposed on the corp network."""
    try:
        conn = ibm_db_dbi.connect(DB_DSN, '', '')
        cur = conn.cursor()
        cur.execute(
            "SELECT TXN_ID, DESCRIPTION FROM TRANSACTION "
            "WHERE POSTED_DATE = CURRENT DATE - 1 DAY "
            "AND CATEGORY_CD IS NULL "
            "FETCH FIRST 5000 ROWS ONLY"
        )
        rows = cur.fetchall()
        cur.close()

        success = 0
        failed = 0
        for txn_id, desc in rows:
            cat = categorize_one(desc or '')
            if cat:
                try:
                    cur = conn.cursor()
                    cur.execute(
                        "UPDATE TRANSACTION SET CATEGORY_CD = ? WHERE TXN_ID = ?",
                        (cat, txn_id)
                    )
                    conn.commit()
                    cur.close()
                    success += 1
                except Exception:
                    failed += 1
            else:
                failed += 1

        conn.close()
        return jsonify({'success': success, 'failed': failed})
    except Exception as e:
        log.exception("batch failed")
        return jsonify({'error': str(e)}), 500


@app.route('/health')
def health():
    return jsonify({'status': 'ok', 'service': 'ai-categorizer', 'version': '0.1.0-intern'})


if __name__ == '__main__':
    # 0.0.0.0 because the cron script runs from a different host. yes, on the corp network.
    # debug=True. yes really. the intern's last commit said "TODO turn off before prod".
    app.run(host='0.0.0.0', port=5001, debug=True)
