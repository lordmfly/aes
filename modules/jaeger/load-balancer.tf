resource "aws_lb" "jaeger" {
  count              = local.create_lb ? 1 : 0
  tags               = var.tags
  name               = "${local.name_prefix}jaeger"
  load_balancer_type = "network"
  internal           = var.lb_internal
  subnets            = var.subnets
}

data "aws_lb" "jaeger" {
  arn = local.lb_arn
}

locals {
  listener_protocol = local.use_tls ? "TLS" : "TCP"
}

# Collector OTLP gRPC
resource "aws_lb_listener" "jaeger_otlp_grpc" {
  load_balancer_arn = local.lb_arn
  protocol          = local.listener_protocol
  ssl_policy        = local.use_tls ? local.tls_policy : null
  certificate_arn   = var.lb_certificate
  port              = 4317

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.jaeger_otlp_grpc.arn
  }
}

resource "aws_lb_target_group" "jaeger_otlp_grpc" {
  tags        = var.tags
  name        = "${local.name_prefix}jaeger-otlp-grpc"
  vpc_id      = var.vpc
  target_type = "ip"
  protocol    = "TCP"
  port        = 4317

  health_check {
    protocol = "HTTP"
    port     = "13133"
    path     = "/"
  }
}

# Collector OTLP HTTP
resource "aws_lb_listener" "jaeger_otlp_http" {
  load_balancer_arn = local.lb_arn
  protocol          = local.listener_protocol
  ssl_policy        = local.use_tls ? local.tls_policy : null
  certificate_arn   = var.lb_certificate
  port              = 4318

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.jaeger_otlp_http.arn
  }
}

resource "aws_lb_target_group" "jaeger_otlp_http" {
  tags        = var.tags
  name        = "${local.name_prefix}jaeger-otlp-http"
  vpc_id      = var.vpc
  target_type = "ip"
  protocol    = "TCP"
  port        = 4318

  health_check {
    protocol = "HTTP"
    port     = "13133"
    path     = "/"
  }
}

# Legacy Jaeger gRPC (optional clients)
resource "aws_lb_listener" "jaeger_collector_grpc" {
  load_balancer_arn = local.lb_arn
  protocol          = local.listener_protocol
  ssl_policy        = local.use_tls ? local.tls_policy : null
  certificate_arn   = var.lb_certificate
  port              = 14250

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.jaeger_collector_grpc.arn
  }
}

resource "aws_lb_target_group" "jaeger_collector_grpc" {
  tags        = var.tags
  name        = "${local.name_prefix}jaeger-coll-grpc"
  vpc_id      = var.vpc
  target_type = "ip"
  protocol    = "TCP"
  port        = 14250

  health_check {
    protocol = "HTTP"
    port     = "13133"
    path     = "/"
  }
}

# Jaeger query UI
resource "aws_lb_listener" "jaeger_query" {
  load_balancer_arn = local.lb_arn
  protocol          = local.listener_protocol
  ssl_policy        = local.use_tls ? local.tls_policy : null
  certificate_arn   = var.lb_certificate
  port              = 16686

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.jaeger_query.arn
  }
}

resource "aws_lb_target_group" "jaeger_query" {
  tags        = var.tags
  name        = "${local.name_prefix}jaeger-query"
  vpc_id      = var.vpc
  target_type = "ip"
  protocol    = "TCP"
  port        = 16686

  health_check {
    protocol = "HTTP"
    port     = "13133"
    path     = "/"
  }
}
