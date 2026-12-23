# Four instances, no key pair, no SSH port open. Administration is SSM: the
# session needs no inbound rule, there is no key to lose, and every session is
# logged to CloudWatch (see SSM session logging below).

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-6.1-arm64"]
  }

  filter {
    name   = "architecture"
    values = ["arm64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

locals {
  roles = ["edge", "api", "worker", "forum"]

  # One log group per stream, named after the host role, not one group with
  # every stream inside it. Retention is per stream then, which is what Q5 asks
  # for, and a noisy stream cannot push another one's retention.
  log_group_names = merge(
    { for r in local.roles : "${r}/app" => "/${var.name}/${r}/app" },
    { for r in local.roles : "${r}/cloud-init" => "/${var.name}/${r}/cloud-init" },
    {
      "edge/nginx-access" = "/${var.name}/edge/nginx-access"
      "edge/nginx-error"  = "/${var.name}/edge/nginx-error"
    },
  )

  # What each host ships, and where it lands. The edge is the only host with
  # nginx. cloud-init's own output is on every host: it is the only record of
  # why a first boot failed, and without it a failed user_data leaves nothing
  # to read.
  collected_files = {
    edge = [
      { path = "/var/log/nginx/access.log", group = local.log_group_names["edge/nginx-access"] },
      { path = "/var/log/nginx/error.log", group = local.log_group_names["edge/nginx-error"] },
      { path = "/var/log/commons/app.log", group = local.log_group_names["edge/app"] },
      { path = "/var/log/cloud-init-output.log", group = local.log_group_names["edge/cloud-init"] },
    ]
    api = [
      { path = "/var/log/commons/app.log", group = local.log_group_names["api/app"] },
      { path = "/var/log/cloud-init-output.log", group = local.log_group_names["api/cloud-init"] },
    ]
    worker = [
      { path = "/var/log/commons/app.log", group = local.log_group_names["worker/app"] },
      { path = "/var/log/cloud-init-output.log", group = local.log_group_names["worker/cloud-init"] },
    ]
    forum = [
      { path = "/var/log/commons/app.log", group = local.log_group_names["forum/app"] },
      { path = "/var/log/cloud-init-output.log", group = local.log_group_names["forum/cloud-init"] },
    ]
  }

  # The registry host alone, without the repository path: docker login takes a
  # host, not a URL.
  ecr_registry = split("/", var.ecr_repository_url)[0]

  # The hosts that exist. One map for every per-instance alarm, so the forum's
  # conditional instance is handled once: an alarm on an instance that was never
  # created is a permanent INSUFFICIENT_DATA.
  instances = merge(
    {
      edge   = aws_instance.edge.id
      api    = aws_instance.api.id
      worker = aws_instance.worker.id
    },
    var.enable_forum ? { forum = aws_instance.forum[0].id } : {},
  )

  # The log groups worth alarming on for silence. cloud-init is excluded on
  # purpose: it writes once, at first boot, so a host that has been up for a day
  # is correctly silent there and an alarm would fire every day on a healthy
  # host.
  delivery_groups = {
    for key, group in local.log_group_names : key => group
    if !endswith(key, "/cloud-init") && (var.enable_forum || !startswith(key, "forum/"))
  }

  # The agent configuration, built here rather than in the shell template so the
  # group names come from the resources above and cannot drift from them.
  cloudwatch_config = {
    for role, files in local.collected_files : role => jsonencode({
      agent = {
        metrics_collection_interval = 60
        run_as_user                 = "root"
      }
      # Q5 answered the logs half and stopped there: there was no metrics
      # section, so no disk metric existed and the disk half of D10a's health
      # check had nothing to read. This is that section.
      #
      # aggregation_dimensions is the part that makes an alarm possible. The
      # disk plugin publishes each metric with device, fstype and path
      # dimensions as well, and on Nitro instances the device name changes
      # across a reboot. An alarm has to name every dimension of its metric
      # exactly, or it sits in INSUFFICIENT_DATA forever. Aggregating to
      # InstanceId alone publishes a second, stable series, which is what the
      # disk alarm below reads.
      metrics = {
        namespace              = "CWAgent"
        append_dimensions      = { InstanceId = "$${aws:InstanceId}" }
        aggregation_dimensions = [["InstanceId"]]
        metrics_collected = {
          disk = {
            measurement                 = ["used_percent", "inodes_free"]
            resources                   = ["/"]
            drop_device                 = true
            ignore_file_system_types    = ["sysfs", "devtmpfs", "tmpfs", "overlay"]
            metrics_collection_interval = 60
          }
        }
      }
      logs = {
        logs_collected = {
          files = {
            collect_list = [
              for f in files : {
                file_path       = f.path
                log_group_name  = f.group
                log_stream_name = "{instance_id}"
                timezone        = "UTC"
              }
            ]
          }
        }
        force_flush_interval = 60
      }
    })
  }

  user_data = {
    edge = templatefile("${path.module}/user_data.sh.tftpl", {
      role                 = "edge"
      region               = var.region
      queue_url            = ""
      bucket_uploads       = ""
      bucket_content       = var.bucket_content_id
      bucket_forum         = ""
      bucket_archive       = ""
      ecr_registry         = local.ecr_registry
      enable_agent         = var.enable_cloudwatch_agent
      cloudwatch_config    = local.cloudwatch_config["edge"]
      log_group_app        = local.log_group_names["edge/app"]
      log_group_cloud_init = local.log_group_names["edge/cloud-init"]
    })
    api = templatefile("${path.module}/user_data.sh.tftpl", {
      role                 = "api"
      region               = var.region
      queue_url            = ""
      bucket_uploads       = var.bucket_uploads_id
      bucket_content       = var.bucket_content_id
      bucket_forum         = ""
      bucket_archive       = ""
      ecr_registry         = local.ecr_registry
      enable_agent         = var.enable_cloudwatch_agent
      cloudwatch_config    = local.cloudwatch_config["api"]
      log_group_app        = local.log_group_names["api/app"]
      log_group_cloud_init = local.log_group_names["api/cloud-init"]
    })
    worker = templatefile("${path.module}/user_data.sh.tftpl", {
      role                 = "worker"
      region               = var.region
      queue_url            = var.queue_url
      bucket_uploads       = var.bucket_uploads_id
      bucket_content       = var.bucket_content_id
      bucket_forum         = var.bucket_forum_id
      bucket_archive       = ""
      ecr_registry         = local.ecr_registry
      enable_agent         = var.enable_cloudwatch_agent
      cloudwatch_config    = local.cloudwatch_config["worker"]
      log_group_app        = local.log_group_names["worker/app"]
      log_group_cloud_init = local.log_group_names["worker/cloud-init"]
    })
    forum = templatefile("${path.module}/user_data.sh.tftpl", {
      role                 = "forum"
      region               = var.region
      queue_url            = ""
      bucket_uploads       = ""
      bucket_content       = ""
      bucket_forum         = var.bucket_forum_id
      bucket_archive       = ""
      ecr_registry         = local.ecr_registry
      enable_agent         = var.enable_cloudwatch_agent
      cloudwatch_config    = local.cloudwatch_config["forum"]
      log_group_app        = local.log_group_names["forum/app"]
      log_group_cloud_init = local.log_group_names["forum/cloud-init"]
    })
  }
}

# --- Application and proxy logs (Q5) ---------------------------------------

# The tree attached the CloudWatch agent policy and never configured the agent,
# so nothing carried nginx or application logs anywhere. Q5 in the audit log is
# that gap: this is the destination, the per-stream retention and the agent
# configuration. What is not here is the 3-2-1 copy (design decision 10) and the
# log rotation the application itself does.
resource "aws_cloudwatch_log_group" "app" {
  for_each = local.log_group_names

  name              = each.value
  retention_in_days = var.app_log_retention_days

  tags = merge(var.tags, { Purpose = "application-logs" })
}

resource "aws_instance" "edge" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type_edge
  subnet_id              = var.public_subnet_id
  vpc_security_group_ids = [var.edge_security_group_id]
  iam_instance_profile   = aws_iam_instance_profile.service["edge"].name
  user_data              = local.user_data["edge"]

  associate_public_ip_address = false

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_size_gb
    encrypted   = true
  }

  tags = merge(var.tags, { Name = "${var.name}-edge", Role = "edge" })
}

