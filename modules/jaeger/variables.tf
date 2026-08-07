variable "vpc" {
  type        = string
  description = "VPC where components are deployed"
}

variable "subnets" {
  type        = list(string)
  description = "Subnet IDs for NLB, ECS tasks, OpenSearch, and Lambda"
  validation {
    condition     = length(var.subnets) >= 1
    error_message = "At least one subnet is required."
  }
}

variable "collector_allow_cidrs" {
  type        = list(string)
  description = "Extra CIDRs allowed to reach the collector (subnet CIDRs are always allowed)"
  default     = []
}

variable "storage_allow_cidrs" {
  type        = list(string)
  description = "Extra CIDRs allowed to reach OpenSearch on 443 (prefer SG-to-SG; keep empty in production)"
  default     = []
}

variable "query_allow_cidrs" {
  type        = list(string)
  description = "CIDRs allowed to reach the Jaeger UI (16686). Do not use 0.0.0.0/0 unless intentionally public."
}

variable "lb_arn" {
  type        = string
  description = "Existing NLB ARN; omit to create one"
  default     = null
}

variable "lb_internal" {
  type        = bool
  description = "Private NLB when true (recommended default)"
  default     = true
}

variable "lb_certificate" {
  type        = string
  description = "ACM certificate ARN for NLB TLS listeners; null keeps plain TCP"
  default     = null
}

variable "storage_domain_name" {
  type        = string
  description = "Existing OpenSearch/ES domain name; omit to create one"
  default     = null
}

variable "storage_instance_type" {
  type        = string
  description = "OpenSearch instance type"
  default     = "t3.small.search"
}

variable "storage_instance_count" {
  type        = number
  description = "OpenSearch data node count"
  default     = 2
  validation {
    condition     = var.storage_instance_count >= 1
    error_message = "storage_instance_count must be >= 1."
  }
}

variable "storage_volume_size" {
  type        = number
  description = "EBS volume size (GiB) for OpenSearch"
  default     = 20
}

variable "storage_encrypt_at_rest" {
  type        = bool
  description = "Encrypt OpenSearch EBS volumes at rest"
  default     = true
}

variable "storage_retention_days" {
  type        = number
  description = "Delete jaeger-* indices older than this many days; null disables the housekeep Lambda"
  default     = null
  validation {
    condition     = var.storage_retention_days == null || var.storage_retention_days > 0
    error_message = "storage_retention_days must be null or > 0."
  }
}

variable "collector_count" {
  type        = number
  description = "Desired count for Jaeger collector tasks"
  default     = 1
  validation {
    condition     = var.collector_count >= 1
    error_message = "collector_count must be >= 1."
  }
}

variable "query_count" {
  type        = number
  description = "Desired count for Jaeger query tasks"
  default     = 1
  validation {
    condition     = var.query_count >= 1
    error_message = "query_count must be >= 1."
  }
}

variable "jaeger_image" {
  type        = string
  description = "Jaeger v2 container image"
  default     = "jaegertracing/jaeger:2.20.0"
}

variable "log_retention_days" {
  type        = number
  description = "CloudWatch log retention for ECS and Lambda"
  default     = 14
}

variable "name_prefix" {
  type        = string
  description = "Prefix for resource names"
  default     = null
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to supported resources"
  default     = {}
}

locals {
  lb_arn       = var.lb_arn == null ? aws_lb.jaeger[0].arn : var.lb_arn
  name_prefix  = var.name_prefix == null ? "" : "${var.name_prefix}-"
  tls_policy   = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  use_tls      = var.lb_certificate != null
  housekeep_on = var.storage_retention_days != null
  create_os    = var.storage_domain_name == null
  create_lb    = var.lb_arn == null
  assign_public_ip = alltrue(data.aws_subnet.selected[*].map_public_ip_on_launch)
  subnet_cidrs = [for s in data.aws_subnet.selected : s.cidr_block]
  collector_cidrs = distinct(concat(var.collector_allow_cidrs, local.subnet_cidrs))
  storage_endpoint = data.aws_opensearch_domain.jaeger_storage.endpoint
  storage_domain_arn = data.aws_opensearch_domain.jaeger_storage.arn
}
