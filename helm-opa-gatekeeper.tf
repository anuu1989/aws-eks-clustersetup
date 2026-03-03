# OPA Gatekeeper Installation
resource "helm_release" "opa_gatekeeper" {
  count = var.enable_opa_gatekeeper ? 1 : 0

  name       = "gatekeeper"
  repository = "https://open-policy-agent.github.io/gatekeeper/charts"
  chart      = "gatekeeper"
  version    = var.opa_gatekeeper_version
  namespace  = "gatekeeper-system"

  create_namespace = true

  depends_on = [
    time_sleep.wait_for_cluster
  ]

  values = [
    yamlencode({
      # Replicas for high availability
      replicas = 3

      # Audit configuration
      audit = {
        replicas = 2
        resources = {
          limits = {
            cpu    = "1000m"
            memory = "512Mi"
          }
          requests = {
            cpu    = "100m"
            memory = "256Mi"
          }
        }
        # Audit interval
        auditInterval = 60
        # Constraint violation limit
        constraintViolationsLimit = 20
        # Audit from cache
        auditFromCache = false
        # Audit chunk size
        auditChunkSize = 500
        # Log level
        logLevel = "INFO"
        # Emit audit events
        emitAuditEvents = true
        # Emit admission events
        emitAdmissionEvents = true
      }

      # Controller manager resources
      controllerManager = {
        resources = {
          limits = {
            cpu    = "1000m"
            memory = "512Mi"
          }
          requests = {
            cpu    = "100m"
            memory = "256Mi"
          }
        }
        # Exempt namespaces from admission control
        exemptNamespaces = [
          "kube-system",
          "gatekeeper-system"
        ]
        # Log level
        logLevel = "INFO"
        # Emit events
        emitAdmissionEvents = true
        emitAuditEvents     = true
      }

      # Webhook configuration
      webhook = {
        # Failure policy
        failurePolicy = "Ignore"
        # Namespace selector
        namespaceSelector = {
          matchExpressions = [
            {
              key      = "admission.gatekeeper.sh/ignore"
              operator = "DoesNotExist"
            }
          ]
        }
      }

      # Enable mutation
      enableMutation = true

      # Mutation webhook
      mutatingWebhookFailurePolicy = "Ignore"
      mutatingWebhookReinvocationPolicy = "Never"
      mutatingWebhookAnnotations = {}

      # Pod disruption budget
      podDisruptionBudget = {
        enabled = true
        minAvailable = 1
      }

      # Enable deletion operations
      enableDeleteOperations = false

      # Enable external data
      enableExternalData = false

      # Enable generator resource expansion
      enableGeneratorResourceExpansion = true

      # Metrics
      metrics = {
        enabled = true
      }

      # Resource quotas
      resourceQuota = false

      # Priority class
      priorityClassName = "system-cluster-critical"

      # Node selector
      nodeSelector = {
        "kubernetes.io/os" = "linux"
      }

      # Tolerations
      tolerations = []

      # Affinity
      affinity = {
        podAntiAffinity = {
          preferredDuringSchedulingIgnoredDuringExecution = [
            {
              weight = 100
              podAffinityTerm = {
                labelSelector = {
                  matchExpressions = [
                    {
                      key      = "app"
                      operator = "In"
                      values   = ["gatekeeper"]
                    }
                  ]
                }
                topologyKey = "kubernetes.io/hostname"
              }
            }
          ]
        }
      }

      # Security context
      podSecurityContext = {
        runAsNonRoot = true
        runAsUser    = 1000
        fsGroup      = 999
        supplementalGroups = [999]
      }

      # Container security context
      securityContext = {
        allowPrivilegeEscalation = false
        capabilities = {
          drop = ["ALL"]
        }
        readOnlyRootFilesystem = true
        runAsNonRoot           = true
        runAsUser              = 1000
      }
    })
  ]
}

# Wait for Gatekeeper to be ready before applying policies
resource "time_sleep" "wait_for_gatekeeper" {
  count = var.enable_opa_gatekeeper ? 1 : 0

  depends_on = [helm_release.opa_gatekeeper]

  create_duration = "30s"
}
