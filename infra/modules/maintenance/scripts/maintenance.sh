#!/bin/bash
# The hourly maintenance task from docs/conduct-migrations.md.
#
#   cleanup_expired()               expired idempotency keys, finished jobs and
#                                   uploads older than 30 days
#   audit_event_ensure_partitions() twelve months of partitions ahead
#   is_minor refresh                a minor who has turned 18 can enrol
#   forum_cleanup_expired()         closed threads past their retention
#
# It runs as commons_migrator, not as the application role. cleanup_expired()
# deletes rows, and the is_minor refresh updates app_user: the runtime roles
# hold neither DELETE on those tables nor UPDATE on a User row.
#
# Every statement is idempotent, so a duplicate run costs nothing.
set -euo pipefail

MIGRATOR_SECRET="{{ MigratorSecretArn }}"
CORE_DB="{{ CoreDatabase }}"
FORUM_DB="{{ ForumDatabase }}"
RUN_FORUM="{{ RunForum }}"

log() { printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }

# psql, once. AL2023 ships a client package; the version need not match.
if ! command -v psql >/dev/null 2>&1; then
  log "installing the PostgreSQL client"
  (dnf install -y postgresql16 || dnf install -y postgresql15 || dnf install -y postgresql) >/dev/null
fi

secret_json=$(aws secretsmanager get-secret-value \
  --secret-id "$MIGRATOR_SECRET" --query SecretString --output text)

url_for() {
  # Built from the fields rather than by editing the stored URL, so a password
  # that happens to contain the database name cannot break it.
  python3 - "$1" "$2" <<'PY'
import json, sys
from urllib.parse import quote
secret = json.loads(sys.argv[1])
print("postgresql://%s:%s@%s:%s/%s?sslmode=require" % (
    quote(secret["username"], safe=""),
    quote(secret["password"], safe=""),
    secret["host"], secret["port"], sys.argv[2]))
PY
}

core_url=$(url_for "$secret_json" "$CORE_DB")

log "core: cleanup_expired()"
psql "$core_url" -v ON_ERROR_STOP=1 -q -c 'SELECT cleanup_expired();'

log "core: audit_event_ensure_partitions(12)"
psql "$core_url" -v ON_ERROR_STOP=1 -q -c 'SELECT audit_event_ensure_partitions(12);'

# The trigger recomputes is_minor on any update. Only rows past the eighteenth
# birthday are touched, so this is usually zero rows.
log "core: refresh is_minor"
psql "$core_url" -v ON_ERROR_STOP=1 -q -c "
UPDATE app_user
   SET updated_at = now()
 WHERE is_minor IS TRUE
   AND date_of_birth <= ((now() AT TIME ZONE 'Asia/Kolkata')::date - interval '18 years')::date;"

# Rows in audit_event_default mean the partition task stopped for a year and a
# month has to be moved by hand. The application role cannot even see them.
stray=$(psql "$core_url" -v ON_ERROR_STOP=1 -q -t -A -c 'SELECT count(*) FROM audit_event_default;')
if [ "$stray" != "0" ]; then
  log "WARNING: $stray audit events sit in audit_event_default; a partition was missing. See conduct-migrations.md"
fi

if [ "$RUN_FORUM" = "true" ]; then
  forum_url=$(url_for "$secret_json" "$FORUM_DB")
  log "forum: forum_cleanup_expired()"
  psql "$forum_url" -v ON_ERROR_STOP=1 -q -t -A -c 'SELECT forum_cleanup_expired();'
fi

log "maintenance done"
