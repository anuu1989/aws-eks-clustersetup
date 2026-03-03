# Advanced EKS Cluster Features

This document provides comprehensive information about all advanced features available in this EKS cluster configuration.

## Table of Contents

1. [Monitoring and Observability](#monitoring-and-observability)
2. [Logging](#logging)
3. [Security](#security)
4. [Backup and Disaster Recovery](#backup-and-disaster-recovery)
5. [GitOps](#gitops)
6. [Ingress and Networking](#ingress-and-networking)
7. [Autoscaling](#autoscaling)
8. [Cost Management](#cost-management)
9. [Chaos Engineering](#chaos-engineering)
10. [Policy Management](#policy-management)

---

## Monitoring and Observability

### Prometheus Stack

**Components:**
- Prometheus (metrics collection and storage)
- Grafana (visualization and dashboards)
- AlertManager (alert routing and management)
- Node Exporter (node-level metrics)
- Kube State Metrics (Kubernetes object metrics)

**Features:**
- High availability with 2 replicas
- 30-day retention with 50GB storage
- Pre-configured dashboards for Kubernetes, Istio, and Cilium
- Service monitors for automatic scraping
- Custom alert rules

**Access:**
```bash
# Port-forward to Grafana
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80

# Default credentials
Username: admin
Password: changeme  # Change this in production!
```

**Configuration:**
- Enable/disable: `var.enable_prometheus_stack = true`
- Helm chart: `kube-prometheus-stack` v55.5.0

### Tempo (Distributed Tracing)

**Features:**
- S3 backend for trace storage
- Support for Jaeger, OpenTelemetry, and Zipkin protocols
- 30-day trace retention
- Integration with Grafana

**Endpoints:**
- OTLP gRPC: `tempo.monitoring.svc.cluster.local:4317`
- OTLP HTTP: `tempo.monitoring.svc.cluster.local:4318`
- Jaeger gRPC: `tempo.monitoring.svc.cluster.local:14250`

**Configuration:**
- Enable/disable: `var.enable_tempo = true`
- Helm chart: `tempo` v1.7.2

---

## Logging

### Loki Stack

**Components:**
- Loki (log aggregation)
- Promtail (log collection from pods)

**Features:**
- 100GB storage with 30-day retention
- Automatic log collection from all pods
- Integration with Grafana
- Label-based log querying

**Query Logs:**
```bash
# Access via Grafana
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
```

**Configuration:**
- Enable/disable: `var.enable_loki_stack = true`
- Helm chart: `loki-stack` v2.9.11

### Fluent Bit

**Features:**
- CloudWatch Logs integration
- Kubernetes metadata enrichment
- Systemd log collection
- IRSA for secure AWS access

**Log Groups:**
- Application logs: `/aws/eks/<cluster-name>/application`
- Host logs: `/aws/eks/<cluster-name>/host`

**Configuration:**
- Enable/disable: `var.enable_fluent_bit = true`
- Helm chart: `fluent-bit` v0.43.0

---

## Security

### Falco (Runtime Security)

**Features:**
- eBPF-based runtime security monitoring
- Real-time threat detection
- Kubernetes audit log analysis
- Falco Sidekick for alert routing
- Web UI for visualization

**Access:**
```bash
kubectl port-forward -n falco-system svc/falco-falcosidekick-ui 2802:2802
```

**Configuration:**
- Enable/disable: `var.enable_falco = true`
- Helm chart: `falco` v4.0.0

### Trivy Operator

**Features:**
- Automated vulnerability scanning
- Configuration audit scanning
- RBAC assessment
- Infrastructure assessment
- Cluster compliance reports

**View Reports:**
```bash
# Vulnerability reports
kubectl get vulnerabilityreports -A

# Config audit reports
kubectl get configauditreports -A

# RBAC assessment
kubectl get rbacassessmentreports -A
```

**Configuration:**
- Enable/disable: `var.enable_trivy_operator = true`
- Helm chart: `trivy-operator` v0.20.0

### External Secrets Operator

**Features:**
- Integration with AWS Secrets Manager
- Integration with AWS Systems Manager Parameter Store
- Automatic secret synchronization
- IRSA for secure AWS access

**Example Usage:**
```yaml
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: aws-secrets-manager
spec:
  provider:
    aws:
      service: SecretsManager
      region: ap-southeast-2
      auth:
        jwt:
          serviceAccountRef:
            name: external-secrets
---
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: my-secret
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: aws-secrets-manager
    kind: SecretStore
  target:
    name: my-k8s-secret
  data:
  - secretKey: password
    remoteRef:
      key: my-secret-name
```

**Configuration:**
- Enable/disable: `var.enable_external_secrets = true`
- Helm chart: `external-secrets` v0.9.11

### Sealed Secrets

**Features:**
- Encrypt secrets in Git
- Asymmetric encryption
- Namespace-scoped or cluster-wide secrets

**Usage:**
```bash
# Install kubeseal CLI
brew install kubeseal

# Seal a secret
kubectl create secret generic mysecret --dry-run=client --from-literal=password=mypassword -o yaml | \
  kubeseal -o yaml > mysealedsecret.yaml

# Apply sealed secret
kubectl apply -f mysealedsecret.yaml
```

**Configuration:**
- Enable/disable: `var.enable_sealed_secrets = true`
- Helm chart: `sealed-secrets` v2.14.1

---

## Backup and Disaster Recovery

### Velero

**Features:**
- Automated daily backups (2 AM by default)
- S3 backend with versioning
- Volume snapshots using EBS
- 30-day backup retention
- Namespace and cluster-wide backups

**Common Operations:**
```bash
# Install Velero CLI
brew install velero

# List backups
velero backup get

# Create on-demand backup
velero backup create my-backup --include-namespaces default

# Restore from backup
velero restore create --from-backup my-backup

# Schedule backup
velero schedule create daily-backup --schedule="0 2 * * *"
```

**Configuration:**
- Enable/disable: `var.enable_velero = true`
- Backup schedule: `var.velero_backup_schedule = "0 2 * * *"`
- Helm chart: `velero` v5.2.0

---

## GitOps

### ArgoCD

**Features:**
- Declarative GitOps continuous delivery
- Multi-cluster management
- Application sets for templating
- High availability with 2+ replicas
- Prometheus metrics integration
- Web UI and CLI

**Access:**
```bash
# Port-forward to ArgoCD UI
kubectl port-forward -n argocd svc/argocd-server 8080:443

# Get admin password
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d

# Install ArgoCD CLI
brew install argocd

# Login
argocd login localhost:8080
```

**Example Application:**
```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: my-app
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://github.com/myorg/myrepo
    targetRevision: HEAD
    path: k8s
  destination:
    server: https://kubernetes.default.svc
    namespace: default
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
```

**Configuration:**
- Enable/disable: `var.enable_argocd = true`
- Helm chart: `argo-cd` v5.51.6

### Flux (Alternative)

**Features:**
- GitOps toolkit
- Helm and Kustomize support
- Image automation
- Notification system

**Configuration:**
- Enable/disable: `var.enable_flux = false`
- Helm chart: `flux2` v2.12.2

---

## Ingress and Networking

### AWS Load Balancer Controller

**Features:**
- Automatic ALB/NLB provisioning
- Integration with AWS services
- Support for Ingress and Service resources
- High availability with 2 replicas

**Example Ingress:**
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-ingress
  annotations:
    kubernetes.io/ingress.class: alb
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/target-type: ip
spec:
  rules:
  - host: myapp.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: my-service
            port:
              number: 80
```

**Configuration:**
- Enable/disable: `var.enable_aws_load_balancer_controller = true`
- Helm chart: `aws-load-balancer-controller` v1.7.1

### NGINX Ingress Controller

**Features:**
- High-performance ingress controller
- SSL/TLS termination
- Rate limiting and authentication
- WebSocket support
- Autoscaling (3-10 replicas)

**Example Ingress:**
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-ingress
  annotations:
    kubernetes.io/ingress.class: nginx
    cert-manager.io/cluster-issuer: letsencrypt-prod
spec:
  tls:
  - hosts:
    - myapp.example.com
    secretName: myapp-tls
  rules:
  - host: myapp.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: my-service
            port:
              number: 80
```

**Configuration:**
- Enable/disable: `var.enable_nginx_ingress = true`
- Helm chart: `ingress-nginx` v4.9.1

### cert-manager

**Features:**
- Automatic TLS certificate management
- Let's Encrypt integration
- Route53 DNS validation
- Certificate renewal automation

**Example ClusterIssuer:**
```yaml
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-prod
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    email: admin@example.com
    privateKeySecretRef:
      name: letsencrypt-prod
    solvers:
    - dns01:
        route53:
          region: ap-southeast-2
```

**Configuration:**
- Enable/disable: `var.enable_cert_manager = true`
- Helm chart: `cert-manager` v1.14.1

### external-dns

**Features:**
- Automatic DNS record management
- Route53 integration
- Sync with Ingress and Service resources

**Configuration:**
- Enable/disable: `var.enable_external_dns = true`
- Domain filters: `var.external_dns_domain_filters = ["example.com"]`
- Helm chart: `external-dns` v1.14.1

---

## Autoscaling

### Cluster Autoscaler

**Features:**
- Automatic node scaling based on pod requirements
- Integration with AWS Auto Scaling Groups
- Cost optimization

**Configuration:**
- Enable/disable: `var.enable_cluster_autoscaler = true`
- Configured in `helm-cluster-autoscaler.tf`

### Karpenter

**Features:**
- Advanced node provisioning
- Faster scaling than Cluster Autoscaler
- Spot instance support
- Custom instance selection
- Interruption handling

**Example Provisioner:**
```yaml
apiVersion: karpenter.sh/v1alpha5
kind: Provisioner
metadata:
  name: default
spec:
  requirements:
    - key: karpenter.sh/capacity-type
      operator: In
      values: ["spot", "on-demand"]
    - key: kubernetes.io/arch
      operator: In
      values: ["amd64"]
  limits:
    resources:
      cpu: 1000
      memory: 1000Gi
  providerRef:
    name: default
  ttlSecondsAfterEmpty: 30
```

**Configuration:**
- Enable/disable: `var.enable_karpenter = true`
- Helm chart: `karpenter` v0.33.1

### KEDA (Event-Driven Autoscaling)

**Features:**
- Scale based on external metrics
- Support for 50+ scalers (SQS, Kafka, Prometheus, etc.)
- Scale to zero capability

**Example ScaledObject:**
```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: sqs-scaledobject
spec:
  scaleTargetRef:
    name: my-deployment
  minReplicaCount: 0
  maxReplicaCount: 10
  triggers:
  - type: aws-sqs-queue
    metadata:
      queueURL: https://sqs.ap-southeast-2.amazonaws.com/123456789/my-queue
      queueLength: "5"
      awsRegion: ap-southeast-2
```

**Configuration:**
- Enable/disable: `var.enable_keda = true`
- Helm chart: `keda` v2.13.0

---

## Cost Management

### Kubecost

**Features:**
- Real-time cost monitoring
- Cost allocation by namespace, pod, label
- AWS Cost Explorer integration
- Cost optimization recommendations
- Budget alerts

**Access:**
```bash
kubectl port-forward -n kubecost svc/kubecost-cost-analyzer 9090:9090
```

**Configuration:**
- Enable/disable: `var.enable_kubecost = true`
- Helm chart: `cost-analyzer` v2.1.0

---

## Chaos Engineering

### Chaos Mesh

**Features:**
- Pod chaos (kill, failure injection)
- Network chaos (delay, loss, corruption)
- Stress testing (CPU, memory)
- Time chaos
- Kernel chaos
- Web UI for experiment management

**Access:**
```bash
kubectl port-forward -n chaos-mesh svc/chaos-dashboard 2333:2333
```

**Example Chaos Experiment:**
```yaml
apiVersion: chaos-mesh.org/v1alpha1
kind: PodChaos
metadata:
  name: pod-kill-example
spec:
  action: pod-kill
  mode: one
  selector:
    namespaces:
      - default
    labelSelectors:
      app: my-app
  scheduler:
    cron: '@every 5m'
```

**Configuration:**
- Enable/disable: `var.enable_chaos_mesh = false` (disabled by default)
- Helm chart: `chaos-mesh` v2.6.2

---

## Policy Management

### OPA Gatekeeper

**Features:**
- Admission control policies
- Constraint templates
- Audit mode and enforcement
- Pre-configured policies for security best practices

**Configuration:**
- Enable/disable: `var.enable_opa_gatekeeper = true`
- Configured in `helm-opa-gatekeeper.tf`

### Kyverno

**Features:**
- Kubernetes-native policy management
- Validation, mutation, and generation policies
- Pod Security Standards enforcement
- Background scanning
- Policy reports

**Example Policy:**
```yaml
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: require-labels
spec:
  validationFailureAction: Audit
  rules:
  - name: check-for-labels
    match:
      any:
      - resources:
          kinds:
          - Pod
    validate:
      message: "Label 'app' is required"
      pattern:
        metadata:
          labels:
            app: "?*"
```

**View Reports:**
```bash
# Policy reports
kubectl get policyreport -A

# Cluster policy reports
kubectl get clusterpolicyreport
```

**Configuration:**
- Enable/disable: `var.enable_kyverno = true`
- Helm chart: `kyverno` v3.1.4

---

## Feature Matrix

| Feature | Variable | Default | Dependencies |
|---------|----------|---------|--------------|
| Prometheus Stack | `enable_prometheus_stack` | `true` | None |
| Loki Stack | `enable_loki_stack` | `true` | None |
| Fluent Bit | `enable_fluent_bit` | `true` | None |
| Tempo | `enable_tempo` | `true` | None |
| Falco | `enable_falco` | `true` | None |
| Trivy Operator | `enable_trivy_operator` | `true` | None |
| External Secrets | `enable_external_secrets` | `true` | None |
| Sealed Secrets | `enable_sealed_secrets` | `true` | None |
| Velero | `enable_velero` | `true` | None |
| ArgoCD | `enable_argocd` | `true` | None |
| Flux | `enable_flux` | `false` | None |
| AWS LB Controller | `enable_aws_load_balancer_controller` | `true` | None |
| NGINX Ingress | `enable_nginx_ingress` | `true` | None |
| cert-manager | `enable_cert_manager` | `true` | None |
| external-dns | `enable_external_dns` | `true` | None |
| Karpenter | `enable_karpenter` | `true` | None |
| KEDA | `enable_keda` | `true` | None |
| Kubecost | `enable_kubecost` | `true` | Prometheus Stack |
| Chaos Mesh | `enable_chaos_mesh` | `false` | None |
| Kyverno | `enable_kyverno` | `true` | None |

---

## Resource Requirements

### Minimum Cluster Size

For all features enabled:
- **Nodes**: 5-10 nodes (t3.large or larger)
- **Total CPU**: ~20-30 cores
- **Total Memory**: ~40-60 GB
- **Storage**: ~500 GB (EBS volumes)

### Cost Estimation

Approximate monthly costs (ap-southeast-2):
- **Compute**: $500-1000 (depending on node count and type)
- **Storage**: $50-100 (EBS volumes)
- **Data Transfer**: $50-200 (depending on traffic)
- **S3**: $10-50 (backups, traces, logs)
- **Total**: ~$610-1350/month

---

## Best Practices

1. **Start Small**: Enable features incrementally
2. **Monitor Resources**: Use Kubecost to track costs
3. **Set Resource Limits**: Define requests and limits for all workloads
4. **Use GitOps**: Manage configurations with ArgoCD or Flux
5. **Regular Backups**: Verify Velero backups regularly
6. **Security Scanning**: Review Trivy reports weekly
7. **Policy Enforcement**: Start with Audit mode, then Enforce
8. **Cost Optimization**: Use Spot instances with Karpenter
9. **Observability**: Set up alerts in Prometheus
10. **Documentation**: Keep runbooks updated

---

## Troubleshooting

### Common Issues

**Helm Release Failures:**
```bash
# Check release status
helm list -A

# Get release details
helm get all <release-name> -n <namespace>

# Rollback if needed
helm rollback <release-name> -n <namespace>
```

**Pod Crashes:**
```bash
# Check pod logs
kubectl logs <pod-name> -n <namespace>

# Check events
kubectl get events -n <namespace> --sort-by='.lastTimestamp'

# Describe pod
kubectl describe pod <pod-name> -n <namespace>
```

**Resource Exhaustion:**
```bash
# Check node resources
kubectl top nodes

# Check pod resources
kubectl top pods -A

# Check resource quotas
kubectl get resourcequota -A
```

---

## Additional Resources

- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [EKS Best Practices Guide](https://aws.github.io/aws-eks-best-practices/)
- [CNCF Landscape](https://landscape.cncf.io/)
- [Helm Charts](https://artifacthub.io/)
