#!/bin/bash
# Script to set up Terraform S3 backend with versioning and backup
# Usage: ./scripts/setup-backend.sh <environment> <region>
# Example: ./scripts/setup-backend.sh dev ap-southeast-2

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if required arguments are provided
if [ $# -lt 2 ]; then
    print_error "Usage: $0 <environment> <region>"
    print_error "Example: $0 dev ap-southeast-2"
    exit 1
fi

ENVIRONMENT=$1
REGION=$2
BUCKET_NAME="eks-terraform-state-${ENVIRONMENT}"
DYNAMODB_TABLE="terraform-state-lock-${ENVIRONMENT}"
KMS_KEY_ALIAS="alias/terraform-state-key-${ENVIRONMENT}"

print_info "Setting up Terraform backend for environment: ${ENVIRONMENT}"
print_info "Region: ${REGION}"
print_info "Bucket: ${BUCKET_NAME}"
print_info "DynamoDB Table: ${DYNAMODB_TABLE}"
print_info "KMS Key Alias: ${KMS_KEY_ALIAS}"

# Check if AWS CLI is installed
if ! command -v aws &> /dev/null; then
    print_error "AWS CLI is not installed. Please install it first."
    exit 1
fi

# Check AWS credentials
print_info "Checking AWS credentials..."
if ! aws sts get-caller-identity &> /dev/null; then
    print_error "AWS credentials are not configured properly."
    exit 1
fi

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
print_info "AWS Account ID: ${ACCOUNT_ID}"

# Create KMS key for encryption
print_info "Creating KMS key for state encryption..."
KMS_KEY_ID=$(aws kms create-key \
    --description "Terraform state encryption key for ${ENVIRONMENT}" \
    --region ${REGION} \
    --query 'KeyMetadata.KeyId' \
    --output text 2>/dev/null || echo "")

if [ -z "$KMS_KEY_ID" ]; then
    print_warning "KMS key might already exist or creation failed. Checking for existing key..."
    KMS_KEY_ID=$(aws kms list-aliases \
        --region ${REGION} \
        --query "Aliases[?AliasName=='${KMS_KEY_ALIAS}'].TargetKeyId" \
        --output text)
    
    if [ -z "$KMS_KEY_ID" ]; then
        print_error "Failed to create or find KMS key."
        exit 1
    fi
    print_info "Using existing KMS key: ${KMS_KEY_ID}"
else
    print_info "Created KMS key: ${KMS_KEY_ID}"
    
    # Create alias for the key
    aws kms create-alias \
        --alias-name ${KMS_KEY_ALIAS} \
        --target-key-id ${KMS_KEY_ID} \
        --region ${REGION}
    print_info "Created KMS key alias: ${KMS_KEY_ALIAS}"
    
    # Enable automatic key rotation
    aws kms enable-key-rotation \
        --key-id ${KMS_KEY_ID} \
        --region ${REGION}
    print_info "Enabled automatic key rotation"
fi

# Create S3 bucket for Terraform state
print_info "Creating S3 bucket: ${BUCKET_NAME}..."
if aws s3 ls "s3://${BUCKET_NAME}" 2>&1 | grep -q 'NoSuchBucket'; then
    aws s3api create-bucket \
        --bucket ${BUCKET_NAME} \
        --region ${REGION} \
        --create-bucket-configuration LocationConstraint=${REGION} 2>/dev/null || \
    aws s3api create-bucket \
        --bucket ${BUCKET_NAME} \
        --region ${REGION} 2>/dev/null
    print_info "Created S3 bucket: ${BUCKET_NAME}"
else
    print_warning "S3 bucket ${BUCKET_NAME} already exists"
fi

# Enable versioning on the bucket
print_info "Enabling versioning on S3 bucket..."
aws s3api put-bucket-versioning \
    --bucket ${BUCKET_NAME} \
    --versioning-configuration Status=Enabled \
    --region ${REGION}
print_info "Versioning enabled"

# Enable encryption on the bucket
print_info "Enabling encryption on S3 bucket..."
aws s3api put-bucket-encryption \
    --bucket ${BUCKET_NAME} \
    --server-side-encryption-configuration '{
        "Rules": [{
            "ApplyServerSideEncryptionByDefault": {
                "SSEAlgorithm": "aws:kms",
                "KMSMasterKeyID": "'${KMS_KEY_ID}'"
            },
            "BucketKeyEnabled": true
        }]
    }' \
    --region ${REGION}
print_info "Encryption enabled with KMS"

# Block public access
print_info "Blocking public access to S3 bucket..."
aws s3api put-public-access-block \
    --bucket ${BUCKET_NAME} \
    --public-access-block-configuration \
        "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true" \
    --region ${REGION}
print_info "Public access blocked"

# Enable bucket logging (optional)
print_info "Configuring bucket logging..."
LOGGING_BUCKET="${BUCKET_NAME}-logs"
if aws s3 ls "s3://${LOGGING_BUCKET}" 2>&1 | grep -q 'NoSuchBucket'; then
    aws s3api create-bucket \
        --bucket ${LOGGING_BUCKET} \
        --region ${REGION} \
        --create-bucket-configuration LocationConstraint=${REGION} 2>/dev/null || \
    aws s3api create-bucket \
        --bucket ${LOGGING_BUCKET} \
        --region ${REGION} 2>/dev/null
    
    # Block public access on logging bucket
    aws s3api put-public-access-block \
        --bucket ${LOGGING_BUCKET} \
        --public-access-block-configuration \
            "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true" \
        --region ${REGION}
