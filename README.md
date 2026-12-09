# terraform-aws-trafficcontrol
Collection of terraform modules created by Team Traffic Control

To use a module in your terraform code include the following:

```
module "local-module-name" {
  source = "github.com/nsbno/terraform-aws-trafficcontrol?ref=<commit-ref>/<module-name>"

  .....
}
```

# Modules
## sns-topic-subscription
Creates an SQS queue (via the `sqs-queue` module) and an SNS topic subscription that delivers messages from a given
SNS topic (`sns_topic_arn`) to that queue, with `raw_message_delivery` enabled. Adds an IAM queue policy allowing
SNS to send messages to the queue.

* `filter_policy` (JSON encoded) is optional, for filtering which messages are delivered to the queue.
* `enable_subscription` (default `true`) can be set to `false` to create the queue without actually subscribing it
  to the topic.
* Dead letter queue support (`enable_dlq`, `max_receive_count`, `message_retention_seconds_dlq`) and a CloudWatch
  alarm on the DLQ (`enable_dlq_alarm`, `alarm_topic_arn`) are passed straight through to the `sqs-queue` module.

Returns the arn, id and name of the created SQS queue and, when `enable_dlq` is set, its DLQ.

## rds-provisioning
Creates a database and role in the given RDS instance from the parameters: database name, username.
The RDS instance identifier specifies which RDS instance the resources should be created in.

#### Prerequisites
This module requires the following to be available in the AWS context:
* An RDS instance with the identifier: `{rds_instance_id}`
* A lambda function with name `{name_prefix}-rds-provisioning` used to access the RDS instance.
* An SSM parameter with name `{rds_instance_id}-rds-master-password` containing the master password of the RDS instance. 

## sns-topic
Creates an SNS topic and, when `external_subscribers` is non-empty, a topic policy that allows those external
accounts to create subscriptions to it (in addition to the owning account, `current_account`).

Optionally (`create_payload_bucket = true`) also creates an S3 bucket for large message payloads (e.g. for use
with the SNS/SQS extended client library, where oversized payloads are stored in S3 and only a pointer is
published to the topic). When external subscribers are configured, those accounts are also granted read access to
that bucket. The payload bucket can have a lifecycle rule applied via `use_s3_bucket_lifecycle` /
`s3_bucket_expiration_days` (default: enabled, 7 days).

Returns the topic's arn and id, and the payload bucket's id/arn when created.

## sns-to-s3-firehose
Module that creates a kinesis firehose delivery stream, a sns role so sns can publish to it, and (optionally)
subscribes one or more existing SNS topics (`sns_topic_arns`) to the stream. Messages published to those topics are
delivered to a caller-supplied s3 bucket.

The caller provides the s3 bucket (`s3_bucket_arn`) that messages are delivered into; the module does not create
the bucket itself. A key prefix (`s3_prefix`) and an object expiration (`expiration_days`, default 14 days) can be
configured. The lifecycle rule applies to everything under `s3_prefix`.

`s3_prefix` supports firehose's dynamic timestamp expressions to partition delivered objects by time, e.g.:
```hcl
module "sns_to_s3_firehose" {
  source = "github.com/nsbno/terraform-aws-trafficcontrol?ref=<commit-ref>/sns-to-s3-firehose"

  name_prefix         = "my-service"
  s3_bucket_arn       = aws_s3_bucket.logs.arn
  s3_prefix           = "my-data/!{timestamp:yyyy}/!{timestamp:MM}/!{timestamp:dd}/!{timestamp:HH}/"
  error_output_prefix = "my-data-errors/!{firehose:error-output-type}/!{timestamp:yyyy}/!{timestamp:MM}/!{timestamp:dd}/!{timestamp:HH}/"
  sns_topic_arns      = [aws_sns_topic.my_topic.arn]
}
```
which stores delivered objects under paths like `my-data/2026/12/09/14/...`. `error_output_prefix` is required by
firehose whenever `s3_prefix` uses `!{timestamp:...}` expressions, and should contain matching expressions of its
own so failed records are partitioned the same way.

Each ARN in `sns_topic_arns` gets its own `aws_sns_topic_subscription` (protocol `firehose`) to this delivery
stream, using the sns role the module creates -- no separate module or manual IAM-role/delivery-stream lookups are
needed to wire up a topic.

This module does not set up any query layer (e.g. Athena/Glue) on top of the delivered data; it only handles
SNS -> Firehose -> S3.

## sns-firehose-subscription
Subscribes an existing SNS topic (`sns_topic_arn`) to an existing Kinesis Firehose delivery stream, using the
`protocol = "firehose"` subscription type. Looks up the delivery stream by name (`kinesis_firehose_delivery_stream_name`)
and the IAM role SNS assumes to publish to it (`sns_to_kinesis_role_name`) via data sources, so both must already
exist -- e.g. a delivery stream/role not managed by `sns-to-s3-firehose`, or one created by it in a different
module/state where you don't have direct resource references available. If you're both creating the delivery
stream and doing the subscription in the same place, prefer `sns-to-s3-firehose`'s own `sns_topic_arns` input
instead of this module.

## sqs-queue
Creates an SQS queue, with support for enabling a dead letter queue (`enable_dlq`, `max_receive_count`,
`message_retention_seconds_dlq`, defaults to 10x the main queue's retention) and a CloudWatch alarm
(`enable_dlq_alarm`) that fires when the DLQ has one or more visible messages, publishing to `alarm_topic_arn`.

Returns the arn, id and name of the queue and, when `enable_dlq` is set, its DLQ.

## oidc-role
Creates an IAM role (`github_actions_assume_role`) that GitHub Actions can assume via an OIDC federated identity
provider for `token.actions.githubusercontent.com`, restricted to the repositories listed in `repository_list`.

The role can additionally be granted, via policies attached unconditionally:
* S3 write access to the buckets in `allowed_s3_write_arns`
* S3 read access to the buckets in `allowed_s3_read_arns`
* Read/write access to the ECR repositories in `allowed_ecr_arns`
* Permission to invoke API Gateway (`execute-api:Invoke`), used to trigger the deployment lambda in the service account
* Permission to publish to SNS (used for the deployment reporter / DORA metrics topic)

The role ARN is used for Github Actions as credentials for AWS.
