#!/bin/sh
# The checks this tree was built with. Run from the repository root.
#
#   ./scripts/check.sh
#
# Needs terraform and, for the last part, tflint. Neither makes an AWS call:
# init with -backend=false and validate are offline once providers are cached.
set -eu

echo "== terraform fmt"
terraform fmt -check -recursive

echo "== terraform init (no backend, no AWS call)"
terraform init -backend=false -input=false >/dev/null

echo "== terraform validate"
terraform validate

echo "== module validate"
for m in alerts network storage database queue registry platform compute maintenance; do
  printf '   %-12s ' "$m"
  ( cd "modules/$m" && terraform init -backend=false -input=false >/dev/null 2>&1 && terraform validate -no-color >/dev/null && echo ok )
done

if command -v tflint >/dev/null 2>&1; then
  echo "== tflint"
  tflint --recursive
else
  echo "== tflint not installed, skipped"
fi

echo "all checks passed"