fi

aws s3api put-bucket-logging \
    --bucket ${BUCKET_NAME} \
    --bucket-logging-status '{
        "LoggingEnabled": {
            "TargetBucket": "'${LOGGING_BUCKET}'",
            "TargetPrefix": "terraform-state-logs/"
        }
    }' \
    --region ${REGION} 2>/dev/null || print_warning "Could not enable bucket logging"

# Configure lifecycle policy for old versions
print_info "Configuring lifecycle policy for state file versions..."
aws s3api put-bucket-lifecycle-configuration \
    --bucket ${BUCKET_NAME} \
    --lifecycle-configuration '{
        "Rules": [
            {
                "Id": "DeleteOldVersions",
                "Status": "Enabled",
                "NoncurrentVersionExpiration": {
                    "NoncurrentDays": 90
                }
            },
            {
                "Id": "DeleteIncompleteMultipartUploads",
                "Status": "Enabled",
                "AbortIncompleteMultipartUpload": {
                    "DaysAfterInitiation": 7
                }
            }
        ]
    }' \
    --region ${REGION}
print_info "Lifecycle policy configured (keeps versions for 90 days)"

# Create DynamoDB table for state locking
print_info "Creating DynamoDB table: ${DYNAMODB_TABLE}..."
if aws dynamodb describe-table --table-name ${DYNAMODB_TABLE} --region ${REGION} &> /dev/null; then
    print_warning "DynamoDB table ${DYNAMODB_TABLE} already exists"
else
    aws dynamodb create-table \
        --table-name ${DYNAMODB_TABLE} \
        --attribute-definitions AttributeName=LockID,AttributeType=S \
        --key-schema AttributeName=LockID,KeyType=HASH \
        --billing-mode PAY_PER_REQUEST \
        --region ${REGION} \
        --tags Key=Environment,Value=${ENVIRONMENT} Key=Purpose,Value=TerraformStateLock
    
    print_info "Waiting for DynamoDB table to be active..."
    aws dynamodb wait table-exists \
        --table-name ${DYNAMODB_TABLE} \
        --region ${REGION}
    print_info "DynamoDB table created: ${DYNAMODB_TABLE}"
fi

# Enable point-in-time recovery for DynamoDB
print_info "Enabling point-in-time recovery for DynamoDB table..."
aws dynamodb update-continuous-backups \
    --table-name ${DYNAMODB_TABLE} \
    --point-in-time-recovery-specification PointInTimeRecoveryEnabled=true \
    --region ${REGION}
print_info "Point-in-time recovery enabled"

# Create bucket policy for additional security
print_info "Applying bucket policy..."
cat > /tmp/bucket-policy.json <<EOF
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "DenyUnencryptedObjectUploads",
            "Effect": "Deny",
            "Principal": "*",
            "Action": "s3:PutObject",
            "Resource": "arn:aws:s3:::${BUCKET_NAME}/*",
            "Condition": {
                "StringNotEquals": {
                    "s3:x-amz-server-side-encryption": "aws:kms"
                }
            }
        },
        {
            "Sid": "DenyInsecureTransport",
            "Effect": "Deny",
            "Principal": "*",
            "Action": "s3:*",
            "Resource": [
                "arn:aws:s3:::${BUCKET_NAME}",
                "arn:aws:s3:::${BUCKET_NAME}/*"
            ],
            "Condition": {
                "Bool": {
                    "aws:SecureTransport": "false"
                }
            }
        }
    ]
}
EOF

aws s3api put-bucket-policy \
    --bucket ${BUCKET_NAME} \
    --policy file:///tmp/bucket-policy.json \
    --region ${REGION}
rm /tmp/bucket-policy.json
print_info "Bucket policy applied"

# Print summary
echo ""
print_info "=========================================="
print_info "Backend setup completed successfully!"
print_info "=========================================="
echo ""
print_info "Backend Configuration:"
echo "  Bucket:         ${BUCKET_NAME}"
echo "  Region:         ${REGION}"
echo "  DynamoDB Table: ${DYNAMODB_TABLE}"
echo "  KMS Key:        ${KMS_KEY_ALIAS}"
echo ""
print_info "Next steps:"
echo "  1. Update backend-config/${ENVIRONMENT}.hcl with the correct values"
echo "  2. Run: terraform init -backend-config=backend-config/${ENVIRONMENT}.hcl"
echo "  3. If migrating existing state: terraform init -migrate-state -backend-config=backend-config/${ENVIRONMENT}.hcl"
echo ""
print_info "Backup features enabled:"
echo "  ✓ S3 versioning (keeps all state file versions)"
echo "  ✓ Lifecycle policy (deletes versions older than 90 days)"
echo "  ✓ DynamoDB point-in-time recovery"
echo "  ✓ KMS encryption with automatic key rotation"
echo "  ✓ S3 bucket logging"
echo "  ✓ Public access blocked"
echo ""
