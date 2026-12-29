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

  # The agent configuration, built here rather than in the shell template so the
  # group names come from the resources above and cannot drift from them.
  cloudwatch_config = {
    for role, files in local.collected_files : role => jsonencode({
      agent = {
        metrics_collection_interval = 60
        run_as_user                 = "root"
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

  # Every host's first-boot values, before the per-host ones. A host that does
  # not run a process gets an empty value for its settings, which keeps the
  # template free of conditionals: platform.env carries the whole set everywhere
  # and each service reads what it needs.
  user_data_defaults = {
    region                      = var.region
    ecr_registry                = local.ecr_registry
    enable_agent                = var.enable_cloudwatch_agent
    app_env                     = "production"
    forum_url                   = ""
    forum_addr                  = ""
    forum_callback_token_secret = ""
    forum_s3_endpoint           = ""
    forum_s3_bucket             = ""
    forum_s3_region             = ""
  }

  # Where Core reaches the forum. This tree gives the forum host no DNS name:
  # the edge proxies to it by address, and so does the API, and the address is
  # the instance's private IP. The port is the one the security groups open,
  # 8081, and the forum's own platform.env sets FORUM_ADDR to the same port,
  # because the application's default is 8090 and a forum listening there
  # answers nobody.
  #
  # The API's user data therefore reads the forum instance, so it is a local of
  # its own and not an entry in one map: a single map holding every host's user
  # data would make the forum instance depend on the API instance and the API
  # instance on the forum instance, which Terraform refuses as a cycle.
  # Replacing the forum host rewrites the API's user data in place; it does not
  # replace the API host, and the new value is written at that host's next boot.
  forum_url = var.enable_forum ? "http://${aws_instance.forum[0].private_ip}:8081" : ""

  user_data_edge = templatefile("${path.module}/user_data.sh.tftpl", merge(local.user_data_defaults, {
    role                 = "edge"
    queue_url            = ""
    bucket_uploads       = ""
    bucket_content       = var.bucket_content_id
    bucket_forum         = ""
    bucket_archive       = ""
    cloudwatch_config    = local.cloudwatch_config["edge"]
    log_group_app        = local.log_group_names["edge/app"]
    log_group_cloud_init = local.log_group_names["edge/cloud-init"]
  }))

  user_data_api = templatefile("${path.module}/user_data.sh.tftpl", merge(local.user_data_defaults, {
    role                        = "api"
    queue_url                   = ""
    bucket_uploads              = var.bucket_uploads_id
    bucket_content              = var.bucket_content_id
    bucket_forum                = ""
    bucket_archive              = ""
    cloudwatch_config           = local.cloudwatch_config["api"]
    log_group_app               = local.log_group_names["api/app"]
    log_group_cloud_init        = local.log_group_names["api/cloud-init"]
    forum_url                   = local.forum_url
    forum_callback_token_secret = var.forum_callback_token_secret
  }))

  user_data_worker = templatefile("${path.module}/user_data.sh.tftpl", merge(local.user_data_defaults, {
    role                 = "worker"
    queue_url            = var.queue_url
    bucket_uploads       = var.bucket_uploads_id
    bucket_content       = var.bucket_content_id
    bucket_forum         = var.bucket_forum_id
    bucket_archive       = ""
    cloudwatch_config    = local.cloudwatch_config["worker"]
    log_group_app        = local.log_group_names["worker/app"]
    log_group_cloud_init = local.log_group_names["worker/cloud-init"]
  }))

  user_data_forum = templatefile("${path.module}/user_data.sh.tftpl", merge(local.user_data_defaults, {
    role                        = "forum"
    queue_url                   = ""
    bucket_uploads              = ""
    bucket_content              = ""
    bucket_forum                = var.bucket_forum_id
    bucket_archive              = ""
    cloudwatch_config           = local.cloudwatch_config["forum"]
    log_group_app               = local.log_group_names["forum/app"]
    log_group_cloud_init        = local.log_group_names["forum/cloud-init"]
    forum_addr                  = ":8081"
    forum_callback_token_secret = var.forum_callback_token_secret
    forum_s3_endpoint           = "https://s3.${var.region}.amazonaws.com"
    forum_s3_bucket             = var.bucket_forum_id
    forum_s3_region             = var.region
  }))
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
  user_data              = local.user_data_edge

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
  user_data              = local.user_data_api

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
  user_data              = local.user_data_worker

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
  user_data              = local.user_data_forum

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
  for_each = merge(
    {
      edge   = aws_instance.edge.id
      api    = aws_instance.api.id
      worker = aws_instance.worker.id
    },
    var.enable_forum ? { forum = aws_instance.forum[0].id } : {},
  )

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
