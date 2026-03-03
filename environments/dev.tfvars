# Development Environment Configuration

region          = "ap-southeast-2"
environment     = "dev"
cluster_name    = "eks-dev"
cluster_version = "1.31"

# VPC Configuration
vpc_cidr        = "10.0.0.0/16"
private_subnets = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
public_subnets  = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]

# Use single NAT gateway for cost savings in dev
single_nat_gateway = true

# EKS Configuration
cluster_endpoint_private_access      = true
cluster_endpoint_public_access       = true
cluster_endpoint_public_access_cidrs = ["0.0.0.0/0"] # Restrict this in production

# Node Groups
node_groups = {
  general = {
    desired_size   = 4
    min_size       = 1
    max_size       = 5
    instance_types = ["t3.large"]
    capacity_type  = "ON_DEMAND"
    disk_size      = 100
    labels = {
      role        = "general"
      environment = "dev"
    }
  }
}

# Feature Flags
enable_cilium            = true
enable_istio             = false
enable_opa_gatekeeper    = true
enable_ebs_csi_driver    = true
enable_cluster_autoscaler = false
enable_sample_operator   = false
enable_cloudwatch_logs   = true
enable_argocd            = true
enable_prometheus_stack  = false
enable_loki_stack        = false
enable_velero            = false
enable_kubecost          = false
enable_falco             = false
enable_trivy_operator    = false
enable_karpenter         = false
enable_keda              = false
enable_tempo             = false
enable_fluent_bit        = false
enable_external_secrets  = false
enable_sealed_secrets    = false

# Versions
cilium_version         = "1.19.1"
istio_version          = "1.28.3"
opa_gatekeeper_version = "3.21.0"

# Tags
tags = {
  Owner       = "DevOps Team"
  CostCenter  = "Engineering"
  Project     = "EKS Infrastructure"
  Environment = "Development"
}
