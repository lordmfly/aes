# Terraform module: Aes Jaeger v2 + OpenSearch

Deploys the Aes tracing backend:

- **Collector** (OTLP 4317/4318, legacy 14250) on ECS Fargate  
- **Query** UI on 16686  
- **OpenSearch** VPC domain (or bring-your-own via `storage_domain_name`)  
- Private **NLB** by default  
- Optional **housekeep** Lambda for index retention  

See root [README](../../README.md) and [SECURITY](../../docs/SECURITY.md).
