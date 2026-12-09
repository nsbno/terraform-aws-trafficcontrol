variable "tags" {
  description = "A map of tags (key-value pairs) passed to resources."
  type        = map(string)
  default     = {}
}
variable "name_prefix" {
  description = "A prefix used for naming resources."
  type        = string
}
variable "s3_bucket_arn" {
  description = "The arn of the s3 bucket kinesis firehose should use to store delivered messages."
  type        = string
}
variable "s3_prefix" {
  description = <<-EOT
    The key prefix under which kinesis firehose stores delivered messages in the bucket,
    and which the s3 lifecycle rule applies to.

    Supports firehose's dynamic timestamp expressions to partition objects by delivery time, e.g.:
      "my-data/!{timestamp:yyyy}/!{timestamp:MM}/!{timestamp:dd}/!{timestamp:HH}/"
    which stores objects under paths like "my-data/2026/12/09/14/...".

    Note: if s3_prefix contains "!{timestamp:...}" expressions, error_output_prefix must be set
    as well (firehose requires it in that case), and should contain matching timestamp expressions.

    Note: the s3 lifecycle rule filters on this prefix literally, so when using timestamp
    expressions here, keep a static prefix segment (e.g. "my-data/") that the lifecycle rule
    can match against.
  EOT
  type        = string
  default     = ""
}
variable "error_output_prefix" {
  description = <<-EOT
    The key prefix under which kinesis firehose stores records it failed to deliver.
    Required, and must contain matching "!{timestamp:...}" expressions, whenever s3_prefix
    uses "!{timestamp:...}" expressions, e.g.:
      "my-data-errors/!{firehose:error-output-type}/!{timestamp:yyyy}/!{timestamp:MM}/!{timestamp:dd}/!{timestamp:HH}/"
  EOT
  type        = string
  default     = ""
}
variable "expiration_days" {
  description = "Number of days before objects written under s3_prefix in the bucket expire."
  type        = number
  default     = 14
}
variable "sns_topic_arns" {
  description = "ARNs of SNS topics to subscribe to this firehose delivery stream."
  type        = list(string)
  default     = []
}