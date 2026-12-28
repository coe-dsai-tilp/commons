# EventBridge Scheduler invokes the maintenance document on the worker.
#
# The review's "monthly job that creates the next audit partition" is covered
# here rather than by a second schedule: audit_event_ensure_partitions(12) runs
# hourly and keeps twelve months ahead, which is strictly safer than a monthly
# run that a missed execution would leave a year short.

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "scheduler_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["scheduler.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_iam_role" "scheduler" {
  name               = "${var.name}-scheduler"
  assume_role_policy = data.aws_iam_policy_document.scheduler_assume.json

  tags = var.tags
}

data "aws_iam_policy_document" "scheduler" {
  statement {
    effect    = "Allow"
    actions   = ["ssm:SendCommand"]
    resources = [aws_ssm_document.maintenance.arn]
  }

  statement {
    effect    = "Allow"
    actions   = ["ssm:SendCommand"]
    resources = ["arn:aws:ec2:${var.region}:${data.aws_caller_identity.current.account_id}:instance/${var.worker_instance_id}"]
  }
}

resource "aws_iam_role_policy" "scheduler" {
  name   = "send-command"
  role   = aws_iam_role.scheduler.id
  policy = data.aws_iam_policy_document.scheduler.json
}

resource "aws_scheduler_schedule" "maintenance" {
  count = var.enable_schedules ? 1 : 0

  name       = "${var.name}-maintenance"
  group_name = "default"

  schedule_expression          = var.schedule_expression
  schedule_expression_timezone = var.schedule_timezone

  flexible_time_window {
    mode = "OFF"
  }

  # A universal target, not the document ARN. EventBridge Scheduler invokes an
  # API action on your behalf, and for Systems Manager that action is
  # SendCommand: the target ARN names the API (arn:aws:scheduler:::aws-sdk:ssm:
  # sendCommand) and the input carries the SendCommand request, DocumentName
  # included. Pointing the target at the document ARN instead does not call
  # SendCommand, so the hourly job never runs and nothing says so.
  # https://docs.aws.amazon.com/scheduler/latest/UserGuide/managing-targets-universal.html
  target {
    arn      = "arn:aws:scheduler:::aws-sdk:ssm:sendCommand"
    role_arn = aws_iam_role.scheduler.arn

    input = jsonencode({
      DocumentName = aws_ssm_document.maintenance.name
      InstanceIds  = [var.worker_instance_id]
      Parameters = {
        MigratorSecretArn = [var.migrator_secret_arn]
        CoreDatabase      = [var.core_database]
        ForumDatabase     = [var.forum_database]
        RunForum          = [var.enable_forum ? "true" : "false"]
      }
    })

    retry_policy {
      maximum_retry_attempts       = 2
      maximum_event_age_in_seconds = 3600
    }
  }
}
