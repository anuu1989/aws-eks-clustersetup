# Main Terraform configuration file
# This file orchestrates all the modules and resources

locals {
  common_tags = merge(
    var.tags,
    {
      Terraform   = "true"
      Environment = var.environment
      Cluster     = var.cluster_name
    }
  )
}

# Data sources
data "aws_caller_identity" "current" {}

data "aws_eks_cluster" "cluster" {
  name = module.eks.cluster_name

  depends_on = [module.eks]
}

data "aws_eks_cluster_auth" "cluster" {
  name = module.eks.cluster_name

  depends_on = [module.eks]
}
