# Prometheus Stack (Prometheus, Grafana, AlertManager)
resource "helm_release" "prometheus_stack" {
  count = var.enable_prometheus_stack ? 1 : 0

  name       = "kube-prometheus-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = "55.5.0"
  namespace  = "monitoring"

  create_namespace = true

  depends_on = [
    time_sleep.wait_for_cluster
  ]

  values = [
    yamlencode({
      # Prometheus configuration
      prometheus = {
        prometheusSpec = {
          replicas = 2
          retention = "30d"
          retentionSize = "50GB"
          
          resources = {
            requests = {
              cpu    = "500m"
              memory = "2Gi"
            }
            limits = {
              cpu    = "2000m"
              memory = "8Gi"
            }
          }

          storageSpec = {
            volumeClaimTemplate = {
              spec = {
                storageClassName = "gp3"
                accessModes      = ["ReadWriteOnce"]
                resources = {
                  requests = {
                    storage = "100Gi"
                  }
                }
              }
            }
          }

          # Service monitors
          serviceMonitorSelectorNilUsesHelmValues = false
          podMonitorSelectorNilUsesHelmValues     = false

          # Additional scrape configs
          additionalScrapeConfigs = [
            {
              job_name = "kubernetes-pods"
              kubernetes_sd_configs = [{
                role = "pod"
              }]
              relabel_configs = [
                {
                  source_labels = ["__meta_kubernetes_pod_annotation_prometheus_io_scrape"]
                  action        = "keep"
                  regex         = "true"
                }
              ]
            }
          ]
        }

        ingress = {
          enabled = false
        }
      }

      # Grafana configuration
      grafana = {
        enabled = true
        replicas = 2

        adminPassword = "changeme" # Change in production!

        persistence = {
          enabled          = true
          storageClassName = "gp3"
          size             = "10Gi"
        }

        resources = {
          requests = {
            cpu    = "100m"
            memory = "256Mi"
          }
          limits = {
            cpu    = "500m"
            memory = "1Gi"
          }
        }

        # Grafana dashboards
        dashboardProviders = {
          "dashboardproviders.yaml" = {
            apiVersion = 1
            providers = [{
              name            = "default"
              orgId           = 1
              folder          = ""
              type            = "file"
              disableDeletion = false
              editable        = true
              options = {
                path = "/var/lib/grafana/dashboards/default"
              }
            }]
          }
        }

        dashboards = {
          default = {
            kubernetes-cluster = {
              gnetId     = 7249
              revision   = 1
              datasource = "Prometheus"
            }
            kubernetes-pods = {
              gnetId     = 6417
              revision   = 1
              datasource = "Prometheus"
            }
            istio-mesh = {
              gnetId     = 7639
              revision   = 1
              datasource = "Prometheus"
            }
            cilium-metrics = {
              gnetId     = 16611
              revision   = 1
              datasource = "Prometheus"
            }
          }
        }

        ingress = {
          enabled = false
        }
      }

      # AlertManager configuration
      alertmanager = {
        alertmanagerSpec = {
          replicas = 2

          storage = {
            volumeClaimTemplate = {
              spec = {
                storageClassName = "gp3"
                accessModes      = ["ReadWriteOnce"]
                resources = {
                  requests = {
                    storage = "10Gi"
                  }
                }
              }
            }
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
        }

        config = {
          global = {
            resolve_timeout = "5m"
          }
          route = {
            group_by        = ["alertname", "cluster", "service"]
            group_wait      = "10s"
            group_interval  = "10s"
            repeat_interval = "12h"
            receiver        = "default"
            routes = [
              {
                match = {
                  alertname = "Watchdog"
                }
                receiver = "null"
              }
            ]
          }
          receivers = [
            {
              name = "null"
            },
            {
              name = "default"
              # Add your notification channels here
              # slack_configs, pagerduty_configs, etc.
            }
          ]
        }
      }

      # Node exporter
      nodeExporter = {
        enabled = true
      }

      # Kube state metrics
      kubeStateMetrics = {
        enabled = true
      }

      # Default rules
      defaultRules = {
        create = true
        rules = {
          alertmanager              = true
          etcd                      = true
          configReloaders           = true
          general                   = true
          k8s                       = true
          kubeApiserverAvailability = true
          kubeApiserverSlos         = true
          kubelet                   = true
          kubeProxy                 = true
          kubePrometheusGeneral     = true
          kubePrometheusNodeRecording = true
          kubernetesApps            = true
          kubernetesResources       = true
          kubernetesStorage         = true
          kubernetesSystem          = true
          kubeScheduler             = true
          kubeStateMetrics          = true
          network                   = true
          node                      = true
          nodeExporterAlerting      = true
          nodeExporterRecording     = true
          prometheus                = true
          prometheusOperator        = true
        }
      }
    })
  ]
}

# ServiceMonitor for Istio
resource "kubectl_manifest" "istio_service_monitor" {
  count = var.enable_prometheus_stack && var.enable_istio ? 1 : 0

  yaml_body = <<-YAML
    apiVersion: monitoring.coreos.com/v1
    kind: ServiceMonitor
    metadata:
      name: istio-component-monitor
      namespace: monitoring
      labels:
        monitoring: istio-components
    spec:
      jobLabel: istio
      targetLabels: [app]
      selector:
        matchExpressions:
        - {key: istio, operator: In, values: [pilot]}
      namespaceSelector:
        matchNames:
        - istio-system
      endpoints:
      - port: http-monitoring
        interval: 15s
  YAML

  depends_on = [
    helm_release.prometheus_stack,
    helm_release.istiod
  ]
}

# ServiceMonitor for Cilium
resource "kubectl_manifest" "cilium_service_monitor" {
  count = var.enable_prometheus_stack && var.enable_cilium ? 1 : 0

  yaml_body = <<-YAML
    apiVersion: monitoring.coreos.com/v1
    kind: ServiceMonitor
    metadata:
      name: cilium-agent
      namespace: monitoring
    spec:
      selector:
        matchLabels:
          k8s-app: cilium
      namespaceSelector:
        matchNames:
        - kube-system
      endpoints:
      - port: prometheus
        interval: 10s
        honorLabels: true
  YAML

  depends_on = [
    helm_release.prometheus_stack,
    helm_release.cilium
  ]
}
