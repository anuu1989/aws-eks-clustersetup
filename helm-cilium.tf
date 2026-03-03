# Cilium CNI Installation
resource "helm_release" "cilium" {
  count = var.enable_cilium ? 1 : 0

  name       = "cilium"
  repository = "https://helm.cilium.io/"
  chart      = "cilium"
  version    = var.cilium_version
  namespace  = "kube-system"

  depends_on = [
    time_sleep.wait_for_cluster
  ]

  timeout = 600

  set {
    name  = "kubeProxyReplacement"
    value = "true"
  }

  values = [
    yamlencode({
      # Cluster identification
      cluster = {
        name = var.cluster_name
        id   = 1
      }

      # EKS specific configuration
      eni = {
        enabled = true
      }
      ipam = {
        mode = "eni"
      }
      egressMasqueradeInterfaces = "eth0"
      routingMode                = "native"

      # Enable Hubble for observability
      hubble = {
        enabled = true
        relay = {
          enabled = true
        }
        ui = {
          enabled = true
          service = {
            type = "ClusterIP"
          }
        }
        metrics = {
          enabled = [
            "dns",
            "drop",
            "tcp",
            "flow",
            "icmp",
            "http"
          ]
          serviceMonitor = {
            enabled = false # Set to true if Prometheus operator is installed
          }
        }
      }

      # Enable Prometheus metrics
      prometheus = {
        enabled = true
        serviceMonitor = {
          enabled = false # Set to true if Prometheus operator is installed
        }
      }

      # Operator configuration
      operator = {
        replicas = 2
        prometheus = {
          enabled = true
        }
      }

      # Enable network policies
      policyEnforcementMode = "default"

      # Enable bandwidth manager
      bandwidthManager = {
        enabled = true
      }

      # Enable local redirect policy
      localRedirectPolicy = true

      # Enable host firewall
      hostFirewall = {
        enabled = true
      }

      # Enable BGP control plane (useful for advanced networking)
      bgpControlPlane = {
        enabled = false # Enable if needed
      }

      # Security features
      encryption = {
        enabled = false # Enable for pod-to-pod encryption (requires kernel support)
        type    = "wireguard"
      }

      # Enable cluster mesh (for multi-cluster)
      clustermesh = {
        useAPIServer = false # Enable for multi-cluster setup
      }

      # Resource limits
      resources = {
        limits = {
          cpu    = "1000m"
          memory = "1Gi"
        }
        requests = {
          cpu    = "100m"
          memory = "128Mi"
        }
      }

      # Enable IPv4
      ipv4 = {
        enabled = true
      }

      # Disable IPv6 (enable if needed)
      ipv6 = {
        enabled = false
      }

      # Enable kube-proxy replacement
      kubeProxyReplacement = "strict"

      # Enable socket LB
      socketLB = {
        enabled = true
      }

      # Node port configuration
      nodePort = {
        enabled = true
      }

      # Enable host port
      hostPort = {
        enabled = true
      }

      # Enable external IPs
      externalIPs = {
        enabled = true
      }

      # Enable host services
      hostServices = {
        enabled = true
      }

      # Enable node local DNS cache
      nodeLocalDNS = {
        enabled = false # Enable if using node-local-dns
      }

      # Rollout configuration
      rollOutCiliumPods = true

      # Priority class
      priorityClassName = "system-node-critical"

      # Update strategy
      updateStrategy = {
        type = "RollingUpdate"
        rollingUpdate = {
          maxUnavailable = 1
        }
      }
    })
  ]
}

# Create namespace for Cilium monitoring tools
resource "kubernetes_namespace" "cilium_monitoring" {
  count = var.enable_cilium ? 1 : 0

  metadata {
    name = "cilium-monitoring"
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }

  depends_on = [
    helm_release.cilium
  ]
}
