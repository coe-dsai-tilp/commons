locals {
  name = "${var.project}-${var.environment}"

  tags = merge(
    {
      Project     = var.project
      Environment = var.environment
      ManagedBy   = "terraform"
      CostCentre  = var.cost_centre
    },
    var.extra_tags,
  )
}
