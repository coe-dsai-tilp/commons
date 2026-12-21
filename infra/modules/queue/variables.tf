variable "name" { type = string }
variable "visibility_timeout" { type = number }
variable "max_receive_count" { type = number }
variable "message_retention" { type = number }
variable "alarm_actions" {
  type    = list(string)
  default = []
}
variable "tags" { type = map(string) }
