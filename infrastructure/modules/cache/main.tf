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
  classes = {
    small  = "cache.t4g.micro"
    medium = "cache.t4g.medium"
    large  = "cache.m7g.large"
  }
}

resource "aws_elasticache_subnet_group" "this" {
  name       = local.full_name
  subnet_ids = var.network.subnet_ids
  tags       = local.tags
}

resource "aws_security_group" "this" {
  name        = "${local.full_name}-cache"
  description = "Cache ${local.full_name}"
  vpc_id      = var.network.vpc_id
  tags        = local.tags
}

resource "aws_vpc_security_group_ingress_rule" "cache" {
  security_group_id = aws_security_group.this.id
  description       = "Cache from the private network"
  cidr_ipv4         = var.network.vpc_cidr
  from_port         = 6379
  to_port           = 6379
  ip_protocol       = "tcp"
}

# Valkey speaks the Redis protocol. There is no password: the private network is the only protection,
# so a cache must hold nothing that other apps in the network may not read.
resource "aws_elasticache_replication_group" "this" {
  replication_group_id = local.full_name
  description          = "Cache ${local.full_name}"
  engine               = "valkey"
  engine_version       = "8.2"
  node_type            = local.classes[var.size]
  tags                 = local.tags

  num_cache_clusters         = local.production ? 2 : 1
  automatic_failover_enabled = local.production
  multi_az_enabled           = local.production

  subnet_group_name          = aws_elasticache_subnet_group.this.name
  security_group_ids         = [aws_security_group.this.id]
  at_rest_encryption_enabled = true
  transit_encryption_enabled = true
}
