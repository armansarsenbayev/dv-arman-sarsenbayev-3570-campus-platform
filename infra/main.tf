# Root module: wires the platform together.
#   network   VPC 10.221.0.0/16, public / app / db subnets, NAT, S3 endpoint, DB NACL
#   security  security groups: internet -> alb -> nodes -> db
#   storage   S3 bucket (attachments, backups with 30 day lifecycle, ops scripts, manifests)
#   registry  ECR repository (immutable tags)
#   secrets   SSM SecureString placeholders (values set by ops/set-secrets.sh)
#   logging   CloudWatch log groups (30 days) + saved request_id query
#   alb       public ALB -> Traefik NodePort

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

module "alb" {
  source            = "./modules/alb"
  prefix            = var.prefix
  vpc_id            = module.network.vpc_id
  public_subnet_ids = module.network.public_subnet_ids
  security_group_id = module.security.alb_sg_id
  node_port         = var.node_port
}
