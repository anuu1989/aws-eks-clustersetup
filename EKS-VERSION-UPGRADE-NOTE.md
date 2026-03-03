# EKS Version Upgrade Process

## Issue Encountered

```
Error: updating EKS Cluster (eks-dev) version: InvalidParameterException: 
Unsupported Kubernetes minor version update from 1.28 to 1.31
```

## Root Cause

AWS EKS does not allow skipping minor versions during upgrades. You must upgrade sequentially, one minor version at a time.

## EKS Version Upgrade Rules

### ❌ Not Allowed
- Skipping versions: 1.28 → 1.31 (skips 1.29 and 1.30)
- Downgrading: 1.30 → 1.29

### ✅ Allowed
- Sequential upgrades: 1.28 → 1.29 → 1.30 → 1.31
- One version at a time

## Current Upgrade Path

Starting from version **1.28**, the upgrade path is:

```
1.28 (current) → 1.29 → 1.30 → 1.31 (latest)
```

## Solution Applied

Updated `environments/dev.tfvars` to upgrade to **1.29** first:

```hcl
cluster_version = "1.29"  # Changed from 1.31
```

## Complete Upgrade Process

To upgrade from 1.28 to 1.31, follow these steps:

### Step 1: Upgrade to 1.29
```bash
# Update dev.tfvars
cluster_version = "1.29"

# Apply
make plan ENV=dev
make apply ENV=dev

# Wait for upgrade to complete (~15-20 minutes)
# Verify
kubectl version --short
```

### Step 2: Upgrade to 1.30
```bash
# Update dev.tfvars
cluster_version = "1.30"

# Apply
make plan ENV=dev
make apply ENV=dev

# Wait for upgrade to complete (~15-20 minutes)
# Verify
kubectl version --short
```

### Step 3: Upgrade to 1.31
```bash
# Update dev.tfvars
cluster_version = "1.31"

# Apply
make plan ENV=dev
make apply ENV=dev

# Wait for upgrade to complete (~15-20 minutes)
# Verify
kubectl version --short
```

## Important Notes

### Before Each Upgrade

1. **Backup your cluster state**:
   ```bash
   make backup-state ENV=dev REGION=ap-southeast-2
   ```

2. **Review breaking changes**:
   - Check [EKS release notes](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html)
   - Review deprecated APIs
   - Test in dev environment first

3. **Check addon compatibility**:
   - CoreDNS
   - kube-proxy
   - VPC CNI (we use Cilium, so less concern)
   - EBS CSI driver

### During Upgrade

- Control plane upgrades first (~10-15 minutes)
- Node groups upgrade after control plane
- Pods may be rescheduled
- Brief service interruptions possible

### After Each Upgrade

1. **Verify cluster health**:
   ```bash
   kubectl get nodes
   kubectl get pods -A
   make verify-all ENV=dev
   ```

2. **Update addons** (if needed):
   ```bash
   # Check addon versions
   aws eks describe-addon-versions --kubernetes-version 1.29
   ```

3. **Test applications**:
   - Run smoke tests
   - Check application logs
   - Verify monitoring dashboards

## EKS Version Support Timeline

| Version | Release Date | End of Support |
|---------|--------------|----------------|
| 1.31    | Nov 2024     | ~Nov 2025      |
| 1.30    | Jul 2024     | ~Jul 2025      |
| 1.29    | Mar 2024     | ~Mar 2025      |
| 1.28    | Sep 2023     | ❌ Ended       |

## Rollback Strategy

If an upgrade fails:

1. **Don't panic** - Control plane can't be downgraded
2. **Fix forward** - Resolve issues and continue
3. **Restore from backup** (last resort):
   ```bash
   make restore-state ENV=dev REGION=ap-southeast-2 SOURCE=<backup-file>
   ```

## Best Practices

1. **Test in dev first** - Always upgrade dev before staging/prod
2. **Upgrade during maintenance window** - Plan for potential downtime
3. **One version at a time** - Don't rush the process
4. **Monitor closely** - Watch logs and metrics during upgrade
5. **Keep addons updated** - Ensure compatibility with new version
6. **Document changes** - Track what was upgraded and when

## Current Status

- **Current Version**: 1.28
- **Target Version**: 1.29 (first step)
- **Next Steps**: Apply the upgrade, then proceed to 1.30 and 1.31

## Apply the Upgrade

```bash
# Review the plan
make plan ENV=dev

# Apply the upgrade to 1.29
make apply ENV=dev

# Monitor the upgrade
watch kubectl get nodes
```

---

**Status**: Ready to upgrade to 1.29  
**Estimated Time**: 15-20 minutes  
**Next Version**: 1.30 (after 1.29 completes)
