# AKS deployment (manifests)

Ships Campux Retail to Azure Kubernetes Service. Apply the folder against a
cluster that has an ingress controller.

- `namespace.yaml` — the namespace.
- `secret.example.yaml` — copy to `secret.yaml` (gitignored), set the real
  connection string. The secure alternative is the Key Vault CSI driver — see
  the deploy guide.
- `deployment.yaml` — pods with CPU requests (so the HPA can scale), and
  liveness/readiness probes on `/healthz` and `/readyz`.
- `service.yaml` — ClusterIP, load-balances across replicas.
- `ingress.yaml` — exposes it through NGINX ingress.
- `hpa.yaml` — scales on CPU from 2 to 10 replicas.

Set the image in `deployment.yaml` first (replace `REPLACE_WITH_ACR`). Full steps
are in [`../../docs/DEPLOY.md`](../../docs/DEPLOY.md).

## Provisioning the cluster (Terraform)

The manifests above deploy the *workload*; they assume a cluster already exists.
[`terraform/`](terraform/) stands up that cluster infrastructure as code — the
AKS cluster, a registry it pulls from with the kubelet's managed identity, a Log
Analytics workspace, and the Postgres and Key Vault the app needs. Every resource
is tagged so it lands cleanly on a Keel landing zone.

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # set a real password
terraform init && terraform apply
az aks get-credentials -g "$(terraform output -raw resource_group)" \
  -n "$(terraform output -raw cluster_name)"
# then apply the manifests in the parent folder
```
