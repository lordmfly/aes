resource "aws_ecs_task_definition" "jaeger_collector" {
  tags                     = var.tags
  family                   = "${local.name_prefix}jaeger-collector"
  cpu                      = 512
  memory                   = 1024
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  execution_role_arn       = aws_iam_role.jaeger_ecs_tasks.arn

  volume {
    name = "config"
  }

  container_definitions = jsonencode([
    {
      name      = "config-init"
      image     = "public.ecr.aws/docker/library/busybox:1.36"
      essential = false
      command = [
        "sh", "-c",
        "echo \"$JAEGER_CONFIG_B64\" | base64 -d > /config/config.yaml"
      ]
      environment = [
        { name = "JAEGER_CONFIG_B64", value = local.collector_config_b64 }
      ]
      mountPoints = [
        { sourceVolume = "config", containerPath = "/config" }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.jaeger_collector.name
          "awslogs-region"        = data.aws_region.current.name
          "awslogs-stream-prefix" = "${local.name_prefix}jaeger-init"
        }
      }
    },
    {
      name      = "${local.name_prefix}jaeger-collector"
      image     = var.jaeger_image
      essential = true
      dependsOn = [
        { containerName = "config-init", condition = "SUCCESS" }
      ]
      command = ["--config", "/config/config.yaml"]
      portMappings = [
        { containerPort = 4317, hostPort = 4317, protocol = "tcp" },
        { containerPort = 4318, hostPort = 4318, protocol = "tcp" },
        { containerPort = 14250, hostPort = 14250, protocol = "tcp" },
        { containerPort = 13133, hostPort = 13133, protocol = "tcp" }
      ]
      mountPoints = [
        { sourceVolume = "config", containerPath = "/config", readOnly = true }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.jaeger_collector.name
          "awslogs-region"        = data.aws_region.current.name
          "awslogs-stream-prefix" = "${local.name_prefix}jaeger"
        }
      }
    }
  ])
}

resource "aws_ecs_service" "jaeger_collector" {
  tags            = var.tags
  cluster         = aws_ecs_cluster.jaeger.arn
  name            = "${local.name_prefix}jaeger-collector"
  task_definition = aws_ecs_task_definition.jaeger_collector.arn
  desired_count   = var.collector_count
  launch_type     = "FARGATE"

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    assign_public_ip = local.assign_public_ip
    subnets          = var.subnets
    security_groups  = [aws_security_group.jaeger_collector.id]
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.jaeger_otlp_grpc.arn
    container_name   = "${local.name_prefix}jaeger-collector"
    container_port   = 4317
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.jaeger_otlp_http.arn
    container_name   = "${local.name_prefix}jaeger-collector"
    container_port   = 4318
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.jaeger_collector_grpc.arn
    container_name   = "${local.name_prefix}jaeger-collector"
    container_port   = 14250
  }

  depends_on = [
    aws_lb_listener.jaeger_otlp_grpc,
    aws_lb_listener.jaeger_otlp_http,
    aws_lb_listener.jaeger_collector_grpc
  ]
}

resource "aws_security_group" "jaeger_collector" {
  tags        = var.tags
  name        = "${local.name_prefix}jaeger-collector"
  description = "Aes Jaeger collector — OTLP and legacy ingest"
  vpc_id      = var.vpc

  dynamic "ingress" {
    for_each = length(local.collector_cidrs) > 0 ? [1] : []
    content {
      description = "OTLP gRPC"
      from_port   = 4317
      to_port     = 4317
      protocol    = "tcp"
      cidr_blocks = local.collector_cidrs
    }
  }

  dynamic "ingress" {
    for_each = length(local.collector_cidrs) > 0 ? [1] : []
    content {
      description = "OTLP HTTP"
      from_port   = 4318
      to_port     = 4318
      protocol    = "tcp"
      cidr_blocks = local.collector_cidrs
    }
  }

  dynamic "ingress" {
    for_each = length(local.collector_cidrs) > 0 ? [1] : []
    content {
      description = "Legacy Jaeger gRPC"
      from_port   = 14250
      to_port     = 14250
      protocol    = "tcp"
      cidr_blocks = local.collector_cidrs
    }
  }

  dynamic "ingress" {
    for_each = length(local.subnet_cidrs) > 0 ? [1] : []
    content {
      description = "Healthcheck from NLB subnets"
      from_port   = 13133
      to_port     = 13133
      protocol    = "tcp"
      cidr_blocks = local.subnet_cidrs
    }
  }

  egress {
    description = "Outbound (OpenSearch HTTPS, ECR, logs)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_cloudwatch_log_group" "jaeger_collector" {
  tags              = var.tags
  name              = "/ecs/${local.name_prefix}jaeger-collector"
  retention_in_days = var.log_retention_days
}
