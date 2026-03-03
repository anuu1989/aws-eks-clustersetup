# Helm Deployment Fixes and Strategy

## Issues Encountered

Multiple Helm chart deployment failures due to configuration issues and timing problems.

## Problems Fixed

### 1. Cilium - Missing kubeProxyReplacement

**Error:**
```
execution error: kubeProxyReplacement must be explicitly set to a valid value (true or false)
```

**Fix Applied:**
Added `kubeProxyReplacement = true` to Cilium configuration in `helm-cilium.tf`:

```hcl
values = [
  yamlencode({
    kubeProxyReplacement = true  # Added this line
    # ... rest of config
  })
]
```

### 2. Velero - Configuration Format Changed

**Error:**
```
ERROR: Please make .configuration.backupStorageLocation from map to slice
ERROR: Please make .configuration.volumeSnapshotLocation from map to slice
REMOVED: .configuration.provider has been removed
```

**Fix Applied:**
Changed Velero configuration from map to array format in `helm-backup.tf`:

```hcl
# Before (map format):
configuration = {
  provider = "aws"
  backupStorageLocation = {
    name   = "default"
    bucket = aws_s3_bucket.velero[0].id
    # ...
  }
}

# After (array format):
configuration = {
  backupStorageLocation = [
    {
      name     = "default"
      provider = "aws"  # Moved inside
      bucket   = aws_s3_bucket.velero[0].id
      # ...
    }
  ]
  volumeSnapshotLocation = [
    {
      name     = "default"
      provider = "aws"
      # ...
    }
  ]
}
```

### 3. AWS Load Balancer Controller Webhook Not Ready

**Error:**
```
failed calling webhook "mservice.elbv2.k8s.aws": no endpoints available for service "aws-load-balancer-webhook-service"
```

**Root Cause:**
Other services trying to create LoadBalancer services before the AWS Load Balancer Controller is fully deployed.

**Fix Applied:**
1. Added timeout and wait flags to AWS Load Balancer Controller
2. Added dependency in other services that create LoadBalancers

```hcl
resource "helm_release" "aws_load_balancer_controller" {
  # ...
  timeout = 600
  wait    = true
  # ...
}

resource "helm_release" "argocd" {
  # ...
  depends_on = [
    time_sleep.wait_for_cluster,
    helm_release.aws_load_balancer_controller  # Added this
  ]
}
```

### 4. Context Deadline Exceeded (Timeouts)

**Error:**
```
Error: context deadline exceeded
```

**Root Cause:**
Helm charts taking longer than default timeout (300s) to install.

**Fix Applied:**
Added `timeout = 600` to slow-installing charts.

## Deployment Strategy

### Phase 1: Core Infrastructure (Current)

Deploy essential components first:

```hcl
enable_cilium                    = true   # CNI - Required
enable_opa_gatekeeper            = true   # Policy enforcement
enable_ebs_csi_driver            = true   # Storage
enable_cloudwatch_logs           = true   # Logging
enable_argocd                    = true   # GitOps
enable_aws_load_balancer_controller = true  # Load balancing
```

Disabled temporarily:
```hcl
enable_prometheus_stack  = false  # Re-enable after core is stable
enable_loki_stack        = false  # Re-enable after core is stable
enable_velero            = false  # Re-enable after core is stable
enable_kubecost          = false  # Re-enable after core is stable
enable_falco             = false  # Re-enable after core is stable
enable_trivy_operator    = false  # Re-enable after core is stable
enable_karpenter         = false  # Re-enable after core is stable
enable_keda              = false  # Re-enable after core is stable
```

### Phase 2: Monitoring and Observability

After Phase 1 is stable, enable:

```hcl
enable_prometheus_stack  = true
enable_loki_stack        = true
```

Apply:
```bash
make apply ENV=dev
```

### Phase 3: Backup and Security

Enable additional security and backup tools:

```hcl
enable_velero            = true
enable_falco             = true
enable_trivy_operator    = true
```

