# EKS Cluster Quick Start Guide

Get your production-ready EKS cluster with 20+ advanced features running in under 30 minutes.

## What You'll Get

A fully configured EKS cluster with:
- **Monitoring:** Prometheus, Grafana, Loki, Tempo
- **Security:** Falco, Trivy, OPA, Kyverno, Sealed Secrets
- **Backup:** Velero with automated daily backups
- **GitOps:** ArgoCD for continuous delivery
- **Ingress:** AWS LB Controller, NGINX, cert-manager
- **Autoscaling:** Cluster Autoscaler, Karpenter, KEDA
- **Cost Management:** Kubecost
- **Service Mesh:** Istio with mTLS
- **Networking:** Cilium CNI with network policies

## Prerequisites

```bash
# Install required tools
brew install terraform kubectl helm awscli

# Verify versions
terraform version  # >= 1.9.0
kubectl version --client  # >= 1.28
helm version  # >= 3.12
aws --version  # >= 2.x

# Configure AWS credentials
aws configure
```

## 5-Minute Setup

### 1. Clone and Configure

```bash
# Create your configuration
cat > terraform.tfvars <<EOF
cluster_name    = "my-eks-cluster"
region          = "ap-southeast-2"
environment     = "dev"

# Node configuration
node_groups = {
  general = {
    desired_size   = 3
    min_size       = 2
    max_size       = 10
    instance_types = ["t3.large"]
  }
}

# Enable all features (or customize as needed)
enable_prometheus_stack = true
enable_loki_stack       = true
enable_fluent_bit       = true
enable_tempo            = true
enable_falco            = true
enable_trivy_operator   = true
enable_velero           = true
enable_argocd           = true
enable_aws_load_balancer_controller = true
enable_nginx_ingress    = true
enable_cert_manager     = true
enable_karpenter        = true
enable_keda             = true
enable_kubecost         = true
enable_kyverno          = true
EOF
```

### 2. Setup Backend (Recommended)

```bash
# Create S3 backend with native locking (no DynamoDB!)
./scripts/setup-backend-s3-native.sh dev ap-southeast-2

# Initialize with backend
terraform init -backend-config=backend-config/dev.hcl
```

Or skip backend for testing:
```bash
terraform init
```

### 3. Deploy

```bash
# Review what will be created
terraform plan

# Deploy (takes ~30 minutes)
terraform apply -auto-approve

# Configure kubectl
aws eks update-kubeconfig --region ap-southeast-2 --name my-eks-cluster

# Verify cluster
kubectl get nodes
```

## Access Your Dashboards

### Grafana (Monitoring)
```bash
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
# Open: http://localhost:3000
# Login: admin / changeme
```

### ArgoCD (GitOps)
```bash
kubectl port-forward -n argocd svc/argocd-server 8080:443
# Open: https://localhost:8080
# Get password:
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
```

### Kubecost (Cost Management)
```bash
kubectl port-forward -n kubecost svc/kubecost-cost-analyzer 9090:9090
# Open: http://localhost:9090
```

## Quick Verification

```bash
# Check all components
kubectl get pods -A

# Verify core features
kubectl get nodes                    # Nodes ready
kubectl get pods -n kube-system      # Cilium running
kubectl get pods -n istio-system     # Istio running
kubectl get pods -n monitoring       # Prometheus/Grafana running
kubectl get pods -n logging          # Loki/Fluent Bit running
kubectl get pods -n argocd           # ArgoCD running

# Check backups
velero backup get  # Install: brew install velero
```

## Common Operations

### Deploy an Application

```bash
# Create namespace
kubectl create namespace myapp

# Deploy with Istio sidecar injection
kubectl label namespace myapp istio-injection=enabled

# Deploy your app
kubectl apply -f myapp.yaml -n myapp
```

### Create a Backup

```bash
# Manual backup
velero backup create myapp-backup --include-namespaces myapp

# View backups
velero backup get

# Restore
velero restore create --from-backup myapp-backup
```

### View Logs

```bash
# Via Grafana (Loki datasource)
# Or directly:
kubectl logs -n <namespace> <pod-name>

# CloudWatch Logs
aws logs tail /aws/eks/my-eks-cluster/application --follow
```

### Deploy with ArgoCD

```bash
# Install ArgoCD CLI
brew install argocd

# Login
argocd login localhost:8080

# Create application
argocd app create myapp \
  --repo https://github.com/myorg/myrepo \
  --path k8s \
  --dest-server https://kubernetes.default.svc \
  --dest-namespace default

# Sync
argocd app sync myapp
```

## Cost Optimization

### Minimal Setup (Save ~60%)
```hcl
# In terraform.tfvars
enable_tempo = false
enable_argocd = false
enable_karpenter = false
enable_kubecost = false
single_nat_gateway = true

node_groups = {
  general = {
    desired_size   = 2
    min_size       = 1
    max_size       = 5
    instance_types = ["t3.medium"]
  }
}
```

### Use Spot Instances
```hcl
node_groups = {
  spot = {
    desired_size   = 3
    min_size       = 2
    max_size       = 10
    instance_types = ["t3.large", "t3a.large"]
    capacity_type  = "SPOT"
  }
}
```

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

# Rollback
helm rollback <release-name> -n <namespace>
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

## Cleanup

```bash
# Destroy everything
terraform destroy -auto-approve

# Clean up backend (if used)
aws s3 rb s3://my-eks-cluster-terraform-state-dev --force
aws kms schedule-key-deletion --key-id <key-id> --pending-window-in-days 7
```

