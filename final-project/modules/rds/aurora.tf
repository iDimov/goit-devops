resource "aws_rds_cluster_parameter_group" "main" {
  count = var.use_aurora ? 1 : 0

  name_prefix = "${var.name}-"
  family      = data.aws_rds_engine_version.main.parameter_group_family

  dynamic "parameter" {
    for_each = var.aurora_cluster_parameters

    content {
      name         = parameter.key
      value        = parameter.value.value
      apply_method = parameter.value.apply_method
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_rds_cluster" "main" {
  count = var.use_aurora ? 1 : 0

  cluster_identifier = var.name
  engine             = local.engine
  engine_version     = data.aws_rds_engine_version.main.version_actual
  storage_encrypted  = true

  database_name               = var.db_name
  master_username             = var.username
  master_password             = var.password
  manage_master_user_password = var.password == null ? true : null
  port                        = local.port

  db_subnet_group_name             = aws_db_subnet_group.main.name
  vpc_security_group_ids           = [aws_security_group.main.id]
  db_cluster_parameter_group_name  = aws_rds_cluster_parameter_group.main[0].name
  db_instance_parameter_group_name = var.allow_major_version_upgrade ? aws_db_parameter_group.main.name : null

  backup_retention_period     = var.backup_retention_period
  deletion_protection         = var.deletion_protection
  skip_final_snapshot         = var.skip_final_snapshot
  final_snapshot_identifier   = "${var.name}-final"
  allow_major_version_upgrade = var.allow_major_version_upgrade
  apply_immediately           = var.apply_immediately
}

resource "aws_rds_cluster_instance" "writer" {
  count = var.use_aurora ? 1 : 0

  identifier              = "${var.name}-writer"
  cluster_identifier      = aws_rds_cluster.main[0].id
  engine                  = aws_rds_cluster.main[0].engine
  engine_version          = aws_rds_cluster.main[0].engine_version
  instance_class          = local.instance_class
  db_parameter_group_name = aws_db_parameter_group.main.name
  promotion_tier          = 0
  apply_immediately       = var.apply_immediately
}

# In Aurora, Multi-AZ means a reader that can take over from the writer
resource "aws_rds_cluster_instance" "reader" {
  count = var.use_aurora && var.multi_az ? 1 : 0

  identifier              = "${var.name}-reader"
  cluster_identifier      = aws_rds_cluster.main[0].id
  engine                  = aws_rds_cluster.main[0].engine
  engine_version          = aws_rds_cluster.main[0].engine_version
  instance_class          = local.instance_class
  db_parameter_group_name = aws_db_parameter_group.main.name
  promotion_tier          = 1
  apply_immediately       = var.apply_immediately

  # The first instance in a cluster becomes the writer
  depends_on = [aws_rds_cluster_instance.writer]
}
