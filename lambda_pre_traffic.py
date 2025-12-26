import os
import urllib.error
import urllib.request
from urllib.parse import urljoin


def lambda_handler(event, context):  # pragma: no cover - executed in AWS
    """Pre-traffic validation hook that pings the deployed API Gateway."""
    base_url = os.environ.get("API_GATEWAY_BASE_URL")
    if not base_url:
        raise Exception("Missing API_GATEWAY_BASE_URL environment variable")

    health_url = urljoin(base_url.rstrip("/") + "/", "health")

    try:
        with urllib.request.urlopen(health_url, timeout=10) as response:
            status_code = response.getcode()
    except urllib.error.URLError as exc:
        raise Exception(f"Unable to reach health endpoint: {exc}") from exc

    if status_code != 200:
        raise Exception(f"Health check failed with status code {status_code}")

    return "OK"
