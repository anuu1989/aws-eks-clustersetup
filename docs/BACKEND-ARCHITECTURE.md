# Backend Architecture Diagram

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                     Terraform Backend Architecture                  │
└─────────────────────────────────────────────────────────────────────┘

                              Developer Workstation
                                      │
                                      │ terraform init/plan/apply
                                      ▼
                         ┌────────────────────────┐
                         │   Terraform CLI        │
                         │   (v1.9.0+)           │
                         └────────────────────────┘
                                      │
                    ┌─────────────────┼─────────────────┐
                    │                 │                 │
                    ▼                 ▼                 ▼
         ┌──────────────────┐ ┌──────────────┐ ┌──────────────┐
         │   S3 Backend     │ │  DynamoDB    │ │   KMS Key    │
         │   (State)        │ │  (Locking)   │ │ (Encryption) │
         └──────────────────┘ └──────────────┘ └──────────────┘
```

## Detailed Component Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                          S3 State Storage                               │
├─────────────────────────────────────────────────────────────────────────┤
│                                                                         │
│  ┌───────────────────────────────────────────────────────────────────┐ │
│  │  S3 Bucket: eks-terraform-state-{env}                             │ │
│  │                                                                   │ │
│  │  ┌─────────────────────────────────────────────────────────────┐ │ │
│  │  │  Current State: terraform.tfstate                           │ │ │
│  │  │  ├─ Version 1 (oldest)                                      │ │ │
│  │  │  ├─ Version 2                                               │ │ │
│  │  │  ├─ Version 3                                               │ │ │
│  │  │  └─ Version 4 (current) ◄── Active                         │ │ │
│  │  └─────────────────────────────────────────────────────────────┘ │ │
│  │                                                                   │ │
│  │  Features:                                                        │ │
│  │  ✓ Versioning enabled (automatic backups)                        │ │
│  │  ✓ KMS encryption at rest                                        │ │
│  │  ✓ HTTPS required (encryption in transit)                        │ │
│  │  ✓ Public access blocked                                         │ │
│  │  ✓ Lifecycle policy (90-day retention)                           │ │
│  │  ✓ Access logging enabled                                        │ │
│  └───────────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────┐
│                        DynamoDB State Locking                           │
├─────────────────────────────────────────────────────────────────────────┤
│                                                                         │
│  ┌───────────────────────────────────────────────────────────────────┐ │
│  │  Table: terraform-state-lock-{env}                                │ │
│  │                                                                   │ │
│  │  Schema:                                                          │ │
│  │  ┌──────────┬──────────┬──────────┬──────────┐                  │ │
│  │  │ LockID   │ Info     │ Who      │ Created  │                  │ │
│  │  │ (Hash)   │          │          │          │                  │ │
│  │  ├──────────┼──────────┼──────────┼──────────┤                  │ │
│  │  │ state-1  │ apply    │ user@aws │ timestamp│ ◄── Active Lock  │ │
│  │  └──────────┴──────────┴──────────┴──────────┘                  │ │
│  │                                                                   │ │
│  │  Features:                                                        │ │
│  │  ✓ Pay-per-request billing                                       │ │
│  │  ✓ Point-in-time recovery (35 days)                              │ │
│  │  ✓ Automatic backups                                             │ │
│  │  ✓ Multi-AZ replication                                          │ │
│  └───────────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────┐
│                          KMS Encryption                                 │
├─────────────────────────────────────────────────────────────────────────┤
│                                                                         │
│  ┌───────────────────────────────────────────────────────────────────┐ │
│  │  KMS Key: alias/terraform-state-key-{env}                         │ │
│  │                                                                   │ │
│  │  ┌─────────────────────────────────────────────────────────────┐ │ │
│  │  │  Master Key                                                  │ │ │
│  │  │  ├─ Key ID: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx           │ │ │
│  │  │  ├─ Key State: Enabled                                      │ │ │
│  │  │  ├─ Key Rotation: Enabled (annual)                          │ │ │
│  │  │  └─ Key Policy: Terraform access only                       │ │ │
│  │  └─────────────────────────────────────────────────────────────┘ │ │
│  │                                                                   │ │
│  │  Features:                                                        │ │
│  │  ✓ Automatic key rotation (yearly)                               │ │
│  │  ✓ Separate key per environment                                  │ │
│  │  ✓ CloudTrail logging of key usage                               │ │
│  │  ✓ IAM-based access control                                      │ │
│  └───────────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────┘
```

