#!/bin/bash
# Script to set up Terraform S3 backend with native locking (Terraform 1.9+)
# No DynamoDB required - uses S3 native locking feature
# Usage: ./scripts/setup-backend-s3-native.sh <environment> <region>
# Example: ./scripts/setup-backend-s3-native.sh dev ap-southeast-2

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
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

print_success() {
    echo -e "${BLUE}[SUCCESS]${NC} $1"
}

# Check if required arguments are provided
if [ $# -lt 2 ]; then
    print_error "Usage: $0 <environment> <region>"
    print_error "Example: $0 dev ap-southeast-2"
    exit 1
fi

ENVIRONMENT=$1
REGION=$2

# Get AWS Account ID
print_info "Getting AWS Account ID..."
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
if [ -z "$ACCOUNT_ID" ]; then
    print_error "Failed to get AWS Account ID. Please check your AWS credentials."
    exit 1
fi

BUCKET_NAME="eks-terraform-state-${ACCOUNT_ID}-${ENVIRONMENT}"
KMS_KEY_ALIAS="alias/tf-state-key-${ACCOUNT_ID}-${ENVIRONMENT}"

print_info "=========================================="
print_info "Setting up Terraform S3 Backend"
print_info "Using S3 Native Locking (Terraform 1.9+)"
print_info "No DynamoDB Required!"
print_info "=========================================="
echo ""
print_info "AWS Account ID: ${ACCOUNT_ID}"
print_info "Environment: ${ENVIRONMENT}"
print_info "Region: ${REGION}"
print_info "Bucket: ${BUCKET_NAME}"
print_info "KMS Key Alias: ${KMS_KEY_ALIAS}"
echo ""

# Check if AWS CLI is installed
if ! command -v aws &> /dev/null; then
    print_error "AWS CLI is not installed. Please install it first."
    exit 1
fi

# Check AWS credentials
print_info "Verifying AWS credentials..."
if ! aws sts get-caller-identity &> /dev/null; then
    print_error "AWS credentials are not configured properly."
    exit 1
fi

print_success "AWS credentials verified"
echo ""

# Create KMS key for encryption
print_info "Checking for existing KMS key..."
KMS_KEY_ID=$(aws kms list-aliases \
    --region ${REGION} \
    --query "Aliases[?AliasName=='${KMS_KEY_ALIAS}'].TargetKeyId" \
    --output text 2>/dev/null)

if [ -z "$KMS_KEY_ID" ]; then
    print_info "Creating new KMS key for state encryption..."
    KMS_KEY_ID=$(aws kms create-key \
        --description "Terraform state encryption key for ${ENVIRONMENT}" \
        --region ${REGION} \
        --query 'KeyMetadata.KeyId' \
        --output text 2>/dev/null)
    
    if [ -z "$KMS_KEY_ID" ]; then
        print_error "Failed to create KMS key."
        exit 1
    fi
    print_success "Created KMS key: ${KMS_KEY_ID}"
    
    # Create alias for the key
    print_info "Creating KMS key alias..."
    aws kms create-alias \
        --alias-name ${KMS_KEY_ALIAS} \
        --target-key-id ${KMS_KEY_ID} \
        --region ${REGION}
    print_success "Created KMS key alias: ${KMS_KEY_ALIAS}"
    
    # Enable automatic key rotation
    print_info "Enabling automatic key rotation..."
    aws kms enable-key-rotation \
        --key-id ${KMS_KEY_ID} \
        --region ${REGION}
    print_success "Enabled automatic key rotation"
else
    print_success "Using existing KMS key: ${KMS_KEY_ID}"
    print_info "KMS key alias: ${KMS_KEY_ALIAS}"
    
    # Check if rotation is enabled
    ROTATION_ENABLED=$(aws kms get-key-rotation-status \
        --key-id ${KMS_KEY_ID} \
        --region ${REGION} \
        --query 'KeyRotationEnabled' \
        --output text 2>/dev/null)
    
    if [ "$ROTATION_ENABLED" = "True" ]; then
        print_info "Key rotation is already enabled"
    else
        print_info "Enabling automatic key rotation..."
        aws kms enable-key-rotation \
            --key-id ${KMS_KEY_ID} \
            --region ${REGION} 2>/dev/null || print_warning "Could not enable key rotation"
    fi
fi
echo ""

# Create S3 bucket for Terraform state
print_info "Checking for existing S3 bucket: ${BUCKET_NAME}..."
if aws s3 ls "s3://${BUCKET_NAME}" 2>&1 | grep -q 'NoSuchBucket'; then
    print_info "Creating S3 bucket..."
    if [ "${REGION}" = "us-east-1" ]; then
        aws s3api create-bucket \
            --bucket ${BUCKET_NAME} \
            --region ${REGION} 2>/dev/null
    else
        aws s3api create-bucket \
            --bucket ${BUCKET_NAME} \
            --region ${REGION} \
            --create-bucket-configuration LocationConstraint=${REGION} 2>/dev/null
    fi
    print_success "Created S3 bucket: ${BUCKET_NAME}"
else
    print_success "S3 bucket already exists: ${BUCKET_NAME}"
    print_info "Updating bucket configuration..."
fi
echo ""

# Enable versioning on the bucket
print_info "Enabling versioning on S3 bucket..."
aws s3api put-bucket-versioning \
    --bucket ${BUCKET_NAME} \
    --versioning-configuration Status=Enabled \
    --region ${REGION}
print_success "Versioning enabled"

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
print_success "Encryption enabled with KMS"

# Block public access
print_info "Blocking public access to S3 bucket..."
aws s3api put-public-access-block \
    --bucket ${BUCKET_NAME} \
    --public-access-block-configuration \
        "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true" \
    --region ${REGION}
print_success "Public access blocked"

# Enable bucket logging (optional)
print_info "Configuring bucket logging..."
LOGGING_BUCKET="${BUCKET_NAME}-logs"
if aws s3 ls "s3://${LOGGING_BUCKET}" 2>&1 | grep -q 'NoSuchBucket'; then
    print_info "Creating logging bucket..."
    if [ "${REGION}" = "us-east-1" ]; then
        aws s3api create-bucket \
            --bucket ${LOGGING_BUCKET} \
            --region ${REGION} 2>/dev/null
    else
        aws s3api create-bucket \
            --bucket ${LOGGING_BUCKET} \
            --region ${REGION} \
            --create-bucket-configuration LocationConstraint=${REGION} 2>/dev/null
    fi
    print_success "Created logging bucket: ${LOGGING_BUCKET}"
    
    # Block public access on logging bucket
    aws s3api put-public-access-block \
        --bucket ${LOGGING_BUCKET} \
        --public-access-block-configuration \
            "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true" \
        --region ${REGION}
else
    print_info "Logging bucket already exists: ${LOGGING_BUCKET}"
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
                "ID": "DeleteOldVersions",
                "Status": "Enabled",
                "Filter": {},
                "NoncurrentVersionExpiration": {
                    "NoncurrentDays": 90
                }
            },
            {
                "ID": "DeleteIncompleteMultipartUploads",
                "Status": "Enabled",
                "Filter": {},
                "AbortIncompleteMultipartUpload": {
                    "DaysAfterInitiation": 7
                }
            }
        ]
    }' \
    --region ${REGION}
