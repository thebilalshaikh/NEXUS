terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
}
variable "region" {
  type    = string
  default = "eu-west-1"
}
variable "kubernetes_version" { type = string }
variable "admin_cidr" {
  type = string
  validation {
    condition     = can(cidrnetmask(var.admin_cidr)) && endswith(var.admin_cidr, "/32")
    error_message = "Supply your public IPv4 address with /32."
  }
}
variable "github_repository" { type = string }
variable "github_oidc_provider_arn" {
  type        = string
  description = "Existing IAM OIDC provider for token.actions.githubusercontent.com with audience sts.amazonaws.com."
}
provider "aws" {
  region = var.region
  default_tags { tags = { Project = "NEXUS" } }
}
data "aws_availability_zones" "available" { state = "available" }
module "vpc" {
  source               = "terraform-aws-modules/vpc/aws"
  version              = "~> 6.0"
  name                 = "nexus"
  cidr                 = "10.62.0.0/16"
  azs                  = slice(data.aws_availability_zones.available.names, 0, 2)
  private_subnets      = ["10.62.10.0/24", "10.62.11.0/24"]
  public_subnets       = ["10.62.1.0/24", "10.62.2.0/24"]
  enable_nat_gateway   = true
  single_nat_gateway   = true
  enable_dns_hostnames = true
  private_subnet_tags  = { "kubernetes.io/role/internal-elb" = "1" }
  public_subnet_tags   = { "kubernetes.io/role/elb" = "1" }
}
module "eks" {
  source                                   = "terraform-aws-modules/eks/aws"
  version                                  = "~> 21.0"
  name                                     = "nexus"
  kubernetes_version                       = var.kubernetes_version
  endpoint_public_access                   = true
  endpoint_private_access                  = true
  endpoint_public_access_cidrs             = [var.admin_cidr]
  enable_cluster_creator_admin_permissions = true
  vpc_id                                   = module.vpc.vpc_id
  subnet_ids                               = module.vpc.private_subnets
  compute_config = {
    enabled    = true
    node_pools = ["general-purpose", "system"]
  }
}
resource "aws_ecr_repository" "app" {
  for_each             = toset(["inventory", "order", "frontend"])
  name                 = "nexus/${each.key}"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true
  image_scanning_configuration { scan_on_push = true }
}
resource "aws_iam_role" "ci" {
  name = "nexus-github-publisher"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow", Action = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = var.github_oidc_provider_arn }
      Condition = { StringEquals = {
        "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        "token.actions.githubusercontent.com:sub" = "repo:${var.github_repository}:ref:refs/heads/main"
      } }
    }]
  })
}
resource "aws_iam_role_policy" "publish" {
  role = aws_iam_role.ci.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = "ecr:GetAuthorizationToken", Resource = "*" },
      { Effect = "Allow", Resource = [for repo in aws_ecr_repository.app : repo.arn], Action = [
        "ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload", "ecr:UploadLayerPart",
        "ecr:CompleteLayerUpload", "ecr:PutImage", "ecr:BatchGetImage", "ecr:DescribeImages"
      ] }
    ]
  })
}
output "ci_role_arn" { value = aws_iam_role.ci.arn }
