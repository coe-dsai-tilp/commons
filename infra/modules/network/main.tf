# VPC layout: public subnets for the edge, private subnets for the API, the
# workers and the forum, and isolated subnets for the database.
#
# The database subnets have no route to the internet at all, not even through
# the NAT gateway. RDS reaches nothing and nothing reaches RDS except the three
# service security groups.

data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, var.availability_zone_count)

  public_subnets   = [for i in range(var.availability_zone_count) : cidrsubnet(var.vpc_cidr, 8, i)]
  private_subnets  = [for i in range(var.availability_zone_count) : cidrsubnet(var.vpc_cidr, 8, i + 10)]
  database_subnets = [for i in range(var.availability_zone_count) : cidrsubnet(var.vpc_cidr, 8, i + 20)]

  nat_count = var.single_nat_gateway ? 1 : var.availability_zone_count

  interface_endpoints = var.enable_interface_endpoints ? toset([
    "ssm",
    "ssmmessages",
    "ec2messages",
    "secretsmanager",
    "logs",
    "monitoring",
  ]) : toset([])
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(var.tags, { Name = "${var.name}-vpc" })
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-igw" })
}

# --- Subnets ---------------------------------------------------------------

resource "aws_subnet" "public" {
  count = var.availability_zone_count

  vpc_id                  = aws_vpc.this.id
  cidr_block              = local.public_subnets[count.index]
  availability_zone       = local.azs[count.index]
  map_public_ip_on_launch = false

  tags = merge(var.tags, {
    Name = "${var.name}-public-${local.azs[count.index]}"
    Tier = "public"
  })
}

resource "aws_subnet" "private" {
  count = var.availability_zone_count

  vpc_id            = aws_vpc.this.id
  cidr_block        = local.private_subnets[count.index]
  availability_zone = local.azs[count.index]

  tags = merge(var.tags, {
    Name = "${var.name}-private-${local.azs[count.index]}"
    Tier = "private"
  })
}

resource "aws_subnet" "database" {
  count = var.availability_zone_count

  vpc_id            = aws_vpc.this.id
  cidr_block        = local.database_subnets[count.index]
  availability_zone = local.azs[count.index]

  tags = merge(var.tags, {
    Name = "${var.name}-database-${local.azs[count.index]}"
    Tier = "database"
  })
}

# --- Routing ---------------------------------------------------------------

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  tags = merge(var.tags, { Name = "${var.name}-public" })
}

resource "aws_route_table_association" "public" {
  count = var.availability_zone_count

  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_eip" "nat" {
  count = local.nat_count

  domain = "vpc"

  tags = merge(var.tags, { Name = "${var.name}-nat-${count.index}" })
}

resource "aws_nat_gateway" "this" {
  count = local.nat_count

  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  tags = merge(var.tags, { Name = "${var.name}-nat-${count.index}" })

  depends_on = [aws_internet_gateway.this]
}

resource "aws_route_table" "private" {
  count = var.availability_zone_count

  vpc_id = aws_vpc.this.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.this[var.single_nat_gateway ? 0 : count.index].id
  }

  tags = merge(var.tags, { Name = "${var.name}-private-${local.azs[count.index]}" })
}

resource "aws_route_table_association" "private" {
  count = var.availability_zone_count

  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

# No default route. The database subnets can reach nothing outside the VPC.
resource "aws_route_table" "database" {
  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-database" })
}

resource "aws_route_table_association" "database" {
  count = var.availability_zone_count

  subnet_id      = aws_subnet.database[count.index].id
  route_table_id = aws_route_table.database.id
}

# --- Endpoints -------------------------------------------------------------

# Gateway endpoint for S3: free, and it keeps content traffic off the NAT
# gateway. The bucket policy on the content bucket requires it.
#
# The public route table is associated too, and it has to be: the edge runs in a
# public subnet, it is the one service that reads content bytes (decision D5),
# and the content bucket's policy refuses object access that does not arrive
# through this endpoint. Without this association every content request from
# the edge is a 403, which is a quiet way to ship a broken platform: the
# instances are healthy, the DNS resolves, and every gated file 403s.
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids = concat(
    [aws_route_table.public.id],
    aws_route_table.private[*].id,
    [aws_route_table.database.id],
  )

  tags = merge(var.tags, { Name = "${var.name}-s3" })
}

data "aws_region" "current" {}

resource "aws_security_group" "endpoints" {
  count = var.enable_interface_endpoints ? 1 : 0

  name        = "${var.name}-endpoints"
  description = "HTTPS to the VPC interface endpoints"
  vpc_id      = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-endpoints" })
}

