# Getting Started with EKS Advanced Cluster

Complete guide to get your production-ready EKS cluster up and running.

## What You're Building

A production-grade EKS cluster with:
- ✅ 20+ enterprise features
- ✅ Complete monitoring and observability
- ✅ Advanced security and compliance
- ✅ Automated backups and disaster recovery
- ✅ GitOps continuous delivery
- ✅ Cost optimization tools
- ✅ High availability and autoscaling

**Deployment time:** ~30 minutes  
**Estimated cost:** $610-1350/month (full setup) or $250-400/month (minimal)

---

## Step 1: Prerequisites (5 minutes)

### Install Required Tools

**macOS:**
```bash
brew install terraform kubectl helm awscli
```

**Linux:**
```bash
# Terraform
wget https://releases.hashicorp.com/terraform/1.9.0/terraform_1.9.0_linux_amd64.zip
unzip terraform_1.9.0_linux_amd64.zip
sudo mv terraform /usr/local/bin/

# kubectl
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl

# Helm
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

# AWS CLI
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install
```

### Verify Versions

```bash
terraform version  # Should be >= 1.9.0
kubectl version --client  # Should be >= 1.28
helm version  # Should be >= 3.12
aws --version  # Should be >= 2.x
```

### Configure AWS Credentials

```bash
aws configure
# Enter your AWS Access Key ID
# Enter your AWS Secret Access Key
# Enter your default region (e.g., ap-southeast-2)
# Enter your default output format (json)

# Verify
aws sts get-caller-identity
```

---

## Step 2: Choose Your Configuration (2 minutes)

### Option A: Full Production Setup (Recommended)

All features enabled for production use.

**Create `terraform.tfvars`:**
```hcl
# Basic Configuration
cluster_name    = "my-eks-cluster"
region          = "ap-southeast-2"
environment     = "production"

# Network Configuration
vpc_cidr        = "10.0.0.0/16"
private_subnets = ["10.0.10.0/24", "10.0.11.0/24", "10.0.12.0/24"]
public_subnets  = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]

# Node Configuration
node_groups = {
  general = {
    desired_size   = 5
    min_size       = 3
    max_size       = 20
    instance_types = ["t3.xlarge"]
    capacity_type  = "ON_DEMAND"
  }
  spot = {
    desired_size   = 3
    min_size       = 0
    max_size       = 10
    instance_types = ["t3.large", "t3a.large"]
    capacity_type  = "SPOT"
  }
}

# All features enabled (default)
enable_prometheus_stack = true
enable_loki_stack       = true
enable_fluent_bit       = true
enable_tempo            = true
enable_falco            = true
enable_trivy_operator   = true
enable_external_secrets = true
enable_sealed_secrets   = true
enable_velero           = true
enable_argocd           = true
enable_aws_load_balancer_controller = true
enable_nginx_ingress    = true
enable_cert_manager     = true
enable_external_dns     = true
enable_karpenter        = true
enable_keda             = true
enable_kubecost         = true
enable_kyverno          = true

# DNS Configuration (update with your domain)
external_dns_domain_filters = ["example.com"]

# Backup Schedule
velero_backup_schedule = "0 2 * * *"  # Daily at 2 AM

# Tags
tags = {
  Project     = "EKS-Advanced"
  Environment = "production"
  ManagedBy   = "Terraform"
}
```

**Cost:** ~$610-1350/month

### Option B: Development/Testing Setup

Minimal features for development and testing.

**Create `terraform.tfvars`:**
```hcl
# Basic Configuration
cluster_name    = "my-eks-dev"
region          = "ap-southeast-2"
environment     = "dev"

# Network Configuration
vpc_cidr        = "10.0.0.0/16"
single_nat_gateway = true  # Cost savings

# Node Configuration
node_groups = {
  general = {
    desired_size   = 2
    min_size       = 1
    max_size       = 5
    instance_types = ["t3.medium"]
    capacity_type  = "SPOT"  # Cost savings
  }
}

# Essential features only
enable_prometheus_stack = true
enable_loki_stack       = true
enable_fluent_bit       = false
enable_tempo            = false
enable_falco            = true
enable_trivy_operator   = true
enable_external_secrets = false
enable_sealed_secrets   = true
enable_velero           = true
enable_argocd           = false
enable_aws_load_balancer_controller = true
enable_nginx_ingress    = false
enable_cert_manager     = false
enable_external_dns     = false
enable_karpenter        = false
enable_keda             = false
enable_kubecost         = false
enable_kyverno          = true

tags = {
  Project     = "EKS-Advanced"
  Environment = "dev"
  ManagedBy   = "Terraform"
}
```

