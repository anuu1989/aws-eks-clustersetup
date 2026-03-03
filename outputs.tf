output "cluster_id" {
  description = "EKS cluster ID"
  value       = module.eks.cluster_id
}

output "cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "Endpoint for EKS control plane"
  value       = module.eks.cluster_endpoint
}

output "cluster_security_group_id" {
  description = "Security group ID attached to the EKS cluster"
  value       = module.eks.cluster_security_group_id
}

output "cluster_iam_role_arn" {
  description = "IAM role ARN of the EKS cluster"
  value       = module.eks.cluster_iam_role_arn
}

output "cluster_certificate_authority_data" {
  description = "Base64 encoded certificate data required to communicate with the cluster"
  value       = module.eks.cluster_certificate_authority_data
  sensitive   = true
}

output "cluster_oidc_issuer_url" {
  description = "The URL on the EKS cluster OIDC Issuer"
  value       = module.eks.cluster_oidc_issuer_url
}

output "oidc_provider_arn" {
  description = "ARN of the OIDC Provider for EKS"
  value       = module.eks.oidc_provider_arn
}

output "vpc_id" {
  description = "The ID of the VPC"
  value       = module.vpc.vpc_id
}

output "vpc_cidr_block" {
  description = "The CIDR block of the VPC"
  value       = module.vpc.vpc_cidr_block
}

output "private_subnets" {
  description = "List of IDs of private subnets"
  value       = module.vpc.private_subnets
}

output "public_subnets" {
  description = "List of IDs of public subnets"
  value       = module.vpc.public_subnets
}

output "nat_gateway_ids" {
  description = "List of NAT Gateway IDs"
  value       = module.vpc.natgw_ids
}

output "node_security_group_id" {
  description = "Security group ID attached to the EKS nodes"
  value       = module.eks.node_security_group_id
}

output "ebs_csi_driver_role_arn" {
  description = "IAM role ARN for EBS CSI driver"
  value       = var.enable_ebs_csi_driver ? aws_iam_role.ebs_csi_driver[0].arn : null
}

output "cluster_autoscaler_role_arn" {
  description = "IAM role ARN for Cluster Autoscaler"
  value       = var.enable_cluster_autoscaler ? aws_iam_role.cluster_autoscaler[0].arn : null
}

output "sample_operator_role_arn" {
  description = "IAM role ARN for Sample Operator"
  value       = var.enable_sample_operator ? aws_iam_role.sample_operator[0].arn : null
}

output "external_dns_role_arn" {
  description = "IAM role ARN for External DNS"
  value       = var.enable_external_dns ? aws_iam_role.external_dns[0].arn : null
}

output "kms_key_id" {
  description = "KMS key ID for EKS secrets encryption"
  value       = aws_kms_key.eks.key_id
}

output "kms_key_arn" {
  description = "KMS key ARN for EKS secrets encryption"
  value       = aws_kms_key.eks.arn
}

output "configure_kubectl" {
  description = "Configure kubectl: make sure you're logged in with the correct AWS profile and run the following command to update your kubeconfig"
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

output "cilium_status_check" {
  description = "Command to check Cilium status"
  value       = var.enable_cilium ? "kubectl -n kube-system exec -it ds/cilium -- cilium status" : "Cilium not enabled"
}

output "istio_ingress_hostname" {
  description = "Istio ingress gateway hostname"
  value       = var.enable_istio ? "kubectl get svc -n istio-ingress istio-ingress -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'" : "Istio not enabled"
}

output "hubble_ui_port_forward" {
  description = "Command to access Hubble UI"
  value       = var.enable_cilium ? "kubectl port-forward -n kube-system svc/hubble-ui 12000:80" : "Cilium/Hubble not enabled"
}

output "kiali_port_forward" {
  description = "Command to access Kiali dashboard"
  value       = var.enable_istio ? "kubectl port-forward -n istio-system svc/kiali-server 20001:20001" : "Istio/Kiali not enabled"
}

# ArgoCD Outputs
output "argocd_server_url" {
  description = "ArgoCD server URL (LoadBalancer)"
  value       = var.enable_argocd ? "kubectl get svc argocd-server -n argocd -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'" : "ArgoCD not enabled"
}

output "argocd_admin_password" {
  description = "Command to get ArgoCD admin password"
  value       = var.enable_argocd ? "kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d" : "ArgoCD not enabled"
}

output "argocd_access_info" {
  description = "ArgoCD access information"
  value = var.enable_argocd ? {
    namespace        = "argocd"
    username         = "admin"
    get_url_command  = "kubectl get svc argocd-server -n argocd -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'"
    get_password_cmd = "kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
    port_forward     = "kubectl port-forward -n argocd svc/argocd-server 8080:443"
    documentation    = "See docs/ARGOCD-ACCESS.md for detailed setup"
  } : null
}
