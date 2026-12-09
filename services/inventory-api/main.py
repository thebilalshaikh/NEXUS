import os

from fastapi import HTTPException
from runtime import application, connect

app = application("inventory")


@app.get("/api/inventory")
def inventory():
    if os.getenv("DEMO_FAULT") == "true":
        raise HTTPException(503, "Simulated inventory release failure")
    with connect() as db:
        return db.execute("SELECT sku, available FROM inventory ORDER BY sku").fetchall()