**Cost:** ~$250-400/month

### Option C: Custom Configuration

Copy one of the above and customize based on your needs. See [variables.tf](variables.tf) for all options.

---

## Step 3: Setup Backend (Optional but Recommended) (3 minutes)

Using S3 backend enables state sharing and locking.

### Automatic Setup (Easiest)

```bash
# Run the setup script
./scripts/setup-backend-s3-native.sh dev ap-southeast-2

# This creates:
# - S3 bucket for state storage
# - KMS key for encryption
# - Backend configuration file
```

### Initialize with Backend

```bash
terraform init -backend-config=backend-config/dev.hcl
```

### Skip Backend (Testing Only)

```bash
# Just initialize without backend
terraform init
```

**Note:** S3 backend uses native locking (Terraform 1.9+) - no DynamoDB required!

---

## Step 4: Deploy Infrastructure (30 minutes)

### Review the Plan

```bash
# See what will be created
terraform plan

# Review the output carefully:
# - Number of resources to create
# - Estimated costs
# - Configuration values
```

### Deploy

```bash
# Deploy everything
terraform apply

# Or auto-approve (use with caution)
terraform apply -auto-approve
```

**What happens during deployment:**
1. VPC and networking (2-3 minutes)
2. EKS cluster creation (15-20 minutes)
3. Node groups (5-7 minutes)
4. Helm releases (5-10 minutes)

**Total time:** ~30-45 minutes

### Monitor Progress

```bash
# In another terminal, watch resources being created
watch -n 5 'terraform state list | wc -l'

# Or check AWS console
# - CloudFormation stacks
# - EKS cluster status
# - EC2 instances
```

---

## Step 5: Configure Access (1 minute)

### Update kubeconfig

```bash
aws eks update-kubeconfig --region ap-southeast-2 --name my-eks-cluster
```

### Verify Access

```bash
# Check cluster connection
kubectl cluster-info

# Check nodes
kubectl get nodes

# Should see nodes in Ready state
```

---

## Step 6: Verify Deployment (5 minutes)

### Quick Health Check

```bash
# Check all pods
kubectl get pods -A

# Check core components
kubectl get pods -n kube-system      # Cilium, CoreDNS
kubectl get pods -n istio-system     # Istio
kubectl get pods -n monitoring       # Prometheus, Grafana
kubectl get pods -n logging          # Loki, Fluent Bit

# All pods should be Running or Completed
```

### Access Dashboards

**Grafana (Monitoring):**
```bash
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
# Open: http://localhost:3000
# Login: admin / changeme
```

**ArgoCD (GitOps):**
```bash
kubectl port-forward -n argocd svc/argocd-server 8080:443
# Open: https://localhost:8080
# Get password:
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
```

**Kubecost (Cost Management):**
```bash
kubectl port-forward -n kubecost svc/kubecost-cost-analyzer 9090:9090
# Open: http://localhost:9090
```

### Run Verification Tests

```bash
# Test DNS
kubectl run -it --rm debug --image=busybox --restart=Never -- nslookup kubernetes.default

# Test pod-to-pod communication
kubectl run nginx --image=nginx
kubectl run busybox --image=busybox --rm -it --restart=Never -- wget -O- http://nginx

# Check Cilium status
kubectl -n kube-system exec -it ds/cilium -- cilium status

# Check Istio
istioctl verify-install
```

---

## Step 7: Post-Deployment Configuration (10 minutes)

### Change Default Passwords

```bash
# Grafana - via UI at http://localhost:3000
# Login with admin/changeme, then change password

# ArgoCD - via CLI
argocd login localhost:8080
argocd account update-password
```

### Configure Alerts