resource "aws_eip" "edge" {
  domain = "vpc"

  tags = merge(var.tags, { Name = "${var.name}-edge" })
}

resource "aws_eip_association" "edge" {
  instance_id   = aws_instance.edge.id
  allocation_id = aws_eip.edge.id
}

resource "aws_instance" "api" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type_api
  subnet_id              = var.private_subnet_ids[0]
  vpc_security_group_ids = [var.api_security_group_id]
  iam_instance_profile   = aws_iam_instance_profile.service["api"].name
  user_data              = local.user_data["api"]

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_size_gb
    encrypted   = true
  }

  tags = merge(var.tags, { Name = "${var.name}-api", Role = "api" })
}

resource "aws_instance" "worker" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type_worker
  subnet_id              = var.private_subnet_ids[0]
  vpc_security_group_ids = [var.worker_security_group_id]
  iam_instance_profile   = aws_iam_instance_profile.service["worker"].name
  user_data              = local.user_data["worker"]

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_size_gb
    encrypted   = true
  }

  tags = merge(var.tags, { Name = "${var.name}-worker", Role = "worker" })
}

resource "aws_instance" "forum" {
  count = var.enable_forum ? 1 : 0

  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type_forum
  subnet_id              = var.private_subnet_ids[1 % length(var.private_subnet_ids)]
  vpc_security_group_ids = [var.forum_security_group_id]
  iam_instance_profile   = aws_iam_instance_profile.service["forum"].name
  user_data              = local.user_data["forum"]

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_size_gb
    encrypted   = true
  }

  tags = merge(var.tags, { Name = "${var.name}-forum", Role = "forum" })
}

# --- SSM session logging ---------------------------------------------------

