# Operations Guide

Day-2 operations guide for managing and maintaining the EKS cluster.

## Cluster Management

### Scaling Node Groups

#### Manual Scaling

```bash
# Update desired size in terraform.tfvars
node_groups = {
  general = {
    desired_size = 5  # Changed from 3
    min_size     = 2
    max_size     = 10
  }
}

# Apply changes
terraform apply -var-file="environments/dev.tfvars"
```

#### Using AWS CLI

```bash
# Get node group name
aws eks list-nodegroups --cluster-name <cluster-name>

# Update node group
aws eks update-nodegroup-config \
  --cluster-name <cluster-name> \
  --nodegroup-name <nodegroup-name> \
  --scaling-config desiredSize=5,minSize=2,maxSize=10
```

### Cluster Autoscaler

The cluster autoscaler automatically adjusts node count based on pod resource requests:

```bash
# Check autoscaler logs
kubectl logs -n kube-system -l app.kubernetes.io/name=aws-cluster-autoscaler

# View autoscaler status
kubectl get configmap cluster-autoscaler-status -n kube-system -o yaml
```

**Autoscaler Behavior**:
- Scales up when pods are pending due to insufficient resources
- Scales down when nodes are underutilized (< 50% by default)
- Respects pod disruption budgets
- Waits 10 minutes before scaling down

### Upgrading the Cluster

#### 1. Upgrade Control Plane

```bash
# Update cluster_version in terraform.tfvars
cluster_version = "1.29"

# Plan upgrade
terraform plan -var-file="environments/dev.tfvars"

# Apply upgrade
terraform apply -var-file="environments/dev.tfvars"
```

#### 2. Upgrade Node Groups

```bash
# Update node AMI (automatic with managed node groups)
# Terraform will create new nodes and drain old ones

# Monitor upgrade
kubectl get nodes -w
```

#### 3. Upgrade Add-ons

```bash
# Update add-on versions in terraform.tfvars
cilium_version = "1.15.0"
istio_version = "1.21.0"

# Apply changes
terraform apply -var-file="environments/dev.tfvars"
```

## Monitoring

### CloudWatch Container Insights

View cluster metrics in CloudWatch:

```bash
# Enable Container Insights (if not already enabled)
aws eks update-cluster-config \
  --name <cluster-name> \
  --logging '{"clusterLogging":[{"types":["api","audit","authenticator","controllerManager","scheduler"],"enabled":true}]}'
```

Access metrics:
- AWS Console → CloudWatch → Container Insights
- View cluster, namespace, pod, and container metrics

### Prometheus Metrics

Cilium and Istio expose Prometheus metrics:

```bash
# Cilium metrics
kubectl port-forward -n kube-system svc/cilium-agent 9090:9090

# Istio metrics
kubectl port-forward -n istio-system svc/istiod 15014:15014
```

### Hubble Observability

Monitor network traffic with Hubble:

```bash
# Port forward Hubble UI
kubectl port-forward -n kube-system svc/hubble-ui 12000:80

# CLI queries
kubectl -n kube-system exec -it ds/cilium -- hubble observe

# Filter by namespace
kubectl -n kube-system exec -it ds/cilium -- hubble observe --namespace default

# Filter by pod
kubectl -n kube-system exec -it ds/cilium -- hubble observe --pod my-pod
```

### Kiali Dashboard

Visualize service mesh traffic:

```bash
# Port forward Kiali
kubectl port-forward -n istio-system svc/kiali-server 20001:20001

# Access at http://localhost:20001
```

## Backup and Disaster Recovery

### Backup Strategies

#### 1. etcd Snapshots

EKS manages etcd backups automatically, but you can also use Velero:

