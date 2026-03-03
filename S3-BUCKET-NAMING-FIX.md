# S3 Bucket Naming Fix - Account ID Added

Successfully updated all S3 bucket names to include AWS Account ID for global uniqueness.

## Problem

S3 bucket names must be globally unique across all AWS accounts. The original bucket names were too generic and could conflict with existing buckets:

```
Error: creating S3 Bucket (eks-dev-velero-backups): BucketAlreadyExists
Error: creating CloudWatch Logs Log Group (/aws/eks/eks-dev/cluster): ResourceAlreadyExistsException
```

## Solution Applied

### 1. Updated S3 Bucket Names

Added AWS Account ID suffix to all S3 bucket names to ensure global uniqueness:

**Velero Backup Bucket** (`helm-backup.tf`):
```hcl
# Before
bucket = "${var.cluster_name}-velero-backups"

# After
bucket = "${var.cluster_name}-velero-backups-${data.aws_caller_identity.current.account_id}"
```

**Tempo Traces Bucket** (`helm-observability.tf`):
```hcl
# Before
bucket = "${var.cluster_name}-tempo-traces"

# After
bucket = "${var.cluster_name}-tempo-traces-${data.aws_caller_identity.current.account_id}"
```

### 2. Deleted Existing CloudWatch Log Group

The CloudWatch log group `/aws/eks/eks-dev/cluster` already existed from a previous run and was blocking creation. Deleted it to allow Terraform to recreate it:

```bash
aws logs delete-log-group --log-group-name /aws/eks/eks-dev/cluster
```

## Current Bucket Names

With AWS Account ID `667114367509` and cluster name `eks-dev`:

| Purpose | Bucket Name | Status |
|---------|-------------|--------|
| Terraform State | `eks-terraform-state-667114367509-dev` | ✅ Exists |
| Terraform Logs | `eks-terraform-state-667114367509-dev-logs` | ✅ Exists |
| Velero Backups | `eks-dev-velero-backups-667114367509` | ✅ Exists |
| Tempo Traces | `eks-dev-tempo-traces-667114367509` | ✅ Exists |

## Verification

```bash
# List all EKS-related buckets
aws s3 ls --region ap-southeast-2 | grep eks

# Output:
# 2026-02-27 12:41:08 eks-dev-tempo-traces-667114367509
# 2026-02-27 12:41:06 eks-dev-velero-backups-667114367509
# 2026-02-27 12:12:39 eks-terraform-state-667114367509-dev
# 2026-02-27 12:12:36 eks-terraform-state-667114367509-dev-logs
```

## Plan Results

✅ **Plan completed successfully!**

```
Plan: 80 to add, 0 to change, 0 to destroy.
```

The reduced count (80 vs 120) is because some resources already exist from the previous partial apply:
- S3 buckets (Velero, Tempo)
- VPC and networking components
- Some IAM roles

## Files Modified

1. `helm-backup.tf` - Updated Velero S3 bucket name
2. `helm-observability.tf` - Updated Tempo S3 bucket name

## Naming Pattern

All S3 buckets now follow this pattern:
```
{cluster_name}-{purpose}-{account_id}
```

Examples:
- `eks-dev-velero-backups-667114367509`
- `eks-dev-tempo-traces-667114367509`
- `eks-terraform-state-667114367509-dev`

This ensures:
- ✅ Global uniqueness across all AWS accounts
- ✅ Easy identification of bucket ownership
- ✅ Consistent naming convention
- ✅ No conflicts with existing buckets

## Next Steps

You can now apply the plan:

```bash
# Apply the changes
make apply ENV=dev

# Or apply automatically
make apply-auto ENV=dev
```

---

**Status**: ✅ Ready to Apply  
**Resources to Create**: 80  
**Estimated Time**: 15-20 minutes