Apply:
```bash
make apply ENV=dev
```

### Phase 4: Advanced Features

Enable cost management and autoscaling:

```hcl
enable_kubecost          = true
enable_karpenter         = true
enable_keda              = true
```

Apply:
```bash
make apply ENV=dev
```

## Current Deployment Command

```bash
# Apply Phase 1 (core infrastructure)
make apply ENV=dev

# Verify deployment
kubectl get pods -A

# Check ArgoCD
kubectl get svc argocd-server -n argocd
```

## Verification Steps

### 1. Check Cilium

```bash
# Check Cilium pods
kubectl get pods -n kube-system -l k8s-app=cilium

# Verify Cilium status
kubectl -n kube-system exec -it ds/cilium -- cilium status
```

### 2. Check AWS Load Balancer Controller

```bash
# Check controller pods
kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller

# Check webhook service
kubectl get svc -n kube-system aws-load-balancer-webhook-service
```

### 3. Check ArgoCD

```bash
# Check ArgoCD pods
kubectl get pods -n argocd

# Get LoadBalancer URL
kubectl get svc argocd-server -n argocd

# Get admin password
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
```

### 4. Check OPA Gatekeeper

```bash
# Check OPA pods
kubectl get pods -n gatekeeper-system

# List constraint templates
kubectl get constrainttemplates
```

## Troubleshooting

### Helm Release in Failed State

```bash
# List all Helm releases
helm list -A

# Check specific release
helm status <release-name> -n <namespace>

# View release history
helm history <release-name> -n <namespace>

# Uninstall and retry
helm uninstall <release-name> -n <namespace>
terraform apply -var-file="environments/dev.tfvars"
```

### Webhook Errors

If you see webhook errors:

```bash
# Delete the webhook configuration
kubectl delete validatingwebhookconfigurations <webhook-name>
kubectl delete mutatingwebhookconfigurations <webhook-name>

# Restart the controller
kubectl rollout restart deployment <controller-name> -n <namespace>
```

### Timeout Issues

Increase timeout in Terraform:

```hcl
resource "helm_release" "example" {
  # ...
  timeout = 900  # 15 minutes
  wait    = true
  # ...
}
```

## Re-enabling Components

To re-enable components after Phase 1 is stable:

1. **Edit `environments/dev.tfvars`**:
   ```hcl
   enable_prometheus_stack = true
   enable_loki_stack       = true
   # etc.
   ```

2. **Apply changes**:
   ```bash
   make plan ENV=dev
   make apply ENV=dev
   ```

3. **Verify**:
   ```bash
   kubectl get pods -A
   ```

## Best Practices

1. **Deploy in Phases**: Don't enable everything at once
2. **Add Timeouts**: Set appropriate timeouts for slow charts
3. **Add Dependencies**: Ensure proper ordering with `depends_on`
4. **Wait for Readiness**: Use `wait = true` for critical components
5. **Monitor Logs**: Watch pod logs during deployment
6. **Verify Each Phase**: Test each phase before moving to the next

## Quick Reference

```bash
# Check all pods
kubectl get pods -A

# Check failed pods
kubectl get pods -A | grep -v Running

# Check Helm releases
helm list -A

# Check events
kubectl get events -A --sort-by='.lastTimestamp'

# Restart a deployment
kubectl rollout restart deployment <name> -n <namespace>

# Force delete a stuck pod
kubectl delete pod <pod-name> -n <namespace> --force --grace-period=0
```

## Files Modified

1. `helm-cilium.tf` - Added `kubeProxyReplacement = true` and timeout
2. `helm-backup.tf` - Changed Velero config from map to array
3. `helm-ingress.tf` - Added timeout and wait to AWS LB Controller
4. `helm-gitops.tf` - Added dependency on AWS LB Controller and timeout
5. `environments/dev.tfvars` - Disabled non-essential components temporarily

---

**Status**: Phase 1 (Core Infrastructure) Ready  
**Next Step**: Apply Phase 1, then gradually enable other components
