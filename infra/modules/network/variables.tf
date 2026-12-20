variable "name" {
  description = "Name prefix."
  type        = string
}

variable "vpc_cidr" {
  type = string
}

variable "availability_zone_count" {
  type = number
}

variable "single_nat_gateway" {
  type = bool
}

variable "enable_interface_endpoints" {
  type = bool
}

variable "flow_log_retention_days" {
  type = number
}

variable "edge_allow_cidrs" {
  type = list(string)
}

variable "edge_allow_http" {
  type = bool
}

variable "admin_allow_cidrs" {
  type = list(string)
}

variable "tags" {
  type = map(string)
}
