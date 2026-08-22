"""Health endpoints. One path, used by both platforms:
  - App Service  -> Health check setting points at /healthz
  - Kubernetes   -> liveness probe hits /healthz, readiness probe hits /readyz

Liveness answers "is the process alive?" (cheap, no dependencies). Readiness
answers "can I actually serve traffic?" (checks the database). Keeping them
separate means a brief database blip does not get the pod killed and restarted —
it just gets taken out of rotation until it recovers."""
from fastapi import APIRouter, Response

from .. import db

router = APIRouter()


@router.get("/healthz")
async def healthz():
    return {"status": "ok"}


@router.get("/readyz")
async def readyz(response: Response):
    if await db.healthy():
        return {"status": "ready"}
    response.status_code = 503
    return {"status": "not-ready"}