```bash
# Install Velero
helm repo add vmware-tanzu https://vmware-tanzu.github.io/helm-charts
helm install velero vmware-tanzu/velero \
  --namespace velero \
  --create-namespace \
  --set configuration.provider=aws \
  --set configuration.backupStorageLocation.bucket=<backup-bucket> \
  --set configuration.backupStorageLocation.config.region=<region>

# Create backup
velero backup create cluster-backup --include-namespaces '*'

# List backups
velero backup get

# Restore from backup
velero restore create --from-backup cluster-backup
```

#### 2. GitOps Approach

Store all Kubernetes manifests in Git:
- Infrastructure as Code (Terraform)
- Application manifests
- Configuration files

### Disaster Recovery Procedures

#### Scenario 1: Node Failure

Automatic recovery via Auto Scaling Groups:
1. ASG detects unhealthy node
2. Terminates failed node
3. Launches replacement node
4. Kubernetes reschedules pods

#### Scenario 2: Availability Zone Failure

Multi-AZ deployment ensures availability:
1. Pods in failed AZ are terminated
2. Kubernetes reschedules on healthy nodes
3. Load balancers route to healthy endpoints

#### Scenario 3: Complete Cluster Loss

Restore from backup:
1. Deploy new cluster using Terraform
2. Restore etcd from Velero backup
3. Verify all resources are restored
4. Update DNS/load balancer endpoints

## Certificate Management

### Istio Certificates

Istio automatically manages certificates:

```bash
# Check certificate expiration
istioctl proxy-config secret <pod-name>.<namespace>

# Force certificate rotation
kubectl delete secret istio-ca-secret -n istio-system
```

### External Certificates

Use cert-manager for external certificates:

```bash
# Install cert-manager
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

# Create ClusterIssuer
cat <<EOF | kubectl apply -f -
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
      - http01:
          ingress:
            class: istio
EOF
```

## Log Management

### Accessing Logs

```bash
# Pod logs
kubectl logs <pod-name> -n <namespace>

# Previous container logs
kubectl logs <pod-name> -n <namespace> --previous

# Follow logs
kubectl logs -f <pod-name> -n <namespace>

# All containers in pod
kubectl logs <pod-name> -n <namespace> --all-containers
```

### CloudWatch Logs

```bash
# Query logs using AWS CLI
aws logs tail /aws/eks/<cluster-name>/cluster --follow

# Filter logs
aws logs filter-log-events \
  --log-group-name /aws/eks/<cluster-name>/cluster \
  --filter-pattern "error"
```

### Log Aggregation

Consider deploying Fluentd or Fluent Bit:

```bash
# Install Fluent Bit
helm repo add fluent https://fluent.github.io/helm-charts
helm install fluent-bit fluent/fluent-bit \
  --namespace logging \
  --create-namespace \
  --set cloudWatch.enabled=true \
  --set cloudWatch.region=<region> \
  --set cloudWatch.logGroupName=/aws/eks/<cluster-name>/application
```

## Performance Tuning

### Node Performance

#### Instance Type Selection

- **General Purpose**: t3, m5 (balanced workloads)
- **Compute Optimized**: c5, c6i (CPU-intensive)
- **Memory Optimized**: r5, r6i (memory-intensive)
- **GPU**: p3, g4dn (ML/AI workloads)

#### Disk Performance

```yaml
# Use gp3 for better performance/cost
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: fast-storage
provisioner: ebs.csi.aws.com
parameters:
  type: gp3
  iops: "3000"
  throughput: "125"
```

### Pod Performance

#### Resource Requests and Limits

```yaml
resources:
  requests:
    cpu: "100m"      # Guaranteed CPU
    memory: "128Mi"  # Guaranteed memory
  limits:
    cpu: "1000m"     # Maximum CPU
    memory: "512Mi"  # Maximum memory
```

#### Horizontal Pod Autoscaler

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: app-hpa
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: my-app
  minReplicas: 2
  maxReplicas: 10
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 70
```

### Network Performance

#### Cilium Bandwidth Manager

Already enabled in configuration:
- Prevents network saturation
- Fair bandwidth allocation
- QoS support

#### Istio Performance

```yaml
# Tune Istio proxy resources
global:
  proxy:
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
      limits:
        cpu: 2000m
        memory: 1024Mi
