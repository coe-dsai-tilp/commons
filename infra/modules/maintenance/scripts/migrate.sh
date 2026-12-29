#!/bin/bash
# The migration gate from docs/conduct-migrations.md.
#
# The rule is: migrations run first, and the new version is deployed only if
# they succeed. A failed migration leaves the old version serving. This script
# is that gate, run over SSM on the worker instance, which has a route to the
# database and needs no public endpoint.
#
# Stages, in order, each idempotent:
#   1. master bootstrap   creates commons_migrator, the group roles and the
#                         forum database, and hands the schema over
#   2. logins             creates the four service logins and sets the password
#                         of the ones this stage owns
#   3. dbmate up          applies the migrations as commons_migrator
#   4. platform admin     creates the first admin, only if none exists
#   5. verify             fails the gate if any role is wrong, in either stage
#
# Nothing here rolls a schema back. Fix forward: the down blocks are for
# development.
set -euo pipefail

STAGE="{{ Stage }}"
IMAGE="{{ ImageUri }}"
IMAGE_WORKDIR="{{ ImageWorkdir }}"
CORE_MIGRATIONS="{{ CoreMigrationsDir }}"
FORUM_MIGRATIONS="{{ ForumMigrationsDir }}"
CORE_DB="{{ CoreDatabase }}"
FORUM_DB="{{ ForumDatabase }}"
MASTER_SECRET="{{ MasterSecretArn }}"
MIGRATOR_SECRET="{{ MigratorSecretArn }}"
API_SECRET="{{ ApiSecretArn }}"
WORKER_SECRET="{{ WorkerSecretArn }}"
FORUM_API_SECRET="{{ ForumApiSecretArn }}"
FORUM_WORKER_SECRET="{{ ForumWorkerSecretArn }}"
PARAM_PREFIX="{{ ParameterPrefix }}"
ADMIN_SUBJECT="{{ AdminOidcSubject }}"
ADMIN_EMAIL="{{ AdminEmail }}"

log() { printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }
die() { log "FAILED: $*"; exit 1; }

if [ -z "$IMAGE" ] || [ "$IMAGE" = "REPLACE_ME" ]; then
  die "no container image: set container_image in the Terraform variables, or pass ImageUri to this document"
fi

if ! command -v psql >/dev/null 2>&1; then
  log "installing the PostgreSQL client"
  (dnf install -y postgresql16 || dnf install -y postgresql15 || dnf install -y postgresql) >/dev/null
fi
if ! command -v docker >/dev/null 2>&1; then
  die "docker is not installed on this instance; the image carries dbmate and the migrations"
fi

get_secret() {
  aws secretsmanager get-secret-value --secret-id "$1" --query SecretString --output text
}

# field <json> <name>
field() {
  python3 -c 'import json,sys; print(json.loads(sys.argv[1])[sys.argv[2]])' "$1" "$2"
}

# url_for <login-json> <database> [address-json]
#
# The login and the address are not always in the same secret. The RDS managed
# master secret holds username and password and nothing else, so reading host
# and port out of it dies with KeyError: 'host'. The migrator secret this tree
# writes carries both, because it is written from aws_db_instance. So the
# address is taken from the third argument when one is given, and the login
# fields always come from the first.
url_for() {
  python3 - "$1" "$2" "${3:-}" <<'PY'
import json, sys
from urllib.parse import quote
login = json.loads(sys.argv[1])
address = json.loads(sys.argv[3]) if sys.argv[3] else login
print("postgresql://%s:%s@%s:%s/%s?sslmode=require" % (
    quote(login["username"], safe=""),
    quote(login["password"], safe=""),
    address["host"], address["port"], sys.argv[2]))
PY
}

# run_sql_file <url> <parameter-name> [psql args...]
run_sql_file() {
  local url="$1" param="$2"
  shift 2
  local file
  file=$(mktemp)
  chmod 600 "$file"
  aws ssm get-parameter --name "$param" --query Parameter.Value --output text >"$file"
  psql "$url" -v ON_ERROR_STOP=1 "$@" -f "$file"
  rm -f "$file"
}

# dbmate_up <url> <migrations-dir>
dbmate_up() {
  docker run --rm --network host \
    -e DATABASE_URL="$1" \
    -e DBMATE_MIGRATIONS_DIR="$2" \
    -e DBMATE_NO_DUMP_SCHEMA=true \
    -w "$IMAGE_WORKDIR" \
    --entrypoint dbmate "$IMAGE" up
}