# Finding X9: the header of this file said the session is audited, and nothing
# configured the audit. Session Manager records the commands only when a
# preferences document names a destination, so this is that document plus the
# log group it writes to.
#
# No instance permission is needed for this. The SSM service writes the log,
# not the instance, and AmazonSSMManagedInstanceCore already lets the agent
# register. What the administrator needs is ssm:StartSession against this
# document, which lives outside this tree:
#
#   aws ssm start-session --target <instance-id> \
#     --document-name <name>-session-preferences
#
# Without --document-name the session uses the AWS-managed default and is not
# logged. The log group is not KMS-encrypted: a customer-managed key would need
# a key policy for the SSM service, and CloudWatch's own encryption covers the
# log at rest.

resource "aws_cloudwatch_log_group" "ssm_sessions" {
  name              = "/aws/ssm/${var.name}/sessions"
  retention_in_days = var.ssm_session_log_retention_days

  tags = var.tags
}

resource "aws_ssm_document" "session_preferences" {
  name            = "${var.name}-session-preferences"
  document_type   = "Session"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "1.0"
    description   = "Every SSM session on ${var.name} is logged to CloudWatch."
    sessionType   = "Standard_Stream"
    inputs = {
      cloudWatchLogGroupName     = aws_cloudwatch_log_group.ssm_sessions.name
      cloudWatchStreamingEnabled = true
      idleSessionTimeout         = "20"
      maxSessionDuration         = "60"
    }
  })

  tags = var.tags
}

# --- Alarms ----------------------------------------------------------------

resource "aws_cloudwatch_metric_alarm" "status_check" {
  for_each = local.instances

  alarm_name          = "${var.name}-${each.key}-status-check"
  alarm_description   = "Instance status check failing on ${each.key}. Reboot it, or replace it and let the deploy reinstall."
  namespace           = "AWS/EC2"
  metric_name         = "StatusCheckFailed"
  statistic           = "Maximum"
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  evaluation_periods  = 2
  period              = 60
  treat_missing_data  = "notBreaching"
  alarm_actions       = var.alarm_actions

  dimensions = {
    InstanceId = each.value
  }

  tags = var.tags
}

# --- Disk usage ------------------------------------------------------------
#
# The disk alarm half of D10a's health check, and it is here rather than with
# the backups because Harsh's answer of 2026-12-23 puts it in compute, where the
# metric is produced. One alarm per metric: there is no second disk alarm
# anywhere in the tree.
#
# A full volume stops PostgreSQL and the containers, which is why this is the
# one capacity alarm worth having before there are dashboards.
#
# treat_missing_data = breaching covers the other half of the same failure: if
# the CloudWatch agent stops, the metric stops, and an agent that stopped is a
# host whose logs also stopped.
resource "aws_cloudwatch_metric_alarm" "disk" {
  for_each = var.enable_cloudwatch_agent ? local.instances : {}

  alarm_name          = "${var.name}-${each.key}-disk-used"
  alarm_description   = "Root volume above ${var.disk_used_percent_threshold}% on ${each.key} for 15 minutes, or the CloudWatch agent stopped publishing. A full volume stops the database client and the containers. Check: df -h /"
  namespace           = "CWAgent"
  metric_name         = "disk_used_percent"
  statistic           = "Maximum"
  comparison_operator = "GreaterThanThreshold"
  threshold           = var.disk_used_percent_threshold
  evaluation_periods  = 3
  period              = 300
  treat_missing_data  = "breaching"
  alarm_actions       = var.alarm_actions

  dimensions = {
    InstanceId = each.value
  }

  tags = var.tags
}

# --- Log delivery stopped --------------------------------------------------
#
# The third thing that used to be missing: nothing told anyone if a host
# quietly stopped shipping logs, which is what a dead agent, a broken config or
# a lost IAM permission all look like.
#
# The metric is IncomingLogEvents on the log group itself, so it measures the
# delivery rather than the agent's opinion of itself. Zero events for
# log_delivery_alarm_hours consecutive hours is the alarm, and missing data
# counts: a group that receives nothing publishes nothing, and that is the same
# signal.
#
# The honest caveat, in the alarm text too: an idle platform is silent. On a
# pilot with no traffic this fires because nobody is using the platform, which
# is worth knowing once a day and not worth waking up for. Set
# log_delivery_alarm_hours higher, or enable_log_delivery_alarms = false, if the
# noise is worse than the signal before there are real users.
resource "aws_cloudwatch_metric_alarm" "log_delivery" {
  for_each = var.enable_log_delivery_alarms ? local.delivery_groups : {}

  alarm_name          = "${var.name}-${replace(each.key, "/", "-")}-log-delivery"
  alarm_description   = "No log events in ${each.value} for ${var.log_delivery_alarm_hours} hours. Either the host is idle, the service is not writing, or the CloudWatch agent stopped: check systemctl status amazon-cloudwatch-agent and the host's disk on ${split("/", each.key)[0]}."
  namespace           = "AWS/Logs"
  metric_name         = "IncomingLogEvents"
  statistic           = "Sum"
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  evaluation_periods  = var.log_delivery_alarm_hours
  period              = 3600
  treat_missing_data  = "breaching"
  alarm_actions       = var.alarm_actions

  dimensions = {
    LogGroupName = each.value
  }

  tags = var.tags
}
