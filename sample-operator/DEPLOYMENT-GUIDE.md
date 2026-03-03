# Sample Operator - Complete Deployment Guide

This guide provides step-by-step instructions for deploying the Sample Operator to your Kubernetes cluster.

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Building the Operator](#building-the-operator)
3. [Deploying to EKS](#deploying-to-eks)
4. [Deploying to Other Clusters](#deploying-to-other-clusters)
5. [Verification](#verification)
6. [Creating Sample Resources](#creating-sample-resources)
7. [Monitoring](#monitoring)
8. [Upgrading](#upgrading)
9. [Uninstalling](#uninstalling)
10. [Troubleshooting](#troubleshooting)

## Prerequisites

### Required Tools

```bash
# Go 1.21+
go version

# Docker
docker version

# kubectl
kubectl version --client

# AWS CLI (for EKS)
aws --version

# (Optional) kubebuilder
kubebuilder version
```

### Kubernetes Cluster

- Kubernetes 1.28+
- kubectl configured to access your cluster
- Sufficient permissions to create CRDs and ClusterRoles

### Container Registry

You'll need access to a container registry:
- Docker Hub
- Amazon ECR
- Google GCR
- Azure ACR
- Private registry

## Building the Operator

### Step 1: Clone and Setup

```bash
# Navigate to operator directory
cd sample-operator

# Download dependencies
go mod download

# Verify dependencies
go mod verify
```

### Step 2: Run Tests

```bash
# Run unit tests
make test

# Run with coverage
go test ./... -coverprofile=coverage.out

# View coverage
go tool cover -html=coverage.out
```

### Step 3: Build Binary

```bash
# Build for your platform
make build

# Binary will be in bin/manager
./bin/manager --help
```

### Step 4: Build Docker Image

#### For Docker Hub

```bash
# Set your Docker Hub username
export DOCKER_USERNAME=your-username

# Build image
make docker-build IMG=${DOCKER_USERNAME}/sample-operator:v1.0.0

# Login to Docker Hub
docker login

# Push image
make docker-push IMG=${DOCKER_USERNAME}/sample-operator:v1.0.0
```

#### For Amazon ECR

```bash
# Set variables
export AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export AWS_REGION=ap-southeast-2
export ECR_REPO=${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/sample-operator

# Create ECR repository
aws ecr create-repository \
  --repository-name sample-operator \
  --region ${AWS_REGION}

# Login to ECR
aws ecr get-login-password --region ${AWS_REGION} | \
  docker login --username AWS --password-stdin ${ECR_REPO}

# Build and push
make docker-build IMG=${ECR_REPO}:v1.0.0
make docker-push IMG=${ECR_REPO}:v1.0.0
```

## Deploying to EKS

### Step 1: Configure kubectl for EKS

```bash
# Update kubeconfig
aws eks update-kubeconfig \
  --region ap-southeast-2 \
  --name your-cluster-name

# Verify connection
kubectl get nodes
```

### Step 2: Create IAM Role for Service Account (IRSA)

```bash
# Get OIDC provider
export OIDC_PROVIDER=$(aws eks describe-cluster \
  --name your-cluster-name \
  --query "cluster.identity.oidc.issuer" \
  --output text | sed -e "s/^https:\/\///")

# Create trust policy
cat > trust-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::${AWS_ACCOUNT_ID}:oidc-provider/${OIDC_PROVIDER}"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "${OIDC_PROVIDER}:sub": "system:serviceaccount:sample-operator-system:sample-operator-controller-manager",
          "${OIDC_PROVIDER}:aud": "sts.amazonaws.com"
        }
      }
    }
  ]
}
EOF

# Create IAM role
aws iam create-role \
  --role-name sample-operator-role \
  --assume-role-policy-document file://trust-policy.json

# Attach policies (if operator needs AWS access)
# aws iam attach-role-policy \
#   --role-name sample-operator-role \
#   --policy-arn arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess
```

### Step 3: Update Service Account

```bash
# Add annotation to service account
kubectl annotate serviceaccount \
  sample-operator-controller-manager \
  -n sample-operator-system \
  eks.amazonaws.com/role-arn=arn:aws:iam::${AWS_ACCOUNT_ID}:role/sample-operator-role
```

### Step 4: Install CRDs

```bash
# Apply CRDs
kubectl apply -f config/crd/bases/sample.example.com_sampleresources.yaml

# Verify CRD installation
kubectl get crd sampleresources.sample.example.com
```

### Step 5: Create Namespace

```bash
# Create namespace
kubectl create namespace sample-operator-system

# Label namespace for Istio (if using)
kubectl label namespace sample-operator-system istio-injection=enabled
```

### Step 6: Deploy RBAC

```bash
# Apply service account
kubectl apply -f config/rbac/service_account.yaml

# Apply cluster role
kubectl apply -f config/rbac/role.yaml

# Apply cluster role binding
kubectl apply -f config/rbac/role_binding.yaml

# Verify RBAC
kubectl get clusterrole sample-operator-manager-role
kubectl get clusterrolebinding sample-operator-manager-rolebinding
```

### Step 7: Deploy Operator

```bash
# Update image in deployment
export IMG=${ECR_REPO}:v1.0.0
sed -i "s|image: sample-operator:latest|image: ${IMG}|g" config/manager/manager.yaml

# Apply deployment
kubectl apply -f config/manager/manager.yaml

# Wait for deployment
kubectl wait --for=condition=available --timeout=300s \
  deployment/sample-operator-controller-manager \
  -n sample-operator-system
```

### Step 8: Verify Deployment

```bash
# Check pods
kubectl get pods -n sample-operator-system

# Check logs
kubectl logs -n sample-operator-system \
  -l control-plane=controller-manager \
  --tail=50

# Check metrics
kubectl port-forward -n sample-operator-system \
  deployment/sample-operator-controller-manager 8080:8080 &
curl http://localhost:8080/metrics
```

## Deploying to Other Clusters

### Minikube

```bash
# Start minikube
minikube start --kubernetes-version=v1.29.0

# Build image in minikube
eval $(minikube docker-env)
make docker-build IMG=sample-operator:v1.0.0

# Deploy
kubectl apply -f config/crd/bases/
kubectl apply -f config/rbac/
kubectl apply -f config/manager/manager.yaml
```

### Kind (Kubernetes in Docker)

```bash
# Create cluster
kind create cluster --name operator-test

# Load image into kind
kind load docker-image sample-operator:v1.0.0 --name operator-test

# Deploy
kubectl apply -f config/crd/bases/
kubectl apply -f config/rbac/
kubectl apply -f config/manager/manager.yaml
```

### GKE (Google Kubernetes Engine)

```bash
# Get credentials
gcloud container clusters get-credentials your-cluster --region us-central1

# Build and push to GCR
export PROJECT_ID=$(gcloud config get-value project)
make docker-build IMG=gcr.io/${PROJECT_ID}/sample-operator:v1.0.0
docker push gcr.io/${PROJECT_ID}/sample-operator:v1.0.0

# Deploy
kubectl apply -f config/crd/bases/
kubectl apply -f config/rbac/
kubectl apply -f config/manager/manager.yaml
```

## Verification

### Check Operator Status

```bash
# Pod status
kubectl get pods -n sample-operator-system -o wide

# Deployment status
kubectl get deployment -n sample-operator-system

# Events
kubectl get events -n sample-operator-system --sort-by='.lastTimestamp'
```

### Check CRD

```bash
# List CRDs
kubectl get crd | grep sample

# Describe CRD
kubectl describe crd sampleresources.sample.example.com

# Check API resources
kubectl api-resources | grep sample
```

### Check RBAC

```bash
# Verify service account
kubectl get sa -n sample-operator-system

# Check permissions
kubectl auth can-i create deployments \
  --as=system:serviceaccount:sample-operator-system:sample-operator-controller-manager

kubectl auth can-i create sampleresources \
  --as=system:serviceaccount:sample-operator-system:sample-operator-controller-manager
```

### Health Checks

```bash
# Port forward
kubectl port-forward -n sample-operator-system \
  deployment/sample-operator-controller-manager 8081:8081 &

# Check health
curl http://localhost:8081/healthz
curl http://localhost:8081/readyz
```

## Creating Sample Resources

### Basic Example

```bash
# Create sample resource
cat <<EOF | kubectl apply -f -
apiVersion: sample.example.com/v1alpha1
kind: SampleResource
metadata:
  name: nginx-example
  namespace: default
spec:
  replicas: 3
  image: nginx:1.25-alpine
  port: 80
EOF

# Watch creation
kubectl get sampleresource nginx-example -w

# Check created resources
kubectl get deployment nginx-example
kubectl get service nginx-example
kubectl get pods -l app=nginx-example
```

### Advanced Example

```bash
# Create with resources and env vars
cat <<EOF | kubectl apply -f -
apiVersion: sample.example.com/v1alpha1
kind: SampleResource
metadata:
  name: webapp
  namespace: default
spec:
  replicas: 5
  image: nginx:1.25-alpine
  port: 8080
  resources:
    requests:
      cpu: "100m"
      memory: "128Mi"
    limits:
      cpu: "500m"
      memory: "512Mi"
  env:
    - name: ENVIRONMENT
      value: "production"
    - name: LOG_LEVEL
      value: "info"
EOF
```

### Check Status

```bash
# Get resource status
kubectl get sampleresource webapp -o yaml

# Check conditions
kubectl get sampleresource webapp -o jsonpath='{.status.conditions}'

# Check phase
kubectl get sampleresource webapp -o jsonpath='{.status.phase}'
```

## Monitoring

### Prometheus Metrics

```bash
# Port forward metrics
kubectl port-forward -n sample-operator-system \
  deployment/sample-operator-controller-manager 8080:8080

# View metrics
curl http://localhost:8080/metrics | grep sample_
```

### Logs

```bash
# Follow logs
kubectl logs -n sample-operator-system \
  -l control-plane=controller-manager \
  -f

# Get logs from all replicas
kubectl logs -n sample-operator-system \
  -l control-plane=controller-manager \
  --all-containers=true \
  --tail=100
```

### Events

```bash
# Watch events
kubectl get events -n sample-operator-system -w

# Filter events
kubectl get events -n sample-operator-system \
  --field-selector involvedObject.kind=SampleResource
```

## Upgrading

### Rolling Update

```bash
# Build new version
make docker-build IMG=sample-operator:v1.1.0
make docker-push IMG=sample-operator:v1.1.0

# Update deployment
kubectl set image deployment/sample-operator-controller-manager \
  manager=sample-operator:v1.1.0 \
  -n sample-operator-system

# Watch rollout
kubectl rollout status deployment/sample-operator-controller-manager \
  -n sample-operator-system
```

### Blue-Green Deployment

```bash
# Deploy new version alongside old
kubectl apply -f config/manager/manager-v2.yaml

# Test new version
# ... testing ...

# Switch traffic
kubectl patch service sample-operator-controller-manager \
  -n sample-operator-system \
  -p '{"spec":{"selector":{"version":"v2"}}}'

# Remove old version
kubectl delete deployment sample-operator-controller-manager-v1 \
  -n sample-operator-system
```

## Uninstalling

### Remove Sample Resources

```bash
# Delete all sample resources
kubectl delete sampleresources --all --all-namespaces

# Wait for cleanup
kubectl get sampleresources --all-namespaces
```

### Remove Operator

```bash
# Delete deployment
kubectl delete -f config/manager/manager.yaml

# Delete RBAC
kubectl delete -f config/rbac/

# Delete CRDs
kubectl delete -f config/crd/bases/

# Delete namespace
kubectl delete namespace sample-operator-system
```

### Clean Up AWS Resources (if using IRSA)

```bash
# Delete IAM role
aws iam delete-role --role-name sample-operator-role

# Delete ECR repository
aws ecr delete-repository \
  --repository-name sample-operator \
  --force
```

## Troubleshooting

### Operator Pods Not Starting

```bash
# Check pod status
kubectl describe pod -n sample-operator-system \
  -l control-plane=controller-manager

# Check image pull
kubectl get events -n sample-operator-system | grep -i pull

# Check RBAC
kubectl auth can-i get pods \
  --as=system:serviceaccount:sample-operator-system:sample-operator-controller-manager \
  -n sample-operator-system
```

### CRD Issues

```bash
# Reinstall CRD
kubectl delete crd sampleresources.sample.example.com
kubectl apply -f config/crd/bases/

# Check CRD status
kubectl get crd sampleresources.sample.example.com -o yaml
```

### Resource Not Reconciling

```bash
# Check operator logs
kubectl logs -n sample-operator-system \
  -l control-plane=controller-manager \
  --tail=100

# Check resource events
kubectl describe sampleresource <name>

# Check finalizers
kubectl get sampleresource <name> -o jsonpath='{.metadata.finalizers}'
```

### Performance Issues

```bash
# Check resource usage
kubectl top pods -n sample-operator-system

# Increase resources
kubectl patch deployment sample-operator-controller-manager \
  -n sample-operator-system \
  -p '{"spec":{"template":{"spec":{"containers":[{"name":"manager","resources":{"limits":{"cpu":"1000m","memory":"1Gi"}}}]}}}}'
```

## Best Practices

1. **Use specific image tags** - Never use `latest` in production
2. **Set resource limits** - Prevent resource exhaustion
3. **Enable leader election** - For high availability
4. **Monitor metrics** - Set up Prometheus alerts
5. **Use IRSA** - For AWS access (no static credentials)
6. **Apply network policies** - Restrict network access
7. **Regular backups** - Backup CRs regularly
8. **Test upgrades** - Always test in non-prod first
9. **Document changes** - Keep deployment docs updated
10. **Security scanning** - Scan images for vulnerabilities

## Additional Resources

- [Operator SDK Documentation](https://sdk.operatorframework.io/)
- [Kubernetes Operators Book](https://www.oreilly.com/library/view/kubernetes-operators/9781492048039/)
- [Controller Runtime](https://github.com/kubernetes-sigs/controller-runtime)
- [Kubebuilder Book](https://book.kubebuilder.io/)