core_gate() {
  local master_json migrator_json api_json worker_json
  master_json=$(get_secret "$MASTER_SECRET")
  migrator_json=$(get_secret "$MIGRATOR_SECRET")
  api_json=$(get_secret "$API_SECRET")
  worker_json=$(get_secret "$WORKER_SECRET")

  local master_url migrator_url
  master_url=$(url_for "$master_json" "$CORE_DB" "$migrator_json")
  migrator_url=$(url_for "$migrator_json" "$CORE_DB")

  log "core: master bootstrap"
  MIGRATOR_PASSWORD="$(field "$migrator_json" password)" \
  CORE_DATABASE="$CORE_DB" \
  FORUM_DATABASE="$FORUM_DB" \
  CREATE_FORUM="true" \
    run_sql_file "$master_url" "$PARAM_PREFIX/00_master_bootstrap.sql"

  log "core: service logins"
  API_PASSWORD="$(field "$api_json" password)" \
  WORKER_PASSWORD="$(field "$worker_json" password)" \
  FORUM_API_PASSWORD="" \
  FORUM_WORKER_PASSWORD="" \
    run_sql_file "$migrator_url" "$PARAM_PREFIX/10_runtime_logins.sql"

  log "core: dbmate up"
  dbmate_up "$migrator_url" "$CORE_MIGRATIONS"

  if [ -n "$ADMIN_SUBJECT" ] && [ -n "$ADMIN_EMAIL" ]; then
    log "core: first platform admin"
    local admin_sql
    admin_sql=$(mktemp)
    chmod 600 "$admin_sql"
    docker run --rm --entrypoint cat "$IMAGE" "$IMAGE_WORKDIR/src/bootstrap/platform_admin.sql" >"$admin_sql"
    psql "$migrator_url" -v ON_ERROR_STOP=1 \
      -v oidc_subject="$ADMIN_SUBJECT" -v email="$ADMIN_EMAIL" -f "$admin_sql"
    rm -f "$admin_sql"
  else
    log "core: no admin subject set, skipping the first admin"
  fi

  log "core: verify"
  run_sql_file "$migrator_url" "$PARAM_PREFIX/20_verify.sql"
}

forum_gate() {
  local master_json migrator_json forum_api_json forum_worker_json
  master_json=$(get_secret "$MASTER_SECRET")
  migrator_json=$(get_secret "$MIGRATOR_SECRET")
  forum_api_json=$(get_secret "$FORUM_API_SECRET")
  forum_worker_json=$(get_secret "$FORUM_WORKER_SECRET")

  local master_url migrator_url
  master_url=$(url_for "$master_json" "$FORUM_DB" "$migrator_json")
  migrator_url=$(url_for "$migrator_json" "$FORUM_DB")

  log "forum: master bootstrap"
  MIGRATOR_PASSWORD="$(field "$migrator_json" password)" \
  CORE_DATABASE="$CORE_DB" \
  FORUM_DATABASE="$FORUM_DB" \
  CREATE_FORUM="false" \
    run_sql_file "$master_url" "$PARAM_PREFIX/00_master_bootstrap.sql"

  log "forum: service logins"
  API_PASSWORD="" \
  WORKER_PASSWORD="" \
  FORUM_API_PASSWORD="$(field "$forum_api_json" password)" \
  FORUM_WORKER_PASSWORD="$(field "$forum_worker_json" password)" \
    run_sql_file "$migrator_url" "$PARAM_PREFIX/10_runtime_logins.sql"

  log "forum: dbmate up"
  dbmate_up "$migrator_url" "$FORUM_MIGRATIONS"

  # The forum stage used to end at dbmate, so a forum login that was missing,
  # could not log in, or sat outside its group passed the gate and failed on the
  # forum host instead. The roles are cluster-wide on the one instance, so the
  # same file checks this database as the core one.
  log "forum: verify"
  run_sql_file "$migrator_url" "$PARAM_PREFIX/20_verify.sql"
}

case "$STAGE" in
  core)  core_gate ;;
  forum) forum_gate ;;
  all)   core_gate; forum_gate ;;
  *)     die "Stage must be core, forum or all (got '$STAGE')" ;;
esac

log "gate passed: $STAGE"
