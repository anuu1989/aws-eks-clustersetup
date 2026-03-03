# Advanced Features Quick Reference

Quick access guide for all advanced features in the EKS cluster.

## Access Dashboards

### Grafana (Monitoring)
```bash
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
# URL: http://localhost:3000
# User: admin / Password: changeme
```

### ArgoCD (GitOps)
```bash
kubectl port-forward -n argocd svc/argocd-server 8080:443
# URL: https://localhost:8080
# Get password:
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
```

### Kubecost (Cost Management)
```bash
kubectl port-forward -n kubecost svc/kubecost-cost-analyzer 9090:9090
# URL: http://localhost:9090
```

### Falco Sidekick UI (Security)
```bash
kubectl port-forward -n falco-system svc/falco-falcosidekick-ui 2802:2802
# URL: http://localhost:2802
```

### Chaos Mesh Dashboard
```bash
kubectl port-forward -n chaos-mesh svc/chaos-dashboard 2333:2333
# URL: http://localhost:2333
```

## Common Commands

### Monitoring

**View Metrics:**
```bash
# Prometheus targets
kubectl port-forward -n monitoring svc/kube-prometheus-stack-prometheus 9090:9090

# Check ServiceMonitors
kubectl get servicemonitor -A
```

**Query Logs:**
```bash
# Via Grafana Explore (Loki datasource)
# Or use LogCLI:
kubectl port-forward -n logging svc/loki 3100:3100
```

### Security

**Vulnerability Scanning:**
```bash
# View vulnerability reports
kubectl get vulnerabilityreports -A

# View config audit reports
kubectl get configauditreports -A

# View RBAC assessments
kubectl get rbacassessmentreports -A
```

**Runtime Security:**
```bash
# View Falco alerts
kubectl logs -n falco-system -l app.kubernetes.io/name=falco -f
```

**Secrets Management:**
```bash
# External Secrets
kubectl get secretstore -A
kubectl get externalsecret -A

# Sealed Secrets
kubectl get sealedsecret -A
```

### Backup & Restore

**Velero Operations:**
```bash
# List backups
velero backup get

# Create backup
velero backup create my-backup --include-namespaces default

# Restore
velero restore create --from-backup my-backup

# View schedules
velero schedule get
```

### GitOps

**ArgoCD:**
```bash
# List applications
argocd app list

# Sync application
argocd app sync my-app

# View application details
argocd app get my-app
```

**Flux:**
```bash
# Check reconciliation
flux get all

# Suspend/resume
flux suspend kustomization my-app
flux resume kustomization my-app
```

### Ingress & Certificates

**cert-manager:**
```bash
# View certificates
kubectl get certificate -A

# View certificate requests
kubectl get certificaterequest -A

# View issuers
kubectl get clusterissuer
```

**external-dns:**
```bash
# View logs
kubectl logs -n external-dns -l app.kubernetes.io/name=external-dns
```

### Autoscaling

**Karpenter:**
```bash
# View provisioners
kubectl get provisioner

# View nodes managed by Karpenter
kubectl get nodes -l karpenter.sh/provisioner-name
```

**KEDA:**
```bash
# View scaled objects
kubectl get scaledobject -A

# View scaled jobs
kubectl get scaledjob -A

# View trigger authentications
kubectl get triggerauthentication -A
```

### Policy Management

**OPA Gatekeeper:**
```bash
# View constraint templates
kubectl get constrainttemplates

# View constraints
kubectl get constraints

# View audit results
kubectl get constraint <constraint-name> -o yaml
```

**Kyverno:**
```bash
# View cluster policies
kubectl get clusterpolicy

# View policies
kubectl get policy -A

# View policy reports
kubectl get policyreport -A
kubectl get clusterpolicyreport
```

### Chaos Engineering

**Chaos Mesh:**
```bash
# View chaos experiments
kubectl get podchaos -A
kubectl get networkchaos -A
kubectl get stresschaos -A

# Create pod kill experiment
kubectl apply -f - <<EOF
apiVersion: chaos-mesh.org/v1alpha1
kind: PodChaos
metadata:
  name: pod-kill-example
  namespace: default
spec:
  action: pod-kill
  mode: one
  selector:
    namespaces:
      - default
    labelSelectors:
      app: my-app
EOF
```

