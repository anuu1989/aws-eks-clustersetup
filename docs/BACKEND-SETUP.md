# Terraform Backend Setup Guide

This guide explains how to set up and manage the Terraform S3 backend with versioning and backup capabilities.

## Overview

The Terraform backend stores the state file remotely in AWS S3 with the following features:

- **S3 Versioning**: Automatic versioning of all state file changes
- **KMS Encryption**: State files encrypted at rest using AWS KMS
- **DynamoDB Locking**: Prevents concurrent state modifications
- **Point-in-Time Recovery**: DynamoDB table backup and restore
- **Lifecycle Policies**: Automatic cleanup of old state versions
- **Audit Logging**: S3 access logs for compliance
- **Security**: Public access blocked, HTTPS required

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                  Terraform Backend                      │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  ┌───────────────────────────────────────────────────┐  │
│  │           S3 Bucket (State Storage)               │  │
│  │  - Versioning enabled                             │  │
│  │  - KMS encryption                                 │  │
│  │  - Lifecycle policy (90 days retention)           │  │
│  │  - Access logging                                 │  │
│  │  - Public access blocked                          │  │
│  └───────────────────────────────────────────────────┘  │
│                          │                              │
│                          ▼                              │
│  ┌───────────────────────────────────────────────────┐  │
│  │      DynamoDB Table (State Locking)               │  │
│  │  - Pay-per-request billing                        │  │
│  │  - Point-in-time recovery                         │  │
│  │  - Automatic backups                              │  │
│  └───────────────────────────────────────────────────┘  │
│                          │                              │
│                          ▼                              │
│  ┌───────────────────────────────────────────────────┐  │
│  │         KMS Key (Encryption)                      │  │
│  │  - Automatic key rotation                         │  │
│  │  - Separate key per environment                   │  │
│  └───────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

## Prerequisites

- AWS CLI installed and configured
- Appropriate IAM permissions:
  - S3: CreateBucket, PutBucketVersioning, PutBucketEncryption
  - DynamoDB: CreateTable, UpdateContinuousBackups
  - KMS: CreateKey, CreateAlias, EnableKeyRotation
- Bash shell (for setup scripts)

## Quick Start

### 1. Set Up Backend Infrastructure

Run the setup script for your environment:

```bash
# For development environment
./scripts/setup-backend.sh dev ap-southeast-2

# For staging environment
./scripts/setup-backend.sh staging ap-southeast-2

# For production environment
./scripts/setup-backend.sh prod ap-southeast-2
```

This script will create:
- S3 bucket with versioning and encryption
- S3 bucket for access logs
- DynamoDB table for state locking
- KMS key for encryption
- Bucket policies for security
- Lifecycle policies for cleanup

### 2. Configure Backend

The backend configuration files are located in `backend-config/`:

```
backend-config/
├── dev.hcl
├── staging.hcl
└── prod.hcl
```

Update the configuration file for your environment if needed.

### 3. Initialize Terraform with Backend

```bash
# Initialize with backend configuration
terraform init -backend-config=backend-config/dev.hcl

# If migrating from local state
terraform init -migrate-state -backend-config=backend-config/dev.hcl
```

### 4. Verify Backend Setup

```bash
# Check S3 bucket
aws s3 ls s3://eks-terraform-state-dev/

# Check DynamoDB table
aws dynamodb describe-table --table-name terraform-state-lock-dev

# Check state file
terraform state list
```

## Backend Configuration Files

### Development (backend-config/dev.hcl)

```hcl
bucket         = "eks-terraform-state-dev"
key            = "eks-cluster/dev/terraform.tfstate"
region         = "ap-southeast-2"
encrypt        = true
kms_key_id     = "alias/terraform-state-key-dev"
dynamodb_table = "terraform-state-lock-dev"
```

### Staging (backend-config/staging.hcl)

```hcl
bucket         = "eks-terraform-state-staging"
key            = "eks-cluster/staging/terraform.tfstate"
region         = "ap-southeast-2"
encrypt        = true
kms_key_id     = "alias/terraform-state-key-staging"
dynamodb_table = "terraform-state-lock-staging"
```

### Production (backend-config/prod.hcl)

