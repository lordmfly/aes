# Aes security controls

Aes ships secure-by-default for the AWS Jaeger/OpenSearch path. Callers must still supply VPC, CIDRs, and (recommended) a TLS certificate.

## Architecture controls

| Control | Default / behavior |
| -------- | ------------------ |
| Network NLB | `lb_internal = true` (private) |
| Query UI CIDRs | Required `query_allow_cidrs` — empty ingress if list empty; do **not** use `0.0.0.0/0` unless intentional |
| Collector CIDRs | Subnet CIDRs + optional `collector_allow_cidrs`; empty CIDR blocks omitted |
| OpenSearch SG | Only collector / query / housekeep security groups (+ optional `storage_allow_cidrs`) |
| Encryption at rest | `storage_encrypt_at_rest = true` |
| Node-to-node encryption | Always on |
| OpenSearch HTTPS | Enforced, TLS 1.2+ |
| NLB TLS | When `lb_certificate` (ACM ARN) is set — policy `ELBSecurityPolicy-TLS13-1-2-2021-06` |
| IAM | `aws_iam_role_policy_attachment` only (never account-wide attachments) |
| OpenSearch access policy | Scoped to the domain ARN, not account-wide |
| Logs | CloudWatch retention (`log_retention_days`, default 14) |
| ECS | Deployment circuit breaker + Container Insights |
| Lambda housekeep | Python 3.12, VPC role only |
| Secrets | `.gitignore` blocks `*.key` / `*.pem` / `.env`; never commit credentials |

## Required caller inputs

1. **`vpc` + `subnets`** — preferably private subnets for tasks and OpenSearch  
2. **`query_allow_cidrs`** — office / VPN / bastion CIDRs for UI access  
3. **`lb_certificate`** (recommended) — ACM certificate ARN in the same region as the NLB  
4. Optional: `collector_allow_cidrs`, `storage_allow_cidrs`, `storage_retention_days`

## Kubernetes demo workload

`deploy/k8s` runs **aes-sample-web** as non-root, drops capabilities, sets resource limits, and does not embed secrets in the Argo CD Application CR. Point `OTEL_EXPORTER_OTLP_ENDPOINT` at your Aes collector.

## Threat notes

- VPC OpenSearch with a domain access policy of `Principal: *` still relies on **security groups** for authorization — keep `storage_allow_cidrs` empty in production.  
- Public UI (`query_allow_cidrs = ["0.0.0.0/0"]`) + no TLS is discouraged.  
- Rotate any keys that ever lived in this tree (historical `ca.key` was removed and must not be reused).