## Next Steps

1. **Change default passwords** (Grafana, ArgoCD)
2. **Configure alerts** in Prometheus/AlertManager
3. **Set up GitOps** workflows with ArgoCD
4. **Review security policies** in OPA and Kyverno
5. **Test backup/restore** procedures
6. **Configure DNS** with external-dns
7. **Set up TLS certificates** with cert-manager
8. **Review costs** in Kubecost

## Feature Flags Reference

Quick reference for enabling/disabling features:

```hcl
# Monitoring & Observability
enable_prometheus_stack = true   # Prometheus, Grafana, AlertManager
enable_loki_stack       = true   # Loki log aggregation
enable_fluent_bit       = true   # CloudWatch Logs integration
enable_tempo            = true   # Distributed tracing

# Security
enable_falco            = true   # Runtime security
enable_trivy_operator   = true   # Vulnerability scanning
enable_external_secrets = true   # AWS Secrets Manager integration
enable_sealed_secrets   = true   # Encrypted secrets in Git

# Backup & DR
enable_velero           = true   # Backup and restore
velero_backup_schedule  = "0 2 * * *"  # Daily at 2 AM

# GitOps
enable_argocd           = true   # ArgoCD (recommended)
enable_flux             = false  # Flux (alternative)

# Ingress & Networking
enable_aws_load_balancer_controller = true  # ALB/NLB
enable_nginx_ingress                = true  # NGINX Ingress
enable_cert_manager                 = true  # TLS certificates
enable_external_dns                 = true  # DNS management
external_dns_domain_filters         = []    # Your domains

# Autoscaling
enable_cluster_autoscaler = true   # Basic node autoscaling
enable_karpenter          = true   # Advanced node provisioning
enable_keda               = true   # Event-driven pod autoscaling

# Cost & Chaos
enable_kubecost           = true   # Cost monitoring
enable_chaos_mesh         = false  # Chaos engineering (use with caution)

# Policy
enable_opa_gatekeeper     = true   # OPA policies
enable_kyverno            = true   # Kyverno policies

# Core Features (always enabled)
enable_cilium             = true   # Cilium CNI
enable_istio              = true   # Istio service mesh
enable_ebs_csi_driver     = true   # EBS CSI driver
```

## Documentation

- **This Guide:** Quick start and common operations
- **[FEATURES-QUICK-REFERENCE.md](FEATURES-QUICK-REFERENCE.md):** Command reference
- **[docs/ADVANCED-FEATURES.md](docs/ADVANCED-FEATURES.md):** Detailed feature documentation
- **[DEPLOYMENT-CHECKLIST.md](DEPLOYMENT-CHECKLIST.md):** Complete deployment checklist
- **[docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md):** Troubleshooting guide

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                    AWS EKS Cluster (1.28)                       │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐         │
│  │   Cilium     │  │    Istio     │  │     OPA      │         │
│  │     CNI      │  │Service Mesh  │  │  Gatekeeper  │         │
│  └──────────────┘  └──────────────┘  └──────────────┘         │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │              Monitoring & Observability                 │   │
│  │  Prometheus │ Grafana │ Loki │ Tempo │ Fluent Bit     │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │                    Security                             │   │
│  │  Falco │ Trivy │ External Secrets │ Kyverno           │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │                 Ingress & Networking                    │   │
│  │  AWS LB Controller │ NGINX │ cert-manager │ external-dns│   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │              GitOps & Autoscaling                       │   │
│  │  ArgoCD │ Velero │ Karpenter │ KEDA │ Kubecost        │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
                              │
                              ▼
                    ┌──────────────────┐
                    │   AWS Services   │
                    │  S3 │ EBS │ IAM  │
                    │ Route53 │ KMS    │
                    └──────────────────┘
```

## Cost Estimate

**Full Setup (all features):** ~$610-1350/month
- Compute (5-10 t3.large nodes): $500-1000
- Storage (EBS): $50-100
- Data Transfer: $50-200
- S3 (backups/traces): $10-50

**Minimal Setup:** ~$250-400/month
- Compute (2-3 t3.medium nodes): $200-300
- Storage: $30-50
- Data Transfer: $20-50

## Support

**Issues?** Check these in order:
1. [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)
2. `kubectl get events -A --sort-by='.lastTimestamp'`
3. `helm list -A` to check release status
4. Pod logs: `kubectl logs <pod> -n <namespace>`

**Need help?** Review the comprehensive documentation:
- Feature details: [docs/ADVANCED-FEATURES.md](docs/ADVANCED-FEATURES.md)
- Commands: [FEATURES-QUICK-REFERENCE.md](FEATURES-QUICK-REFERENCE.md)
- Deployment: [DEPLOYMENT-CHECKLIST.md](DEPLOYMENT-CHECKLIST.md)

## Pro Tips

1. **Start with defaults** - All recommended features are enabled by default
2. **Use the backend** - S3 backend with native locking is production-ready
3. **Monitor costs** - Check Kubecost daily during first week
4. **Test backups** - Verify Velero backups work before going to production
5. **Change passwords** - Update Grafana and ArgoCD passwords immediately
6. **Use GitOps** - Let ArgoCD manage your applications
7. **Enable autoscaling** - Karpenter is faster and cheaper than Cluster Autoscaler
8. **Review policies** - Start with Audit mode, then switch to Enforce

---

**Ready to deploy?** Just run:
```bash
terraform init && terraform apply -auto-approve
```

That's it! Your production-ready EKS cluster will be ready in ~30 minutes.
