locals {
  is_postgres = var.engine == "postgres"
  port        = local.is_postgres ? 5432 : 3306

  aurora_engines = {
    postgres = "aurora-postgresql"
    mysql    = "aurora-mysql"
  }
  engine = var.use_aurora ? local.aurora_engines[var.engine] : var.engine

  # Aurora does not support micro instances
  instance_class = coalesce(var.instance_class, var.use_aurora ? "db.t4g.medium" : "db.t4g.micro")

  default_parameters = {
    postgres = {
      max_connections = { value = "100", apply_method = "pending-reboot" }
      log_statement   = { value = "ddl", apply_method = "immediate" }
      work_mem        = { value = "8192", apply_method = "immediate" } # kB
    }
    # log_statement and work_mem exist only in PostgreSQL, these are the MySQL counterparts
    mysql = {
      max_connections  = { value = "100", apply_method = "immediate" }
      slow_query_log   = { value = "1", apply_method = "immediate" }
      sort_buffer_size = { value = "524288", apply_method = "immediate" } # bytes
    }
  }
  parameters = merge(local.default_parameters[var.engine], var.parameters)
}

# Resolves the exact version and the matching parameter group family
data "aws_rds_engine_version" "main" {
  engine       = local.engine
  version      = var.engine_version
  default_only = var.engine_version == null ? true : null
}

resource "aws_db_subnet_group" "main" {
  name       = var.name
  subnet_ids = var.subnet_ids

  tags = {
    Name = var.name
  }
}

resource "aws_security_group" "main" {
  name        = "${var.name}-db"
  description = "Access to the ${var.name} database"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.name}-db"
  }
}

resource "aws_vpc_security_group_ingress_rule" "cidr" {
  count = length(var.allowed_cidr_blocks)

  security_group_id = aws_security_group.main.id
  cidr_ipv4         = var.allowed_cidr_blocks[count.index]
  ip_protocol       = "tcp"
  from_port         = local.port
  to_port           = local.port
}

resource "aws_vpc_security_group_ingress_rule" "security_group" {
  count = length(var.allowed_security_group_ids)

  security_group_id            = aws_security_group.main.id
  referenced_security_group_id = var.allowed_security_group_ids[count.index]
  ip_protocol                  = "tcp"
  from_port                    = local.port
  to_port                      = local.port
}

# Used by the RDS instance or by every Aurora instance
resource "aws_db_parameter_group" "main" {
  name_prefix = "${var.name}-"
  family      = data.aws_rds_engine_version.main.parameter_group_family

  dynamic "parameter" {
    for_each = local.parameters

    content {
      name         = parameter.key
      value        = parameter.value.value
      apply_method = parameter.value.apply_method
    }
  }

  # A new engine version needs a new group before the old one can be deleted
  lifecycle {
    create_before_destroy = true
  }
}
