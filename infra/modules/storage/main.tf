# One private bucket: app attachments (items/), DB backups (backups/),
# ops scripts for the VMs (ops/) and Kubernetes manifests for deploys (deploy/).
# The bucket itself is made by the AWS CLI (Learner Lab SCP denies
# s3:GetBucketObjectLockConfiguration, read by aws_s3_bucket); every setting
# below is a normal Terraform resource.

variable "prefix" {
  type = string
}

variable "region" {
  type = string
}

variable "backup_retention_days" {
  description = "Variant backup_retention_days: backups/ objects expire after this"
  type        = number
}

resource "terraform_data" "files" {
  input = {
    bucket = "${var.prefix}-files"
    region = var.region
    tag    = var.prefix
    create = "${path.module}/../../../scripts/create-bucket.sh"
    delete = "${path.module}/../../../scripts/delete-bucket.sh"
  }

  provisioner "local-exec" {
    command = "bash ${self.input.create} ${self.input.bucket} ${self.input.region} ${self.input.tag}"
  }

  # Empties every version and delete marker, then deletes the bucket.
  provisioner "local-exec" {
    when    = destroy
    command = "bash ${self.input.delete} ${self.input.bucket}"
  }
}

locals {
  bucket     = terraform_data.files.output.bucket
  bucket_arn = "arn:aws:s3:::${terraform_data.files.output.bucket}"
}

resource "aws_s3_bucket_ownership_controls" "files" {
  bucket = local.bucket
  rule {
    object_ownership = "BucketOwnerEnforced" # ACLs off
  }
}

resource "aws_s3_bucket_public_access_block" "files" {
  bucket                  = local.bucket
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "files" {
  bucket = local.bucket
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "files" {
  bucket = local.bucket
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "files" {
  bucket = local.bucket

  # Variant: backups are kept 30 days, then deleted (old versions after 1 more day).
  rule {
    id     = "db-backups-retention"
    status = "Enabled"
    filter {
      prefix = "backups/"
    }
    expiration {
      days = var.backup_retention_days
    }
    noncurrent_version_expiration {
      noncurrent_days = 1
    }
  }

  rule {
    id     = "old-versions-and-uploads"
    status = "Enabled"
    filter {}
    noncurrent_version_expiration {
      noncurrent_days = 7
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }

  depends_on = [aws_s3_bucket_versioning.files]
}

# Refuse plain HTTP: every request must use TLS.
data "aws_iam_policy_document" "tls_only" {
  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [local.bucket_arn, "${local.bucket_arn}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "files" {
  bucket     = local.bucket
  policy     = data.aws_iam_policy_document.tls_only.json
  depends_on = [aws_s3_bucket_public_access_block.files]
}

# The ops scripts the DB VM runs (backup timer, restore). Updated on every apply.
resource "aws_s3_object" "ops" {
  for_each = toset(["backup.sh", "restore.sh", "healthcheck.sh"])

  bucket = local.bucket
  key    = "ops/${each.key}"
  source = "${path.module}/../../../ops/${each.key}"
  etag   = filemd5("${path.module}/../../../ops/${each.key}")

  depends_on = [aws_s3_bucket_policy.files]
}

# Schema and roles for the DB VM bootstrap (run as admin, app roles get DML/SELECT only).
resource "aws_s3_object" "sql" {
  for_each = toset(["roles.postgresql.sql", "schema.postgresql.sql"])

  bucket = local.bucket
  key    = "sql/${each.key}"
  source = "${path.module}/../../../sql/${each.key}"
  etag   = filemd5("${path.module}/../../../sql/${each.key}")

  depends_on = [aws_s3_bucket_policy.files]
}

output "bucket" {
  value = local.bucket
}

output "bucket_arn" {
  value = local.bucket_arn
}
