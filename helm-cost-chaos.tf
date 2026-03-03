# Cost Management and Chaos Engineering

# Kubecost - Cost Monitoring and Optimization
resource "helm_release" "kubecost" {
  count = var.enable_kubecost ? 1 : 0

  name       = "kubecost"
  repository = "https://kubecost.github.io/cost-analyzer"
  chart      = "cost-analyzer"
  version    = "2.1.0"
  namespace  = "kubecost"

  create_namespace = true

  depends_on = [
    time_sleep.wait_for_cluster
  ]

  values = [
    yamlencode({
      global = {
        prometheus = {
          enabled = false
          fqdn    = var.enable_prometheus_stack ? "http://kube-prometheus-stack-prometheus.monitoring.svc.cluster.local:9090" : ""
        }
        grafana = {
          enabled = false
          domainName = var.enable_prometheus_stack ? "kube-prometheus-stack-grafana.monitoring.svc.cluster.local" : ""
        }
      }

      kubecostProductConfigs = {
        clusterName = var.cluster_name
      }

      kubecostModel = {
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

      kubecostFrontend = {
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

      ingress = {
        enabled = false
      }

      persistentVolume = {
        enabled      = true
        size         = "32Gi"
        storageClass = "gp3"
      }

      serviceAccount = {
        create = true
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.kubecost[0].arn
        }
      }
    })
  ]
}

# IAM Role for Kubecost
resource "aws_iam_role" "kubecost" {
  count = var.enable_kubecost ? 1 : 0

  name = "${var.cluster_name}-kubecost"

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
            "${module.eks.oidc_provider}:sub" = "system:serviceaccount:kubecost:kubecost-cost-analyzer"
            "${module.eks.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_policy" "kubecost" {
  count = var.enable_kubecost ? 1 : 0

  name = "${var.cluster_name}-kubecost"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ce:GetCostAndUsage",
          "ce:GetCostForecast",
          "ce:GetDimensionValues",
          "ce:GetTags"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:DescribeInstances",
          "ec2:DescribeVolumes",
          "ec2:DescribeSnapshots",
          "ec2:DescribeRegions"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "cloudwatch:GetMetricStatistics",
          "cloudwatch:ListMetrics"
        ]
        Resource = "*"
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "kubecost" {
  count = var.enable_kubecost ? 1 : 0

  role       = aws_iam_role.kubecost[0].name
  policy_arn = aws_iam_policy.kubecost[0].arn
}

# Chaos Mesh - Chaos Engineering
resource "helm_release" "chaos_mesh" {
  count = var.enable_chaos_mesh ? 1 : 0

  name       = "chaos-mesh"
  repository = "https://charts.chaos-mesh.org"
  chart      = "chaos-mesh"
  version    = "2.6.2"
  namespace  = "chaos-mesh"

  create_namespace = true

  depends_on = [
    time_sleep.wait_for_cluster
  ]

  values = [
    yamlencode({
      controllerManager = {
        replicaCount = 2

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

      chaosDaemon = {
        runtime    = "containerd"
        socketPath = "/run/containerd/containerd.sock"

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

      dashboard = {
        create = true
        
        replicaCount = 2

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

        ingress = {
          enabled = false
        }

        securityMode = true
      }

      dnsServer = {
        create = true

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

      prometheus = {
        enabled = var.enable_prometheus_stack
        serviceMonitor = {
          enabled = var.enable_prometheus_stack
        }
      }
    })
  ]
}
