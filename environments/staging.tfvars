# Staging Environment Configuration

region          = "ap-southeast-2"
environment     = "staging"
cluster_name    = "eks-staging-cluster"
cluster_version = "1.28"

# VPC Configuration
vpc_cidr        = "10.0.0.0/16"
private_subnets = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
public_subnets  = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]

# Use NAT gateway per AZ for staging
single_nat_gateway = false

# EKS Configuration
cluster_endpoint_private_access      = true
cluster_endpoint_public_access       = true
cluster_endpoint_public_access_cidrs = ["0.0.0.0/0"] # Restrict this to your office/VPN IPs

# Node Groups
node_groups = {
  general = {
    desired_size   = 3
    min_size       = 2
    max_size       = 8
    instance_types = ["t3.large"]
    capacity_type  = "ON_DEMAND"
    disk_size      = 100
    labels = {
      role        = "general"
      environment = "staging"
    }
  }
  spot = {
    desired_size   = 1
    min_size       = 0
    max_size       = 5
    instance_types = ["t3.large", "t3a.large"]
    capacity_type  = "SPOT"
    disk_size      = 100
    labels = {
      role        = "spot"
      environment = "staging"
    }
  }
}

# Feature Flags
enable_cilium            = true
enable_istio             = true
enable_opa_gatekeeper    = true
enable_ebs_csi_driver    = true
enable_cluster_autoscaler = true
enable_sample_operator   = true
enable_cloudwatch_logs   = true

# Versions
cilium_version         = "1.14.5"
istio_version          = "1.20.2"
opa_gatekeeper_version = "3.15.0"

# Tags
tags = {
  Owner       = "Platform Team"
  CostCenter  = "Engineering"
  Project     = "EKS Infrastructure"
  Environment = "Staging"
}
