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

output "app_url" {
  value = "http://${module.alb.dns_name}"
}
