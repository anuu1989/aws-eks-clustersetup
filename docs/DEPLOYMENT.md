# Deployment Guide

This guide walks you through deploying the EKS cluster with all advanced features.

## Prerequisites

### Required Tools

1. **AWS CLI** (v2.x or later)
   ```bash
   aws --version
   ```

2. **Terraform** (v1.5.0 or later)
   ```bash
   terraform version
   ```

3. **kubectl** (v1.28 or later)
   ```bash
   kubectl version --client
   ```

4. **helm** (v3.12 or later)
   ```bash
   helm version
   ```

5. **istioctl** (v1.20 or later)
   ```bash
   istioctl version
   ```

### AWS Credentials

Ensure your AWS credentials are configured:

```bash
aws configure
# Or use environment variables
export AWS_ACCESS_KEY_ID="your-access-key"
export AWS_SECRET_ACCESS_KEY="your-secret-key"
export AWS_DEFAULT_REGION="ap-southeast-2"
```

### IAM Permissions

Your AWS user/role needs permissions for:
- VPC and networking resources
- EKS cluster management
- EC2 instances and Auto Scaling groups
- IAM roles and policies
- KMS keys
- CloudWatch logs
- S3 (for Terraform state)

## Deployment Steps

### 1. Clone and Configure

```bash
# Clone the repository
git clone <repository-url>
cd eks-infrastructure

# Review and customize variables
cp environments/dev.tfvars terraform.tfvars
vim terraform.tfvars
```

### 2. Configure Backend (Optional but Recommended)

Edit `versions.tf` to configure S3 backend:

```hcl
backend "s3" {
  bucket         = "your-terraform-state-bucket"
  key            = "eks-cluster/terraform.tfstate"
  region         = "ap-southeast-2"
  encrypt        = true
  dynamodb_table = "terraform-state-lock"
}
```

Create the S3 bucket and DynamoDB table:

```bash
# Create S3 bucket
aws s3 mb s3://your-terraform-state-bucket --region ap-southeast-2

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket your-terraform-state-bucket \
  --versioning-configuration Status=Enabled

# Create DynamoDB table for state locking
aws dynamodb create-table \
  --table-name terraform-state-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region ap-southeast-2
```

### 3. Initialize Terraform

```bash
terraform init
```

### 4. Plan Deployment

```bash
terraform plan -var-file="environments/dev.tfvars" -out=tfplan
```

Review the plan carefully. You should see resources for:
- VPC with public/private subnets
- NAT Gateways
- EKS cluster
- Managed node groups
- Security groups
- IAM roles and policies
- KMS keys
- Helm releases (Cilium, Istio, OPA Gatekeeper, etc.)

### 5. Apply Configuration

```bash
terraform apply tfplan
```

This will take approximately 20-30 minutes. The process includes:
- Creating VPC and networking (5 min)
- Creating EKS cluster (10-15 min)
- Creating node groups (5-10 min)
- Installing Helm charts (5-10 min)

### 6. Configure kubectl

```bash
aws eks update-kubeconfig --region ap-southeast-2 --name <cluster-name>
```

Verify connectivity:

```bash
kubectl get nodes
kubectl get pods --all-namespaces
```

## Post-Deployment Verification

### 1. Verify Cilium

```bash
# Check Cilium status
kubectl -n kube-system get pods -l k8s-app=cilium

# Detailed status
kubectl -n kube-system exec -it ds/cilium -- cilium status

# Check connectivity
kubectl -n kube-system exec -it ds/cilium -- cilium connectivity test
```

### 2. Verify Istio

```bash
# Check Istio components
kubectl get pods -n istio-system
kubectl get pods -n istio-ingress
kubectl get pods -n istio-egress

# Verify Istio installation
istioctl verify-install

# Check ingress gateway
kubectl get svc -n istio-ingress
```

### 3. Verify OPA Gatekeeper

```bash
# Check Gatekeeper pods
kubectl get pods -n gatekeeper-system

# List constraint templates
kubectl get constrainttemplates

# Apply constraint templates
kubectl apply -f manifests/opa-policies/

# Verify constraints
kubectl get constraints
```

### 4. Verify EBS CSI Driver

```bash
# Check CSI driver pods
kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-ebs-csi-driver

# Create a test PVC
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: test-pvc
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 10Gi
  storageClassName: gp3
EOF

# Verify PVC is bound
kubectl get pvc test-pvc
```

### 5. Verify Sample Operator

```bash
# Check operator pods
kubectl get pods -n sample-operator

# Apply CRD
kubectl apply -f manifests/sample-operator/crd.yaml

# Create sample resource
kubectl apply -f manifests/sample-operator/example-cr.yaml

# Check custom resource
kubectl get sampleresources
```

### 6. Apply Network Policies

```bash
# Apply network policies
kubectl apply -f manifests/network-policies/

# Verify policies
kubectl get networkpolicies
```

## Access Dashboards

### Hubble UI (Cilium Observability)

```bash
kubectl port-forward -n kube-system svc/hubble-ui 12000:80
```

Access at: http://localhost:12000

### Kiali (Istio Dashboard)

```bash
kubectl port-forward -n istio-system svc/kiali-server 20001:20001
```

Access at: http://localhost:20001

### Istio Ingress Gateway

```bash
# Get the load balancer hostname
kubectl get svc -n istio-ingress istio-ingress \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
```

## Troubleshooting

### Cluster Not Accessible

```bash
# Verify AWS credentials
aws sts get-caller-identity

# Update kubeconfig
aws eks update-kubeconfig --region ap-southeast-2 --name <cluster-name>

# Check cluster status
aws eks describe-cluster --name <cluster-name> --region ap-southeast-2
```

### Pods Not Starting

```bash
# Check pod status
kubectl get pods --all-namespaces

# Describe problematic pod
kubectl describe pod <pod-name> -n <namespace>

# Check logs
kubectl logs <pod-name> -n <namespace>
```

### Cilium Issues

```bash
# Check Cilium logs
kubectl -n kube-system logs -l k8s-app=cilium

# Run connectivity test
kubectl -n kube-system exec -it ds/cilium -- cilium connectivity test
```

### Istio Issues

```bash
# Check Istio status
istioctl analyze

# Check proxy status
istioctl proxy-status

# Check configuration
istioctl proxy-config cluster <pod-name>.<namespace>
```

## Cleanup

To destroy all resources:

```bash
# Delete Kubernetes resources first
kubectl delete -f manifests/sample-operator/example-cr.yaml
kubectl delete -f manifests/opa-policies/
kubectl delete -f manifests/network-policies/

# Destroy infrastructure
terraform destroy -var-file="environments/dev.tfvars"
```

## Next Steps

- Review [SECURITY.md](SECURITY.md) for security best practices
- Check [OPERATIONS.md](OPERATIONS.md) for day-2 operations
- See [TROUBLESHOOTING.md](TROUBLESHOOTING.md) for common issues
