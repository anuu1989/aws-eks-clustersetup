# Backend Setup - Quick Reference

Quick guide to set up Terraform S3 backend with unique bucket names.

## Problem

S3 bucket names must be globally unique. The default bucket names like `eks-terraform-state-dev` are likely already taken by other AWS accounts.

## Solution

Use your AWS Account ID in the bucket name to ensure uniqueness:
```
eks-terraform-state-{YOUR-ACCOUNT-ID}-{ENVIRONMENT}
```

## Quick Setup (3 Steps)

### Step 1: Update Backend Config Files

**Automatic (Recommended):**
```bash
./scripts/update-backend-config.sh
```

**Manual:**
```bash
# Get your AWS Account ID
aws sts get-caller-identity --query Account --output text

# Replace YOUR-AWS-ACCOUNT-ID in these files:
# - backend-config/dev.hcl
# - backend-config/staging.hcl
# - backend-config/prod.hcl
```

### Step 2: Create Backend Infrastructure

```bash
# For development environment
./scripts/setup-backend-s3-native.sh dev ap-southeast-2

# For staging environment
./scripts/setup-backend-s3-native.sh staging ap-southeast-2

# For production environment
./scripts/setup-backend-s3-native.sh prod ap-southeast-2
```

This creates:
- S3 bucket with unique name
- KMS key for encryption
- Bucket versioning
- Lifecycle policies
- Security policies

### Step 3: Initialize Terraform

```bash
# Initialize with backend
terraform init -backend-config=backend-config/dev.hcl

# Or if migrating existing state
terraform init -migrate-state -backend-config=backend-config/dev.hcl
```

## What Gets Created

For environment `dev` with account ID `123456789012`:

```
S3 Bucket:
  Name: eks-terraform-state-123456789012-dev
  Region: ap-southeast-2
  Encryption: KMS
  Versioning: Enabled
  Locking: S3 Native (Terraform 1.9+)

KMS Key:
  Alias: alias/terraform-state-key-dev
  Rotation: Enabled

Logging Bucket:
  Name: eks-terraform-state-123456789012-dev-logs
```

## Verification

```bash
# Check if bucket exists
aws s3 ls | grep eks-terraform-state

# Check bucket configuration
aws s3api get-bucket-versioning --bucket eks-terraform-state-123456789012-dev

# Check KMS key
aws kms list-aliases | grep terraform-state-key
```

## Cost

**With S3 Native Locking (Terraform 1.9+):**
- S3 storage: ~$0.023/GB/month
- S3 requests: ~$0.005/1000 requests
- KMS: ~$1/month per key
- **No DynamoDB charges!**

**Estimated monthly cost:** $1-2 for typical usage

## Troubleshooting

### Error: Bucket already exists

**Cause:** Bucket name is not unique

**Solution:** Run `./scripts/update-backend-config.sh` to use your account ID

### Error: Access Denied

**Cause:** AWS credentials not configured

**Solution:**
```bash
aws configure
# Enter your AWS Access Key ID and Secret Access Key
```

### Error: KMS key not found

**Cause:** KMS key alias doesn't exist

**Solution:** Run the setup script again:
```bash
./scripts/setup-backend-s3-native.sh dev ap-southeast-2
```

### Error: State lock timeout

**Cause:** Another process is using the state

**Solution:**
```bash
# Wait for other process to finish, or force unlock (use with caution)
terraform force-unlock <lock-id>
```

## Multiple Environments

You can have separate backends for each environment:

```bash
# Development
./scripts/update-backend-config.sh
./scripts/setup-backend-s3-native.sh dev ap-southeast-2
terraform init -backend-config=backend-config/dev.hcl

# Staging
./scripts/setup-backend-s3-native.sh staging ap-southeast-2
terraform init -backend-config=backend-config/staging.hcl

# Production
./scripts/setup-backend-s3-native.sh prod ap-southeast-2
terraform init -backend-config=backend-config/prod.hcl
```

Each environment gets its own:
- S3 bucket
- KMS key
- State file
- Lock file

## Security Best Practices

✅ **Enabled by default:**
- KMS encryption at rest
- HTTPS required for all requests
- Public access blocked
- Versioning enabled (90-day retention)
- Bucket logging enabled
- Automatic key rotation

✅ **Recommended:**
- Use IAM roles with least privilege
- Enable MFA for production
- Regular state backups
- Monitor CloudTrail logs

## Next Steps

After backend setup:

1. **Deploy infrastructure:**
   ```bash
   terraform plan -var-file=environments/dev.tfvars
   terraform apply -var-file=environments/dev.tfvars
   ```

2. **Verify state is in S3:**
   ```bash
   aws s3 ls s3://eks-terraform-state-123456789012-dev/eks-cluster/dev/
   ```

3. **Check state locking:**
   ```bash
   # In one terminal
   terraform plan -var-file=environments/dev.tfvars
   
   # In another terminal (should wait for lock)
   terraform plan -var-file=environments/dev.tfvars
   ```

## Additional Resources

- **Full Documentation:** [docs/BACKEND-SETUP.md](docs/BACKEND-SETUP.md)
- **S3 Native Locking:** [docs/S3-NATIVE-LOCKING.md](docs/S3-NATIVE-LOCKING.md)
- **Backend Config:** [backend-config/README.md](backend-config/README.md)
- **Terraform S3 Backend:** https://www.terraform.io/docs/language/settings/backends/s3.html

## Summary

```bash
# Quick setup (3 commands)
./scripts/update-backend-config.sh
./scripts/setup-backend-s3-native.sh dev ap-southeast-2
terraform init -backend-config=backend-config/dev.hcl
```

That's it! Your Terraform state is now stored securely in S3 with unique bucket names.
