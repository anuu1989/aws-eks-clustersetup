# Logging Stack (Loki, Promtail, Fluent Bit)
resource "helm_release" "loki_stack" {
  count = var.enable_loki_stack ? 1 : 0

  name       = "loki"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "loki-stack"
  version    = "2.9.11"
  namespace  = "logging"

  create_namespace = true

  depends_on = [
    time_sleep.wait_for_cluster
  ]

  values = [
    yamlencode({
      loki = {
        enabled = true
        
        persistence = {
          enabled          = true
          storageClassName = "gp3"
          size             = "100Gi"
        }

        config = {
          auth_enabled = false

          ingester = {
            chunk_idle_period   = "3m"
            chunk_block_size    = 262144
            chunk_retain_period = "1m"
            max_transfer_retries = 0
            lifecycler = {
              ring = {
                kvstore = {
                  store = "inmemory"
                }
                replication_factor = 1
              }
            }
          }

          limits_config = {
            enforce_metric_name      = false
            reject_old_samples       = true
            reject_old_samples_max_age = "168h"
            ingestion_rate_mb        = 10
            ingestion_burst_size_mb  = 20
          }

          schema_config = {
            configs = [{
              from         = "2020-10-24"
              store        = "boltdb-shipper"
              object_store = "filesystem"
              schema       = "v11"
              index = {
                prefix = "index_"
                period = "24h"
              }
            }]
          }

          server = {
            http_listen_port = 3100
          }

          storage_config = {
            boltdb_shipper = {
              active_index_directory = "/data/loki/boltdb-shipper-active"
              cache_location         = "/data/loki/boltdb-shipper-cache"
              cache_ttl              = "24h"
              shared_store           = "filesystem"
            }
            filesystem = {
              directory = "/data/loki/chunks"
            }
          }

          chunk_store_config = {
            max_look_back_period = "0s"
          }

          table_manager = {
            retention_deletes_enabled = true
            retention_period          = "720h" # 30 days
          }

          compactor = {
            working_directory = "/data/loki/boltdb-shipper-compactor"
            shared_store      = "filesystem"
          }
        }

        resources = {
          requests = {
            cpu    = "200m"
            memory = "512Mi"
          }
          limits = {
            cpu    = "1000m"
            memory = "2Gi"
          }
        }
      }

      promtail = {
        enabled = true

        config = {
          clients = [{
            url = "http://loki:3100/loki/api/v1/push"
          }]

          snippets = {
            scrapeConfigs = <<-EOT
              - job_name: kubernetes-pods
                pipeline_stages:
                  - cri: {}
                kubernetes_sd_configs:
                  - role: pod
                relabel_configs:
                  - source_labels:
                      - __meta_kubernetes_pod_controller_name
                    regex: ([0-9a-z-.]+?)(-[0-9a-f]{8,10})?
                    action: replace
                    target_label: __tmp_controller_name
                  - source_labels:
                      - __meta_kubernetes_pod_label_app_kubernetes_io_name
                      - __meta_kubernetes_pod_label_app
                      - __tmp_controller_name
                      - __meta_kubernetes_pod_name
                    regex: ^;*([^;]+)(;.*)?$
                    action: replace
                    target_label: app
                  - source_labels:
                      - __meta_kubernetes_pod_label_app_kubernetes_io_component
                      - __meta_kubernetes_pod_label_component
                    regex: ^;*([^;]+)(;.*)?$
                    action: replace
                    target_label: component
                  - action: replace
                    source_labels:
                    - __meta_kubernetes_pod_node_name
                    target_label: node_name
                  - action: replace
                    source_labels:
                    - __meta_kubernetes_namespace
                    target_label: namespace
                  - action: replace
                    replacement: $1
                    separator: /
                    source_labels:
                    - namespace
                    - app
                    target_label: job
                  - action: replace
                    source_labels:
                    - __meta_kubernetes_pod_name
                    target_label: pod
                  - action: replace
                    source_labels:
                    - __meta_kubernetes_pod_container_name
                    target_label: container
                  - action: replace
                    replacement: /var/log/pods/*$1/*.log
                    separator: /
                    source_labels:
                    - __meta_kubernetes_pod_uid
                    - __meta_kubernetes_pod_container_name
                    target_label: __path__
                  - action: replace
                    regex: true/(.*)
                    replacement: /var/log/pods/*$1/*.log
                    separator: /
                    source_labels:
                    - __meta_kubernetes_pod_annotationpresent_kubernetes_io_config_hash
                    - __meta_kubernetes_pod_annotation_kubernetes_io_config_hash
                    - __meta_kubernetes_pod_container_name
                    target_label: __path__
            EOT
          }
        }

        resources = {
          requests = {
            cpu    = "100m"
            memory = "128Mi"
          }
          limits = {
            cpu    = "200m"
            memory = "256Mi"
          }
        }
      }

      grafana = {
        enabled = false # Using grafana from prometheus-stack
      }
    })
  ]
}

# Fluent Bit for advanced log processing
resource "helm_release" "fluent_bit" {
  count = var.enable_fluent_bit ? 1 : 0

  name       = "fluent-bit"
  repository = "https://fluent.github.io/helm-charts"
  chart      = "fluent-bit"
  version    = "0.43.0"
  namespace  = "logging"

  create_namespace = true

  depends_on = [
    time_sleep.wait_for_cluster
  ]

  values = [
    yamlencode({
      image = {
        repository = "fluent/fluent-bit"
        tag        = "2.2.2"
      }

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

      config = {
        service = <<-EOT
          [SERVICE]
              Daemon Off
              Flush 1
              Log_Level info
              Parsers_File parsers.conf
              Parsers_File custom_parsers.conf
              HTTP_Server On
              HTTP_Listen 0.0.0.0
              HTTP_Port 2020
              Health_Check On
        EOT

        inputs = <<-EOT
          [INPUT]
              Name tail
              Path /var/log/containers/*.log
              multiline.parser docker, cri
              Tag kube.*
              Mem_Buf_Limit 5MB
              Skip_Long_Lines On

          [INPUT]
              Name systemd
              Tag host.*
              Systemd_Filter _SYSTEMD_UNIT=kubelet.service
              Read_From_Tail On
        EOT

        filters = <<-EOT
          [FILTER]
              Name kubernetes
              Match kube.*
              Kube_URL https://kubernetes.default.svc:443
              Kube_CA_File /var/run/secrets/kubernetes.io/serviceaccount/ca.crt
              Kube_Token_File /var/run/secrets/kubernetes.io/serviceaccount/token
              Kube_Tag_Prefix kube.var.log.containers.
              Merge_Log On
              Keep_Log Off
              K8S-Logging.Parser On
              K8S-Logging.Exclude On

          [FILTER]
              Name modify
              Match kube.*
              Add cluster_name ${var.cluster_name}
              Add environment ${var.environment}
        EOT

        outputs = <<-EOT
          [OUTPUT]
              Name cloudwatch_logs
              Match kube.*
              region ${var.region}
              log_group_name /aws/eks/${var.cluster_name}/application
              log_stream_prefix fluent-bit-
              auto_create_group true

          [OUTPUT]
              Name cloudwatch_logs
              Match host.*
              region ${var.region}
              log_group_name /aws/eks/${var.cluster_name}/host
              log_stream_prefix fluent-bit-
              auto_create_group true
        EOT
      }

      serviceAccount = {
        create = true
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.fluent_bit[0].arn
        }
      }

      tolerations = [
        {
          key      = "node-role.kubernetes.io/master"
          operator = "Exists"
          effect   = "NoSchedule"
        }
      ]
    })
  ]
}

# IAM role for Fluent Bit
resource "aws_iam_role" "fluent_bit" {
  count = var.enable_fluent_bit ? 1 : 0

  name = "${var.cluster_name}-fluent-bit"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = module.eks.oidc_provider_arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${module.eks.oidc_provider}:sub" = "system:serviceaccount:logging:fluent-bit"
            "${module.eks.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_policy" "fluent_bit" {
  count = var.enable_fluent_bit ? 1 : 0

  name = "${var.cluster_name}-fluent-bit"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = "arn:aws:logs:${var.region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/eks/${var.cluster_name}/*"
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "fluent_bit" {
  count = var.enable_fluent_bit ? 1 : 0

  role       = aws_iam_role.fluent_bit[0].name
  policy_arn = aws_iam_policy.fluent_bit[0].arn
}
