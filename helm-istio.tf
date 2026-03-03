# Istio Base Installation
resource "helm_release" "istio_base" {
  count = var.enable_istio ? 1 : 0

  name       = "istio-base"
  repository = "https://istio-release.storage.googleapis.com/charts"
  chart      = "base"
  version    = var.istio_version
  namespace  = "istio-system"

  create_namespace = true

  depends_on = [
    helm_release.cilium
  ]
}

# Istiod (Control Plane)
resource "helm_release" "istiod" {
  count = var.enable_istio ? 1 : 0

  name       = "istiod"
  repository = "https://istio-release.storage.googleapis.com/charts"
  chart      = "istiod"
  version    = var.istio_version
  namespace  = "istio-system"

  depends_on = [
    helm_release.istio_base
  ]

  values = [
    yamlencode({
      global = {
        # Mesh configuration
        meshID = var.cluster_name
        multiCluster = {
          clusterName = var.cluster_name
        }
        network = var.cluster_name

        # Logging configuration
        logging = {
          level = "default:info"
        }

        # Proxy configuration
        proxy = {
          resources = {
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
            limits = {
              cpu    = "2000m"
              memory = "1024Mi"
            }
          }
          # Enable automatic sidecar injection
          autoInject = "enabled"
          
          # Access logging
          accessLogFile = "/dev/stdout"
          accessLogEncoding = "JSON"
        }

        # Tracing configuration
        tracer = {
          zipkin = {
            address = ""
          }
        }
      }

      pilot = {
        autoscaleEnabled = true
        autoscaleMin     = 2
        autoscaleMax     = 5
        
        resources = {
          requests = {
            cpu    = "500m"
            memory = "2048Mi"
          }
          limits = {
            cpu    = "1000m"
            memory = "4096Mi"
          }
        }

        # Enable configuration validation
        configValidation = true

        # CPU target for autoscaling
        cpu = {
          targetAverageUtilization = 80
        }

        # Environment variables
        env = {
          PILOT_ENABLE_WORKLOAD_ENTRY_AUTOREGISTRATION = true
          PILOT_ENABLE_WORKLOAD_ENTRY_HEALTHCHECKS     = true
        }
      }

      # Telemetry configuration
      telemetry = {
        enabled = true
        v2 = {
          enabled = true
          prometheus = {
            enabled = true
          }
        }
      }

      # Security
      meshConfig = {
        accessLogFile = "/dev/stdout"
        enableTracing = true
        defaultConfig = {
          proxyMetadata = {}
          tracing = {
            sampling = 1.0
          }
        }
        enablePrometheusMerge = true
      }
    })
  ]
}

# Istio Ingress Gateway
resource "helm_release" "istio_ingress" {
  count = var.enable_istio ? 1 : 0

  name       = "istio-ingress"
  repository = "https://istio-release.storage.googleapis.com/charts"
  chart      = "gateway"
  version    = var.istio_version
  namespace  = "istio-ingress"

  create_namespace = true

  depends_on = [
    helm_release.istiod
  ]

  values = [
    yamlencode({
      labels = {
        istio = "ingressgateway"
      }

      service = {
        type = "LoadBalancer"
        ports = [
          {
            name       = "status-port"
            port       = 15021
            protocol   = "TCP"
            targetPort = 15021
          },
          {
            name       = "http2"
            port       = 80
            protocol   = "TCP"
            targetPort = 80
          },
          {
            name       = "https"
            port       = 443
            protocol   = "TCP"
            targetPort = 443
          }
        ]
        annotations = {
          "service.beta.kubernetes.io/aws-load-balancer-type"            = "nlb"
          "service.beta.kubernetes.io/aws-load-balancer-scheme"          = "internet-facing"
          "service.beta.kubernetes.io/aws-load-balancer-nlb-target-type" = "ip"
        }
      }

      resources = {
        requests = {
          cpu    = "100m"
          memory = "128Mi"
        }
        limits = {
          cpu    = "2000m"
          memory = "1024Mi"
        }
      }

      autoscaling = {
        enabled     = true
        minReplicas = 2
        maxReplicas = 5
        targetCPUUtilizationPercentage = 80
      }

      podAnnotations = {
        "prometheus.io/scrape" = "true"
        "prometheus.io/port"   = "15020"
        "prometheus.io/path"   = "/stats/prometheus"
      }

      securityContext = {
        runAsUser    = 1337
        runAsGroup   = 1337
        runAsNonRoot = true
        fsGroup      = 1337
      }
    })
  ]
}

# Istio Egress Gateway (optional but recommended)
resource "helm_release" "istio_egress" {
  count = var.enable_istio ? 1 : 0

  name       = "istio-egress"
  repository = "https://istio-release.storage.googleapis.com/charts"
  chart      = "gateway"
  version    = var.istio_version
  namespace  = "istio-egress"

  create_namespace = true

  depends_on = [
    helm_release.istiod
  ]

  values = [
    yamlencode({
      labels = {
        istio = "egressgateway"
      }

      service = {
        type = "ClusterIP"
        ports = [
          {
            name       = "http2"
            port       = 80
            protocol   = "TCP"
            targetPort = 80
          },
          {
            name       = "https"
            port       = 443
            protocol   = "TCP"
            targetPort = 443
          }
        ]
      }

      resources = {
        requests = {
          cpu    = "100m"
          memory = "128Mi"
        }
        limits = {
          cpu    = "2000m"
          memory = "1024Mi"
        }
      }

      autoscaling = {
        enabled     = true
        minReplicas = 2
        maxReplicas = 5
        targetCPUUtilizationPercentage = 80
      }
    })
  ]
}

# Kiali for Istio visualization (optional)
resource "helm_release" "kiali" {
  count = var.enable_istio ? 1 : 0

  name       = "kiali-server"
  repository = "https://kiali.org/helm-charts"
  chart      = "kiali-server"
  version    = "1.79.0"
  namespace  = "istio-system"

  depends_on = [
    helm_release.istiod
  ]

  values = [
    yamlencode({
      auth = {
        strategy = "anonymous"
      }
      deployment = {
        ingress = {
          enabled = false
        }
      }
      external_services = {
        prometheus = {
          url = "http://prometheus-server.monitoring:80"
        }
        grafana = {
          enabled = false
        }
        tracing = {
          enabled = false
        }
      }
    })
  ]
}