resource "aws_vpc_security_group_ingress_rule" "endpoints_https" {
  count = var.enable_interface_endpoints ? 1 : 0

  security_group_id = aws_security_group.endpoints[0].id
  description       = "HTTPS from inside the VPC"
  cidr_ipv4         = var.vpc_cidr
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_endpoint" "interface" {
  for_each = local.interface_endpoints

  vpc_id              = aws_vpc.this.id
  service_name        = "com.amazonaws.${data.aws_region.current.region}.${each.key}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.endpoints[0].id]
  private_dns_enabled = true

  tags = merge(var.tags, { Name = "${var.name}-${each.key}" })
}

# --- Security groups -------------------------------------------------------

# The edge: the only thing reachable from outside the VPC, and only from the
# edge provider's ranges. No SSH unless admin_allow_cidrs says so.
resource "aws_security_group" "edge" {
  name        = "${var.name}-edge"
  description = "Reverse proxy: 443 from the edge, 80 for ACME"
  vpc_id      = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-edge" })
}

resource "aws_vpc_security_group_ingress_rule" "edge_https" {
  for_each = toset(var.edge_allow_cidrs)

  security_group_id = aws_security_group.edge.id
  description       = "HTTPS from the edge provider"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_ingress_rule" "edge_http" {
  count = var.edge_allow_http ? 1 : 0

  security_group_id = aws_security_group.edge.id
  description       = "HTTP for ACME http-01 and redirects"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "edge_ssh" {
  for_each = toset(var.admin_allow_cidrs)

  security_group_id = aws_security_group.edge.id
  description       = "SSH from an admin range. Prefer SSM."
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_security_group" "api" {
  name        = "${var.name}-api"
  description = "Core API: reachable only from the edge"
  vpc_id      = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-api" })
}

resource "aws_vpc_security_group_ingress_rule" "api_from_edge" {
  security_group_id            = aws_security_group.api.id
  description                  = "HTTP from the reverse proxy"
  referenced_security_group_id = aws_security_group.edge.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
}

# docs/api-internal.md section 1: the forum calls Core for permissions, run
# scope, user lookup and notices. Sir's remark on X1 settled that this is a
# connection the design needs and the tree was missing.
resource "aws_vpc_security_group_ingress_rule" "api_from_forum" {
  security_group_id            = aws_security_group.api.id
  description                  = "HTTP from the forum, for the internal API calls"
  referenced_security_group_id = aws_security_group.forum.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
}

resource "aws_security_group" "worker" {
  name        = "${var.name}-worker"
  description = "Workers: no inbound at all, they only poll"
  vpc_id      = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-worker" })
}

resource "aws_security_group" "forum" {
  name        = "${var.name}-forum"
  description = "Forum service: reachable only from the edge"
  vpc_id      = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-forum" })
}

resource "aws_vpc_security_group_ingress_rule" "forum_from_edge" {
  security_group_id            = aws_security_group.forum.id
  description                  = "HTTP from the reverse proxy"
  referenced_security_group_id = aws_security_group.edge.id
  ip_protocol                  = "tcp"
  from_port                    = 8081
  to_port                      = 8081
}

# docs/api-internal.md section 5: Core calls the forum to post a staff note when
# a Run is rejected, and to run an erasure. The erasure call is made by the
# worker, because that is the host the user.erasure job runs on.
resource "aws_vpc_security_group_ingress_rule" "forum_from_api" {
  security_group_id            = aws_security_group.forum.id
  description                  = "HTTP from the API, for the internal notes call"
  referenced_security_group_id = aws_security_group.api.id
  ip_protocol                  = "tcp"
  from_port                    = 8081
  to_port                      = 8081
}

resource "aws_vpc_security_group_ingress_rule" "forum_from_worker" {
  security_group_id            = aws_security_group.forum.id
  description                  = "HTTP from the workers, for the erasure call"
  referenced_security_group_id = aws_security_group.worker.id
  ip_protocol                  = "tcp"
  from_port                    = 8081
  to_port                      = 8081
}

resource "aws_security_group" "db" {
  name        = "${var.name}-db"
  description = "PostgreSQL: reachable only from the API, the workers and the forum"
  vpc_id      = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-db" })
}

resource "aws_vpc_security_group_ingress_rule" "db_from_api" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from the API"
  referenced_security_group_id = aws_security_group.api.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_vpc_security_group_ingress_rule" "db_from_worker" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from the workers, including the migration gate"
  referenced_security_group_id = aws_security_group.worker.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_vpc_security_group_ingress_rule" "db_from_forum" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from the forum service"
  referenced_security_group_id = aws_security_group.forum.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

# --- Egress ----------------------------------------------------------------

# A security group the AWS provider creates has no egress rule: the default
# allow-all rule is removed. Without the rules below no instance can open a
# single connection, so nothing reaches the API, the database, SSM, S3 or
# Secrets Manager. This is finding X1 in archive/docs/infra-audit-log.md,
# implemented as its recommended option 1, and waiting for sign-off.
#
# Everything not listed stays denied, which is the rule in
# docs/architecture.md. The 443-to-the-world rules are the ones that carry SSM,
# Secrets Manager, SQS, CloudWatch, KMS, the identity broker, the certificate
# authority and OS package updates through the NAT.
#
# The three internal connections are opened here, on sir's remark on X1
# (2026-12-21): the forum calls the API on 8080 (docs/api-internal.md section
# 1), the API calls the forum on 8081 (section 5, the staff note), and the
# workers call the forum on 8081 (section 5, the erasure). docs/architecture.md
# does not draw them; decision D19 records them.

data "aws_ec2_managed_prefix_list" "s3" {
  name = "com.amazonaws.${data.aws_region.current.region}.s3"
}

locals {
  # The VPC resolver answers on the .2 address of the VPC CIDR; the Route 53
  # Resolver also answers on its link-local address.
  dns_cidrs = [var.vpc_cidr, "169.254.169.253/32"]
}

# The edge: to the API and the forum, to S3, to DNS, and 443 out for ACME and
# package updates.

resource "aws_vpc_security_group_egress_rule" "edge_to_api" {
  security_group_id            = aws_security_group.edge.id
  description                  = "HTTP to the API"
  referenced_security_group_id = aws_security_group.api.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
}

resource "aws_vpc_security_group_egress_rule" "edge_to_forum" {
  security_group_id            = aws_security_group.edge.id
  description                  = "HTTP to the forum"
  referenced_security_group_id = aws_security_group.forum.id
  ip_protocol                  = "tcp"
  from_port                    = 8081
  to_port                      = 8081
}

resource "aws_vpc_security_group_egress_rule" "edge_s3" {
  security_group_id = aws_security_group.edge.id
  description       = "HTTPS to S3 through the gateway endpoint"
  prefix_list_id    = data.aws_ec2_managed_prefix_list.s3.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "edge_https" {
  security_group_id = aws_security_group.edge.id
  description       = "HTTPS out: ACME, package updates, Cloudflare API"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "edge_dns_udp" {
  for_each = toset(local.dns_cidrs)

  security_group_id = aws_security_group.edge.id
  description       = "DNS to the VPC resolver"
  cidr_ipv4         = each.value
  ip_protocol       = "udp"
  from_port         = 53
  to_port           = 53
}

resource "aws_vpc_security_group_egress_rule" "edge_dns_tcp" {
  for_each = toset(local.dns_cidrs)

  security_group_id = aws_security_group.edge.id
  description       = "DNS over TCP to the VPC resolver"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 53
  to_port           = 53
}

# The API: to the database, to S3, to DNS, and 443 out through the NAT.

resource "aws_vpc_security_group_egress_rule" "api_to_db" {
  security_group_id            = aws_security_group.api.id
  description                  = "PostgreSQL to the database"
  referenced_security_group_id = aws_security_group.db.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_vpc_security_group_egress_rule" "api_to_forum" {
  security_group_id            = aws_security_group.api.id
  description                  = "HTTP to the forum, for the internal staff note call"
  referenced_security_group_id = aws_security_group.forum.id
  ip_protocol                  = "tcp"
  from_port                    = 8081
  to_port                      = 8081
}

resource "aws_vpc_security_group_egress_rule" "api_s3" {
  security_group_id = aws_security_group.api.id
  description       = "HTTPS to S3 through the gateway endpoint"
  prefix_list_id    = data.aws_ec2_managed_prefix_list.s3.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "api_https" {
  security_group_id = aws_security_group.api.id
  description       = "HTTPS out: SSM, Secrets Manager, SQS, CloudWatch, KMS, the identity broker"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "api_dns_udp" {
  for_each = toset(local.dns_cidrs)

  security_group_id = aws_security_group.api.id
  description       = "DNS to the VPC resolver"
  cidr_ipv4         = each.value
  ip_protocol       = "udp"
  from_port         = 53
  to_port           = 53
}

resource "aws_vpc_security_group_egress_rule" "api_dns_tcp" {
  for_each = toset(local.dns_cidrs)

  security_group_id = aws_security_group.api.id
  description       = "DNS over TCP to the VPC resolver"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 53
  to_port           = 53
}

# The workers: the same, plus nothing inbound at all.

resource "aws_vpc_security_group_egress_rule" "worker_to_db" {
  security_group_id            = aws_security_group.worker.id
  description                  = "PostgreSQL to the database, including the migration gate"
  referenced_security_group_id = aws_security_group.db.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_vpc_security_group_egress_rule" "worker_to_forum" {
  security_group_id            = aws_security_group.worker.id
  description                  = "HTTP to the forum, for the erasure call"
  referenced_security_group_id = aws_security_group.forum.id
  ip_protocol                  = "tcp"
  from_port                    = 8081
  to_port                      = 8081
}

resource "aws_vpc_security_group_egress_rule" "worker_s3" {
  security_group_id = aws_security_group.worker.id
  description       = "HTTPS to S3 through the gateway endpoint"
  prefix_list_id    = data.aws_ec2_managed_prefix_list.s3.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "worker_https" {
  security_group_id = aws_security_group.worker.id
  description       = "HTTPS out: SSM, Secrets Manager, SQS, CloudWatch, KMS, the image registry"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "worker_dns_udp" {
  for_each = toset(local.dns_cidrs)

  security_group_id = aws_security_group.worker.id
  description       = "DNS to the VPC resolver"
  cidr_ipv4         = each.value
  ip_protocol       = "udp"
  from_port         = 53
  to_port           = 53
}

resource "aws_vpc_security_group_egress_rule" "worker_dns_tcp" {
  for_each = toset(local.dns_cidrs)

  security_group_id = aws_security_group.worker.id
  description       = "DNS over TCP to the VPC resolver"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 53
  to_port           = 53
}

# The forum: its own database access, its own bucket, DNS, 443 out.

resource "aws_vpc_security_group_egress_rule" "forum_to_db" {
  security_group_id            = aws_security_group.forum.id
  description                  = "PostgreSQL to the database"
  referenced_security_group_id = aws_security_group.db.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_vpc_security_group_egress_rule" "forum_to_api" {
  security_group_id            = aws_security_group.forum.id
  description                  = "HTTP from the forum to the API, for the internal calls"
  referenced_security_group_id = aws_security_group.api.id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
}

resource "aws_vpc_security_group_egress_rule" "forum_s3" {
  security_group_id = aws_security_group.forum.id
  description       = "HTTPS to S3 through the gateway endpoint"
  prefix_list_id    = data.aws_ec2_managed_prefix_list.s3.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "forum_https" {
  security_group_id = aws_security_group.forum.id
  description       = "HTTPS out: SSM, Secrets Manager, CloudWatch, KMS, the identity broker"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "forum_dns_udp" {
  for_each = toset(local.dns_cidrs)

  security_group_id = aws_security_group.forum.id
  description       = "DNS to the VPC resolver"
  cidr_ipv4         = each.value
  ip_protocol       = "udp"
  from_port         = 53
  to_port           = 53
}

resource "aws_vpc_security_group_egress_rule" "forum_dns_tcp" {
  for_each = toset(local.dns_cidrs)

  security_group_id = aws_security_group.forum.id
  description       = "DNS over TCP to the VPC resolver"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 53
  to_port           = 53
}

# --- RDS subnet group ------------------------------------------------------

resource "aws_db_subnet_group" "this" {
  name       = "${var.name}-db"
  subnet_ids = aws_subnet.database[*].id

  tags = merge(var.tags, { Name = "${var.name}-db" })
}

# --- Flow logs -------------------------------------------------------------

resource "aws_cloudwatch_log_group" "flow" {
  name              = "/aws/vpc/${var.name}/flow"
  retention_in_days = var.flow_log_retention_days
  kms_key_id        = null

  tags = var.tags
}

data "aws_iam_policy_document" "flow_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "flow" {
  name               = "${var.name}-flow-logs"
  assume_role_policy = data.aws_iam_policy_document.flow_assume.json

  tags = var.tags
}

data "aws_iam_policy_document" "flow" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogGroups",
      "logs:DescribeLogStreams",
    ]
    resources = ["${aws_cloudwatch_log_group.flow.arn}:*"]
  }
}

resource "aws_iam_role_policy" "flow" {
  name   = "flow-logs"
  role   = aws_iam_role.flow.id
  policy = data.aws_iam_policy_document.flow.json
}

# Every flow, not just rejected ones: the architecture doc lists which
# connections are allowed, so the log has to show what actually happened.
resource "aws_flow_log" "vpc" {
  traffic_type             = "ALL"
  vpc_id                   = aws_vpc.this.id
  log_destination_type     = "cloud-watch-logs"
  log_destination          = aws_cloudwatch_log_group.flow.arn
  iam_role_arn             = aws_iam_role.flow.arn
  max_aggregation_interval = 60

  tags = var.tags
}
