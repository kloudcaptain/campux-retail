"""The cart.

The cart identifier lives in a browser cookie; the cart *contents* live in
Postgres. Nothing is held in application memory. This is what lets you run
`docker compose up --scale app=2` (or scale the AKS Deployment to N replicas)
and still have a cart that behaves correctly no matter which instance serves the
next request. If you ever find yourself reaching for a module-level dict to hold
cart state, stop — that is the bug that breaks the scale-out demo."""
import uuid

from fastapi import APIRouter, Cookie, Response
from pydantic import BaseModel

from .. import db

router = APIRouter(prefix="/api/cart", tags=["cart"])

COOKIE = "cart_id"


class AddItem(BaseModel):
    product_id: int
    qty: int = 1


async def _ensure_cart(cart_id: str | None, response: Response) -> str:
    """Return a valid cart id, creating one (and setting the cookie) if needed."""
    if cart_id:
        exists = await db.pool().fetchval(
            "SELECT 1 FROM carts WHERE id = $1", uuid.UUID(cart_id)
        )
        if exists:
            return cart_id
    new_id = await db.pool().fetchval(
        "INSERT INTO carts DEFAULT VALUES RETURNING id"
    )
    response.set_cookie(COOKIE, str(new_id), httponly=True, samesite="lax")
    return str(new_id)


async def _contents(cart_id: str) -> dict:
    rows = await db.pool().fetch(
        "SELECT p.id, p.name, p.price_cents, ci.qty "
        "FROM cart_items ci JOIN products p ON p.id = ci.product_id "
        "WHERE ci.cart_id = $1 ORDER BY p.id",
        uuid.UUID(cart_id),
    )
    items = [dict(r) for r in rows]
    total = sum(i["price_cents"] * i["qty"] for i in items)
    return {"cart_id": cart_id, "items": items, "total_cents": total}


@router.get("")
async def get_cart(response: Response, cart_id: str | None = Cookie(default=None)):
    cid = await _ensure_cart(cart_id, response)
    return await _contents(cid)


@router.post("/items")
async def add_item(
    item: AddItem, response: Response, cart_id: str | None = Cookie(default=None)
):
    cid = await _ensure_cart(cart_id, response)
    await db.pool().execute(
        "INSERT INTO cart_items (cart_id, product_id, qty) VALUES ($1, $2, $3) "
        "ON CONFLICT (cart_id, product_id) "
        "DO UPDATE SET qty = cart_items.qty + EXCLUDED.qty",
        uuid.UUID(cid),
        item.product_id,
        item.qty,
    )
    return await _contents(cid)


@router.delete("/items/{product_id}")
async def remove_item(
    product_id: int, response: Response, cart_id: str | None = Cookie(default=None)
):
    cid = await _ensure_cart(cart_id, response)
    await db.pool().execute(
        "DELETE FROM cart_items WHERE cart_id = $1 AND product_id = $2",
        uuid.UUID(cid),
        product_id,
    )
    return await _contents(cid)
