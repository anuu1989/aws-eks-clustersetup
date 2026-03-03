# Backup and Disaster Recovery

# Velero - Backup and Restore
resource "helm_release" "velero" {
  count = var.enable_velero ? 1 : 0

  name       = "velero"
  repository = "https://vmware-tanzu.github.io/helm-charts"
  chart      = "velero"
  version    = "5.2.0"
  namespace  = "velero"

  create_namespace = true

  depends_on = [
    time_sleep.wait_for_cluster,
    aws_s3_bucket.velero
  ]

  values = [
    yamlencode({
      initContainers = [
        {
          name  = "velero-plugin-for-aws"
          image = "velero/velero-plugin-for-aws:v1.9.0"
          volumeMounts = [
            {
              mountPath = "/target"
              name      = "plugins"
            }
          ]
        }
      ]

      configuration = {
        backupStorageLocation = [
          {
            name     = "default"
            provider = "aws"
            bucket   = aws_s3_bucket.velero[0].id
            prefix   = "backups"
            config = {
              region = var.region
            }
          }
        ]

        volumeSnapshotLocation = [
          {
            name     = "default"
            provider = "aws"
            config = {
              region = var.region
            }
          }
        ]

        features = "EnableCSI"
      }

      credentials = {
        useSecret = false
      }

      serviceAccount = {
        server = {
          create = true
          annotations = {
            "eks.amazonaws.com/role-arn" = aws_iam_role.velero[0].arn
          }
        }
      }

      schedules = {
        daily = {
          disabled = false
          schedule = var.velero_backup_schedule
          template = {
            ttl                   = "720h" # 30 days
            includedNamespaces    = ["*"]
            snapshotVolumes       = true
            includeClusterResources = true
          }
        }
      }

      resources = {
        requests = {
          cpu    = "500m"
          memory = "512Mi"
        }
        limits = {
          cpu    = "1000m"
          memory = "1Gi"
        }
      }
    })
  ]
}

# S3 Bucket for Velero
resource "aws_s3_bucket" "velero" {
  count = var.enable_velero ? 1 : 0

  bucket = "${var.cluster_name}-velero-backups-${data.aws_caller_identity.current.account_id}"

  tags = merge(
    var.tags,
    {
      Name = "${var.cluster_name}-velero-backups"
    }
  )
}

resource "aws_s3_bucket_versioning" "velero" {
  count = var.enable_velero ? 1 : 0

  bucket = aws_s3_bucket.velero[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "velero" {
  count = var.enable_velero ? 1 : 0

  bucket = aws_s3_bucket.velero[0].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "velero" {
  count = var.enable_velero ? 1 : 0

  bucket = aws_s3_bucket.velero[0].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# IAM Role for Velero
resource "aws_iam_role" "velero" {
  count = var.enable_velero ? 1 : 0

  name = "${var.cluster_name}-velero"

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
            "${module.eks.oidc_provider}:sub" = "system:serviceaccount:velero:velero"
            "${module.eks.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_policy" "velero" {
  count = var.enable_velero ? 1 : 0

  name = "${var.cluster_name}-velero"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ec2:DescribeVolumes",
          "ec2:DescribeSnapshots",
          "ec2:CreateTags",
          "ec2:CreateVolume",
          "ec2:CreateSnapshot",
          "ec2:DeleteSnapshot"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:PutObject",
          "s3:AbortMultipartUpload",
          "s3:ListMultipartUploadParts"
        ]
        Resource = "${aws_s3_bucket.velero[0].arn}/*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket"
        ]
        Resource = aws_s3_bucket.velero[0].arn
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "velero" {
  count = var.enable_velero ? 1 : 0

  role       = aws_iam_role.velero[0].name
  policy_arn = aws_iam_policy.velero[0].arn
}
