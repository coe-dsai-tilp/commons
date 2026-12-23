#!/bin/bash
# commons-pg-restore: put one dump back into a scratch database, and time it.
#
#   commons-pg-restore <s3-key-or-uri> <target-database> [--with-owner]
#
#   commons-pg-restore db-backups/rotating/daily/20261224T000000Z.dump.enc drill_20261224
#
# The dump is downloaded, decrypted, checked, and restored into a database it
# creates. It refuses to touch a database that already exists: this is a drill
# and a recovery tool, not something that should be able to overwrite a live
# database by a typo.
#
# It prints the elapsed seconds. That number is the RTO for this path, and
# docs/backup-restore.md has the table to write it in.
#
# Two gaps it does not close, both written down in that document:
#   - a six-monthly copy sits in Glacier Deep Archive: it has to be restored
#     (up to 12 hours) before this script can download it;
#   - the dump carries the roles' passwords only as ownership, so a restore into
#     a cluster that does not have the roles needs the bootstrap first, or
#     --with-owner off (the default, which restores the data without owners).
set -euo pipefail

CONFIG=/etc/commons/backup.env
if [ ! -r "$CONFIG" ]; then
  echo "no $CONFIG: run the backup install document first" >&2
  exit 1
fi
# shellcheck disable=SC1090
. "$CONFIG"

log() { printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }
die() { log "FAILED: $*"; exit 1; }

usage() {
  cat >&2 <<'USAGE'
usage: commons-pg-restore <s3-key-or-uri> <target-database> [--with-owner]

  <s3-key-or-uri>   db-backups/rotating/daily/<stamp>.dump.enc, or the full
                    s3://bucket/key. List what is there with:
                      aws s3 ls s3://<archive-bucket>/db-backups/rotating/daily/
  <target-database> a database name that does not exist yet
  --with-owner      keep the original owners; without it the restore runs
                    --no-owner --no-privileges, which is what a scratch
                    database on a cluster without those roles needs
USAGE
  exit 2
}

if [ "$#" -lt 2 ]; then
  usage
fi

key="$1"
target="$2"
owner_flag="--no-owner"
if [ "${3:-}" = "--with-owner" ]; then
  owner_flag=""
elif [ -n "${3:-}" ]; then
  usage
fi

if ! printf '%s' "$target" | grep -Eq '^[a-z_][a-z0-9_]{0,62}$'; then
  die "target database must be lowercase letters, digits and underscores: $target"
fi

case "$key" in
  s3://*) uri="$key" ;;
  *) uri="s3://$BACKUP_BUCKET/$key" ;;
esac

WORKDIR=$(mktemp -d /var/lib/commons/backup/restore.XXXXXXXX)
chmod 0700 "$WORKDIR"
cleanup() { rm -rf "$WORKDIR"; }
trap cleanup EXIT

encrypted="$WORKDIR/db.dump.enc"
dump="$WORKDIR/db.dump"

log "downloading $uri"
aws s3 cp "$uri" "$encrypted" --region "$BACKUP_REGION" --only-show-errors \
  || die "cannot download $uri (a Deep Archive object has to be restored first: aws s3api restore-object)"

passphrase_json=$(aws secretsmanager get-secret-value \
  --secret-id "$BACKUP_PASSPHRASE_SECRET" \
  --region "$BACKUP_REGION" \
  --query SecretString --output text) || die "cannot read the passphrase secret"
passphrase=$(python3 -c 'import json,sys; print(json.load(sys.stdin)["passphrase"])' <<<"$passphrase_json") \
  || die "the passphrase secret does not carry a passphrase"

log "decrypting"
BACKUP_PASSPHRASE="$passphrase" openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 \
  -in "$encrypted" -out "$dump" -pass env:BACKUP_PASSPHRASE \
  || die "cannot decrypt (wrong passphrase, or the object is truncated)"
rm -f "$encrypted"

pg_restore --list "$dump" >/dev/null || die "the decrypted file is not a pg_dump archive"

pg_exports=$(/usr/local/bin/commons-pg-env) || die "cannot read the database login from $BACKUP_DATABASE_SECRET"
eval "$pg_exports"

exists=$(psql -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname = '$target'") \
  || die "cannot reach the database"
if [ "$exists" = "1" ]; then
  die "database $target already exists; drop it first or pick another name"
fi

log "creating database $target"
psql -d postgres -v ON_ERROR_STOP=1 -q -c "CREATE DATABASE \"$target\"" \
  || die "could not create $target"

started=$(date -u +%s)
log "restoring into $target"
if [ -n "$owner_flag" ]; then
  pg_restore --dbname="$target" --no-owner --no-privileges "$dump" || die "pg_restore failed"
else
  pg_restore --dbname="$target" "$dump" || die "pg_restore failed"
fi
finished=$(date -u +%s)
elapsed=$(( finished - started ))

log "row counts in $target"
for table in app_user audit_event job upload; do
  count=$(psql -d "$target" -tAc "SELECT count(*) FROM $table" 2>/dev/null || echo "not present")
  log "  $table: $count"
done

log "restore took ${elapsed}s; write it in docs/backup-restore.md"
log "when you are done looking: psql -d postgres -c 'DROP DATABASE \"$target\";'"
