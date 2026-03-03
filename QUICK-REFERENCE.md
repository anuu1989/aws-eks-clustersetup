# Quick Reference Card

Essential commands and information for daily operations.

## Project Overview

**Type:** Production-ready EKS infrastructure with 20+ features  
**Terraform Version:** >= 1.9.0  
**Kubernetes Version:** 1.28  
**Provider:** AWS

## Quick Start

```bash
# 1. Initialize
terraform init -backend-config=backend-config/dev.hcl

# 2. Plan
terraform plan -var-file=environments/dev.tfvars

# 3. Apply
terraform apply -var-file=environments/dev.tfvars

# 4. Configure kubectl
aws eks update-kubeconfig --region ap-southeast-2 --name <cluster-name>
```

## File Locations

| What | Where |
|------|-------|
| Terraform configs | `*.tf` files in root |
| Environment configs | `environments/*.tfvars` |
| Backend configs | `backend-config/*.hcl` |
| Documentation | `docs/*.md` |
| Operator code | `sample-operator/` |
| Kubernetes manifests | `manifests/` |
| Scripts | `scripts/` |

## Documentation Quick Links

| Need | Document |
|------|----------|
| First deployment | [docs/GETTING-STARTED.md](docs/GETTING-STARTED.md) |
| Fast deployment | [docs/QUICK-START.md](docs/QUICK-START.md) |
| Understand deployment flow | [docs/DEPLOYMENT-FLOW.md](docs/DEPLOYMENT-FLOW.md) |
| Feature details | [docs/ADVANCED-FEATURES.md](docs/ADVANCED-FEATURES.md) |
| Daily operations | [docs/OPERATIONS.md](docs/OPERATIONS.md) |
| Fix problems | [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) |
| Security guide | [docs/SECURITY.md](docs/SECURITY.md) |
| All docs | [docs/DOCUMENTATION-INDEX.md](docs/DOCUMENTATION-INDEX.md) |
| Project structure | [PROJECT-STRUCTURE.md](PROJECT-STRUCTURE.md) |

## Common Commands

### Terraform

```bash
# Format code
terraform fmt -recursive

# Validate
terraform validate

# Plan with environment
terraform plan -var-file=environments/prod.tfvars

# Apply with environment
terraform apply -var-file=environments/prod.tfvars

# Destroy
terraform destroy -var-file=environments/dev.tfvars

# Show outputs
terraform output

# Refresh state
terraform refresh
```

### Kubernetes

```bash
# Get cluster info
kubectl cluster-info

# Get all resources
kubectl get all -A

# Get nodes
kubectl get nodes -o wide

# Get pods in namespace
kubectl get pods -n <namespace>

# Describe resource
kubectl describe <resource> <name> -n <namespace>

# View logs
kubectl logs <pod> -n <namespace>

# Port forward
kubectl port-forward -n <namespace> svc/<service> <local-port>:<remote-port>

# Execute command in pod
kubectl exec -it <pod> -n <namespace> -- <command>
```

### Helm

```bash
# List releases
helm list -A

# Get release details
helm get all <release> -n <namespace>

# Get values
helm get values <release> -n <namespace>

# Upgrade release
helm upgrade <release> <chart> -n <namespace>

# Rollback
helm rollback <release> -n <namespace>
```

## Feature Flags

Enable/disable features in `terraform.tfvars`:

```hcl
# Monitoring
enable_prometheus_stack = true
enable_loki_stack       = true
enable_fluent_bit       = true
enable_tempo            = true

# Security
enable_falco            = true
enable_trivy_operator   = true
enable_kyverno          = true

# Backup
enable_velero           = true

# GitOps
enable_argocd           = true

# Ingress
enable_aws_load_balancer_controller = true
enable_nginx_ingress                = true
enable_cert_manager                 = true

# Autoscaling
enable_karpenter        = true
enable_keda             = true

# Cost
enable_kubecost         = true
```

## Environments

| Environment | File | Cost/Month | Use Case |
|-------------|------|------------|----------|
| Development | `environments/dev.tfvars` | $250-400 | Testing, development |
| Staging | `environments/staging.tfvars` | $400-600 | Pre-production |
| Production | `environments/prod.tfvars` | $800-1500 | Production workloads |

## Access Dashboards

