import json
import os
from concurrent.futures import ThreadPoolExecutor
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4

BASE = os.getenv("BASE_URL", "http://localhost:8080")


def request(path, payload=None):
    body = json.dumps(payload).encode() if payload else None
    req = Request(BASE + path, data=body, headers={"Content-Type": "application/json"})
    try:
        with urlopen(req, timeout=8) as response:
            return response.status, json.load(response)
    except HTTPError as exc:
        return exc.code, json.load(exc)


def stock():
    status, rows = request("/api/inventory")
    assert status == 200
    return {row["sku"]: row["available"] for row in rows}


def test_retry_is_atomic():
    before = stock()["headset"]
    payload = {"id": str(uuid4()), "sku": "headset", "quantity": 1}
    with ThreadPoolExecutor(4) as pool:
        responses = list(pool.map(lambda _: request("/api/orders", payload), range(4)))
    assert all(status == 200 and item["id"] == payload["id"] for status, item in responses)
    assert stock()["headset"] == before - 1
    assert request("/api/orders", {**payload, "quantity": 2})[0] == 409


def test_rejected_order_preserves_stock():
    before = stock()
    payload = {"id": str(uuid4()), "sku": "monitor", "quantity": 10000}
    assert request("/api/orders", payload)[0] == 409
    assert request("/api/orders", {**payload, "quantity": 0})[0] == 422
    assert stock() == before