```hcl
bucket         = "eks-terraform-state-prod"
key            = "eks-cluster/prod/terraform.tfstate"
region         = "ap-southeast-2"
encrypt        = true
kms_key_id     = "alias/terraform-state-key-prod"
dynamodb_table = "terraform-state-lock-prod"
```

## Backup and Restore

### Manual Backup

Create a manual backup of the current state:

```bash
./scripts/backup-state.sh dev ap-southeast-2
```

This creates:
- Local backup file: `./backups/dev/terraform.tfstate.TIMESTAMP.backup`
- Compressed backup: `./backups/dev/terraform.tfstate.TIMESTAMP.backup.gz`

### Automatic Backups

S3 versioning provides automatic backups:

```bash
# List all versions
aws s3api list-object-versions \
  --bucket eks-terraform-state-dev \
  --prefix eks-cluster/dev/terraform.tfstate

# Download specific version
aws s3api get-object \
  --bucket eks-terraform-state-dev \
  --key eks-cluster/dev/terraform.tfstate \
  --version-id <version-id> \
  terraform.tfstate.backup
```

### Restore from Backup

#### Option 1: Restore from Local File

```bash
./scripts/restore-state.sh dev ap-southeast-2 ./backups/dev/terraform.tfstate.20240101-120000.backup
```

#### Option 2: Restore from S3 Version

```bash
# List versions
aws s3api list-object-versions \
  --bucket eks-terraform-state-dev \
  --prefix eks-cluster/dev/terraform.tfstate

# Restore specific version
./scripts/restore-state.sh dev ap-southeast-2 <version-id>
```

## State Management

### View State

```bash
# List all resources
terraform state list

# Show specific resource
terraform state show <resource-address>

# Pull current state
terraform state pull > current-state.json
```

### State Locking

State locking prevents concurrent modifications:

```bash
# Lock is automatically acquired during:
terraform apply
terraform plan
terraform destroy

# Force unlock (use with caution)
terraform force-unlock <lock-id>
```

### Check Lock Status

```bash
# Query DynamoDB for locks
aws dynamodb scan \
  --table-name terraform-state-lock-dev \
  --region ap-southeast-2
```

## Security Best Practices

### 1. Bucket Security

- ✅ Versioning enabled
- ✅ Encryption at rest (KMS)
- ✅ Public access blocked
- ✅ HTTPS required
- ✅ Access logging enabled
- ✅ Bucket policy enforced

### 2. Access Control

Recommended IAM policy for Terraform users:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:ListBucket",
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject"
      ],
      "Resource": [
        "arn:aws:s3:::eks-terraform-state-*",
        "arn:aws:s3:::eks-terraform-state-*/*"
      ]
    },
    {
      "Effect": "Allow",
      "Action": [
        "dynamodb:GetItem",
        "dynamodb:PutItem",
        "dynamodb:DeleteItem"
      ],
      "Resource": "arn:aws:dynamodb:*:*:table/terraform-state-lock-*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "kms:Decrypt",
        "kms:Encrypt",
        "kms:DescribeKey",
        "kms:GenerateDataKey"
      ],
      "Resource": "arn:aws:kms:*:*:key/*",
      "Condition": {
        "StringEquals": {
          "kms:ViaService": "s3.*.amazonaws.com"
        }
      }
    }
  ]
}
```

### 3. Separate Environments

- Use separate buckets per environment
- Use separate KMS keys per environment
- Use separate DynamoDB tables per environment
- Apply different retention policies per environment

### 4. Audit and Monitoring

Enable CloudTrail for audit logging:

```bash
# View S3 access logs
aws s3 ls s3://eks-terraform-state-dev-logs/terraform-state-logs/

# View CloudTrail events
aws cloudtrail lookup-events \
  --lookup-attributes AttributeKey=ResourceName,AttributeValue=eks-terraform-state-dev
```

## Lifecycle Management

### State Version Retention

The lifecycle policy automatically:
- Keeps current version indefinitely
- Keeps non-current versions for 90 days
- Deletes versions older than 90 days
- Cleans up incomplete multipart uploads after 7 days

### Modify Retention Period

Edit the lifecycle policy:

```bash
aws s3api put-bucket-lifecycle-configuration \
  --bucket eks-terraform-state-dev \
  --lifecycle-configuration '{
    "Rules": [{
      "Id": "DeleteOldVersions",
      "Status": "Enabled",
      "NoncurrentVersionExpiration": {
        "NoncurrentDays": 180
      }
    }]
  }'
