# Cluster Autoscaler
resource "helm_release" "cluster_autoscaler" {
  count = var.enable_cluster_autoscaler ? 1 : 0

  name       = "cluster-autoscaler"
  repository = "https://kubernetes.github.io/autoscaler"
  chart      = "cluster-autoscaler"
  version    = "9.34.0"
  namespace  = "kube-system"

  depends_on = [
    time_sleep.wait_for_cluster
  ]

  values = [
    yamlencode({
      autoDiscovery = {
        clusterName = var.cluster_name
        enabled     = true
      }

      awsRegion = var.region

      rbac = {
        create = true
        serviceAccount = {
          create = true
          name   = "cluster-autoscaler"
          annotations = {
            "eks.amazonaws.com/role-arn" = aws_iam_role.cluster_autoscaler[0].arn
          }
        }
      }

      extraArgs = {
        balance-similar-node-groups      = true
        skip-nodes-with-system-pods      = false
        scale-down-enabled               = true
        scale-down-delay-after-add       = "10m"
        scale-down-unneeded-time         = "10m"
        scale-down-utilization-threshold = 0.5
      }

      resources = {
        limits = {
          cpu    = "100m"
          memory = "300Mi"
        }
        requests = {
          cpu    = "100m"
          memory = "300Mi"
        }
      }

      priorityClassName = "system-cluster-critical"

      podAnnotations = {
        "cluster-autoscaler.kubernetes.io/safe-to-evict" = "false"
      }

      securityContext = {
        runAsNonRoot = true
        runAsUser    = 65534
        fsGroup      = 65534
      }
    })
  ]
}
