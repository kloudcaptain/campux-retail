# Landing Campux Retail on a Keel landing zone

The deploys in `docs/DEPLOY.md` stand up Campux Retail on their own. This is the
advanced overlay: deploying the same app into a subscription **governed by
[Keel](https://github.com/kloudcaptain/keel)**, so the guardrails apply to the
workload the moment it lands.

This is where the two projects meet. Keel is the secure foundation; Campux Retail
is a workload that lands on it and inherits the foundation's rules. Nothing about
the app changes — you only make sure its configuration satisfies the guardrails,
which is the whole point of a landing zone: the safe thing is the default, and a
non-compliant deploy is refused, not merely flagged.

## What Keel enforces, and how the app meets it

Keel assigns a baseline policy initiative at the root management group, so every
subscription under it — including the one you deploy this workload into —
inherits these. Each row is a Keel guardrail and the knob on this side that
satisfies it.

| Keel guardrail | What it does | What you set here |
|---|---|---|
| **require-tag** (`env`, `owner`, `costCenter`) | Denies any resource missing a required tag | Pass `tags` — the `tags` variable (Terraform) / `tags` param (Bicep) is already wired through every resource. The defaults carry all three. |
| **allowed-locations** | Denies resources outside the permitted regions | Set `location` to one of the landing zone's allowed regions (e.g. `eastus`, `eastus2`). |
| **deny-public-network-access-storage** and the private-egress posture | Pushes data services off the public internet | Take the private-endpoint upgrade in `docs/DEPLOY.md`: give Postgres a private endpoint and remove the `AllowAzureServices` firewall rule. On a strict landing zone this is required, not optional. |
| **deny-public-ip-addresses** | Denies public IPs on resources | The app has none by design — it sits behind App Service or an ingress. Keep it that way. |
| **Budget + alerts** (platform) | A spend ceiling with alerts | Nothing to do in the app; the landing zone's budget already covers the subscription. Keep the SKUs modest. |

If you deploy with an untagged resource, a public IP, or into a disallowed
region, the deployment **fails** — that is Keel working. Read the message, fix the
input, redeploy.

## Steps

1. **Stand up the landing zone** (once, by whoever owns the platform), following
   the Keel repo. You end with a management-group hierarchy, the baseline
   initiative assigned at the root, and a platform subscription with a hub
   network and Log Analytics.

2. **Get a workload subscription** placed under the `keel-workloads` management
   group, so it inherits the baseline on join.

3. **Deploy this workload into it**, with compliant inputs:

   ```bash
   # Terraform (App Service shown; AKS is the same idea in deploy/aks/terraform)
   cd deploy/app-service
   terraform apply \
     -var 'name_prefix=campuxretail' \
     -var 'location=eastus' \
     -var 'pg_admin_password=<strong>' \
     -var 'tags={ env = "prod", owner = "retail-team", costCenter = "cc-1024" }'
   ```

4. **Take the private-endpoint upgrade** (`docs/DEPLOY.md`, section 4) so the
   database has no public access. On a strict landing zone this is not optional —
   the guardrail refuses the public path.

5. **Point diagnostics at the platform workspace.** The landing zone already runs
   a Log Analytics workspace; send the app's diagnostics there instead of a
   workspace of its own, so the platform team sees the whole estate in one place.

## Why this is the finish line

A workload that deploys anywhere is a demo. A workload that deploys **into a
governed landing zone and passes every guardrail** is the job. When an interviewer
asks how you keep an estate safe as it grows, this is the answer you can show:
the foundation enforces the rules, and the workload was built to land on it.
