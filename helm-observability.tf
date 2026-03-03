# Distributed Tracing and Additional Observability

# Tempo - Distributed Tracing
resource "helm_release" "tempo" {
  count = var.enable_tempo ? 1 : 0

  name       = "tempo"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "tempo"
  version    = "1.7.2"
  namespace  = "monitoring"

  create_namespace = false

  depends_on = [
    time_sleep.wait_for_cluster,
    helm_release.prometheus_stack
  ]

  values = [
    yamlencode({
      tempo = {
        repository = "grafana/tempo"
        tag        = "2.3.1"

        resources = {
          requests = {
            cpu    = "500m"
            memory = "1Gi"
          }
          limits = {
            cpu    = "2000m"
            memory = "4Gi"
          }
        }

        storage = {
          trace = {
            backend = "s3"
            s3 = {
              bucket          = aws_s3_bucket.tempo[0].id
              region          = var.region
              forcepathstyle  = false
            }
          }
        }

        receivers = {
          jaeger = {
            protocols = {
              grpc = {
                endpoint = "0.0.0.0:14250"
              }
              thrift_http = {
                endpoint = "0.0.0.0:14268"
              }
              thrift_compact = {
                endpoint = "0.0.0.0:6831"
              }
            }
          }
          opencensus = null
          otlp = {
            protocols = {
              grpc = {
                endpoint = "0.0.0.0:4317"
              }
              http = {
                endpoint = "0.0.0.0:4318"
              }
            }
          }
          zipkin = null
        }

        retention = "720h" # 30 days
      }

      serviceAccount = {
        create = true
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.tempo[0].arn
        }
      }

      persistence = {
        enabled = true
        size    = "10Gi"
      }
    })
  ]
}

# S3 Bucket for Tempo
resource "aws_s3_bucket" "tempo" {
  count = var.enable_tempo ? 1 : 0

  bucket = "${var.cluster_name}-tempo-traces-${data.aws_caller_identity.current.account_id}"

  tags = merge(
    var.tags,
    {
      Name = "${var.cluster_name}-tempo-traces"
    }
  )
}

resource "aws_s3_bucket_versioning" "tempo" {
  count = var.enable_tempo ? 1 : 0

  bucket = aws_s3_bucket.tempo[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tempo" {
  count = var.enable_tempo ? 1 : 0

  bucket = aws_s3_bucket.tempo[0].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "tempo" {
  count = var.enable_tempo ? 1 : 0

  bucket = aws_s3_bucket.tempo[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "tempo" {
  count = var.enable_tempo ? 1 : 0

  bucket = aws_s3_bucket.tempo[0].id

  rule {
    id     = "delete-old-traces"
    status = "Enabled"

    filter {}

    expiration {
      days = 30
    }
  }
}

# IAM Role for Tempo
resource "aws_iam_role" "tempo" {
  count = var.enable_tempo ? 1 : 0

  name = "${var.cluster_name}-tempo"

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
            "${module.eks.oidc_provider}:sub" = "system:serviceaccount:monitoring:tempo"
            "${module.eks.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_policy" "tempo" {
  count = var.enable_tempo ? 1 : 0

  name = "${var.cluster_name}-tempo"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:PutObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.tempo[0].arn,
          "${aws_s3_bucket.tempo[0].arn}/*"
        ]
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "tempo" {
  count = var.enable_tempo ? 1 : 0

  role       = aws_iam_role.tempo[0].name
  policy_arn = aws_iam_policy.tempo[0].arn
}
