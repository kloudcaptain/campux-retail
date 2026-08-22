# App Service deployment

Ships Campux Retail to Azure App Service for Containers. Self-contained — one
resource group holds the registry, the Postgres database, the Key Vault, and the
Web App. No landing zone required.

Two implementations of the **same** deployment, side by side, so you can use
whichever your team runs — and compare them line for line:

**Bicep**
- `main.bicep` — the deployment.
- `main.parameters.example.json` — copy to `main.parameters.json` (gitignored),
  set a strong `pgAdminPassword`.

**Terraform**
- `providers.tf`, `variables.tf`, `main.tf`, `outputs.tf` — the mirror.
- `terraform.tfvars.example` — copy to `terraform.tfvars` (gitignored).
- The Terraform version also creates the resource group; the Bicep deploys into
  one you make first. Note: creating the Key Vault secret needs the caller to
  hold "Key Vault Secrets Officer" on the vault (RBAC auth is on by design).

Full steps, including building and pushing the image, are in
[`../../docs/DEPLOY.md`](../../docs/DEPLOY.md).
