variable "name" { type = string }
variable "email" {
  description = "Address subscribed to the alarm topic. Empty creates the topic with no subscription, so alarms have somewhere to go but notify nobody until one is added."
  type        = string
  default     = ""
}
variable "tags" { type = map(string) }
