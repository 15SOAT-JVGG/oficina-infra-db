output "db_endpoint" {
  description = "Endpoint (host:porta) do PostgreSQL."
  value       = aws_db_instance.database.endpoint
}

output "db_identifier" {
  description = "Identificador do RDS, usado para consultar as métricas nativas no CloudWatch."
  value       = aws_db_instance.database.identifier
}

output "db_address" {
  description = "Host do PostgreSQL."
  value       = aws_db_instance.database.address
}

output "db_port" {
  description = "Porta do PostgreSQL."
  value       = aws_db_instance.database.port
}

output "db_name" {
  description = "Nome do database."
  value       = aws_db_instance.database.db_name
}

output "db_username" {
  description = "Usuário administrador."
  value       = aws_db_instance.database.username
}

output "jdbc_url" {
  description = "URL JDBC para a aplicação Quarkus."
  value       = "jdbc:postgresql://${aws_db_instance.database.endpoint}/${aws_db_instance.database.db_name}"
}

output "reactive_url" {
  description = "URL do cliente reativo (Hibernate Reactive) para a aplicação Quarkus."
  value       = "postgresql://${aws_db_instance.database.endpoint}/${aws_db_instance.database.db_name}"
}

output "vpc_id" {
  description = "VPC onde o banco foi criado (consumida por oficina-infra-k8s e oficina-lambda-auth)."
  value       = data.aws_vpc.default.id
}

output "vpc_cidr_block" {
  description = "CIDR da VPC."
  value       = data.aws_vpc.default.cidr_block
}

output "subnet_ids" {
  description = "Subnets do DB subnet group."
  value       = data.aws_subnets.default.ids
}

output "security_group_id" {
  description = "Security group do banco."
  value       = aws_security_group.database.id
}

output "os_db_address" {
  description = "Host do PostgreSQL exclusivo de OS (alias explícito do output legado db_address)."
  value       = aws_db_instance.database.address
}

output "os_db_port" {
  description = "Porta do PostgreSQL de OS."
  value       = aws_db_instance.database.port
}

output "os_db_name" {
  description = "Database PostgreSQL de OS."
  value       = aws_db_instance.database.db_name
}

output "os_db_username" {
  description = "Usuário administrador do PostgreSQL de OS."
  value       = aws_db_instance.database.username
}

output "os_db_security_group_id" {
  description = "Security group exclusivo da instância PostgreSQL de OS."
  value       = aws_security_group.database.id
}

output "billing_db_address" {
  description = "Host do PostgreSQL exclusivo de Billing."
  value       = aws_db_instance.billing.address
}

output "billing_db_port" {
  description = "Porta do PostgreSQL de Billing."
  value       = aws_db_instance.billing.port
}

output "billing_db_name" {
  description = "Database PostgreSQL de Billing."
  value       = aws_db_instance.billing.db_name
}

output "billing_db_username" {
  description = "Usuário administrador do PostgreSQL de Billing."
  value       = aws_db_instance.billing.username
}

output "billing_db_security_group_id" {
  description = "Security group exclusivo da instância PostgreSQL de Billing."
  value       = aws_security_group.billing_database.id
}

output "sonarqube_db_address" {
  description = "Host do PostgreSQL privado e exclusivo do SonarQube."
  value       = one(aws_db_instance.sonarqube[*].address)
}

output "sonarqube_db_port" {
  description = "Porta do PostgreSQL do SonarQube."
  value       = one(aws_db_instance.sonarqube[*].port)
}

output "sonarqube_db_name" {
  description = "Database exclusivo do SonarQube."
  value       = one(aws_db_instance.sonarqube[*].db_name)
}

output "sonarqube_db_username" {
  description = "Usuário administrador exclusivo do SonarQube."
  value       = one(aws_db_instance.sonarqube[*].username)
}
