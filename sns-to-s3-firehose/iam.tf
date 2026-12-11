### IAM policies for the kinesis firehose delivery stream
# Policy to allow firehose to assume a role
data "aws_iam_policy_document" "kinesis_firehose_stream_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["firehose.amazonaws.com"]
    }
  }
}

# Policy to allow kinesis access to the s3 bucket where it will store the content of the delivery stream
data "aws_iam_policy_document" "kinesis_firehose_access_bucket_assume_policy" {
  statement {
    effect = "Allow"

    actions = [
      "s3:AbortMultipartUpload",
      "s3:GetObject",
      "s3:PutObject",
    ]

    resources = [
      "${var.s3_bucket_arn}/${local.s3_prefix_static_root}*",
    ]
  }

  statement {
    effect = "Allow"

    actions = [
      "s3:GetBucketLocation",
      "s3:ListBucket",
      "s3:ListBucketMultipartUploads",
    ]

    resources = [var.s3_bucket_arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${local.s3_prefix_static_root}*"]
    }
  }
}

# IAM role for kinesis firehose delivery stream
resource "aws_iam_role" "kinesis_firehose_stream_role" {
  name               = "${var.name_prefix}-kinesis_firehose_stream_role"
  assume_role_policy = data.aws_iam_policy_document.kinesis_firehose_stream_assume_role.json
  tags               = var.tags
}

# Attach role policy to allow kinesis firehose to access s3bucket
resource "aws_iam_role_policy" "kinesis_firehose_access_bucket_policy" {
  name   = "${var.name_prefix}-kinesis_firehose_access_bucket_policy"
  role   = aws_iam_role.kinesis_firehose_stream_role.name
  policy = data.aws_iam_policy_document.kinesis_firehose_access_bucket_assume_policy.json
}

### IAM policies for sns
# Policy to allow sns to assume a role
data "aws_iam_policy_document" "sns_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["sns.amazonaws.com"]
    }
  }
}

# Policy to allow sns to publish messages to kinesis firehose and confirm subscriptions
data "aws_iam_policy_document" "sns_to_firehose_role_assume_policy" {
  statement {
    effect = "Allow"
    actions = [
      "firehose:DescribeDeliveryStream",
      "firehose:ListDeliveryStreams",
      "firehose:ListTagsForDeliveryStream",
      "firehose:PutRecord",
      "firehose:PutRecordBatch"
    ]
    resources = [aws_kinesis_firehose_delivery_stream.kinesis_delivery_stream.arn]
  }
}
# IAM role for sns with policy to assume role
resource "aws_iam_role" "sns_to_firehose_role" {
  name               = "${var.name_prefix}-sns_to_firehose_role"
  assume_role_policy = data.aws_iam_policy_document.sns_assume_role.json
  tags               = var.tags
}

# Attach policy to sns role to allow sns to publish messages to kinesis firehose
resource "aws_iam_role_policy" "sns_to_firehose_role_policy" {
  name   = "${var.name_prefix}-sns_to_firehose_role_policy"
  policy = data.aws_iam_policy_document.sns_to_firehose_role_assume_policy.json
  role   = aws_iam_role.sns_to_firehose_role.name
}
