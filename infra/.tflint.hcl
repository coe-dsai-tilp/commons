# TFLint configuration. Bundled rules only, so this runs with no extra setup:
#   tflint --recursive
# The AWS ruleset plugin is worth adding before a production apply; it checks
# instance types and argument values against the live provider schema.
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}
