locals {
  # arn:aws:s3:::bucket-name -> bucket-name
  s3_bucket_name = element(split(":::", var.s3_bucket_arn), 1)

  # Firehose's "!{timestamp:...}" / "!{firehose:error-output-type}" expressions are resolved by firehose itself,
  # not by IAM, so IAM policies can only scope access to the static portion of the prefix that precedes the
  # first such expression, e.g. "my-data/!{timestamp:yyyy}/MM/dd/" -> "my-data/".
  s3_prefix_static_root = split("!{", var.s3_prefix)[0]
}

### Kinesis firehose delivery stream
# Use extended s3 configuration
resource "aws_kinesis_firehose_delivery_stream" "kinesis_delivery_stream" {
  name        = "${var.name_prefix}-sns-to-s3-delivery-stream"
  destination = "extended_s3"

  extended_s3_configuration {
    bucket_arn          = var.s3_bucket_arn
    prefix              = var.s3_prefix
    error_output_prefix = var.error_output_prefix
    role_arn            = aws_iam_role.kinesis_firehose_stream_role.arn
  }
  tags = var.tags
}

### Lifecycle rule on the caller-supplied s3 bucket, scoped to the prefix kinesis firehose writes to
resource "aws_s3_bucket_lifecycle_configuration" "s3_kinesis_bucket_lifecycle" {
  bucket = local.s3_bucket_name

  rule {
    id     = "lifecycle"
    status = "Enabled"
    filter {
      prefix = var.s3_prefix
    }
    expiration {
      days = var.expiration_days
    }
  }
}

### Subscribe the given sns topics to the delivery stream, using the sns role created in iam.tf
resource "aws_sns_topic_subscription" "firehose_topic_subscription" {
  for_each = toset(var.sns_topic_arns)

  endpoint              = aws_kinesis_firehose_delivery_stream.kinesis_delivery_stream.arn
  protocol              = "firehose"
  subscription_role_arn = aws_iam_role.sns_to_firehose_role.arn
  topic_arn             = each.value
}
