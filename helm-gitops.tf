# GitOps Tools

# ArgoCD
resource "helm_release" "argocd" {
  count = var.enable_argocd ? 1 : 0

  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = "5.51.6"
  namespace  = "argocd"

  create_namespace = true

  timeout = 600
  wait    = true

  depends_on = [
    time_sleep.wait_for_cluster,
    helm_release.aws_load_balancer_controller
  ]

  values = [
    yamlencode({
      global = {
        domain = "argocd.${var.cluster_name}.local"
      }

      server = {
        replicas = 2

        autoscaling = {
          enabled     = true
          minReplicas = 2
          maxReplicas = 5
        }

        resources = {
          requests = {
            cpu    = "100m"
            memory = "256Mi"
          }
          limits = {
            cpu    = "500m"
            memory = "512Mi"
          }
        }

        metrics = {
          enabled = true
          serviceMonitor = {
            enabled = var.enable_prometheus_stack
          }
        }

        service = {
          type = "LoadBalancer"
          annotations = {
            "service.beta.kubernetes.io/aws-load-balancer-type"              = "nlb"
            "service.beta.kubernetes.io/aws-load-balancer-scheme"            = "internet-facing"
            "service.beta.kubernetes.io/aws-load-balancer-cross-zone-load-balancing-enabled" = "true"
          }
        }

        ingress = {
          enabled = false
        }
      }

      controller = {
        replicas = 2

        resources = {
          requests = {
            cpu    = "500m"
            memory = "1Gi"
          }
          limits = {
            cpu    = "2000m"
            memory = "2Gi"
          }
        }

        metrics = {
          enabled = true
          serviceMonitor = {
            enabled = var.enable_prometheus_stack
          }
        }
      }

      repoServer = {
        replicas = 2

        autoscaling = {
          enabled     = true
          minReplicas = 2
          maxReplicas = 5
        }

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

        metrics = {
          enabled = true
          serviceMonitor = {
            enabled = var.enable_prometheus_stack
          }
        }
      }

      applicationSet = {
        enabled  = true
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

      dex = {
        enabled = false
      }

      redis = {
        enabled = true
        
        resources = {
          requests = {
            cpu    = "100m"
            memory = "128Mi"
          }
          limits = {
            cpu    = "500m"
            memory = "256Mi"
          }
        }
      }

      configs = {
        params = {
          "server.insecure" = true
        }
      }
    })
  ]
}

# Flux (alternative to ArgoCD)
resource "helm_release" "flux" {
  count = var.enable_flux ? 1 : 0

  name       = "flux2"
  repository = "https://fluxcd-community.github.io/helm-charts"
  chart      = "flux2"
  version    = "2.12.2"
  namespace  = "flux-system"

  create_namespace = true

  depends_on = [
    time_sleep.wait_for_cluster
  ]

  values = [
    yamlencode({
      installCRDs = true

      helmController = {
        create = true
        resources = {
          requests = {
            cpu    = "100m"
            memory = "64Mi"
          }
          limits = {
            cpu    = "1000m"
            memory = "1Gi"
          }
        }
      }

      sourceController = {
        create = true
        resources = {
          requests = {
            cpu    = "100m"
            memory = "64Mi"
          }
          limits = {
            cpu    = "1000m"
            memory = "1Gi"
          }
        }
      }

      kustomizeController = {
        create = true
        resources = {
          requests = {
            cpu    = "100m"
            memory = "64Mi"
          }
          limits = {
            cpu    = "1000m"
            memory = "1Gi"
          }
        }
      }

      notificationController = {
        create = true
        resources = {
          requests = {
            cpu    = "100m"
            memory = "64Mi"
          }
          limits = {
            cpu    = "1000m"
            memory = "512Mi"
          }
        }
      }

      imageAutomationController = {
        create = true
        resources = {
          requests = {
            cpu    = "100m"
            memory = "64Mi"
          }
          limits = {
            cpu    = "1000m"
            memory = "1Gi"
          }
        }
      }

      imageReflectionController = {
        create = true
        resources = {
          requests = {
            cpu    = "100m"
            memory = "64Mi"
          }
          limits = {
            cpu    = "1000m"
            memory = "1Gi"
          }
        }
      }
    })
  ]
}
