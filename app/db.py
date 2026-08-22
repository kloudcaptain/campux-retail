"""The database pool and first-boot initialisation.

Every bit of state the app holds lives here, in Postgres — not in process
memory. That is deliberate: when AKS runs three replicas of this container, or
App Service scales out, a cart added on one instance must be visible on the next.
Keep state in the database and the app scales horizontally for free."""
import asyncio
from pathlib import Path

import asyncpg

from . import config

_pool: asyncpg.Pool | None = None
_SQL_DIR = Path(__file__).resolve().parent.parent / "db"


async def connect(retries: int = 10, delay: float = 2.0) -> None:
    """Open the pool, retrying while the database comes up (compose/AKS start the
    app and the database at the same time, so a few connection refusals at boot
    are normal)."""
    global _pool
    last_err: Exception | None = None
    for attempt in range(1, retries + 1):
        try:
            _pool = await asyncpg.create_pool(
                config.DATABASE_URL, min_size=1, max_size=10
            )
            break
        except (OSError, asyncpg.PostgresError) as err:  # not up yet
            last_err = err
            print(f"db: not ready (attempt {attempt}/{retries}): {err}")
            await asyncio.sleep(delay)
    if _pool is None:
        raise RuntimeError(f"could not reach the database: {last_err}")

    if config.AUTO_INIT_DB:
        await _init()


async def _init() -> None:
    """Create tables and seed the catalogue if they are not there yet. Idempotent:
    safe to run on every boot and on every replica."""
    schema = (_SQL_DIR / "schema.sql").read_text(encoding="utf-8")
    seed = (_SQL_DIR / "seed.sql").read_text(encoding="utf-8")
    async with _pool.acquire() as conn:
        async with conn.transaction():
            await conn.execute(schema)
            await conn.execute(seed)
    print("db: schema ensured and catalogue seeded")


async def disconnect() -> None:
    if _pool is not None:
        await _pool.close()


def pool() -> asyncpg.Pool:
    if _pool is None:
        raise RuntimeError("database pool is not initialised")
    return _pool


async def healthy() -> bool:
    """A real round-trip, used by the readiness probe. Liveness only checks the
    process; readiness checks that we can actually serve traffic."""
    try:
        async with _pool.acquire() as conn:
            await conn.execute("SELECT 1")
        return True
    except Exception:
        return False
