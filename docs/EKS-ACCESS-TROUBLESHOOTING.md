# EKS Cluster Access Troubleshooting Guide

Complete guide for resolving EKS cluster authentication and access issues.

## Common Error

```
Error: Kubernetes cluster unreachable: the server has asked for the client to provide credentials

error: You must be logged in to the server (the server has asked for the client to provide credentials)
```

## Root Cause

Starting with EKS 1.23+, AWS introduced a new authentication method called **EKS Access Entries** which replaces the traditional aws-auth ConfigMap. When using EKS module v20+, the cluster uses this new authentication method by default.

## Understanding EKS Authentication

### Traditional Method (Pre-1.23)
- Used `aws-auth` ConfigMap in `kube-system` namespace
- Manually managed IAM role mappings
- Required ConfigMap updates for new users

### New Method (1.23+)
- Uses **EKS Access Entries** API
- Managed through AWS API (not ConfigMap)
- More secure and easier to manage
- Supports fine-grained permissions

## Solution Steps

### Step 1: Update Kubeconfig

First, ensure your kubeconfig is properly configured:

```bash
# Update kubeconfig for the cluster
aws eks update-kubeconfig --region ap-southeast-2 --name eks-dev

# Verify the context was added
kubectl config get-contexts

# Test connection (will fail if access not configured)
kubectl get nodes
```

### Step 2: Check Your AWS Identity

Identify your current AWS identity:

```bash
# Get your current AWS identity
aws sts get-caller-identity

# Example output:
# {
#     "UserId": "AROAZWUY5NIKVK7RF44ZS:vaidhyaa",
#     "Account": "667114367509",
#     "Arn": "arn:aws:sts::667114367509:assumed-role/AWSReservedSSO_AdministratorAccess_121b452496cfb0ab/vaidhyaa"
# }
```

**Important**: Note the role ARN from the output. For SSO users, the role ARN format is:
```
arn:aws:iam::{ACCOUNT_ID}:role/aws-reserved/sso.amazonaws.com/{REGION}/{ROLE_NAME}
```

### Step 3: List Existing Access Entries

Check what access entries already exist:

```bash
# List all access entries for the cluster
aws eks list-access-entries \
  --cluster-name eks-dev \
  --region ap-southeast-2

# Example output:
# {
#     "accessEntries": [
#         "arn:aws:iam::667114367509:role/aws-reserved/sso.amazonaws.com/ap-southeast-2/AWSReservedSSO_AdministratorAccess_121b452496cfb0ab",
#         "arn:aws:iam::667114367509:role/aws-service-role/eks.amazonaws.com/AWSServiceRoleForAmazonEKS",
#         "arn:aws:iam::667114367509:role/eks-dev-general-eks-node-group-20260227011820909300000015"
#     ]
# }
```

### Step 4: Associate Admin Policy

If your role exists in the access entries but you still can't access, you need to associate the admin policy:

```bash
# Associate the cluster admin policy with your role
aws eks associate-access-policy \
  --cluster-name eks-dev \
  --principal-arn "arn:aws:iam::667114367509:role/aws-reserved/sso.amazonaws.com/ap-southeast-2/AWSReservedSSO_AdministratorAccess_121b452496cfb0ab" \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy \
  --access-scope type=cluster \
  --region ap-southeast-2
```

**Replace the principal-arn with your actual role ARN from Step 2.**

### Step 5: Verify Access

Test that you can now access the cluster:

```bash
# Get nodes
kubectl get nodes

# Get all namespaces
kubectl get namespaces

# Get pods across all namespaces
kubectl get pods -A
```

## Available EKS Access Policies

AWS provides several predefined access policies:

| Policy ARN | Description | Permissions |
|------------|-------------|-------------|
| `arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy` | Full admin access | All Kubernetes resources |
| `arn:aws:eks::aws:cluster-access-policy/AmazonEKSAdminPolicy` | Admin access (no cluster-wide) | Most resources, namespace-scoped |
| `arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy` | Edit access | Create/update/delete resources |
| `arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy` | Read-only access | View resources only |

