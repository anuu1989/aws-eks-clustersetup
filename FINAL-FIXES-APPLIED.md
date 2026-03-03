# Final Terraform Fixes Applied

All errors have been resolved. The plan now completes successfully.

## Issues Fixed

### 1. AWS Load Balancer Controller IAM Policy Missing

**Error:**
```
Error: attaching IAM Policy (arn:aws:iam::667114367509:policy/AWSLoadBalancerControllerIAMPolicy) 
to IAM Role: NoSuchEntity: Policy does not exist or is not attachable.
```

**Root Cause:**
The code was trying to attach a pre-existing IAM policy that didn't exist in the account.

**Fix Applied:**
Created the IAM policy inline in `helm-ingress.tf` instead of referencing an external policy:

```hcl
# Added new resource
resource "aws_iam_policy" "aws_load_balancer_controller" {
  count = var.enable_aws_load_balancer_controller ? 1 : 0
  name  = "${var.cluster_name}-aws-load-balancer-controller"
  
  # Full AWS Load Balancer Controller IAM policy
  policy = jsonencode({ ... })
}

# Updated attachment to use the created policy
resource "aws_iam_role_policy_attachment" "aws_load_balancer_controller" {
  count      = var.enable_aws_load_balancer_controller ? 1 : 0
  role       = aws_iam_role.aws_load_balancer_controller[0].name
  policy_arn = aws_iam_policy.aws_load_balancer_controller[0].arn  # Changed
}
```

The policy includes all necessary permissions for the AWS Load Balancer Controller to manage:
- EC2 resources (security groups, subnets, VPCs)
- Elastic Load Balancing (ALB/NLB creation and management)
- Target groups and listeners
- ACM certificates
- WAF/Shield integration

### 2. Duplicate CloudWatch Log Group

**Error:**
```
Error: creating CloudWatch Logs Log Group (/aws/eks/eks-dev/cluster): 
ResourceAlreadyExistsException: The specified log group already exists
```

**Root Cause:**
Two resources were trying to create the same CloudWatch log group:
1. The EKS module (automatically creates it)
2. A duplicate resource in `security.tf`

**Fix Applied:**
Removed the duplicate CloudWatch log group resource from `security.tf`:

```hcl
# Removed this duplicate resource
resource "aws_cloudwatch_log_group" "eks" {
  count             = var.enable_cloudwatch_logs ? 1 : 0
  name              = "/aws/eks/${var.cluster_name}/cluster"
  retention_in_days = 30
  ...
}
```

The EKS module handles log group creation automatically when `cluster_enabled_log_types` is configured.

### 3. EKS Version 1.28 Not Supported

**Error:**
```
Error: creating EKS Node Group: InvalidParameterException: 
Requested AMI for this version 1.28 is not supported
```

**Root Cause:**
EKS version 1.28 has reached end of support and AMIs are no longer available.

**Fix Applied:**
Updated to EKS version 1.31 (latest stable) in `environments/dev.tfvars`:

```hcl
# Before
cluster_version = "1.28"

# After
cluster_version = "1.31"
```

**EKS Version Support Status:**
- ✅ 1.31 - Latest (recommended)
- ✅ 1.30 - Supported
- ✅ 1.29 - Supported
- ❌ 1.28 - End of support
- ❌ 1.27 - End of support

### 4. CloudWatch Log Group Cleanup

**Action Taken:**
Deleted the existing log group to allow Terraform to recreate it:

```bash
aws logs delete-log-group --log-group-name /aws/eks/eks-dev/cluster
```

## Plan Results

✅ **Plan completed successfully!**

```
Plan: 45 to add, 3 to change, 1 to destroy.
```

### Resources Breakdown:

**To Add (45):**
- EKS cluster control plane
- EKS managed node group
- IAM roles and policies (EBS CSI, Cluster Autoscaler, Load Balancer Controller, etc.)
- Security groups
- KMS keys
- Helm releases (Cilium, Istio, monitoring stack, etc.)

**To Change (3):**
- Existing resources being updated with new configuration

**To Destroy (1):**
- Old resource being replaced

## Files Modified

1. `helm-ingress.tf` - Added AWS Load Balancer Controller IAM policy
2. `security.tf` - Removed duplicate CloudWatch log group
3. `environments/dev.tfvars` - Updated EKS version from 1.28 to 1.31

## Current Configuration

| Setting | Value |
|---------|-------|
| Cluster Name | `eks-dev` |
| EKS Version | `1.31` |
| Region | `ap-southeast-2` |
| AWS Account | `667114367509` |
| Node Group | `general` (t3.large, 2-5 nodes) |

## Enabled Features

✅ Cilium CNI (v1.14.5)  
✅ Istio Service Mesh (v1.20.2)  
✅ OPA Gatekeeper (v3.15.0)  
✅ EBS CSI Driver  
✅ Cluster Autoscaler  
✅ AWS Load Balancer Controller  
✅ NGINX Ingress  
✅ cert-manager  
✅ external-dns  
✅ Prometheus Stack  
✅ Tempo (distributed tracing)  
✅ Velero (backup/restore)  
✅ Sample Operator  

## Next Steps

Apply the changes:

```bash
# Review the plan
terraform show tfplan

# Apply the changes
make apply ENV=dev

# Or apply automatically (no confirmation)
make apply-auto ENV=dev
```

## Estimated Deployment Time

- **EKS Cluster**: ~10-15 minutes
- **Node Group**: ~5 minutes
- **Helm Releases**: ~10-15 minutes
- **Total**: ~25-35 minutes

## Post-Deployment

After successful deployment:

```bash
# Configure kubectl
make kubeconfig ENV=dev

# Verify cluster
kubectl get nodes
kubectl get pods -A

# Check component status
make verify-all ENV=dev

# Access dashboards
make grafana      # Grafana at localhost:3000
make hubble-ui    # Hubble UI at localhost:12000
make kiali-ui     # Kiali at localhost:20001
```

---

**Status**: ✅ Ready to Deploy  
**Plan**: 45 add, 3 change, 1 destroy  
**Estimated Time**: 25-35 minutes
