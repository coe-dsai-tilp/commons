#!/bin/bash
# commons-pg-env: print the PG* environment for the configured database login.
#
# Sourced by the dump and restore scripts as
#
#   pg_exports=$(/usr/local/bin/commons-pg-env) || exit 1
#   eval "$pg_exports"
#
# The login comes from Secrets Manager as a connection string, which is what
# makes the dump path work the same on RDS and on a server we run. A secret that
# carries no connection string is built from username, password, host, port and
# dbname instead, so an older secret shape still works.
#
# It prints export lines, never a bare password, so a caller can put the values
# into its own environment and keep them off every command line.
set -euo pipefail

CONFIG=/etc/commons/backup.env
if [ ! -r "$CONFIG" ]; then
  echo "no $CONFIG: run the backup install document first" >&2
  exit 1
fi
# shellcheck disable=SC1090
. "$CONFIG"

secret_json=$(aws secretsmanager get-secret-value \
  --secret-id "$BACKUP_DATABASE_SECRET" \
  --region "$BACKUP_REGION" \
  --query SecretString --output text)

python3 -c '
import json, shlex, sys
from urllib.parse import urlparse, unquote

field = sys.argv[1]
secret = json.load(sys.stdin)
url = (secret.get(field) or "").strip()

if url:
    parsed = urlparse(url)
    host = parsed.hostname or ""
    port = parsed.port or 5432
    user = unquote(parsed.username or "")
    password = unquote(parsed.password or "")
    dbname = (parsed.path or "/").lstrip("/")
    sslmode = "require"
    for part in (parsed.query or "").split("&"):
        if part.startswith("sslmode="):
            sslmode = part.split("=", 1)[1]
else:
    host = secret["host"]
    port = secret.get("port", 5432)
    user = secret["username"]
    password = secret["password"]
    dbname = secret.get("dbname") or secret.get("database") or ""
    sslmode = "require"

for key, value in (("PGHOST", host), ("PGPORT", str(port)), ("PGUSER", user),
                   ("PGPASSWORD", password), ("PGDATABASE", dbname),
                   ("PGSSLMODE", sslmode), ("PGCONNECT_TIMEOUT", "10")):
    print("export %s=%s" % (key, shlex.quote(str(value))))
' "$BACKUP_DATABASE_SECRET_FIELD" <<<"$secret_json"