## Terraform Configuration

### Enable Cluster Creator Admin Permissions

In your `eks.tf`, ensure this is set:

```hcl
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"

  cluster_name    = var.cluster_name
  cluster_version = var.cluster_version

  # ... other configuration ...

  # Enable access entry for the cluster creator
  enable_cluster_creator_admin_permissions = true

  tags = var.tags
}
```

This automatically creates an access entry for the IAM principal that creates the cluster.

## Adding Additional Users/Roles

### Add a New User with Admin Access

```bash
# Create access entry
aws eks create-access-entry \
  --cluster-name eks-dev \
  --principal-arn arn:aws:iam::667114367509:user/john.doe \
  --type STANDARD \
  --region ap-southeast-2

# Associate admin policy
aws eks associate-access-policy \
  --cluster-name eks-dev \
  --principal-arn arn:aws:iam::667114367509:user/john.doe \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy \
  --access-scope type=cluster \
  --region ap-southeast-2
```

### Add a Role with View-Only Access

```bash
# Create access entry
aws eks create-access-entry \
  --cluster-name eks-dev \
  --principal-arn arn:aws:iam::667114367509:role/developers \
  --type STANDARD \
  --region ap-southeast-2

# Associate view policy
aws eks associate-access-policy \
  --cluster-name eks-dev \
  --principal-arn arn:aws:iam::667114367509:role/developers \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy \
  --access-scope type=cluster \
  --region ap-southeast-2
```

### Add Namespace-Scoped Access

```bash
# Associate policy with namespace scope
aws eks associate-access-policy \
  --cluster-name eks-dev \
  --principal-arn arn:aws:iam::667114367509:role/app-team \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy \
  --access-scope type=namespace,namespaces=app-namespace \
  --region ap-southeast-2
```

## Managing Access Entries

### List All Access Entries

```bash
aws eks list-access-entries \
  --cluster-name eks-dev \
  --region ap-southeast-2
```

### Describe Specific Access Entry

```bash
aws eks describe-access-entry \
  --cluster-name eks-dev \
  --principal-arn "arn:aws:iam::667114367509:role/aws-reserved/sso.amazonaws.com/ap-southeast-2/AWSReservedSSO_AdministratorAccess_121b452496cfb0ab" \
  --region ap-southeast-2
```

### List Associated Policies

```bash
aws eks list-associated-access-policies \
  --cluster-name eks-dev \
  --principal-arn "arn:aws:iam::667114367509:role/aws-reserved/sso.amazonaws.com/ap-southeast-2/AWSReservedSSO_AdministratorAccess_121b452496cfb0ab" \
  --region ap-southeast-2
```

### Remove Access

```bash
# Disassociate policy first
aws eks disassociate-access-policy \
  --cluster-name eks-dev \
  --principal-arn arn:aws:iam::667114367509:user/john.doe \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy \
  --region ap-southeast-2

# Then delete access entry
aws eks delete-access-entry \
  --cluster-name eks-dev \
  --principal-arn arn:aws:iam::667114367509:user/john.doe \
  --region ap-southeast-2
```

## Troubleshooting Specific Issues

### Issue 1: "The server has asked for the client to provide credentials"

**Cause**: No access entry or policy associated with your IAM principal.

**Solution**:
```bash
# Check if your role has an access entry
aws eks list-access-entries --cluster-name eks-dev --region ap-southeast-2

# If not listed, create one
aws eks create-access-entry \
  --cluster-name eks-dev \
  --principal-arn <YOUR_ROLE_ARN> \
  --type STANDARD \
  --region ap-southeast-2

# Associate admin policy
aws eks associate-access-policy \
  --cluster-name eks-dev \
  --principal-arn <YOUR_ROLE_ARN> \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy \
  --access-scope type=cluster \
  --region ap-southeast-2
```

### Issue 2: "Forbidden: User cannot list resource"

**Cause**: Access entry exists but insufficient permissions.

