# Sample Operator Namespace
resource "kubernetes_namespace" "sample_operator" {
  count = var.enable_sample_operator ? 1 : 0

  metadata {
    name = "sample-operator"
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
      "istio-injection"              = "enabled"
    }
  }

  depends_on = [
    helm_release.istiod
  ]
}

# Service Account for Sample Operator
resource "kubernetes_service_account" "sample_operator" {
  count = var.enable_sample_operator ? 1 : 0

  metadata {
    name      = "sample-operator-sa"
    namespace = kubernetes_namespace.sample_operator[0].metadata[0].name
    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.sample_operator[0].arn
    }
  }

  automount_service_account_token = true
}

# ClusterRole for Sample Operator
resource "kubernetes_cluster_role" "sample_operator" {
  count = var.enable_sample_operator ? 1 : 0

  metadata {
    name = "sample-operator-role"
  }

  rule {
    api_groups = [""]
    resources  = ["pods", "services", "configmaps", "secrets"]
    verbs      = ["get", "list", "watch", "create", "update", "patch", "delete"]
  }

  rule {
    api_groups = ["apps"]
    resources  = ["deployments", "statefulsets", "daemonsets"]
    verbs      = ["get", "list", "watch", "create", "update", "patch", "delete"]
  }

  rule {
    api_groups = [""]
    resources  = ["events"]
    verbs      = ["create", "patch"]
  }

  rule {
    api_groups = ["sample.example.com"]
    resources  = ["sampleresources", "sampleresources/status", "sampleresources/finalizers"]
    verbs      = ["get", "list", "watch", "create", "update", "patch", "delete"]
  }
}

# ClusterRoleBinding for Sample Operator
resource "kubernetes_cluster_role_binding" "sample_operator" {
  count = var.enable_sample_operator ? 1 : 0

  metadata {
    name = "sample-operator-rolebinding"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = kubernetes_cluster_role.sample_operator[0].metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.sample_operator[0].metadata[0].name
    namespace = kubernetes_namespace.sample_operator[0].metadata[0].name
  }
}

# Sample Operator Deployment
resource "kubernetes_deployment" "sample_operator" {
  count = var.enable_sample_operator ? 1 : 0

  metadata {
    name      = "sample-operator"
    namespace = kubernetes_namespace.sample_operator[0].metadata[0].name
    labels = {
      "app.kubernetes.io/name"    = "sample-operator"
      "app.kubernetes.io/version" = "1.0.0"
    }
  }

  spec {
    replicas = 2

    selector {
      match_labels = {
        "app.kubernetes.io/name" = "sample-operator"
      }
    }

    template {
      metadata {
        labels = {
          "app.kubernetes.io/name"    = "sample-operator"
          "app.kubernetes.io/version" = "1.0.0"
        }
        annotations = {
          "prometheus.io/scrape" = "true"
          "prometheus.io/port"   = "8080"
        }
      }

      spec {
        service_account_name            = kubernetes_service_account.sample_operator[0].metadata[0].name
        automount_service_account_token = true

        security_context {
          run_as_non_root = true
          run_as_user     = 1000
          fs_group        = 1000
        }

        container {
          name  = "manager"
          image = "gcr.io/kubebuilder/kube-rbac-proxy:v0.13.1" # Replace with actual operator image

          command = [
            "/manager"
          ]

          args = [
            "--leader-elect",
            "--health-probe-bind-address=:8081",
            "--metrics-bind-address=:8080"
          ]

          port {
            name           = "metrics"
            container_port = 8080
            protocol       = "TCP"
          }

          port {
            name           = "health"
            container_port = 8081
            protocol       = "TCP"
          }

          liveness_probe {
            http_get {
              path = "/healthz"
              port = 8081
            }
            initial_delay_seconds = 15
            period_seconds        = 20
          }

          readiness_probe {
            http_get {
              path = "/readyz"
              port = 8081
            }
            initial_delay_seconds = 5
            period_seconds        = 10
          }

          resources {
            limits = {
              cpu    = "500m"
              memory = "512Mi"
            }
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
          }

          security_context {
            allow_privilege_escalation = false
            capabilities {
              drop = ["ALL"]
            }
            read_only_root_filesystem = true
            run_as_non_root           = true
          }

          env {
            name  = "AWS_REGION"
            value = var.region
          }

          env {
            name = "POD_NAMESPACE"
            value_from {
              field_ref {
                field_path = "metadata.namespace"
              }
            }
          }
        }

        affinity {
          pod_anti_affinity {
            preferred_during_scheduling_ignored_during_execution {
              weight = 100
              pod_affinity_term {
                label_selector {
                  match_expressions {
                    key      = "app.kubernetes.io/name"
                    operator = "In"
                    values   = ["sample-operator"]
                  }
                }
                topology_key = "kubernetes.io/hostname"
              }
            }
          }
        }
      }
    }
  }

  depends_on = [
    kubernetes_cluster_role_binding.sample_operator
  ]
}

# Sample Operator Service
resource "kubernetes_service" "sample_operator" {
  count = var.enable_sample_operator ? 1 : 0

  metadata {
    name      = "sample-operator-metrics"
    namespace = kubernetes_namespace.sample_operator[0].metadata[0].name
    labels = {
      "app.kubernetes.io/name" = "sample-operator"
    }
  }

  spec {
    selector = {
      "app.kubernetes.io/name" = "sample-operator"
    }

    port {
      name        = "metrics"
      port        = 8080
      target_port = 8080
      protocol    = "TCP"
    }

    type = "ClusterIP"
  }
}