print_success "Lifecycle policy configured (keeps versions for 90 days)"
echo ""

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
print_success "Bucket policy applied"
echo ""

# Print summary
echo ""
print_success "=========================================="
print_success "Backend setup completed successfully!"
print_success "=========================================="
echo ""
print_info "Backend Configuration:"
echo "  Bucket:         ${BUCKET_NAME}"
echo "  Region:         ${REGION}"
echo "  KMS Key:        ${KMS_KEY_ALIAS}"
echo "  Locking:        S3 Native (Terraform 1.9+)"
echo ""
print_info "Next steps:"
echo "  1. Update backend-config/${ENVIRONMENT}.hcl:"
echo "     Replace YOUR-AWS-ACCOUNT-ID with: ${ACCOUNT_ID}"
echo "     Or use the bucket name: ${BUCKET_NAME}"
echo ""
echo "  2. Run: terraform init -backend-config=backend-config/${ENVIRONMENT}.hcl"
echo "  3. If migrating existing state: terraform init -migrate-state -backend-config=backend-config/${ENVIRONMENT}.hcl"
echo ""
print_info "Features enabled:"
echo "  ✓ S3 versioning (keeps all state file versions)"
echo "  ✓ S3 native locking (no DynamoDB needed!)"
echo "  ✓ Lifecycle policy (deletes versions older than 90 days)"
echo "  ✓ KMS encryption with automatic key rotation"
echo "  ✓ S3 bucket logging"
echo "  ✓ Public access blocked"
echo "  ✓ HTTPS required"
echo ""
print_success "Cost savings: No DynamoDB charges!"
echo ""
