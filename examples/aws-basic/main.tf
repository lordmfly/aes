# Aes AWS example — private NLB + Jaeger collector/query + OpenSearch
# Replace vpc/subnets/query_allow_cidrs before apply.

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "name_prefix" {
  type    = string
  default = "aes"
}

variable "vpc_id" {
  type        = string
  description = "VPC for Aes"
}

variable "subnet_ids" {
  type        = list(string)
  description = "Private subnets preferred"
}

variable "query_allow_cidrs" {
  type        = list(string)
  description = "Who can open the Jaeger UI (no 0.0.0.0/0 unless intentional)"
}

variable "lb_certificate_arn" {
  type        = string
  description = "ACM cert ARN for NLB TLS (null = plain TCP)"
  default     = null
}

module "aes" {
  source = "../../modules/jaeger"

  name_prefix         = var.name_prefix
  vpc                 = var.vpc_id
  subnets             = var.subnet_ids
  query_allow_cidrs   = var.query_allow_cidrs
  lb_internal         = true
  lb_certificate      = var.lb_certificate_arn
  storage_encrypt_at_rest = true
  storage_retention_days  = 7
  collector_count         = 2
  tags = {
    Project = "aes"
    Component = "tracing"
  }
}

output "ui_url" {
  value = module.aes.url
}

output "otlp_grpc" {
  value = module.aes.otlp_grpc_endpoint
}

output "otlp_http" {
  value = module.aes.otlp_http_endpoint
}
