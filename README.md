# NEXUS
A local-first release engineering lab for a React inventory screen, two FastAPI services and PostgreSQL. Inventory is the progressive delivery target. Orders use a single transaction and a client-provided request ID to prevent duplicate stock deductions. Shared tables keep the lab small.

## Project overview

NEXUS is a cloud-native GitOps and progressive delivery platform designed to reduce deployment risk for microservice-based applications.

### Architecture

![NEXUS Architecture](docs/architecture.svg)

### Technology stack

| Layer | Technology |
|---|---|
| Infrastructure | AWS EKS Auto Mode, VPC, EBS, Terraform |
| Application | React, FastAPI, PostgreSQL |
| Containers | Docker, Amazon ECR |
| CI/CD | GitHub Actions, AWS OIDC |
| GitOps | Argo CD, Kustomize |
| Progressive delivery | Argo Rollouts, NGINX Gateway API |
| Security | Trivy, IAM, KMS, non-root containers |
| Observability | Prometheus, Grafana, Loki, Alloy |

### Verified engineering outcomes

- Provisioned 54 additional AWS resources through Terraform.
- Deployed all three application images from ECR using immutable digests.
- Demonstrated GitOps self-healing on local Kubernetes.
- Validated 90/10 canary traffic distribution and successful promotion locally.
- Triggered automatic rollback through Prometheus error-rate analysis.
- Restored 100% traffic to the stable application revision.
- Deployed eight healthy application pods on AWS EKS.
- Verified an end-to-end order transaction backed by PostgreSQL and EBS.
- Validated live application metrics and centralized Kubernetes logs.

### Environment and limitations

Canary promotion and automated rollback were demonstrated on k3d. EKS deployment, application functionality and observability were separately verified on AWS.

The demonstration uses single-binary Loki with temporary storage and a single NAT Gateway. Production deployments require additional durability and availability planning.

## Module checkpoints
| Module | Days | Evidence to save |
|---|---|---|
| 1. Application | 1–3 | Inventory read, order confirmation, remaining stock, rejected oversell and duplicate retry |
| 2. Containers | 4–5 | Compose startup from an empty volume and non-root application containers |
| 3. Local Kubernetes | 6–8 | Pod readiness, service endpoints, gateway routing and denied direct database access |
| 4. Infrastructure | 9–10 | Terraform validation and reviewed EKS plan. Defer apply until the final cloud session |
| 5. CI and image security | 11–12 | Pull request test run, critical-image rejection and successful image digests |
| 6. GitOps | 13–14 | Argo CD sync and self-healing after manual configuration drift |
| 7. Progressive delivery | 15–16 | Healthy promotion, failed canary analysis and stable traffic restoration |
| 8. Observability | 17–18 | Dashboard and logs around a release. Install Prometheus before Module 7 |
| 9. Reliability | 19–20 | Replacement pod UID, HPA scale-up under load and subsequent scale-down |
| 10. Cloud validation and publication | 21 | EKS replay, recording, teardown inventory and observed cost |

## First session
Read services/schema.sql and the two API endpoints. Predict the result of submitting the same order twice. With Docker Compose v2 available, run from this directory:

```sh
docker compose up -d --build
curl --retry 20 --retry-all-errors --retry-delay 2 http://localhost:8080/api/inventory
```

Open http://localhost:8080 and place one order. With Python and pytest installed, run `python -m pytest -q tests/test_delivery.py` against this disposable dataset. The tests consume one headset. Stop the stack with `docker compose down`. To reset disposable data explicitly, add `-v`.

## Local cluster
Use Bash, Docker, k3d, kubectl, Helm, openssl, Git, k6 and a public Git remote containing this tree on main. Run `bash scripts/local.sh` once on a fresh machine, then `bash scripts/bootstrap.sh local https://github.com/OWNER/nexus-kubernetes-gitops-platform.git`. Inspect `kubectl -n nexus get pods,svc,gateway,httproute`. Once ready, forward the generated gateway Service, normally `kubectl -n nexus port-forward svc/edge-nginx 8080:80`. The gateway is intended for loopback demo access. Start the load driver before changing the rollout. Local images are imported into k3d. EKS uses ECR digests written by CI. Use separate clusters for the two environments.

## EKS integration
Use an isolated lab account or project-specific credentials. Create or reuse the GitHub Actions IAM OIDC provider with audience sts.amazonaws.com. Set four Terraform input variables in terraform/terraform.tfvars: kubernetes_version (a standard-support version available in the region), admin_cidr (your public IPv4 /32), github_repository (OWNER/REPO) and github_oidc_provider_arn. Region defaults to eu-west-1. Check regional pricing and the expected session duration before applying. The requested $5–15 is a target. Nodes, Auto Mode, EKS, NAT, EBS, ECR and IPs can all affect the total.

```sh
terraform -chdir=terraform init
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=nexus.tfplan
terraform -chdir=terraform apply nexus.tfplan
aws eks update-kubeconfig --region eu-west-1 --name nexus
```

Set GitHub repository variables AWS_REGION and AWS_ROLE_ARN from the region and Terraform output ci_role_arn. The workflow needs repository contents write access for the promotion commit on main. Use a dedicated lab repository whose branch rules allow the workflow to push. For protected production environments, implement reviewed promotion PRs. Dispatch NEXUS delivery on main and wait for all three ECR digests to land in the EKS overlay before bootstrap. Run `bash scripts/bootstrap.sh eks https://github.com/OWNER/nexus-kubernetes-gitops-platform.git`. Repeat the same gateway and rollback tests as on k3d.

## Teardown
For EKS first disable reconciliation by deleting the nexus Application, then delete the nexus and monitoring namespaces. Wait for their PVCs, attached EBS volumes and any gateway load balancers to disappear before destroying the infrastructure. Confirm the selected AWS profile, region and Terraform state. Run `terraform -chdir=terraform destroy` and review the project-specific deletion plan. ECR repositories in this lab have force deletion enabled. Check EC2 instances, EBS volumes, load balancers, NAT gateways, EIPs, CloudWatch logs and ECR afterward. Preserve evidence before teardown. For local k3d use `k3d cluster delete nexus`.

## Verification status

Local GitOps, progressive delivery, automated rollback, AWS EKS deployment, application transactions, metrics and centralized logging have been validated.

See [deployment strategy](docs/deployment-strategy.md) and [rollback runbook](docs/rollback-runbook.md).
