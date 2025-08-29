import json
import os
import azure.functions as func
from ..lib import db as dbmod


def _cors_headers():
    return {
        "Access-Control-Allow-Origin": os.getenv("FRONTEND_ORIGIN", "*"),
        "Access-Control-Allow-Headers": "*",
        "Access-Control-Allow-Methods": "POST,OPTIONS",
    }


def main(req: func.HttpRequest) -> func.HttpResponse:
    if req.method == 'OPTIONS':
        return func.HttpResponse(status_code=204, headers=_cors_headers())

    try:
        body = req.get_json()
    except Exception:
        body = {}
    email = (body.get('email') or '').strip()
    amount_cents = int(body.get('amount') or 0)
    if not email or amount_cents <= 0:
        return func.HttpResponse(json.dumps({"error":"email and amount required"}), status_code=400, mimetype='application/json', headers=_cors_headers())

    # NOTE: This is a demo withdrawal. No real transfer is performed here.
    try:
        bal, curr = dbmod.get_balance(email)
        if bal < amount_cents:
            return func.HttpResponse(json.dumps({"error":"insufficient funds"}), status_code=400, mimetype='application/json', headers=_cors_headers())
        dbmod.post_transaction(email, 'withdrawal', amount_cents, curr, reference='demo')
        bal2, _ = dbmod.get_balance(email)
        return func.HttpResponse(json.dumps({"ok":True, "balance_cents": bal2, "currency": curr}), mimetype='application/json', headers=_cors_headers())
    except Exception as e:
        return func.HttpResponse(json.dumps({"error": str(e)}), status_code=500, mimetype='application/json', headers=_cors_headers())