```bash
# Grafana (monitoring)
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
# http://localhost:3000 (admin/changeme)

# ArgoCD (GitOps)
kubectl port-forward -n argocd svc/argocd-server 8080:443
# https://localhost:8080

# Kubecost (cost management)
kubectl port-forward -n kubecost svc/kubecost-cost-analyzer 9090:9090
# http://localhost:9090

# Kiali (Istio)
kubectl port-forward -n istio-system svc/kiali 20001:20001
# http://localhost:20001

# Hubble UI (Cilium)
kubectl port-forward -n kube-system svc/hubble-ui 12000:80
# http://localhost:12000
```

## Troubleshooting Quick Fixes

### Pods not starting
```bash
kubectl describe pod <pod> -n <namespace>
kubectl logs <pod> -n <namespace>
kubectl get events -n <namespace> --sort-by='.lastTimestamp'
```

### Helm release failed
```bash
helm list -A
helm get all <release> -n <namespace>
helm rollback <release> -n <namespace>
```

### Node issues
```bash
kubectl get nodes -o wide
kubectl describe node <node-name>
kubectl logs -n kube-system -l app.kubernetes.io/name=cluster-autoscaler
```

### Network issues
```bash
kubectl -n kube-system exec -it ds/cilium -- cilium status
kubectl -n kube-system exec -it ds/cilium -- cilium connectivity test
```

## Backend Setup

```bash
# Create backend infrastructure
./scripts/setup-backend-s3-native.sh <env> <region>

# Initialize with backend
terraform init -backend-config=backend-config/<env>.hcl
```

## Operator Operations

```bash
# Build operator
cd sample-operator
make docker-build

# Deploy operator
make deploy

# Check operator
kubectl get pods -n sample-operator-system

# Apply sample CR
kubectl apply -f manifests/sample-operator/example-cr.yaml

# Check CRs
kubectl get sampleresources
```

## Backup & Restore

```bash
# Install Velero CLI
brew install velero

# List backups
velero backup get

# Create backup
velero backup create <name> --include-namespaces <namespace>

# Restore backup
velero restore create --from-backup <backup-name>

# Check backup status
velero backup describe <backup-name>
```

## Cost Optimization

```bash
# View costs in Kubecost
kubectl port-forward -n kubecost svc/kubecost-cost-analyzer 9090:9090

# Check node utilization
kubectl top nodes

# Check pod utilization
kubectl top pods -A

# Review autoscaler logs
kubectl logs -n kube-system -l app.kubernetes.io/name=cluster-autoscaler
```

## Security Checks

```bash
# Check vulnerability reports
kubectl get vulnerabilityreports -A

# Check policy reports
kubectl get policyreport -A

# Check OPA constraints
kubectl get constraints

# Check Kyverno policies
kubectl get clusterpolicy
```

## Useful Aliases

Add to your `~/.bashrc` or `~/.zshrc`:

```bash
alias k='kubectl'
alias kgp='kubectl get pods'
alias kgs='kubectl get svc'
alias kgn='kubectl get nodes'
alias kd='kubectl describe'
alias kl='kubectl logs'
alias kx='kubectl exec -it'
alias tf='terraform'
alias tfp='terraform plan'
alias tfa='terraform apply'
alias tfo='terraform output'
```

## Environment Variables

```bash
# AWS
export AWS_PROFILE=<profile-name>
export AWS_REGION=ap-southeast-2

# Kubernetes
export KUBECONFIG=~/.kube/config

# Terraform
export TF_VAR_cluster_name=my-cluster
export TF_VAR_region=ap-southeast-2
```

## Important Files

| File | Purpose |
|------|---------|
| `variables.tf` | All input variables |
| `outputs.tf` | Output values |
| `versions.tf` | Provider versions |
| `main.tf` | Main configuration |
| `eks.tf` | EKS cluster |
| `vpc.tf` | Networking |
| `irsa.tf` | IAM roles |

## Support

**Documentation:** [docs/DOCUMENTATION-INDEX.md](docs/DOCUMENTATION-INDEX.md)  
**Troubleshooting:** [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)  
**Operations:** [docs/OPERATIONS.md](docs/OPERATIONS.md)

## Quick Health Check

```bash
# Check everything
kubectl get nodes
kubectl get pods -A | grep -v Running
helm list -A
terraform output
```

## Emergency Commands

```bash
# Force delete stuck pod
kubectl delete pod <pod> -n <namespace> --force --grace-period=0

# Drain node
kubectl drain <node> --ignore-daemonsets --delete-emptydir-data

# Cordon node
kubectl cordon <node>

# Uncordon node
kubectl uncordon <node>

# Emergency backup
velero backup create emergency-backup --include-namespaces <namespace>
```

---

**For detailed information, see the full documentation in the `docs/` directory.**
