import json
import os
from typing import List
import azure.functions as func
from azure.messaging.webpubsubservice import WebPubSubServiceClient

hub = os.getenv("WEBPUBSUB_HUB", "live")
client = None

def _client():
    global client
    if client is None:
        conn = os.environ["WEBPUBSUB_CONNECTION_STRING"]
        client = WebPubSubServiceClient.from_connection_string(conn, hub=hub)
    return client


def main(events: List[func.EventHubEvent]):
    svc = _client()
    for e in events:
        try:
            body = e.get_body().decode("utf-8")
        except Exception:
            body = str(e.get_body())
        # Forward to group 'ticks' for frontend subscribers
        svc.send_to_group("ticks", body, content_type="application/json")

