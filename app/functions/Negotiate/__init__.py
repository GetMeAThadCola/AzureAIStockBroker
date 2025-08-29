import json
import os
import azure.functions as func
from azure.messaging.webpubsubservice import WebPubSubServiceClient


def main(req: func.HttpRequest) -> func.HttpResponse:
    hub = os.getenv("WEBPUBSUB_HUB", "live")
    conn = os.environ.get("WEBPUBSUB_CONNECTION_STRING")
    if not conn:
        return func.HttpResponse(
            json.dumps({"error": "WEBPUBSUB_CONNECTION_STRING not configured"}),
            status_code=500,
            mimetype="application/json",
            headers={
                "Access-Control-Allow-Origin": "*",
                "Access-Control-Allow-Headers": "*",
                "Access-Control-Allow-Methods": "GET,OPTIONS",
            },
        )
    client = WebPubSubServiceClient.from_connection_string(conn, hub=hub)
    # allow client to join groups; adjust roles as needed
    token = client.get_client_access_token(roles=["webpubsub.joinLeaveGroup"], expires_after=3600)
    return func.HttpResponse(
        json.dumps({"url": token["url"], "hub": hub}),
        status_code=200,
        mimetype="application/json",
        headers={
            "Access-Control-Allow-Origin": "*",
            "Access-Control-Allow-Headers": "*",
            "Access-Control-Allow-Methods": "GET,OPTIONS",
        },
    )
