# Deploying uno-game to AWS with Terraform

This deploys the **whole stack** to AWS — there is no dependency on Convex Cloud:

- **Frontend** (Vite/React SPA) → S3 + CloudFront
- **Convex backend** (self-hosted) → ECS Fargate behind an ALB
- **Database** → RDS Postgres (private)
- **Convex file/module storage** → S3 buckets
- **HTTPS for the Convex API/site origins** → CloudFront in front of the ALB
  (so the HTTPS frontend can talk to them without mixed-content errors, with no
  custom domain required)

```
                ┌─ CloudFront (frontend) ──► S3 (dist/)
Browser ───────►├─ CloudFront (convex api) ──► ALB:80   ──► ECS :3210  (WebSocket sync)
                └─ CloudFront (convex site)──► ALB:8080  ──► ECS :3211  (http actions)
                                                  │  └──────► dashboard :6791 (admin)
                                                  ▼
                                          RDS Postgres (private)
                                          S3 (convex storage)
```

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.6
  (`brew install terraform`)
- AWS CLI v2, authenticated (`aws sts get-caller-identity` works)
- The [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)
  (only needed to generate the Convex admin key via ECS Exec)
- Node 20+ (`npm`) for building the frontend and pushing Convex functions

## One-time deploy

```sh
cd terraform
cp terraform.tfvars.example terraform.tfvars   # edit: region, lock dashboard CIDR, etc.
terraform init
terraform apply
```

`apply` takes ~10–15 min (RDS + CloudFront are the slow parts). It stands up the
VPC, RDS, ECS service, ALB, S3 buckets, and all three CloudFront distributions.

Once the ECS task is healthy, finish the app deploy:

```sh
# 1) Generate the Convex admin key (stable across restarts)
export CONVEX_SELF_HOSTED_ADMIN_KEY="$(../scripts/convex-admin-key.sh | tail -1)"

# 2) Push the Convex functions (convex/) to the self-hosted backend
../scripts/deploy-convex.sh

# 3) Build the frontend against the AWS Convex URLs and publish to S3/CloudFront
../scripts/deploy-frontend.sh
```

Open the URL printed by `terraform output frontend_url`.

## Redeploys

- **Changed `convex/` code:** `CONVEX_SELF_HOSTED_ADMIN_KEY=... ./scripts/deploy-convex.sh`
- **Changed frontend code:** `./scripts/deploy-frontend.sh`
- **Changed infra:** `cd terraform && terraform apply`

## Key design decisions

| Decision | Why |
|---|---|
| CloudFront in front of the ALB for the Convex origins | Gives free `*.cloudfront.net` HTTPS with no custom domain, so the HTTPS SPA can reach the backend without mixed-content errors. WebSocket sync works through CloudFront. |
| `enable_nat_gateway = false` (default) | ECS tasks run in public subnets with a public IP for image pulls/egress; inbound is locked to the ALB security group. Saves the ~$32/mo NAT gateway. Set `true` for private subnets + NAT. |
| S3 for Convex storage | Fargate's container disk is ephemeral. Document data lives in Postgres; files/modules/exports/search indexes go to S3 so nothing is lost on restart. The task role grants S3 access (no static keys). |
| `DO_NOT_REQUIRE_SSL=1` to RDS | RDS is private and only reachable from the ECS security group, so we skip TLS to avoid RDS CA-verification friction. Traffic stays inside the VPC. |
| `desired_count = 1`, deploy stops-before-start | The self-hosted backend is single-writer. Expect a brief blip on infra redeploys. |
| Secrets in Secrets Manager | `POSTGRES_URL` and `INSTANCE_SECRET` are injected at container start, never baked into the task definition. `INSTANCE_SECRET` is stable so admin keys keep working. |

## Cost (rough, us-east-1, low traffic)

| Resource | ~Monthly |
|---|---|
| Fargate task (1 vCPU / 2 GB, always on) | ~$30 |
| RDS db.t4g.micro + 20 GB gp3 | ~$15 |
| ALB | ~$18 + LCUs |
| CloudFront + S3 | ~$1–5 |
| NAT gateway (only if enabled) | ~$32+ |
| **Total** | **~$65–90** (no NAT) |

Trim further with Fargate Spot, a scale-to-zero schedule for non-prod, or by
turning off the dashboard.

## Production hardening (not enabled by default)

- Pin `convex_backend_image` / `convex_dashboard_image` to a release tag.
- Restrict `dashboard_admin_cidrs` to your IP (it defaults to open).
- Set `db_multi_az = true` and `deletion_protection`/`skip_final_snapshot` on RDS.
- Restrict the ALB ingress (80/8080) to the [CloudFront managed prefix list](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/LocationsOfEdgeServers.html) instead of `0.0.0.0/0`.
- Enable the remote S3 state backend (commented block in `versions.tf`).

## Tear down

```sh
cd terraform && terraform destroy
```

S3 buckets must be empty first if versioned objects remain — empty the frontend
and convex buckets, then re-run.
