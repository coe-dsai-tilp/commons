# One standard queue for jobs, one dead-letter queue behind it.
#
# The message carries a job id and nothing else (data-model.md), so the queue
# never holds personal data and a message is never larger than one 64 KB chunk.
# Consumers long-poll; the pricing note in the design says short polling at idle
# is the only thing that makes this cost real money.

resource "aws_sqs_queue" "dead_letter" {
  name                      = "${var.name}-jobs-dlq"
  message_retention_seconds = 1209600 # 14 days, the maximum: a failed job needs a person
  sqs_managed_sse_enabled   = true

  tags = merge(var.tags, { Purpose = "job-dead-letter" })
}

resource "aws_sqs_queue" "jobs" {
  name                       = "${var.name}-jobs"
  visibility_timeout_seconds = var.visibility_timeout
  message_retention_seconds  = var.message_retention
  receive_wait_time_seconds  = 20 # long polling
  delay_seconds              = 0
  max_message_size           = 65536
  sqs_managed_sse_enabled    = true

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dead_letter.arn
    maxReceiveCount     = var.max_receive_count
  })

  tags = merge(var.tags, { Purpose = "jobs" })
}

# --- Alarms ----------------------------------------------------------------

resource "aws_cloudwatch_metric_alarm" "dead_letter_depth" {
  alarm_name          = "${var.name}-jobs-dlq-depth"
  alarm_description   = "A job reached the dead-letter queue. Read the SOP for failed jobs; the sweeper will not retry it."
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  statistic           = "Maximum"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  evaluation_periods  = 1
  period              = 300
  treat_missing_data  = "notBreaching"
  alarm_actions       = var.alarm_actions

  dimensions = {
    QueueName = aws_sqs_queue.dead_letter.name
  }

  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "oldest_message" {
  alarm_name          = "${var.name}-jobs-oldest-message"
  alarm_description   = "The oldest queued job is over an hour old. Either the workers are down or the sweeper is not running."
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateAgeOfOldestMessage"
  statistic           = "Maximum"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 3600
  evaluation_periods  = 3
  period              = 300
  treat_missing_data  = "notBreaching"
  alarm_actions       = var.alarm_actions

  dimensions = {
    QueueName = aws_sqs_queue.jobs.name
  }

  tags = var.tags
}
