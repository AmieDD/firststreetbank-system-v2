"""
fraud_api.py - Real-time HTTP fraud scoring endpoint.
Uses the same scoring logic as the batch fraud_score module.
"""
import os
import logging
from flask import Flask, request, jsonify

from fraud_score import score_transaction_api, FRAUD_MEMO_RE

app = Flask(__name__)
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


@app.route('/health', methods=['GET'])
def health():
    return jsonify({"status": "ok"}), 200


@app.route('/score', methods=['POST'])
def score():
    """Score a single transaction for fraud risk."""
    data = request.get_json()
    if not data:
        return jsonify({"error": "Request body required"}), 400

    required_fields = ['amount', 'memo', 'from_account', 'to_account']
    missing = [f for f in required_fields if f not in data]
    if missing:
        return jsonify({"error": "Missing fields: " + ", ".join(missing)}), 400

    try:
        result = score_transaction_api(data)
        return jsonify(result), 200
    except Exception as e:
        logger.error("Scoring error: %s", e)
        return jsonify({"error": "Internal scoring error"}), 500


if __name__ == '__main__':
    port = int(os.environ.get('FRAUD_API_PORT', '5001'))
    app.run(host='0.0.0.0', port=port)
