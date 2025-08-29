import json
import os
import azure.functions as func
from ..lib import db as dbmod


def _cors_headers():
    return {
        "Access-Control-Allow-Origin": os.getenv("FRONTEND_ORIGIN", "*"),
        "Access-Control-Allow-Headers": "*",
        "Access-Control-Allow-Methods": "GET,POST,OPTIONS",
    }


def main(req: func.HttpRequest) -> func.HttpResponse:
    if req.method == 'OPTIONS':
        return func.HttpResponse(status_code=204, headers=_cors_headers())

    if req.method == 'GET':
        email = req.params.get('email') or ''
        if not email:
            return func.HttpResponse(json.dumps({"error":"email required"}), status_code=400, mimetype='application/json', headers=_cors_headers())
        try:
            dbmod.get_or_create_user(email)
            bal, curr = dbmod.get_balance(email)
            return func.HttpResponse(json.dumps({"email": email, "balance_cents": bal, "currency": curr}), mimetype='application/json', headers=_cors_headers())
        except Exception as e:
            return func.HttpResponse(json.dumps({"error": str(e)}), status_code=500, mimetype='application/json', headers=_cors_headers())

    if req.method == 'POST':
        try:
            body = req.get_json()
        except Exception:
            body = {}
        email = (body.get('email') or '').strip()
        if not email:
            return func.HttpResponse(json.dumps({"error":"email required"}), status_code=400, mimetype='application/json', headers=_cors_headers())
        try:
            dbmod.get_or_create_user(email)
            bal, curr = dbmod.get_balance(email)
            return func.HttpResponse(json.dumps({"ok": True, "email": email, "balance_cents": bal, "currency": curr}), mimetype='application/json', headers=_cors_headers())
        except Exception as e:
            return func.HttpResponse(json.dumps({"error": str(e)}), status_code=500, mimetype='application/json', headers=_cors_headers())

    return func.HttpResponse(json.dumps({"error":"method not allowed"}), status_code=405, mimetype='application/json', headers=_cors_headers())

