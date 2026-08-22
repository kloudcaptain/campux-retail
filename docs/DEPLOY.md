# Deploying Campux Retail

Three stops: run it locally, ship it to App Service, ship it to AKS. Then the
secure upgrades that turn the "it works" version into the "it is production" one.

The same image runs at every stop. Everything that differs between them is
configuration, and all configuration comes from the environment.

## 0. Prerequisites

- Docker (local run and building the image)
- Azure CLI (`az`) logged in to a subscription you can create resources in
- `kubectl` (for the AKS path)

Pick a short, lowercase prefix used to name things, e.g. `campuxretail`.

## 1. Local

```bash
docker compose up --build
```

App on http://localhost:8000, Postgres beside it, catalogue seeded. Prove it is
stateless with `--scale app=2` (see the README).

## 2. Azure App Service (PaaS)

App Service for Containers runs the image directly. The Bicep in
`deploy/app-service/` stands up everything in one resource group: a container
registry, a Postgres flexible server, a Key Vault holding the connection string,
and the Web App itself.

```bash
# a) provision
cp deploy/app-service/main.parameters.example.json deploy/app-service/main.parameters.json
#    edit it: set a strong pgAdminPassword
az group create -n campux-retail-rg -l eastus
az deployment group create -g campux-retail-rg \
  -f deploy/app-service/main.bicep \
  -p @deploy/app-service/main.parameters.json

# b) build and push the image to the registry that was just created
ACR=$(az deployment group show -g campux-retail-rg -n main \
  --query properties.outputs.acrLoginServer.value -o tsv)
az acr login --name "${ACR%%.*}"
docker build -t "$ACR/campux-retail:v1" .
docker push "$ACR/campux-retail:v1"

# c) point the Web App at the image and restart
az webapp config container set -g campux-retail-rg -n campuxretail-web \
  --container-image-name "$ACR/campux-retail:v1"
az webapp restart -g campux-retail-rg -n campuxretail-web
```

The Web App pulls the image with its managed identity (no registry password) and
reads `DATABASE_URL` from Key Vault (no literal in app settings). It listens on
the port App Service injects; the image already reads `PORT`.

## 3. Azure Kubernetes Service

Reuse the registry and database from step 2 (or provision your own). You need a
cluster with an ingress controller — the AKS "application routing" add-on or a
helm install of ingress-nginx.

```bash
# a) build/push a tag (as in step 2), then set it in the Deployment
#    edit deploy/aks/deployment.yaml: replace REPLACE_WITH_ACR

# b) the database connection as a Secret (simple path)
cp deploy/aks/secret.example.yaml deploy/aks/secret.yaml
#    edit it: real connection string. secret.yaml is gitignored.

# c) apply everything
kubectl apply -f deploy/aks/namespace.yaml
kubectl apply -f deploy/aks/secret.yaml
kubectl apply -f deploy/aks/

# d) watch the autoscaler
kubectl -n campux-retail get hpa -w
```

The Service load-balances across replicas, which only works because the app is
stateless. The HPA scales on CPU — which only works because the Deployment sets a
CPU request. Both facts are the lesson.

## 4. The secure upgrades

The steps above are the working version. These turn it into the production
version, and they are the posture [Keel](https://github.com/kloudcaptain/keel)
enforces by policy:

- **No public database.** Give the Postgres server a private endpoint and remove
  the "allow Azure services" firewall rule. Traffic reaches it over the VNet only.
- **Passwordless database auth.** Switch from a username/password connection
  string to Entra managed-identity auth, so there is no password to leak or
  rotate. The connection string in Key Vault goes away.
- **Secrets from Key Vault on AKS.** Replace the Kubernetes Secret with the Azure
  Key Vault Provider for Secrets Store CSI Driver plus a workload identity, so the
  pod mounts the connection straight from Key Vault and nothing sensitive lives in
  the cluster. Then `deploy/aks/secret.yaml` is deleted entirely.
- **Land on a Keel landing zone.** Deploy all of the above into a subscription
  governed by Keel, so the guardrails (deny public access, required tags, allowed
  regions, a budget) apply to this workload the moment it lands.

Do these in order, verifying at each step, exactly the way Keel moves a guardrail
from `Audit` to `Deny` only once you have confirmed nothing breaks.

The full overlay — deploying this workload into a Keel-governed subscription and
passing every guardrail — is its own guide: [`LAND-ON-KEEL.md`](LAND-ON-KEEL.md).