## State Lifecycle Flow

```
┌─────────────────────────────────────────────────────────────────────────┐
│                      Terraform Operation Flow                           │
└─────────────────────────────────────────────────────────────────────────┘

1. INIT
   ┌──────────────┐
   │ terraform    │
   │ init         │
   └──────┬───────┘
          │
          ▼
   ┌──────────────┐
   │ Download     │
   │ state from   │
   │ S3           │
   └──────────────┘

2. PLAN/APPLY
   ┌──────────────┐
   │ Acquire lock │
   │ in DynamoDB  │
   └──────┬───────┘
          │
          ▼
   ┌──────────────┐
   │ Download     │
   │ current      │
   │ state        │
   └──────┬───────┘
          │
          ▼
   ┌──────────────┐
   │ Execute      │
   │ terraform    │
   │ operations   │
   └──────┬───────┘
          │
          ▼
   ┌──────────────┐
   │ Upload new   │
   │ state to S3  │
   │ (encrypted)  │
   └──────┬───────┘
          │
          ▼
   ┌──────────────┐
   │ Release lock │
   │ in DynamoDB  │
   └──────────────┘

3. VERSIONING
   ┌──────────────┐
   │ S3 creates   │
   │ new version  │
   │ automatically│
   └──────┬───────┘
          │
          ▼
   ┌──────────────┐
   │ Old versions │
   │ retained for │
   │ 90 days      │
   └──────────────┘
```

## Multi-Environment Setup

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    Multi-Environment Architecture                       │
└─────────────────────────────────────────────────────────────────────────┘

                         ┌─────────────────┐
                         │  AWS Account    │
                         └─────────────────┘
                                  │
                ┌─────────────────┼─────────────────┐
                │                 │                 │
                ▼                 ▼                 ▼
        ┌───────────────┐ ┌───────────────┐ ┌───────────────┐
        │  Development  │ │    Staging    │ │  Production   │
        └───────────────┘ └───────────────┘ └───────────────┘
                │                 │                 │
        ┌───────┴───────┐ ┌───────┴───────┐ ┌───────┴───────┐
        │               │ │               │ │               │
        ▼               ▼ ▼               ▼ ▼               ▼
    ┌────────┐  ┌────────┐ ┌────────┐  ┌────────┐ ┌────────┐  ┌────────┐
    │ S3     │  │ DDB    │ │ S3     │  │ DDB    │ │ S3     │  │ DDB    │
    │ -dev   │  │ -dev   │ │ -stg   │  │ -stg   │ │ -prod  │  │ -prod  │
    └────────┘  └────────┘ └────────┘  └────────┘ └────────┘  └────────┘
        │           │         │           │         │           │
        └─────┬─────┘         └─────┬─────┘         └─────┬─────┘
              │                     │                     │
              ▼                     ▼                     ▼
        ┌────────────┐        ┌────────────┐        ┌────────────┐
        │ KMS Key    │        │ KMS Key    │        │ KMS Key    │
        │ -dev       │        │ -staging   │        │ -prod      │
        └────────────┘        └────────────┘        └────────────┘

