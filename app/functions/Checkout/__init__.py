import json
import os
import azure.functions as func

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

    amount = int(body.get('amount') or 0)
    currency = (body.get('currency') or 'usd').lower()
    success_url = body.get('successUrl') or '/' 
    cancel_url = body.get('cancelUrl') or '/'

    sk = os.getenv('STRIPE_SECRET_KEY', '')
    if not sk:
        return func.HttpResponse(
            json.dumps({"error": "Payments not configured"}),
            status_code=501,
            mimetype='application/json',
            headers=_cors_headers(),
        )

    import stripe
    stripe.api_key = sk
    if amount <= 0:
        return func.HttpResponse(
            json.dumps({"error": "Invalid amount"}),
            status_code=400,
            mimetype='application/json',
            headers=_cors_headers(),
        )

    session = stripe.checkout.Session.create(
        mode='payment',
        line_items=[{
            'price_data': {
                'currency': currency,
                'product_data': {'name': 'Account Deposit'},
                'unit_amount': amount,
            },
            'quantity': 1,
        }],
        success_url=success_url,
        cancel_url=cancel_url,
    )

    return func.HttpResponse(
        json.dumps({"url": session.url}),
        status_code=200,
        mimetype='application/json',
        headers=_cors_headers(),
    )

