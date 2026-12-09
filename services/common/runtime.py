import os
import time

import psycopg
from fastapi import FastAPI, HTTPException, Request
from prometheus_client import Counter, Histogram, make_asgi_app
from psycopg.rows import dict_row

REQUESTS = Counter("nexus_requests", "Business requests", ["service", "status"])
LATENCY = Histogram("nexus_latency_seconds", "Business request latency", ["service"])


def connect():
    return psycopg.connect(os.environ["DATABASE_URL"], connect_timeout=3, row_factory=dict_row)


def application(service: str) -> FastAPI:
    app = FastAPI(title=f"NEXUS {service}")
    app.mount("/metrics", make_asgi_app())

    @app.get("/live")
    def live():
        return {"service": service}

    @app.get("/ready")
    def ready():
        try:
            with connect() as db:
                db.execute("SELECT sku FROM inventory LIMIT 1")
        except psycopg.Error as exc:
            raise HTTPException(503, "Database unavailable") from exc
        return {"ready": True}

    @app.middleware("http")
    async def measure(request: Request, call_next):
        if not request.url.path.startswith("/api/"):
            return await call_next(request)
        started = time.monotonic()
        status = 500
        try:
            response = await call_next(request)
            status = response.status_code
            response.headers["X-Nexus-Revision"] = os.getenv("POD_REVISION", "compose")
            return response
        finally:
            REQUESTS.labels(service, str(status)).inc()
            LATENCY.labels(service).observe(time.monotonic() - started)

    return app
