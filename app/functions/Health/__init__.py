import os
import json
import logging
from datetime import datetime
import azure.functions as func


def main(req: func.HttpRequest) -> func.HttpResponse:
    logging.info("Health check invoked")

    info = {
        "status": "ok",
        "time": datetime.utcnow().isoformat() + "Z",
        "app": {
            "name": os.getenv("WEBSITE_SITE_NAME", "func"),
            "region": os.getenv("REGION_NAME", ""),
        },
        "deps": {
            "eventhub_ns": os.getenv("EVENTHUB_NAMESPACE", ""),
            "redis_host": os.getenv("REDIS_HOSTNAME", ""),
            "postgres_host": os.getenv("POSTGRES_HOST", ""),
        },
    }

    return func.HttpResponse(
        json.dumps(info),
        status_code=200,
        mimetype="application/json",
        headers={
            "Access-Control-Allow-Origin": "*",
            "Access-Control-Allow-Headers": "*",
            "Access-Control-Allow-Methods": "GET,OPTIONS",
        },
    )