Benefits:
✓ Complete isolation between environments
✓ Separate access controls per environment
✓ Independent backup retention policies
✓ No cross-environment dependencies
```

## Backup and Recovery Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    Backup and Recovery System                           │
└─────────────────────────────────────────────────────────────────────────┘

Automatic Backups (S3 Versioning)
┌─────────────────────────────────────────────────────────────────────────┐
│                                                                         │
│  Every state change creates a new version:                             │
│                                                                         │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │  Version History                                                  │  │
│  │  ├─ v1: Initial state (Day 1)                                    │  │
│  │  ├─ v2: Added VPC (Day 1)                                        │  │
│  │  ├─ v3: Added EKS cluster (Day 2)                                │  │
│  │  ├─ v4: Added node groups (Day 2)                                │  │
│  │  └─ v5: Current state (Day 3) ◄── Active                         │  │
│  └──────────────────────────────────────────────────────────────────┘  │
│                                                                         │
│  Lifecycle Policy:                                                      │
│  ├─ Current version: Kept indefinitely                                 │
│  ├─ Non-current versions: Kept for 90 days                             │
│  └─ Versions > 90 days: Automatically deleted                          │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘

Manual Backups (Scripts)
┌─────────────────────────────────────────────────────────────────────────┐
│                                                                         │
│  ./scripts/backup-state.sh creates:                                    │
│                                                                         │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │  Local Backups                                                    │  │
│  │  backups/dev/                                                     │  │
│  │  ├─ terraform.tfstate.20240101-120000.backup                     │  │
│  │  ├─ terraform.tfstate.20240101-120000.backup.gz                  │  │
│  │  ├─ terraform.tfstate.20240115-140000.backup                     │  │
│  │  └─ terraform.tfstate.20240115-140000.backup.gz                  │  │
│  └──────────────────────────────────────────────────────────────────┘  │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘

Recovery Options
┌─────────────────────────────────────────────────────────────────────────┐
│                                                                         │
│  Option 1: Restore from S3 Version                                     │
│  ┌────────────────────────────────────────────────────────────────┐    │
│  │  1. List versions                                               │    │
│  │  2. Select version ID                                           │    │
│  │  3. Restore to current                                          │    │
│  │  4. Verify with terraform plan                                  │    │
│  └────────────────────────────────────────────────────────────────┘    │
│                                                                         │
│  Option 2: Restore from Local Backup                                   │
│  ┌────────────────────────────────────────────────────────────────┐    │
│  │  1. Select backup file                                          │    │
│  │  2. Upload to S3                                                │    │
│  │  3. Verify with terraform plan                                  │    │
│  └────────────────────────────────────────────────────────────────┘    │
│                                                                         │
│  Option 3: DynamoDB Point-in-Time Recovery                             │
│  ┌────────────────────────────────────────────────────────────────┐    │
│  │  1. Select recovery point (last 35 days)                        │    │
│  │  2. Restore to new table                                        │    │
│  │  3. Update backend config                                       │    │
│  └────────────────────────────────────────────────────────────────┘    │
│                                                                         │
└─────────────────────────────────────────────────────────────────────────┘
```

## Security Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                        Security Layers                                  │
└─────────────────────────────────────────────────────────────────────────┘

Layer 1: Network Security
┌─────────────────────────────────────────────────────────────────────────┐
│  ✓ HTTPS required for all S3 operations                                │
│  ✓ Public access blocked on all buckets                                │
│  ✓ VPC endpoints for private connectivity (optional)                   │
└─────────────────────────────────────────────────────────────────────────┘

Layer 2: Encryption
┌─────────────────────────────────────────────────────────────────────────┐
│  ✓ KMS encryption at rest (S3)                                          │
│  ✓ TLS encryption in transit                                            │
│  ✓ Automatic key rotation (KMS)                                         │
└─────────────────────────────────────────────────────────────────────────┘

Layer 3: Access Control
┌─────────────────────────────────────────────────────────────────────────┐
│  ✓ IAM policies for least privilege                                     │
│  ✓ Bucket policies enforce encryption                                   │
│  ✓ DynamoDB access restricted to Terraform                              │
│  ✓ KMS key policies limit usage                                         │
└─────────────────────────────────────────────────────────────────────────┘

Layer 4: Audit and Compliance
┌─────────────────────────────────────────────────────────────────────────┐
│  ✓ S3 access logging enabled                                            │
│  ✓ CloudTrail logging of all API calls                                  │
│  ✓ DynamoDB streams for change tracking                                 │
│  ✓ KMS key usage logged                                                 │
└─────────────────────────────────────────────────────────────────────────┘

