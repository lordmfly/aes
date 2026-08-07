data "archive_file" "housekeep" {
  count       = local.housekeep_on ? 1 : 0
  type        = "zip"
  source_file = "${path.module}/lambda/housekeep.py"
  output_path = "${path.module}/housekeep.zip"
}

resource "aws_security_group" "jaeger_housekeep" {
  count       = local.housekeep_on ? 1 : 0
  tags        = var.tags
  name        = "${local.name_prefix}jaeger-housekeep"
  description = "Aes retention Lambda — egress only"
  vpc_id      = var.vpc

  egress {
    description = "Outbound to OpenSearch and AWS APIs"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_cloudwatch_log_group" "jaeger_housekeep" {
  count             = local.housekeep_on ? 1 : 0
  tags              = var.tags
  name              = "/aws/lambda/${local.name_prefix}jaeger-housekeep"
  retention_in_days = var.log_retention_days
}

resource "aws_lambda_function" "jaeger_housekeep" {
  count         = local.housekeep_on ? 1 : 0
  tags          = var.tags
  function_name = "${local.name_prefix}jaeger-housekeep"
  role          = aws_iam_role.jaeger_housekeep[0].arn
  handler       = "housekeep.lambda_handler"
  runtime       = "python3.12"
  timeout       = 120
  filename         = data.archive_file.housekeep[0].output_path
  source_code_hash = data.archive_file.housekeep[0].output_base64sha256

  environment {
    variables = {
      ES_HOSTNAME       = local.storage_endpoint
      ES_RETENTION_DAYS = tostring(var.storage_retention_days)
    }
  }

  vpc_config {
    security_group_ids = [aws_security_group.jaeger_housekeep[0].id]
    subnet_ids         = var.subnets
  }

  depends_on = [aws_cloudwatch_log_group.jaeger_housekeep]
}

resource "aws_iam_role" "jaeger_housekeep" {
  count              = local.housekeep_on ? 1 : 0
  tags               = var.tags
  name               = "${local.name_prefix}jaeger-housekeep"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume[0].json
}

data "aws_iam_policy_document" "lambda_assume" {
  count = local.housekeep_on ? 1 : 0

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy_attachment" "housekeep_lambda_vpc" {
  count      = local.housekeep_on ? 1 : 0
  role       = aws_iam_role.jaeger_housekeep[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_cloudwatch_event_rule" "housekeep" {
  count               = local.housekeep_on ? 1 : 0
  tags                = var.tags
  name                = "${local.name_prefix}jaeger-housekeep"
  schedule_expression = "rate(1 day)"
}

resource "aws_cloudwatch_event_target" "housekeep" {
  count = local.housekeep_on ? 1 : 0
  rule  = aws_cloudwatch_event_rule.housekeep[0].name
  arn   = aws_lambda_function.jaeger_housekeep[0].arn
}

resource "aws_lambda_permission" "housekeep" {
  count         = local.housekeep_on ? 1 : 0
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.jaeger_housekeep[0].function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.housekeep[0].arn
}
