resource "aws_ecs_task_definition" "jaeger_query" {
  tags                     = var.tags
  family                   = "${local.name_prefix}jaeger-query"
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
        { name = "JAEGER_CONFIG_B64", value = local.query_config_b64 }
      ]
      mountPoints = [
        { sourceVolume = "config", containerPath = "/config" }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.jaeger_query.name
          "awslogs-region"        = data.aws_region.current.name
          "awslogs-stream-prefix" = "${local.name_prefix}jaeger-init"
        }
      }
    },
    {
      name      = "${local.name_prefix}jaeger-query"
      image     = var.jaeger_image
      essential = true
      dependsOn = [
        { containerName = "config-init", condition = "SUCCESS" }
      ]
      command = ["--config", "/config/config.yaml"]
      portMappings = [
        { containerPort = 16686, hostPort = 16686, protocol = "tcp" },
        { containerPort = 16685, hostPort = 16685, protocol = "tcp" },
        { containerPort = 13133, hostPort = 13133, protocol = "tcp" }
      ]
      mountPoints = [
        { sourceVolume = "config", containerPath = "/config", readOnly = true }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.jaeger_query.name
          "awslogs-region"        = data.aws_region.current.name
          "awslogs-stream-prefix" = "${local.name_prefix}jaeger"
        }
      }
    }
  ])
}

resource "aws_ecs_service" "jaeger_query" {
  tags            = var.tags
  cluster         = aws_ecs_cluster.jaeger.arn
  name            = "${local.name_prefix}jaeger-query"
  task_definition = aws_ecs_task_definition.jaeger_query.arn
  desired_count   = var.query_count
  launch_type     = "FARGATE"

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  network_configuration {
    assign_public_ip = local.assign_public_ip
    subnets          = var.subnets
    security_groups  = [aws_security_group.jaeger_query.id]
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.jaeger_query.arn
    container_name   = "${local.name_prefix}jaeger-query"
    container_port   = 16686
  }

  depends_on = [aws_lb_listener.jaeger_query]
}

resource "aws_security_group" "jaeger_query" {
  tags        = var.tags
  name        = "${local.name_prefix}jaeger-query"
  description = "Aes Jaeger query UI — restricted by query_allow_cidrs"
  vpc_id      = var.vpc

  dynamic "ingress" {
    for_each = length(var.query_allow_cidrs) > 0 ? [1] : []
    content {
      description = "Jaeger UI"
      from_port   = 16686
      to_port     = 16686
      protocol    = "tcp"
      cidr_blocks = var.query_allow_cidrs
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

resource "aws_cloudwatch_log_group" "jaeger_query" {
  tags              = var.tags
  name              = "/ecs/${local.name_prefix}jaeger-query"
  retention_in_days = var.log_retention_days
}
