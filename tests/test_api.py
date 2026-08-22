"""End-to-end API tests against a running Postgres.

These need a database — they exercise the real cart and checkout paths, not
mocks, because the whole point of the app is that its state lives in Postgres.
Point DATABASE_URL at a throwaway database and run:

    pip install -r requirements-dev.txt
    DATABASE_URL=postgresql://retail:retail@localhost:5432/retail pytest

CI does exactly this against a Postgres service container. The TestClient keeps
cookies between requests, so the cart cookie flows the way a browser's would."""
from fastapi.testclient import TestClient

from app.main import app


def test_healthz_is_ok():
    with TestClient(app) as client:
        assert client.get("/healthz").json()["status"] == "ok"


def test_catalogue_is_seeded():
    with TestClient(app) as client:
        products = client.get("/api/products").json()
        assert len(products) >= 1
        assert all("price_cents" in p for p in products)


def test_cart_and_checkout_flow():
    with TestClient(app) as client:
        products = client.get("/api/products").json()
        product = products[0]

        assert client.get("/api/cart").json()["items"] == []

        cart = client.post(
            "/api/cart/items", json={"product_id": product["id"], "qty": 2}
        ).json()
        assert cart["total_cents"] == product["price_cents"] * 2

        order = client.post("/api/checkout", json={"email": "buyer@example.com"}).json()
        assert order["status"] == "placed"
        assert order["total_cents"] == product["price_cents"] * 2

        # checkout empties the cart
        assert client.get("/api/cart").json()["items"] == []


def test_checkout_empty_cart_is_rejected():
    with TestClient(app) as client:
        # establish a cart, then check out without adding anything
        client.get("/api/cart")
        resp = client.post("/api/checkout", json={"email": "buyer@example.com"})
        assert resp.status_code == 400
