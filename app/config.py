"""All configuration comes from the environment. Nothing platform-specific is
baked into the image, so the same container runs unchanged on your laptop, on
Azure App Service, and on AKS — each platform just populates these variables its
own way. That is the whole point of the capstone: one image, two deployments."""
import os


def _int(name: str, default: int) -> int:
    try:
        return int(os.environ.get(name, default))
    except ValueError:
        return default


# The port to listen on. App Service sets WEBSITES_PORT; Kubernetes maps a
# containerPort. Locally it defaults to 8000. The app reads one variable.
PORT = _int("PORT", 8000)

# One connection string for the database. Compose points it at the local
# Postgres; App Service and AKS point it at Azure Database for PostgreSQL. Start
# with a username/password string (simple), then graduate to managed identity —
# see docs/DEPLOY.md. The app does not care which, as long as it can connect.
DATABASE_URL = os.environ.get(
    "DATABASE_URL", "postgresql://retail:retail@db:5432/retail"
)

# On first boot, create the schema and seed the catalogue if they are missing.
# Convenient for local and demo runs; in a real estate you would run migrations
# as a separate step. Set to "0" to turn it off.
AUTO_INIT_DB = os.environ.get("AUTO_INIT_DB", "1") == "1"

APP_ENV = os.environ.get("APP_ENV", "local")
