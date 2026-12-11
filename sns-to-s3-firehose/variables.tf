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
    The key prefix under which kinesis firehose stores delivered messages in the bucket.

    Supports firehose's dynamic timestamp expressions to partition objects by delivery time, e.g.:
      "my-data/!{timestamp:yyyy}/!{timestamp:MM}/!{timestamp:dd}/!{timestamp:HH}/"
    which stores objects under paths like "my-data/2026/12/09/14/...".

    Note: if s3_prefix contains "!{timestamp:...}" expressions, error_output_prefix must be set
    as well (firehose requires it in that case), and should contain matching timestamp expressions.
  EOT
  type        = string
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

  validation {
    condition     = !strcontains(var.s3_prefix, "!{") || length(trimspace(var.error_output_prefix)) > 0
    error_message = "error_output_prefix is required when s3_prefix contains \"!{...}\" expressions (e.g. \"!{timestamp:...}\")."
  }
}
variable "sns_topic_arn" {
  description = "ARNs of SNS topics to subscribe to this firehose delivery stream."
  type        = string
}
variable "raw_message_delivery" {
  description = <<-EOT
    Whether sns should deliver the raw, unwrapped message body to firehose, instead of wrapping it
    in sns's own JSON envelope (with Type/MessageId/TopicArn/Message/Timestamp/... fields, where
    the actual payload sits escaped inside the "Message" field). Defaults to true, since consumers
    reading the delivered files from s3 almost always want the original payload, not the envelope.
  EOT
  type        = bool
  default     = true
}