```bash
# Edit AlertManager configuration
kubectl edit configmap -n monitoring alertmanager-kube-prometheus-stack-alertmanager

# Add your notification channels (Slack, PagerDuty, etc.)
```

### Test Backups

```bash
# Install Velero CLI
brew install velero

# Check backup schedule
velero schedule get

# Create test backup
velero backup create test-backup --include-namespaces default

# Verify backup
velero backup describe test-backup
```

### Apply Network Policies

```bash
# Apply default network policies
kubectl apply -f manifests/network-policies/

# Verify
kubectl get networkpolicies -A
```

### Configure DNS (if using external-dns)

```bash
# Update terraform.tfvars with your domain
external_dns_domain_filters = ["yourdomain.com"]

# Apply changes
terraform apply

# external-dns will automatically manage DNS records
```

---

## Step 8: Deploy Your First Application (5 minutes)

### Create Namespace

```bash
kubectl create namespace myapp
kubectl label namespace myapp istio-injection=enabled
```

### Deploy Application

```bash
# Example: Deploy a simple app
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
  namespace: myapp
spec:
  replicas: 3
  selector:
    matchLabels:
      app: myapp
  template:
    metadata:
      labels:
        app: myapp
    spec:
      containers:
      - name: nginx
        image: nginx:latest
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: myapp
  namespace: myapp
spec:
  selector:
    app: myapp
  ports:
  - port: 80
    targetPort: 80
  type: ClusterIP
EOF
```

### Verify Deployment

```bash
# Check pods
kubectl get pods -n myapp

# Check service
kubectl get svc -n myapp

# Test access
kubectl run -it --rm debug --image=busybox --restart=Never -- wget -O- http://myapp.myapp.svc.cluster.local
```

### Create Ingress (Optional)

```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: myapp
  namespace: myapp
  annotations:
    kubernetes.io/ingress.class: nginx
spec:
  rules:
  - host: myapp.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: myapp
            port:
              number: 80
EOF
```

---

## Step 9: Set Up GitOps (Optional) (10 minutes)

### Install ArgoCD CLI

```bash
brew install argocd
```

### Login to ArgoCD

```bash
# Port-forward
kubectl port-forward -n argocd svc/argocd-server 8080:443 &

# Get password
ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)

# Login
argocd login localhost:8080 --username admin --password $ARGOCD_PASSWORD --insecure
```

### Create Application

```bash
argocd app create myapp \
  --repo https://github.com/yourusername/yourrepo \
  --path k8s \
  --dest-server https://kubernetes.default.svc \
  --dest-namespace myapp \
  --sync-policy automated \
  --auto-prune \
  --self-heal
```

### Sync Application

```bash
argocd app sync myapp
argocd app get myapp
```

---

## Step 10: Monitor and Optimize (Ongoing)

### Daily Tasks

```bash
# Check cluster health
kubectl get nodes
kubectl get pods -A | grep -v Running

# Check Grafana dashboards
# - Kubernetes Cluster Overview
# - Node Metrics
# - Pod Metrics

# Review Kubecost for costs
# Open: http://localhost:9090
```

### Weekly Tasks

```bash
# Review security scans
kubectl get vulnerabilityreports -A

# Check backup status
velero backup get

# Review policy reports
kubectl get policyreport -A

# Check resource utilization
kubectl top nodes
kubectl top pods -A
```

### Monthly Tasks

```bash
# Review and optimize costs in Kubecost
# Update Helm charts
# Review and update policies
# Test disaster recovery
```

---

## Common Operations

### Scale Node Group

```bash
# Update terraform.tfvars
node_groups = {
  general = {
    desired_size = 7  # Changed from 5
    min_size     = 3
    max_size     = 20
    instance_types = ["t3.xlarge"]
  }
}

# Apply
terraform apply
```

### Add New Feature

```bash
# Update terraform.tfvars
enable_chaos_mesh = true

# Apply
terraform apply

# Verify
kubectl get pods -n chaos-mesh
```

### Backup Namespace

```bash
velero backup create myapp-backup --include-namespaces myapp
```

### Restore Namespace

```bash
velero restore create --from-backup myapp-backup
```

### View Logs

