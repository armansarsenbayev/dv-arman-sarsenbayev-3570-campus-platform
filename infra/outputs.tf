output "vpc_id" {
  value = module.network.vpc_id
}

output "subnets" {
  description = "Subnet name => CIDR / zone / id / tier"
  value       = module.network.subnets
}

output "nat_public_ip" {
  value = module.network.nat_public_ip
}

output "security_groups" {
  value = {
    alb   = module.security.alb_sg_id
    nodes = module.security.nodes_sg_id
    db    = module.security.db_sg_id
  }
}

output "bucket" {
  value = module.storage.bucket
}

output "ecr_repository_url" {
  value = module.registry.repository_url
}

output "ssm_parameters" {
  description = "Parameter names only, never values"
  value       = module.secrets.parameter_names
}

output "log_groups" {
  value = [module.logging.pods_log_group, module.logging.nodes_log_group]
}

output "db_private_ip" {
  value = module.database.private_ip
}

output "db_public_ip" {
  description = "Must be empty: the DB VM has no public address"
  value       = module.database.public_ip
}

output "k3s_server_id" {
  value = module.cluster.server_id
}

output "k3s_agent_id" {
  value = module.cluster.agent_id
}

output "app_url" {
  value = "http://${module.alb.dns_name}"
}
