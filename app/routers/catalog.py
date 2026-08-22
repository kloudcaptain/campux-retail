"""The product catalogue — read-only, straight from Postgres."""
from fastapi import APIRouter, HTTPException

from .. import db

router = APIRouter(prefix="/api/products", tags=["catalog"])


@router.get("")
async def list_products():
    rows = await db.pool().fetch(
        "SELECT id, sku, name, blurb, price_cents, badge, stock "
        "FROM products ORDER BY id"
    )
    return [dict(r) for r in rows]


@router.get("/{product_id}")
async def get_product(product_id: int):
    row = await db.pool().fetchrow(
        "SELECT id, sku, name, blurb, price_cents, badge, stock "
        "FROM products WHERE id = $1",
        product_id,
    )
    if row is None:
        raise HTTPException(status_code=404, detail="product not found")
    return dict(row)
