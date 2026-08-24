# Campux Retail

The storefront the [CAMPUX Cloud Engineering Bootcamp](https://www.campuxlearn.com)
builds toward and ships as its capstone. Campux Retail is the fictional company
you work for through the course; this is its shop.

The application is deliberately small — a catalogue, a cart, and a checkout — and
that is the point. **The lesson is not the app; it is the platform.** You take
this one container and ship it to Azure two ways:

1. **Azure App Service** (Web App for Containers) — the PaaS path.
2. **Azure Kubernetes Service** — the container-orchestration path, with an
   ingress and a HorizontalPodAutoscaler.

Both run the same image, unchanged, reading every setting from the environment.
That is the whole capstone: one image, two deployments, both secure by default.

## Run it locally

You need Docker. Nothing else — not even Python.

```bash
docker compose up --build
# open http://localhost:8000
```

Compose starts the app and a Postgres beside it, seeds the catalogue, and you
have a working shop.

**Prove it is stateless** — the property everything else depends on. The cart
lives in Postgres, never in the app's memory, so it does not matter which
instance serves a request:

```bash
docker compose up --build --scale app=2
# add something to the cart, refresh, and watch it stay put no matter
# which replica answers
```

If you ever move cart state into the process, that test breaks — and so does the
AKS autoscaling demo. Keep state in the database.

## Ship it to Azure

The full walkthrough — build, push to a registry, and deploy both ways — is in
[`docs/DEPLOY.md`](docs/DEPLOY.md). In short:

```bash
# App Service (PaaS)
az group create -n campux-retail-rg -l eastus
az deployment group create -g campux-retail-rg \
  -f deploy/app-service/main.bicep -p @deploy/app-service/main.parameters.json

# AKS (Kubernetes)
kubectl apply -f deploy/aks/
```

## What is in here

```
app/            FastAPI application — routers, database, static storefront
db/             schema and the Campux Retail catalogue seed
deploy/
  app-service/  Bicep: ACR + Postgres + Key Vault + Web App for Containers
  aks/          Kubernetes manifests: Deployment, Service, Ingress, HPA
tests/          end-to-end API tests (run against a real Postgres)
docs/DEPLOY.md  local -> App Service -> AKS, and the secure upgrades
```

## The secure defaults

None of these are extras you turn on later — they are how it ships:

- The image runs as a **non-root** user.
- The database connection is read from **Key Vault**, never baked into app
  settings as a literal.
- The image is pulled with a **managed identity**, not a registry password.
- Health is split into **liveness** (`/healthz`) and **readiness** (`/readyz`)
  so a database blip takes a pod out of rotation instead of killing it.
- Traffic is **HTTPS-only** on App Service.

The advanced path — no public database access (private endpoints), passwordless
database auth (managed identity), and mounting secrets straight from Key Vault on
AKS — is documented in `docs/DEPLOY.md`, and mirrors the posture of
[Keel](https://github.com/kloudcaptain/keel), the landing zone this can deploy
onto.

## Related reading

Campux Retail is the capstone of the [CAMPUX Cloud Engineering Bootcamp](https://www.campuxlearn.com). To understand the two deployment paths it ships on:

- [Container Apps vs AKS vs App Service](https://www.campuxlearn.com/blog-container-apps-vs-aks-vs-app-service) — choosing the runtime
- [What is Azure App Service?](https://www.campuxlearn.com/blog-what-is-azure-app-service) — the PaaS path
- [Azure Kubernetes Service explained](https://www.campuxlearn.com/blog-azure-kubernetes-service-explained) — the orchestration path
- [Free AZ-104 / AZ-305 exam practice](https://www.campuxlearn.com/exam-practice) — the certs this maps to


## Licence

MIT — see [`LICENSE`](LICENSE).
