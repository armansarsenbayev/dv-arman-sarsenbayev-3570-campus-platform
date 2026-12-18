# Root module: wires the platform together.
#   network   VPC 10.221.0.0/16, public / app / db subnets, NAT, S3 endpoint, DB NACL
#   security  security groups: internet -> alb -> nodes -> db
#   storage   S3 bucket (attachments, backups with 30 day lifecycle, ops scripts, manifests)
#   registry  ECR repository (immutable tags)
#   secrets   SSM SecureString placeholders (values set by ops/set-secrets.sh)
#   logging   CloudWatch log groups (30 days) + saved request_id query
#   alb       public ALB -> Traefik NodePort
#   database  PostgreSQL VM in the private db subnet (10.221.20.10)
#   cluster   k3s server (10.221.10.10) + agent in the private app subnets, ALB targets

module "network" {
  source   = "./modules/network"
  prefix   = var.prefix
  vpc_cidr = var.vpc_cidr
  azs      = var.azs
}

module "security" {
  source    = "./modules/security"
  prefix    = var.prefix
  vpc_id    = module.network.vpc_id
  node_port = var.node_port
}

module "storage" {
  source                = "./modules/storage"
  prefix                = var.prefix
  region                = var.region
  backup_retention_days = var.backup_retention_days
}

module "registry" {
  source = "./modules/registry"
  prefix = var.prefix
}

module "secrets" {
  source = "./modules/secrets"
  prefix = var.prefix
}

module "logging" {
  source         = "./modules/logging"
  prefix         = var.prefix
  retention_days = var.log_retention_days
}

module "database" {
  source                  = "./modules/database"
  prefix                  = var.prefix
  region                  = var.region
  subnet                  = { id = module.network.subnets["db-a"].id, cidr = module.network.subnets["db-a"].cidr }
  app_cidrs               = [module.network.subnets["app-a"].cidr, module.network.subnets["app-b"].cidr]
  security_group_id       = module.security.db_sg_id
  bucket                  = module.storage.bucket
  password_min_length     = var.password_min_length
  password_require_symbol = var.password_require_symbol
  backup_cron_utc         = var.backup_cron_utc

  # scripts and SQL must be in S3 before the VM boots; on destroy the VM goes
  # before the log groups and the bucket (lesson 13)
  depends_on = [module.storage, module.secrets, module.logging, module.network]
}

module "cluster" {
  source             = "./modules/cluster"
  prefix             = var.prefix
  region             = var.region
  subnets            = { for k in ["app-a", "app-b"] : k => { id = module.network.subnets[k].id, cidr = module.network.subnets[k].cidr } }
  security_group_id  = module.security.nodes_sg_id
  bucket             = module.storage.bucket
  ecr_repository_url = module.registry.repository_url
  ecr_registry       = split("/", module.registry.repository_url)[0]
  target_group_arn   = module.alb.target_group_arn
  node_port          = var.node_port

  depends_on = [module.storage, module.secrets, module.logging, module.network]
}

module "alb" {
  source            = "./modules/alb"
  prefix            = var.prefix
  vpc_id            = module.network.vpc_id
  public_subnet_ids = module.network.public_subnet_ids
  security_group_id = module.security.alb_sg_id
  node_port         = var.node_port
}
