"""Campux Retail — the storefront the CAMPUX bootcamp deploys as its capstone.

The application is intentionally small. The interesting part is not the code
here; it is that this one container ships to Azure App Service *and* to AKS
without changing a line, reading all of its configuration from the environment.
See docs/DEPLOY.md."""
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

from . import config, db
from .routers import cart, catalog, checkout, health


@asynccontextmanager
async def lifespan(app: FastAPI):
    await db.connect()
    yield
    await db.disconnect()


app = FastAPI(title="Campux Retail", version="0.1.0", lifespan=lifespan)

app.include_router(health.router)
app.include_router(catalog.router)
app.include_router(cart.router)
app.include_router(checkout.router)

# The storefront. Mounted last so the API routes above take precedence.
app.mount("/", StaticFiles(directory="app/static", html=True), name="static")


def run() -> None:
    import uvicorn

    uvicorn.run("app.main:app", host="0.0.0.0", port=config.PORT)


if __name__ == "__main__":
    run()
