# Aes

**Aes** is a cohesive observability stack: Jaeger v2 tracing on AWS (OpenSearch + ECS Fargate + private NLB), with a local compose twin and a sample Kubernetes workload that sends traffic toward Aes.

```
Apps / sample-web  --OTLP-->  Collector  -->  OpenSearch
                                  ^
                                  |
                               Query UI (NLB :16686)
```

## Layout

| Path | Role |
| ---- | ---- |
| [`modules/jaeger`](modules/jaeger) | Terraform module: Jaeger v2 collector + query, OpenSearch, NLB (OTLP), retention Lambda |
| [`examples/aws-basic`](examples/aws-basic) | Apply Aes in your VPC |
| [`examples/local`](examples/local) | Same collector / query / OpenSearch / OTLP / UI model on Docker Compose |
| [`apps/sample-web`](apps/sample-web) | Demo ASP.NET workload for Aes |
| [`deploy/k8s`](deploy/k8s) | Kubernetes manifests for the sample |
| [`deploy/argocd`](deploy/argocd) | Argo CD Application for the sample |
| [`docs/SECURITY.md`](docs/SECURITY.md) | Security defaults and required inputs |

## Quick start (local)

```bash
cd examples/local
docker compose up -d
# UI: http://localhost:16686
# OTLP: localhost:4317 (gRPC) / :4318 (HTTP)
docker compose --profile demo up -d --build   # optional sample-web on :8080
```

## Quick start (AWS)

```bash
cd examples/aws-basic
terraform init
terraform apply \
  -var="vpc_id=vpc-..." \
  -var='subnet_ids=["subnet-...","subnet-..."]' \
  -var='query_allow_cidrs=["10.0.0.0/8"]'
```

Point apps at the `otlp_http` / `otlp_grpc` outputs. Open the UI via `ui_url` (from a host inside `query_allow_cidrs`).

## Naming

Resources use the `aes-` / `jaeger` prefix via `name_prefix` (default `aes` in the AWS example). Kubernetes labels use `app.kubernetes.io/part-of: aes`.

## Security

Secure-by-default networking, encryption, IAM, and logging — see [`docs/SECURITY.md`](docs/SECURITY.md).

## Validate

```bash
task test
```
