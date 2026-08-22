"""Checkout — a deliberate stub. It turns a cart into an order and empties the
cart, but it does not talk to a payment provider. The capstone is about shipping
and operating the platform, not about building a real till. Wiring a payment
gateway here is a fair stretch goal once everything else runs."""
import uuid

from fastapi import APIRouter, Cookie, HTTPException, Response
from pydantic import BaseModel, EmailStr

from .. import db

router = APIRouter(prefix="/api/checkout", tags=["checkout"])


class Checkout(BaseModel):
    email: EmailStr


@router.post("")
async def checkout(
    body: Checkout, response: Response, cart_id: str | None = Cookie(default=None)
):
    if not cart_id:
        raise HTTPException(status_code=400, detail="no cart")

    async with db.pool().acquire() as conn:
        async with conn.transaction():
            items = await conn.fetch(
                "SELECT p.id, p.price_cents, ci.qty "
                "FROM cart_items ci JOIN products p ON p.id = ci.product_id "
                "WHERE ci.cart_id = $1",
                uuid.UUID(cart_id),
            )
            if not items:
                raise HTTPException(status_code=400, detail="cart is empty")

            total = sum(r["price_cents"] * r["qty"] for r in items)
            order_id = await conn.fetchval(
                "INSERT INTO orders (cart_id, email, total_cents, status) "
                "VALUES ($1, $2, $3, 'placed') RETURNING id",
                uuid.UUID(cart_id),
                body.email,
                total,
            )
            for r in items:
                await conn.execute(
                    "INSERT INTO order_items (order_id, product_id, qty, price_cents)"
                    " VALUES ($1, $2, $3, $4)",
                    order_id,
                    r["id"],
                    r["qty"],
                    r["price_cents"],
                )
            await conn.execute(
                "DELETE FROM cart_items WHERE cart_id = $1", uuid.UUID(cart_id)
            )

    return {"order_id": order_id, "total_cents": total, "status": "placed"}