**Solution**:
```bash
# Check current policies
aws eks list-associated-access-policies \
  --cluster-name eks-dev \
  --principal-arn <YOUR_ROLE_ARN> \
  --region ap-southeast-2

# Associate a higher-level policy
aws eks associate-access-policy \
  --cluster-name eks-dev \
  --principal-arn <YOUR_ROLE_ARN> \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy \
  --access-scope type=cluster \
  --region ap-southeast-2
```

### Issue 3: "InvalidParameterException: The principalArn parameter format is not valid"

**Cause**: Using assumed role ARN instead of role ARN.

**Solution**:
```bash
# Wrong (assumed role ARN):
arn:aws:sts::667114367509:assumed-role/AWSReservedSSO_AdministratorAccess_121b452496cfb0ab/vaidhyaa

# Correct (role ARN):
arn:aws:iam::667114367509:role/aws-reserved/sso.amazonaws.com/ap-southeast-2/AWSReservedSSO_AdministratorAccess_121b452496cfb0ab
```

### Issue 4: Terraform Helm Releases Failing

**Cause**: Cluster created but Terraform can't authenticate to install Helm charts.

**Solution**:
1. Update kubeconfig: `aws eks update-kubeconfig --region ap-southeast-2 --name eks-dev`
2. Verify access: `kubectl get nodes`
3. If access fails, follow Steps 1-5 above
4. Re-run Terraform apply: `make apply ENV=dev`

## Quick Reference Commands

```bash
# Update kubeconfig
aws eks update-kubeconfig --region ap-southeast-2 --name eks-dev

# Get your identity
aws sts get-caller-identity

# List access entries
aws eks list-access-entries --cluster-name eks-dev --region ap-southeast-2

# Add admin access for your role
aws eks associate-access-policy \
  --cluster-name eks-dev \
  --principal-arn <YOUR_ROLE_ARN> \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy \
  --access-scope type=cluster \
  --region ap-southeast-2

# Test access
kubectl get nodes
```

## Best Practices

1. **Use Access Entries over aws-auth ConfigMap**: For EKS 1.23+, always use access entries
2. **Principle of Least Privilege**: Grant minimum required permissions
3. **Use Namespace Scoping**: Limit access to specific namespaces when possible
4. **Automate with Terraform**: Use the EKS module's built-in access entry support
5. **Document Access**: Keep track of who has access and why
6. **Regular Audits**: Periodically review access entries and remove unused ones
7. **Use IAM Roles**: Prefer IAM roles over IAM users for better security

## Migration from aws-auth ConfigMap

If you have an existing cluster using aws-auth ConfigMap:

1. **List current aws-auth mappings**:
   ```bash
   kubectl get configmap aws-auth -n kube-system -o yaml
   ```

2. **Create equivalent access entries**:
   ```bash
   # For each role/user in aws-auth, create an access entry
   aws eks create-access-entry \
     --cluster-name eks-dev \
     --principal-arn <ARN> \
     --type STANDARD \
     --region ap-southeast-2
   ```

3. **Associate appropriate policies**:
   ```bash
   aws eks associate-access-policy \
     --cluster-name eks-dev \
     --principal-arn <ARN> \
     --policy-arn <POLICY_ARN> \
     --access-scope type=cluster \
     --region ap-southeast-2
   ```

4. **Test access** before removing aws-auth ConfigMap

5. **Remove aws-auth ConfigMap** (optional, but recommended):
   ```bash
   kubectl delete configmap aws-auth -n kube-system
   ```

## Additional Resources

- [EKS Access Entries Documentation](https://docs.aws.amazon.com/eks/latest/userguide/access-entries.html)
- [EKS Access Policies](https://docs.aws.amazon.com/eks/latest/userguide/access-policies.html)
- [Terraform EKS Module v20 Documentation](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws/latest)

---

**Cluster**: eks-dev  
**Region**: ap-southeast-2  
**Account**: 667114367509  
**Authentication Method**: EKS Access Entries (v1.23+)
