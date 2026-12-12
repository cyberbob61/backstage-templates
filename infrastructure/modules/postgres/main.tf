locals {
  full_name = "${var.prefix}-${var.environment}-${var.name}"
  tags = {
    Name        = local.full_name
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terraform"
  }
}

locals {
  production = var.environment == "prod"
  sizes = {
    small  = { class = "db.t4g.micro", storage = 20 }
    medium = { class = "db.t4g.medium", storage = 50 }
    large  = { class = "db.m7g.large", storage = 100 }
  }
}

resource "aws_db_subnet_group" "this" {
  name       = local.full_name
  subnet_ids = var.network.subnet_ids
  tags       = local.tags
}

resource "aws_security_group" "this" {
  name        = "${local.full_name}-db"
  description = "PostgreSQL ${local.full_name}"
  vpc_id      = var.network.vpc_id
  tags        = local.tags
}

resource "aws_vpc_security_group_ingress_rule" "postgres" {
  security_group_id = aws_security_group.this.id
  description       = "PostgreSQL from the private network"
  cidr_ipv4         = var.network.vpc_cidr
  from_port         = 5432
  to_port           = 5432
  ip_protocol       = "tcp"
}

resource "aws_db_instance" "this" {
  identifier     = local.full_name
  engine         = "postgres"
  engine_version = var.engine_version
  instance_class = local.sizes[var.size].class
  db_name        = replace(var.name, "-", "_")
  username       = "app_admin"
  tags           = local.tags

  # AWS creates the password, rotates it and keeps it in Secrets Manager.
  manage_master_user_password = true

  allocated_storage     = local.sizes[var.size].storage
  max_allocated_storage = local.sizes[var.size].storage * 4
  storage_type          = "gp3"
  storage_encrypted     = true

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.this.id]
  publicly_accessible    = false
  multi_az               = local.production

  backup_retention_period    = local.production ? 30 : 7
  copy_tags_to_snapshot      = true
  auto_minor_version_upgrade = true

  # A deleted database leaves a last snapshot. Protection in prod must be turned off by hand first.
  deletion_protection       = local.production
  skip_final_snapshot       = false
  final_snapshot_identifier = "${local.full_name}-final"
}
