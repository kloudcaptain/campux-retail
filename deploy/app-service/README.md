# App Service deployment (Bicep)

Ships Campux Retail to Azure App Service for Containers. Self-contained — one
resource group holds the registry, the Postgres database, the Key Vault, and the
Web App. No landing zone required.

- `main.bicep` — the whole deployment.
- `main.parameters.example.json` — copy to `main.parameters.json` (gitignored),
  set a strong `pgAdminPassword`.

Full steps, including building and pushing the image, are in
[`../../docs/DEPLOY.md`](../../docs/DEPLOY.md).
