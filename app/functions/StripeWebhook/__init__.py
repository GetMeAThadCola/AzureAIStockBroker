import json
import os
import azure.functions as func
import stripe
from ..lib import db as dbmod

def main(req: func.HttpRequest) -> func.HttpResponse:
    payload = req.get_body()
    sig = req.headers.get('stripe-signature')
    endpoint_secret = os.getenv('STRIPE_WEBHOOK_SECRET', '')
    if not endpoint_secret:
        return func.HttpResponse('not configured', status_code=501)
    try:
        event = stripe.Webhook.construct_event(payload, sig, endpoint_secret)
    except Exception:
        return func.HttpResponse('invalid', status_code=400)

    # Handle only checkout.session.completed for deposits
    if event['type'] == 'checkout.session.completed':
        obj = event['data']['object']
        amount = int(obj.get('amount_total') or obj.get('amount_subtotal') or 0)
        currency = (obj.get('currency') or 'usd').lower()
        email = obj.get('customer_details', {}).get('email') or obj.get('customer_email') or ''
        if email and amount > 0:
            try:
                dbmod.post_transaction(email, 'deposit', amount, currency, reference=f"stripe:{obj.get('id')}")
            except Exception:
                pass
    return func.HttpResponse('ok', status_code=200)

