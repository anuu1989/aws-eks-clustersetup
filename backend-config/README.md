# Backend Configuration Files

This directory contains Terraform backend configuration files for different environments using S3 with native locking (Terraform 1.9+).

## ⚠️ Important: Unique Bucket Names Required

S3 bucket names must be globally unique across all AWS accounts. The configuration files use a placeholder `YOUR-AWS-ACCOUNT-ID` that must be replaced with your actual AWS Account ID.

## Quick Setup (Recommended)

### Option 1: Automatic Setup (Easiest) ⭐

Run the helper script to automatically update all backend config files:

```bash
# This will automatically get your AWS Account ID and update all config files
./scripts/update-backend-config.sh
```

Then create the backend infrastructure:

```bash
# For development
./scripts/setup-backend-s3-native.sh dev ap-southeast-2

# For staging
./scripts/setup-backend-s3-native.sh staging ap-southeast-2

# For production
./scripts/setup-backend-s3-native.sh prod ap-southeast-2
```

### Option 2: Manual Setup

1. Get your AWS Account ID:
```bash
aws sts get-caller-identity --query Account --output text
```

2. Replace `YOUR-AWS-ACCOUNT-ID` in each `.hcl` file with your actual account ID

3. Create the backend infrastructure:
```bash
./scripts/setup-backend-s3-native.sh dev ap-southeast-2
```

## Bucket Naming Convention

The bucket names follow this pattern:
```
eks-terraform-state-{ACCOUNT_ID}-{ENVIRONMENT}
```

Examples:
- `eks-terraform-state-123456789012-dev`
- `eks-terraform-state-123456789012-staging`
- `eks-terraform-state-123456789012-prod`

This ensures:
- ✅ Global uniqueness (includes account ID)
- ✅ Easy identification (includes environment)
- ✅ No conflicts with other AWS accounts

## Files

- `dev.hcl` - Development environment backend configuration
- `staging.hcl` - Staging environment backend configuration
- `prod.hcl` - Production environment backend configuration

## Usage

### Initial Setup with S3 Native Locking

1. Update backend config files (choose one method):
```bash
# Automatic (recommended)
./scripts/update-backend-config.sh

# OR Manual
# Replace YOUR-AWS-ACCOUNT-ID in backend-config/*.hcl files
```

2. Create backend infrastructure:
```bash
./scripts/setup-backend-s3-native.sh dev ap-southeast-2
```

3. Initialize Terraform with backend:
```bash
terraform init -backend-config=backend-config/dev.hcl
```

### Using Makefile (if available)

```bash
# Setup backend
make setup-backend ENV=dev REGION=ap-southeast-2

# Initialize with backend
make init-backend ENV=dev
```

### Migrating Existing State

If you have existing local state:

```bash
make init-migrate ENV=dev
```

### Switching Environments

```bash
# Switch to staging
make init-backend ENV=staging

# Switch to production
make init-backend ENV=prod
```

## Configuration Format

Each `.hcl` file contains:

```hcl
bucket         = "eks-terraform-state-{ACCOUNT_ID}-{env}"
key            = "eks-cluster/{env}/terraform.tfstate"
region         = "ap-southeast-2"
encrypt        = true
kms_key_id     = "alias/terraform-state-key-{env}"

# S3 native locking (Terraform 1.9+) - No DynamoDB needed!
use_lockfile   = true
```

## Key Features

### S3 Native Locking (Terraform 1.9+)
- ✅ No DynamoDB table required
- ✅ Lower costs (no DynamoDB charges)
- ✅ Simpler infrastructure
- ✅ Built-in locking mechanism

### Security Features
- ✅ KMS encryption at rest
- ✅ Encryption in transit (HTTPS required)
- ✅ S3 versioning enabled
- ✅ Public access blocked
- ✅ Bucket logging enabled
- ✅ Lifecycle policies for old versions

## Customization

To customize for your organization:

1. Update bucket names to match your naming convention
2. Change region if deploying to different AWS region
3. Update key path to match your project structure
4. Ensure KMS key alias matches your setup

## Security

- All state files are encrypted using KMS
- S3 versioning is enabled for backup
- DynamoDB provides state locking
- Public access is blocked on all buckets

## Backup and Recovery

See [BACKEND-SETUP.md](../docs/BACKEND-SETUP.md) for:
- Backup procedures
- Restore procedures
- Disaster recovery
- Troubleshooting

## Best Practices

1. **Separate Environments**: Use different buckets per environment
2. **Version Control**: Commit these files to Git (they contain no secrets)
3. **Access Control**: Use IAM policies to restrict access
4. **Regular Backups**: Use `make backup-state` regularly
5. **Test Restores**: Periodically test state restoration

## Troubleshooting

### Backend Not Found

```bash
# Check if backend resources exist
make check-backend ENV=dev

# If missing, create them
make setup-backend ENV=dev REGION=ap-southeast-2
```

### State Lock Issues

```bash
# Check for locks
aws dynamodb scan --table-name terraform-state-lock-dev

# Force unlock if needed (use with caution)
terraform force-unlock <lock-id>
```

### Migration Issues

```bash
# Reconfigure backend
make reconfigure ENV=dev
```

## Additional Resources

- [Terraform S3 Backend Documentation](https://www.terraform.io/docs/language/settings/backends/s3.html)
- [Backend Setup Guide](../docs/BACKEND-SETUP.md)
- [AWS S3 Best Practices](https://docs.aws.amazon.com/AmazonS3/latest/userguide/security-best-practices.html)