```bash
# Via kubectl
kubectl logs <pod-name> -n <namespace>

# Via Grafana (Loki)
# Open Grafana > Explore > Select Loki datasource

# Via CloudWatch (if Fluent Bit enabled)
aws logs tail /aws/eks/my-eks-cluster/application --follow
```

---

## Troubleshooting

### Pods Not Starting

```bash
# Check pod status
kubectl describe pod <pod-name> -n <namespace>

# Check events
kubectl get events -n <namespace> --sort-by='.lastTimestamp'

# Check logs
kubectl logs <pod-name> -n <namespace>
```

### Helm Release Failed

```bash
# List releases
helm list -A

# Get release details
helm get all <release-name> -n <namespace>

# Check values
helm get values <release-name> -n <namespace>

# Rollback
helm rollback <release-name> -n <namespace>
```

### Terraform Errors

```bash
# Refresh state
terraform refresh

# Check state
terraform state list

# Re-run apply
terraform apply
```

### Node Issues

```bash
# Check node status
kubectl get nodes -o wide

# Describe node
kubectl describe node <node-name>

# Check autoscaler logs
kubectl logs -n kube-system -l app.kubernetes.io/name=cluster-autoscaler
```

**For more troubleshooting:** See [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)

---

## Cleanup

### Destroy Cluster

```bash
# Destroy all resources
terraform destroy

# Confirm by typing 'yes'
```

### Clean Up Backend (if used)

```bash
# Delete S3 bucket
aws s3 rb s3://my-eks-cluster-terraform-state-dev --force

# Schedule KMS key deletion
aws kms schedule-key-deletion --key-id <key-id> --pending-window-in-days 7
```

---

## Next Steps

### Learn More

- **[DOCUMENTATION-INDEX.md](DOCUMENTATION-INDEX.md)** - Complete documentation guide
- **[docs/ADVANCED-FEATURES.md](docs/ADVANCED-FEATURES.md)** - Detailed feature documentation
- **[FEATURES-QUICK-REFERENCE.md](FEATURES-QUICK-REFERENCE.md)** - Command reference
- **[docs/OPERATIONS.md](docs/OPERATIONS.md)** - Day-to-day operations

### Production Readiness

- [ ] Change all default passwords
- [ ] Configure AlertManager notifications
- [ ] Set up DNS with external-dns
- [ ] Configure TLS certificates with cert-manager
- [ ] Test backup and restore procedures
- [ ] Review and enforce security policies
- [ ] Set up cost alerts in Kubecost
- [ ] Configure log retention policies
- [ ] Document runbooks
- [ ] Train team on operations

### Advanced Topics

- **Multi-cluster management** with ArgoCD
- **Service mesh** advanced features with Istio
- **Chaos engineering** with Chaos Mesh
- **Custom operators** development
- **Advanced autoscaling** with Karpenter
- **Cost optimization** strategies

---

## Support

### Documentation

- **Quick Start:** [QUICK-START.md](QUICK-START.md)
- **Full Index:** [DOCUMENTATION-INDEX.md](DOCUMENTATION-INDEX.md)
- **Troubleshooting:** [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)
- **Operations:** [docs/OPERATIONS.md](docs/OPERATIONS.md)

### Getting Help

1. Check documentation
2. Review logs and events
3. Check Helm release status
4. Verify resource availability
5. Review AWS service quotas

---

## Summary

You now have a production-ready EKS cluster with:

✅ **Monitoring** - Prometheus, Grafana, Loki, Tempo  
✅ **Security** - Falco, Trivy, OPA, Kyverno  
✅ **Backup** - Velero with automated backups  
✅ **GitOps** - ArgoCD for continuous delivery  
✅ **Ingress** - AWS LB Controller, NGINX  
✅ **Autoscaling** - Karpenter, KEDA  
✅ **Cost Management** - Kubecost  
✅ **Service Mesh** - Istio with mTLS  
✅ **Networking** - Cilium CNI  

**Total deployment time:** ~1 hour  
**Ongoing management:** ~1-2 hours/week  

**Congratulations! Your cluster is ready for production workloads.**

---

**Questions?** Check [DOCUMENTATION-INDEX.md](DOCUMENTATION-INDEX.md) for complete documentation.
