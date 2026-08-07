data "aws_caller_identity" "effective" {}

data "aws_region" "current" {}

data "aws_subnet" "selected" {
  count = length(var.subnets)
  id    = var.subnets[count.index]
}

output "hostname" {
  description = "DNS name of the NLB fronting Jaeger"
  value       = data.aws_lb.jaeger.dns_name
}

output "url" {
  description = "Jaeger UI URL (https when lb_certificate is set)"
  value = format(
    "%s://%s:16686",
    local.use_tls ? "https" : "http",
    data.aws_lb.jaeger.dns_name
  )
}

output "otlp_grpc_endpoint" {
  description = "OTLP gRPC endpoint host:port"
  value       = "${data.aws_lb.jaeger.dns_name}:4317"
}

output "otlp_http_endpoint" {
  description = "OTLP HTTP endpoint host:port"
  value       = "${data.aws_lb.jaeger.dns_name}:4318"
}

output "lb_zone_id" {
  description = "Route53 zone ID of the NLB"
  value       = data.aws_lb.jaeger.zone_id
}

output "opensearch_endpoint" {
  description = "OpenSearch domain endpoint hostname"
  value       = local.storage_endpoint
}

output "security_group_ids" {
  description = "Security group IDs created by this module"
  value = {
    collector = aws_security_group.jaeger_collector.id
    query     = aws_security_group.jaeger_query.id
    storage   = try(aws_security_group.jaeger_storage[0].id, null)
    housekeep = try(aws_security_group.jaeger_housekeep[0].id, null)
  }
}
