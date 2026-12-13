locals {
  full_name = "${var.environment}-${var.name}"
  tags = {
    Name        = local.full_name
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terraform"
  }
  production = var.environment == "prod"
  size = {
    small  = { cpu = 256, memory = 512 }
    medium = { cpu = 512, memory = 1024 }
    large  = { cpu = 1024, memory = 2048 }
  }[var.size]
}

# The cluster and the load balancer are shared by all applications of the environment.
data "aws_region" "this" {}

data "aws_ecs_cluster" "this" {
  cluster_name = var.ecs.cluster
}

data "aws_lb" "this" {
  name = var.ecs.load_balancer
}

data "aws_lb_listener" "https" {
  load_balancer_arn = data.aws_lb.this.arn
  port              = 443
}

resource "aws_cloudwatch_log_group" "this" {
  name              = "/ecs/${local.full_name}"
  retention_in_days = local.production ? 90 : 14
  tags              = local.tags
}

data "aws_iam_policy_document" "trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

# The rights of the application. The template "Access to AWS resources" adds them.
resource "aws_iam_role" "application" {
  name               = "${local.full_name}-ecs"
  assume_role_policy = data.aws_iam_policy_document.trust.json
  tags               = local.tags
}

# The rights of ECS itself: to load the image and to write logs.
resource "aws_iam_role" "start" {
  name               = "${local.full_name}-ecs-start"
  assume_role_policy = data.aws_iam_policy_document.trust.json
  tags               = local.tags
}

resource "aws_iam_role_policy_attachment" "start" {
  role       = aws_iam_role.start.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

data "aws_iam_policy_document" "registry" {
  count = var.ecs.registry_secret == null ? 0 : 1
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [var.ecs.registry_secret]
  }
}

resource "aws_iam_role_policy" "registry" {
  count  = var.ecs.registry_secret == null ? 0 : 1
  name   = "registry"
  role   = aws_iam_role.start.id
  policy = data.aws_iam_policy_document.registry[0].json
}

resource "aws_ecs_task_definition" "this" {
  family                   = local.full_name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = local.size.cpu
  memory                   = local.size.memory
  task_role_arn            = aws_iam_role.application.arn
  execution_role_arn       = aws_iam_role.start.arn
  tags                     = local.tags

  container_definitions = jsonencode([merge(
    {
      name            = "app"
      image           = var.image
      essential       = true
      user            = "10001"
      portMappings    = [{ containerPort = var.port, protocol = "tcp" }]
      environment     = [{ name = "PORT", value = tostring(var.port) }]
      linuxParameters = { capabilities = { drop = ["ALL"] }, initProcessEnabled = true }
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.this.name
          awslogs-region        = data.aws_region.this.region
          awslogs-stream-prefix = "app"
        }
      }
    },
    var.ecs.registry_secret == null ? {} : { repositoryCredentials = { credentialsParameter = var.ecs.registry_secret } },
  )])
}

resource "aws_security_group" "this" {
  name        = "${local.full_name}-ecs"
  description = "Application ${local.full_name}, only the load balancer may call it"
  vpc_id      = var.network.vpc_id
  tags        = local.tags
}

resource "aws_vpc_security_group_ingress_rule" "this" {
  for_each                     = { for i, id in tolist(data.aws_lb.this.security_groups) : i => id }
  security_group_id            = aws_security_group.this.id
  referenced_security_group_id = each.value
  ip_protocol                  = "tcp"
  from_port                    = var.port
  to_port                      = var.port
}

resource "aws_vpc_security_group_egress_rule" "this" {
  security_group_id = aws_security_group.this.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_lb_target_group" "this" {
  # A new port needs a new group while the old one still works, so the port is a part of the name.
  name                 = "${local.full_name}-${var.port}"
  port                 = var.port
  protocol             = "HTTP"
  target_type          = "ip"
  vpc_id               = var.network.vpc_id
  deregistration_delay = 30
  tags                 = local.tags

  health_check {
    path     = var.health_path
    matcher  = "200"
    interval = 15
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_lb_listener_rule" "this" {
  listener_arn = data.aws_lb_listener.https.arn
  tags         = local.tags

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this.arn
  }

  condition {
    host_header {
      values = ["${var.name}.${var.ecs.domain}"]
    }
  }
}

resource "aws_ecs_service" "this" {
  name                              = local.full_name
  cluster                           = data.aws_ecs_cluster.this.arn
  task_definition                   = aws_ecs_task_definition.this.arn
  launch_type                       = "FARGATE"
  desired_count                     = local.production ? 2 : 1
  health_check_grace_period_seconds = 120
  propagate_tags                    = "SERVICE"
  force_new_deployment              = var.restart != null
  triggers                          = var.restart == null ? null : { restart = var.restart }
  tags                              = local.tags

  network_configuration {
    subnets         = var.network.subnet_ids
    security_groups = [aws_security_group.this.id]
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.this.arn
    container_name   = "app"
    container_port   = var.port
  }

  # A version that does not become healthy is replaced with the previous one.
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # Autoscaling changes the number of copies.
  lifecycle {
    ignore_changes = [desired_count]
  }

  depends_on = [aws_lb_listener_rule.this, aws_iam_role_policy_attachment.start, aws_iam_role_policy.registry]
}

resource "aws_appautoscaling_target" "this" {
  service_namespace  = "ecs"
  resource_id        = "service/${var.ecs.cluster}/${aws_ecs_service.this.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  min_capacity       = local.production ? 2 : 1
  max_capacity       = var.max_replicas
}

resource "aws_appautoscaling_policy" "this" {
  name               = "cpu"
  policy_type        = "TargetTrackingScaling"
  service_namespace  = aws_appautoscaling_target.this.service_namespace
  resource_id        = aws_appautoscaling_target.this.resource_id
  scalable_dimension = aws_appautoscaling_target.this.scalable_dimension

  target_tracking_scaling_policy_configuration {
    target_value = 70
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
  }
}