```

## Disaster Recovery

### Scenario 1: Corrupted State File

1. List available versions:
```bash
aws s3api list-object-versions \
  --bucket eks-terraform-state-dev \
  --prefix eks-cluster/dev/terraform.tfstate
```

2. Restore previous version:
```bash
./scripts/restore-state.sh dev ap-southeast-2 <version-id>
```

3. Verify state:
```bash
terraform plan
```

### Scenario 2: Deleted State File

1. Check S3 versions (soft delete):
```bash
aws s3api list-object-versions \
  --bucket eks-terraform-state-dev \
  --prefix eks-cluster/dev/terraform.tfstate
```

2. Restore latest version:
```bash
./scripts/restore-state.sh dev ap-southeast-2 <version-id>
```

### Scenario 3: Lost DynamoDB Table

1. Restore from point-in-time backup:
```bash
aws dynamodb restore-table-to-point-in-time \
  --source-table-name terraform-state-lock-dev \
  --target-table-name terraform-state-lock-dev-restored \
  --restore-date-time <timestamp>
```

2. Update backend configuration to use restored table

### Scenario 4: Complete Backend Loss

1. Run setup script to recreate infrastructure:
```bash
./scripts/setup-backend.sh dev ap-southeast-2
```

2. Restore state from local backup:
```bash
./scripts/restore-state.sh dev ap-southeast-2 ./backups/dev/terraform.tfstate.latest.backup
```

## Troubleshooting

### State Lock Issues

**Problem**: State is locked and cannot be unlocked

**Solution**:
```bash
# Check lock in DynamoDB
aws dynamodb get-item \
  --table-name terraform-state-lock-dev \
  --key '{"LockID":{"S":"eks-terraform-state-dev/eks-cluster/dev/terraform.tfstate-md5"}}'

# Force unlock (use with caution)
terraform force-unlock <lock-id>
```

### Backend Initialization Fails

**Problem**: `terraform init` fails with backend errors

**Solution**:
```bash
# Verify backend resources exist
aws s3 ls s3://eks-terraform-state-dev/
aws dynamodb describe-table --table-name terraform-state-lock-dev

# Reconfigure backend
terraform init -reconfigure -backend-config=backend-config/dev.hcl
```

### State Drift

**Problem**: State file doesn't match actual infrastructure

**Solution**:
```bash
# Refresh state
terraform refresh

# Import missing resources
terraform import <resource-type>.<resource-name> <resource-id>

# Remove deleted resources
terraform state rm <resource-address>
```

## Cost Optimization

### Estimated Costs (per environment)

- **S3 Storage**: ~$0.023/GB/month
- **S3 Requests**: ~$0.005/1000 requests
- **DynamoDB**: Pay-per-request (~$0.25/million requests)
- **KMS**: $1/month per key + $0.03/10,000 requests
- **S3 Versioning**: Additional storage for versions

**Total estimated cost**: $2-5/month per environment

### Cost Reduction Tips

1. Reduce version retention period
2. Use S3 Intelligent-Tiering
3. Clean up old backups regularly
4. Use DynamoDB on-demand pricing

## Maintenance

### Monthly Tasks

- [ ] Review S3 storage usage
- [ ] Check DynamoDB table metrics
- [ ] Verify backup retention
- [ ] Review access logs
- [ ] Test restore procedure

### Quarterly Tasks

- [ ] Audit IAM permissions
- [ ] Review lifecycle policies
- [ ] Test disaster recovery
- [ ] Update documentation
- [ ] Review costs

## Additional Resources

- [Terraform S3 Backend Documentation](https://www.terraform.io/docs/language/settings/backends/s3.html)
- [AWS S3 Versioning](https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html)
- [DynamoDB Point-in-Time Recovery](https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/PointInTimeRecovery.html)
- [AWS KMS Best Practices](https://docs.aws.amazon.com/kms/latest/developerguide/best-practices.html)
