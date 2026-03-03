# Additional Policy Management

# Kyverno - Policy Engine
resource "helm_release" "kyverno" {
  count = var.enable_kyverno ? 1 : 0

  name       = "kyverno"
  repository = "https://kyverno.github.io/kyverno"
  chart      = "kyverno"
  version    = "3.1.4"
  namespace  = "kyverno"

  create_namespace = true

  depends_on = [
    time_sleep.wait_for_cluster
  ]

  values = [
    yamlencode({
      replicaCount = 3

      resources = {
        requests = {
          cpu    = "100m"
          memory = "256Mi"
        }
        limits = {
          cpu    = "1000m"
          memory = "1Gi"
        }
      }

      admissionController = {
        replicas = 3

        resources = {
          requests = {
            cpu    = "100m"
            memory = "256Mi"
          }
          limits = {
            cpu    = "1000m"
            memory = "1Gi"
          }
        }
      }

      backgroundController = {
        replicas = 2

        resources = {
          requests = {
            cpu    = "100m"
            memory = "256Mi"
          }
          limits = {
            cpu    = "1000m"
            memory = "1Gi"
          }
        }
      }

      cleanupController = {
        replicas = 2

        resources = {
          requests = {
            cpu    = "100m"
            memory = "128Mi"
          }
          limits = {
            cpu    = "500m"
            memory = "512Mi"
          }
        }
      }

      reportsController = {
        replicas = 2

        resources = {
          requests = {
            cpu    = "100m"
            memory = "128Mi"
          }
          limits = {
            cpu    = "500m"
            memory = "512Mi"
          }
        }
      }

      config = {
        webhooks = [
          {
            namespaceSelector = {
              matchExpressions = [
                {
                  key      = "kubernetes.io/metadata.name"
                  operator = "NotIn"
                  values   = ["kube-system", "kyverno"]
                }
              ]
            }
          }
        ]
      }

      metricsService = {
        create = true
      }

      serviceMonitor = {
        enabled = var.enable_prometheus_stack
      }
    })
  ]
}

# Kyverno Policies
resource "helm_release" "kyverno_policies" {
  count = var.enable_kyverno ? 1 : 0

  name       = "kyverno-policies"
  repository = "https://kyverno.github.io/kyverno"
  chart      = "kyverno-policies"
  version    = "3.1.4"
  namespace  = "kyverno"

  depends_on = [
    helm_release.kyverno
  ]

  values = [
    yamlencode({
      podSecurityStandard = "restricted"

      validationFailureAction = "Audit" # Change to "Enforce" in production

      # Best Practices
      policies = {
        disallow-capabilities = {
          enabled = true
        }
        disallow-host-namespaces = {
          enabled = true
        }
        disallow-host-path = {
          enabled = true
        }
        disallow-host-ports = {
          enabled = true
        }
        disallow-privileged-containers = {
          enabled = true
        }
        disallow-proc-mount = {
          enabled = true
        }
        disallow-selinux = {
          enabled = true
        }
        require-drop-all-capabilities = {
          enabled = true
        }
        require-non-root-user = {
          enabled = true
        }
        require-run-as-nonroot = {
          enabled = true
        }
        restrict-apparmor-profiles = {
          enabled = true
        }
        restrict-seccomp = {
          enabled = true
        }
        restrict-sysctls = {
          enabled = true
        }
        restrict-volume-types = {
          enabled = true
        }
      }
    })
  ]
}
