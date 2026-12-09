from uuid import UUID

from fastapi import HTTPException
from pydantic import BaseModel, Field
from runtime import application, connect

app = application("order")


class Order(BaseModel):
    id: UUID
    sku: str = Field(min_length=1, max_length=100)
    quantity: int = Field(gt=0, le=10000)


@app.post("/api/orders")
def place(order: Order):
    with connect() as db:
        # Serialize retries of one request ID, including retries on other pods.
        db.execute("SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))", (str(order.id),))
        existing = db.execute("SELECT * FROM orders WHERE id = %s", (order.id,)).fetchone()
        if existing:
            if (existing["sku"], existing["quantity"]) != (order.sku, order.quantity):
                raise HTTPException(409, "Order ID already used for a different request")
            return existing
        updated = db.execute(
            "UPDATE inventory SET available = available - %s WHERE sku = %s AND available >= %s",
            (order.quantity, order.sku, order.quantity),
        )
        if updated.rowcount != 1:
            raise HTTPException(409, "Item unavailable")
        return db.execute(
            "INSERT INTO orders VALUES (%s, %s, %s) RETURNING *",
            (order.id, order.sku, order.quantity),
        ).fetchone()