```

## Cost Optimization

### Right-Sizing

```bash
# Install metrics-server
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# View resource usage
kubectl top nodes
kubectl top pods --all-namespaces
```

### Spot Instances

Use spot instances for fault-tolerant workloads:

```hcl
node_groups = {
  spot = {
    capacity_type = "SPOT"
    instance_types = ["t3.large", "t3a.large"]
    taints = [{
      key    = "spot"
      value  = "true"
      effect = "NoSchedule"
    }]
  }
}
```

### Storage Optimization

- Delete unused PVCs
- Use lifecycle policies for EBS snapshots
- Consider EFS for shared storage

### Network Optimization

- Use VPC endpoints to avoid NAT gateway costs
- Single NAT gateway for dev environments
- Review data transfer costs

## Maintenance Windows

### Planning Maintenance

1. **Notify stakeholders** of maintenance window
2. **Create backup** before changes
3. **Test in non-production** environment first
4. **Monitor during maintenance** for issues
5. **Have rollback plan** ready

### Draining Nodes

```bash
# Cordon node (prevent new pods)
kubectl cordon <node-name>

# Drain node (evict pods)
kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data

# Uncordon node (allow scheduling)
kubectl uncordon <node-name>
```

## Troubleshooting Common Issues

### Pods Stuck in Pending

```bash
# Check pod events
kubectl describe pod <pod-name>

# Common causes:
# - Insufficient resources
# - Node selector mismatch
# - Taints/tolerations
# - PVC not bound
```

### Network Connectivity Issues

```bash
# Test DNS
kubectl run -it --rm debug --image=busybox --restart=Never -- nslookup kubernetes.default

# Test service connectivity
kubectl run -it --rm debug --image=busybox --restart=Never -- wget -O- http://service-name

# Check Cilium connectivity
kubectl -n kube-system exec -it ds/cilium -- cilium connectivity test
```

### High Resource Usage

```bash
# Identify resource-hungry pods
kubectl top pods --all-namespaces --sort-by=cpu
kubectl top pods --all-namespaces --sort-by=memory

# Check node pressure
kubectl describe nodes | grep -A 5 "Conditions:"
```

## Health Checks

### Cluster Health

```bash
# Check component status
kubectl get componentstatuses

# Check node status
kubectl get nodes

# Check system pods
kubectl get pods -n kube-system
```

### Add-on Health

```bash
# Cilium
kubectl -n kube-system exec -it ds/cilium -- cilium status

# Istio
istioctl analyze
istioctl proxy-status

# OPA Gatekeeper
kubectl get pods -n gatekeeper-system
kubectl get constrainttemplates
```

## Automation

### GitOps with ArgoCD

```bash
# Install ArgoCD
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Access ArgoCD UI
kubectl port-forward svc/argocd-server -n argocd 8080:443
```

### CI/CD Integration

Integrate with:
- GitHub Actions
- GitLab CI
- Jenkins
- CircleCI

Example GitHub Actions workflow:

```yaml
name: Deploy to EKS
on:
  push:
    branches: [main]
jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: aws-actions/configure-aws-credentials@v1
      - run: aws eks update-kubeconfig --name <cluster-name>
      - run: kubectl apply -f manifests/
```

## Support and Escalation

### AWS Support

- Open support case in AWS Console
- Use AWS Support API
- Contact TAM (if Enterprise Support)

### Community Resources

- EKS GitHub: https://github.com/aws/containers-roadmap
- Kubernetes Slack: https://kubernetes.slack.com
- Istio Discuss: https://discuss.istio.io
- Cilium Slack: https://cilium.io/slack

## Runbooks

Create runbooks for common scenarios:
- Node replacement
- Certificate renewal
- Backup and restore
- Security incident response
- Performance degradation
