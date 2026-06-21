resource "aws_db_subnet_group" "db_subnet_group" {
  name       = "three-tier-db-subnet-group"
  subnet_ids = aws_subnet.db[*].id
  tags       = { Name = "db-subnet-group" }
}

resource "aws_db_instance" "mysql" {
  identifier             = "three-tier-mysql"
  engine                 = "mysql"
  engine_version         = "8.0"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  storage_type           = "gp2"
  db_name                = "tododb"
  username               = var.db_username
  password               = var.db_password
  db_subnet_group_name   = aws_db_subnet_group.db_subnet_group.name
  vpc_security_group_ids = [aws_security_group.db_sg.id]
  multi_az               = false # set true for production HA
  publicly_accessible    = false
  skip_final_snapshot    = true
  backup_retention_period = 7
  tags = { Name = "three-tier-mysql" }
}