## Feature Status Check

```bash
# Check all namespaces
kubectl get ns

# Check Helm releases
helm list -A

# Check pod status by namespace
kubectl get pods -n monitoring
kubectl get pods -n logging
kubectl get pods -n falco-system
kubectl get pods -n trivy-system
kubectl get pods -n velero
kubectl get pods -n argocd
kubectl get pods -n ingress-nginx
kubectl get pods -n cert-manager
kubectl get pods -n karpenter
kubectl get pods -n keda
kubectl get pods -n kubecost
kubectl get pods -n kyverno
```

## Resource Usage

```bash
# Node resources
kubectl top nodes

# Pod resources
kubectl top pods -A

# Resource quotas
kubectl get resourcequota -A

# Limit ranges
kubectl get limitrange -A
```

## Troubleshooting

### Check Logs
```bash
# Specific pod
kubectl logs <pod-name> -n <namespace>

# Previous container
kubectl logs <pod-name> -n <namespace> --previous

# All containers in pod
kubectl logs <pod-name> -n <namespace> --all-containers

# Follow logs
kubectl logs -f <pod-name> -n <namespace>
```

### Check Events
```bash
# All events
kubectl get events -A --sort-by='.lastTimestamp'

# Namespace events
kubectl get events -n <namespace> --sort-by='.lastTimestamp'
```

### Describe Resources
```bash
kubectl describe pod <pod-name> -n <namespace>
kubectl describe node <node-name>
kubectl describe service <service-name> -n <namespace>
```

### Helm Troubleshooting
```bash
# List releases
helm list -A

# Get release details
helm get all <release-name> -n <namespace>

# Get release values
helm get values <release-name> -n <namespace>

# Rollback
helm rollback <release-name> -n <namespace>
```

## Quick Disable/Enable Features

Edit `terraform.tfvars`:

```hcl
# Disable a feature
enable_chaos_mesh = false

# Enable a feature
enable_tempo = true
```

Then apply:
```bash
terraform plan
terraform apply
```

## Emergency Procedures

### Disable All Policies (Emergency)
```bash
# OPA Gatekeeper
kubectl delete validatingwebhookconfiguration gatekeeper-validating-webhook-configuration

# Kyverno
kubectl delete validatingwebhookconfiguration kyverno-resource-validating-webhook-cfg
kubectl delete mutatingwebhookconfiguration kyverno-resource-mutating-webhook-cfg
```

### Stop Chaos Experiments
```bash
# Delete all chaos experiments
kubectl delete podchaos --all -A
kubectl delete networkchaos --all -A
kubectl delete stresschaos --all -A
```

### Emergency Backup
```bash
velero backup create emergency-backup-$(date +%Y%m%d-%H%M%S) \
  --include-namespaces '*' \
  --snapshot-volumes=true
```

## Performance Tuning

### Reduce Resource Usage

**Disable non-essential features:**
```hcl
enable_tempo = false
enable_chaos_mesh = false
enable_flux = false
```

**Scale down replicas:**
```bash
kubectl scale deployment -n monitoring kube-prometheus-stack-grafana --replicas=1
kubectl scale deployment -n argocd argocd-server --replicas=1
```

### Increase Performance

**Scale up critical components:**
```bash
kubectl scale deployment -n monitoring kube-prometheus-stack-prometheus --replicas=3
kubectl scale deployment -n karpenter karpenter --replicas=3
```

## Documentation Links

- [Advanced Features Guide](docs/ADVANCED-FEATURES.md) - Comprehensive documentation
- [Quickstart Guide](QUICKSTART.md) - Getting started
- [Backend Setup](S3-NATIVE-LOCKING.md) - Terraform backend configuration
- [Operator Guide](OPERATOR-QUICK-START.md) - Sample operator deployment
- [Troubleshooting](docs/TROUBLESHOOTING.md) - Common issues and solutions

## Support

For issues or questions:
1. Check [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)
2. Review logs and events
3. Check Helm release status
4. Verify resource availability
5. Review AWS service quotas