Layer 5: Data Protection
┌─────────────────────────────────────────────────────────────────────────┐
│  ✓ S3 versioning for backup                                             │
│  ✓ Lifecycle policies for retention                                     │
│  ✓ DynamoDB point-in-time recovery                                      │
│  ✓ Cross-region replication (optional)                                  │
└─────────────────────────────────────────────────────────────────────────┘
```

## Cost Breakdown

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    Monthly Cost per Environment                         │
└─────────────────────────────────────────────────────────────────────────┘

S3 Storage
├─ Current state file: ~1 MB                    $0.023/GB = $0.02
├─ 90 days of versions: ~90 MB                  $0.023/GB = $0.20
└─ Access logs: ~10 MB                          $0.023/GB = $0.01
                                                Total: $0.23

S3 Requests
├─ PUT requests: ~100/month                     $0.005/1K = $0.01
├─ GET requests: ~1000/month                    $0.0004/1K = $0.01
└─ LIST requests: ~50/month                     $0.005/1K = $0.01
                                                Total: $0.03

DynamoDB
├─ Storage: ~1 KB                               $0.25/GB = $0.01
├─ Read requests: ~100/month                    $0.25/M = $0.01
├─ Write requests: ~50/month                    $1.25/M = $0.01
└─ Point-in-time recovery: Included             Free
                                                Total: $0.03

KMS
├─ Key storage: 1 key                           $1.00/month
├─ Requests: ~1000/month                        $0.03/10K = $0.01
└─ Key rotation: Included                       Free
                                                Total: $1.01

S3 Logging Bucket
└─ Storage: ~10 MB                              $0.023/GB = $0.01

────────────────────────────────────────────────────────────────
TOTAL PER ENVIRONMENT:                          ~$1.32/month

For 3 environments (dev/staging/prod):          ~$3.96/month
────────────────────────────────────────────────────────────────
```

## Monitoring and Alerts

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    Monitoring Architecture                              │
└─────────────────────────────────────────────────────────────────────────┘

CloudWatch Metrics
┌─────────────────────────────────────────────────────────────────────────┐
│  S3 Metrics:                                                            │
│  ├─ BucketSizeBytes                                                     │
│  ├─ NumberOfObjects                                                     │
│  └─ AllRequests                                                         │
│                                                                         │
│  DynamoDB Metrics:                                                      │
│  ├─ ConsumedReadCapacityUnits                                           │
│  ├─ ConsumedWriteCapacityUnits                                          │
│  └─ UserErrors                                                          │
│                                                                         │
│  KMS Metrics:                                                           │
│  ├─ NumberOfDecryptCalls                                                │
│  └─ NumberOfEncryptCalls                                                │
└─────────────────────────────────────────────────────────────────────────┘

CloudWatch Alarms (Recommended)
┌─────────────────────────────────────────────────────────────────────────┐
│  ├─ S3 bucket size > 100 MB (unusual growth)                            │
│  ├─ DynamoDB errors > 5 in 5 minutes                                    │
│  ├─ State lock held > 30 minutes                                        │
│  └─ KMS key disabled                                                    │
└─────────────────────────────────────────────────────────────────────────┘

CloudTrail Events
┌─────────────────────────────────────────────────────────────────────────┐
│  ├─ S3 PutObject (state updates)                                        │
│  ├─ S3 DeleteObject (state deletions)                                   │
│  ├─ DynamoDB PutItem (lock acquisitions)                                │
│  ├─ DynamoDB DeleteItem (lock releases)                                 │
│  └─ KMS Decrypt/Encrypt (key usage)                                     │
└─────────────────────────────────────────────────────────────────────────┘
```

## Best Practices Summary

```
┌─────────────────────────────────────────────────────────────────────────┐
│                        Best Practices                                   │
└─────────────────────────────────────────────────────────────────────────┘

✓ Use separate backends per environment
✓ Enable versioning for automatic backups
✓ Use KMS encryption for state files
✓ Enable DynamoDB point-in-time recovery
✓ Configure lifecycle policies for cost optimization
✓ Enable access logging for audit trails
✓ Use IAM policies for least privilege access
✓ Test backup and restore procedures regularly
✓ Monitor backend health with CloudWatch
✓ Document recovery procedures
✓ Keep local backups before major changes
✓ Use state locking to prevent conflicts
✓ Review and rotate KMS keys annually
✓ Set up alerts for unusual activity
✓ Maintain separate AWS accounts per environment (optional)
```
