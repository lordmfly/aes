resource "aws_opensearch_domain" "jaeger_storage" {
  count       = local.create_os ? 1 : 0
  tags        = var.tags
  domain_name = "${local.name_prefix}jaeger-storage"
  engine_version = "OpenSearch_2.11"

  ebs_options {
    ebs_enabled = true
    volume_size = var.storage_volume_size
    volume_type = "gp3"
  }

  cluster_config {
    instance_type          = var.storage_instance_type
    instance_count         = var.storage_instance_count
    zone_awareness_enabled = var.storage_instance_count > 1

    dynamic "zone_awareness_config" {
      for_each = var.storage_instance_count > 1 ? [1] : []
      content {
        availability_zone_count = min(var.storage_instance_count, min(length(var.subnets), 3))
      }
    }
  }

  vpc_options {
    subnet_ids = var.storage_instance_count == 1 ? [var.subnets[0]] : (
      var.storage_instance_count < 3
      ? slice(var.subnets, 0, min(var.storage_instance_count, length(var.subnets)))
      : slice(var.subnets, 0, min(3, length(var.subnets)))
    )
    security_group_ids = [aws_security_group.jaeger_storage[0].id]
  }

  # Domain-scoped policy only (no account-wide wildcards beyond this domain)
  access_policies = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = "*" }
      Action    = "es:*"
      Resource = [
        "arn:aws:es:${data.aws_region.current.name}:${data.aws_caller_identity.effective.account_id}:domain/${local.name_prefix}jaeger-storage",
        "arn:aws:es:${data.aws_region.current.name}:${data.aws_caller_identity.effective.account_id}:domain/${local.name_prefix}jaeger-storage/*"
      ]
    }]
  })

  encrypt_at_rest {
    enabled = var.storage_encrypt_at_rest
  }

  node_to_node_encryption {
    enabled = true
  }

  domain_endpoint_options {
    enforce_https       = true
    tls_security_policy = "Policy-Min-TLS-1-2-2019-07"
  }
}

data "aws_opensearch_domain" "jaeger_storage" {
  domain_name = local.create_os ? "${local.name_prefix}jaeger-storage" : var.storage_domain_name
  depends_on  = [aws_opensearch_domain.jaeger_storage]
}

resource "aws_security_group" "jaeger_storage" {
  count       = local.create_os ? 1 : 0
  tags        = var.tags
  name        = "${local.name_prefix}jaeger-storage"
  description = "OpenSearch for Jaeger — ingress only from collector/query/housekeep (and optional CIDRs)"
  vpc_id      = var.vpc

  ingress {
    description     = "HTTPS from Jaeger collector"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.jaeger_collector.id]
  }

  ingress {
    description     = "HTTPS from Jaeger query"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.jaeger_query.id]
  }

  dynamic "ingress" {
    for_each = local.housekeep_on ? [1] : []
    content {
      description     = "HTTPS from housekeep Lambda"
      from_port       = 443
      to_port         = 443
      protocol        = "tcp"
      security_groups = [aws_security_group.jaeger_housekeep[0].id]
    }
  }

  dynamic "ingress" {
    for_each = length(var.storage_allow_cidrs) > 0 ? [1] : []
    content {
      description = "HTTPS from extra CIDRs"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = var.storage_allow_cidrs
    }
  }

  egress {
    description = "Allow outbound within VPC use-cases"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
