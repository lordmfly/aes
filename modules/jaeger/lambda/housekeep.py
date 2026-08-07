import datetime
import json
import logging
import os
import re
import urllib3

logger = logging.getLogger()
logger.setLevel(logging.INFO)
http = urllib3.PoolManager()


def _require_env(name: str) -> str:
    value = os.environ.get(name)
    if not value:
        raise RuntimeError(f"Missing required environment variable: {name}")
    return value


def lambda_handler(event, context):
    retention_days = int(_require_env("ES_RETENTION_DAYS"))
    hostname = _require_env("ES_HOSTNAME")
    retention = datetime.timedelta(days=retention_days)
    base = f"https://{hostname}"

    try:
        response = http.request("GET", f"{base}/_cat/indices?format=json")
        if response.status >= 400:
            raise RuntimeError(f"List indices failed: {response.status} {response.data}")
        indices = json.loads(response.data)
    except Exception:
        logger.exception("Failed to list OpenSearch indices")
        raise

    cutoff = datetime.date.today() - retention
    to_delete = []
    for entry in indices:
        name = entry.get("index", "")
        if not re.match(r"^jaeger-", name):
            continue
        date_part = re.sub(r"^[^0-9]*", "", name)
        try:
            stamp = datetime.date.fromisoformat(date_part)
        except ValueError:
            logger.warning("Skipping index with unparsable date: %s", name)
            continue
        if stamp < cutoff:
            to_delete.append(name)

    to_delete.sort()
    logger.info("Deleting %d indices older than %s: %s", len(to_delete), cutoff, to_delete)

    errors = []
    for index in to_delete:
        try:
            delete_response = http.request("DELETE", f"{base}/{index}")
            if delete_response.status >= 400:
                errors.append(f"{index}: {delete_response.status} {delete_response.data}")
                logger.error("Delete failed for %s: %s", index, delete_response.data)
        except Exception as exc:
            errors.append(f"{index}: {exc}")
            logger.exception("Failed to delete index %s", index)

    if errors:
        raise RuntimeError(f"Housekeep completed with errors: {errors}")

    return {"statusCode": 200, "deleted": to_delete}
