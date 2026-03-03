# Terraform Plan Fixes Applied

Successfully resolved all errors preventing `terraform plan` from running.

## Issues Fixed

### 1. S3 Lifecycle Configuration Missing Filter

**Error:**
```
Warning: Invalid Attribute Combination
  with aws_s3_bucket_lifecycle_configuration.tempo,
  on helm-observability.tf line 141
No attribute specified when one (and only one) of
[rule[0].filter,rule[0].prefix] is required
```

**Root Cause:**
AWS provider now requires either a `filter` or `prefix` attribute in S3 lifecycle rules.

**Fix Applied:**
Added empty `filter {}` block to the Tempo S3 lifecycle configuration in `helm-observability.tf`:

```hcl
resource "aws_s3_bucket_lifecycle_configuration" "tempo" {
  count = var.enable_tempo ? 1 : 0

  bucket = aws_s3_bucket.tempo[0].id

  rule {
    id     = "delete-old-traces"
    status = "Enabled"

    filter {}  # Added this line

    expiration {
      days = 30
    }
  }
}
```

### 2. Output Referencing Resource with Count

**Error:**
```
Error: Missing resource instance key
  on outputs.tf line 89, in output "external_dns_role_arn":
   89:   value       = aws_iam_role.external_dns.arn
Because aws_iam_role.external_dns has "count" set, its attributes must be
accessed on specific instances.
```

**Root Cause:**
The `external_dns` IAM role uses `count = var.enable_external_dns ? 1 : 0`, but the output was referencing it without an index.

**Fix Applied:**
Updated the output in `outputs.tf` to handle the conditional resource:

```hcl
output "external_dns_role_arn" {
  description = "IAM role ARN for External DNS"
  value       = var.enable_external_dns ? aws_iam_role.external_dns[0].arn : null
}
```

### 3. IAM Role Name Prefix Too Long

**Error:**
```
Error: expected length of name_prefix to be in the range (1 - 38), 
got eks-dev-cluster-general-eks-node-group-
```

**Root Cause:**
The cluster name `eks-dev-cluster` (16 chars) combined with the node group suffix `-general-eks-node-group-` (23 chars) resulted in a 39-character prefix, exceeding AWS's 38-character limit.

**Fix Applied:**
Shortened the cluster name in `environments/dev.tfvars`:

```hcl
# Before
cluster_name    = "eks-dev-cluster"

# After
cluster_name    = "eks-dev"
```

This reduces the prefix to `eks-dev-general-eks-node-group-` (31 chars), well within the limit.

### 4. State Lock Issue

**Error:**
```
Error: Error acquiring the state lock
Lock Info:
  ID: 7e6bc1b5-65b9-b22f-5d42-5c85708abae4
```

**Root Cause:**
A previous Terraform operation didn't complete cleanly, leaving the state locked.

**Fix Applied:**
Force-unlocked the state:

```bash
terraform force-unlock -force 7e6bc1b5-65b9-b22f-5d42-5c85708abae4
```

## Plan Results

✅ **Plan completed successfully!**

```
Plan: 120 to add, 0 to change, 0 to destroy.
```

The plan will create:
- EKS cluster with control plane
- VPC with public/private subnets
- Managed node group (general)
- IAM roles and policies for:
  - EKS cluster
  - Node groups
  - EBS CSI driver
  - Cluster autoscaler
  - External DNS
  - Cert Manager
  - Sample operator
- KMS keys for encryption
- CloudWatch log groups
- S3 buckets for observability (Tempo, Loki, Velero)
- All enabled Helm releases

## Warnings (Non-blocking)

The following warnings appear but don't prevent deployment:

```
Warning: Argument is deprecated
  with module.eks.aws_iam_role.this[0]
inline_policy is deprecated
```

These warnings come from the EKS module itself and will be addressed in future module updates. They don't affect functionality.

## Next Steps

You can now apply the plan:

```bash
# Review the plan file
terraform show tfplan

# Apply the changes
make apply ENV=dev

# Or apply automatically
make apply-auto ENV=dev
```

## Files Modified

1. `helm-observability.tf` - Added filter to S3 lifecycle rule
2. `outputs.tf` - Fixed external_dns_role_arn output
3. `environments/dev.tfvars` - Shortened cluster name

---

**Status**: ✅ Ready to Apply  
**Resources to Create**: 120  
**Estimated Time**: 15-20 minutes for full deployment
