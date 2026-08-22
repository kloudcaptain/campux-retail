# Multi-stage build. The first stage installs dependencies into a virtualenv; the
# final stage copies only what runs. The result is a small image that carries no
# build tools and no platform-specific configuration — every setting comes from
# the environment at run time, which is what lets this same image ship to App
# Service and to AKS unchanged.

FROM python:3.12-slim AS build
WORKDIR /app
ENV PIP_NO_CACHE_DIR=1
COPY requirements.txt .
RUN python -m venv /venv \
    && /venv/bin/pip install --upgrade pip \
    && /venv/bin/pip install -r requirements.txt

FROM python:3.12-slim
WORKDIR /app

# Run as a non-root user. Containers that run as root are a finding waiting to
# happen; the app needs nothing root can do.
RUN useradd --create-home --uid 10001 appuser

COPY --from=build /venv /venv
COPY app ./app
COPY db ./db

ENV PATH="/venv/bin:$PATH" \
    PYTHONUNBUFFERED=1 \
    PORT=8000

USER appuser
EXPOSE 8000

# Read the port from the environment so the platform decides it, not the image.
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT}"]
