#!/bin/bash
# commons-pg-backup: one logical dump of the platform database, tiered by the
# clock, encrypted before it leaves the host, uploaded to the archive bucket and
# pruned by least recent. Decision D10a in infra/docs/decisions.md.
#
# Tiers, chosen from the half-hour slot the timer fired in, all UTC:
#
#   half-hourly   every run                 keep 48   a day
#   three-hourly  on the hour, every third   keep 49   a week
#   daily         00:00                     keep 31   a month
#   weekly        Sunday 00:00              keep 52   a year
#   six-monthly   1 January and 1 July      keep all  Deep Archive
#
# Run by commons-pg-backup.timer every 30 minutes. A systemd timer and not a
# cron job because a cron job that fails is silent: here the failure is in
# systemctl --failed and in the journal, and the backup-age alarm fires whether
# a run fails or never happens at all.
#
# Idempotent within a slot: the object key carries the slot's timestamp, so a
# second run in the same half hour overwrites that object instead of adding a
# new one.
set -euo pipefail

CONFIG=/etc/commons/backup.env
if [ ! -r "$CONFIG" ]; then
  echo "no $CONFIG: run the backup install document first" >&2
  exit 1
fi
# shellcheck disable=SC1090
. "$CONFIG"

log() { printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }

WORKDIR=""
cleanup() {
  if [ -n "$WORKDIR" ] && [ -d "$WORKDIR" ]; then
    rm -rf "$WORKDIR"
  fi
}
trap cleanup EXIT

# --- Backup age ------------------------------------------------------------
#
# The age of the newest dump in the bucket, in seconds, published after every
# run whether it worked or not. Computed from the bucket rather than from this
# run, so a run that keeps failing keeps publishing a growing number: the alarm
# then sees a stale dump, not a fresh one. If the bucket cannot be listed at
# all, nothing is published and the alarm's treat_missing_data = breaching takes
# over, which is the same signal one period later.
publish_age() {
  local newest newest_epoch age
  newest=$(aws s3api list-objects-v2 \
    --bucket "$BACKUP_BUCKET" \
    --prefix "$BACKUP_ROTATING_PREFIX/" \
    --region "$BACKUP_REGION" \
    --query 'reverse(sort_by(Contents,&LastModified))[0].LastModified' \
    --output text 2>/dev/null) || newest=""
  if [ -z "$newest" ] || [ "$newest" = "None" ]; then
    log "no dump under s3://$BACKUP_BUCKET/$BACKUP_ROTATING_PREFIX/ yet; BackupAgeSeconds stays unpublished"
    return 0
  fi
  newest_epoch=$(date -u -d "$newest" +%s)
  age=$(( $(date -u +%s) - newest_epoch ))
  # A clock that is behind the bucket's timestamp would publish a negative age,
  # and a negative age is below every threshold: the alarm would never fire.
  # Clamp it, and let the missing-dump case be the one that stays silent.
  if [ "$age" -lt 0 ]; then
    age=0
  fi
  if ! aws cloudwatch put-metric-data \
    --region "$BACKUP_REGION" \
    --namespace "$BACKUP_METRIC_NAMESPACE" \
    --metric-name BackupAgeSeconds \
    --unit Seconds \
    --value "$age" \
    --dimensions "$BACKUP_METRIC_DIMENSION=$BACKUP_METRIC_DIMENSION_VALUE"; then
    log "WARNING: could not publish BackupAgeSeconds (age ${age}s)"
  fi
}

die() {
  log "FAILED: $*"
  publish_age || true
  exit 1
}

# One run at a time. A slow dump on a large database must not overlap the next
# slot and double the disk it uses.
exec 9>/run/commons-pg-backup.lock
if ! flock -n 9; then
  log "a dump is still running; leaving this slot alone"
  exit 0
fi

if ! command -v pg_dump >/dev/null 2>&1; then
  log "installing the PostgreSQL client"
  (dnf install -y postgresql16 || dnf install -y postgresql15 || dnf install -y postgresql) >/dev/null \
    || die "no PostgreSQL client is installable on this host"
fi

# --- Which tiers this slot writes ------------------------------------------

now=$(date -u +%s)
slot=$(( now - now % 1800 ))
slot_stamp=$(date -u -d "@$slot" +%Y%m%dT%H%M%SZ)
slot_minute=$(( 10#$(date -u -d "@$slot" +%M) ))
slot_hour=$(( 10#$(date -u -d "@$slot" +%H) ))
slot_day=$(( 10#$(date -u -d "@$slot" +%d) ))
slot_month=$(( 10#$(date -u -d "@$slot" +%m) ))
slot_weekday=$(( 10#$(date -u -d "@$slot" +%u) ))

tiers=(half-hourly)
if [ "$slot_minute" -eq 0 ]; then
  if [ "$(( slot_hour % 3 ))" -eq 0 ]; then
    tiers+=(three-hourly)
  fi
  if [ "$slot_hour" -eq 0 ]; then
    tiers+=(daily)
    if [ "$slot_weekday" -eq 7 ]; then
      tiers+=(weekly)
    fi
    if [ "$slot_day" -eq 1 ]; then
      if [ "$slot_month" -eq 1 ] || [ "$slot_month" -eq 7 ]; then
        tiers+=(six-monthly)
      fi
    fi
  fi
fi
log "slot $slot_stamp; writing tiers: ${tiers[*]}"

# --- Connection ------------------------------------------------------------
#
# The login comes from a connection string in Secrets Manager, so this works the
# same whether the database is RDS or a server we run. The exports are built
# into this shell's environment rather than passed on a command line: a
# password in argv is visible in ps for the life of the dump.
pg_exports=$(/usr/local/bin/commons-pg-env) || die "cannot read the database login from $BACKUP_DATABASE_SECRET"
eval "$pg_exports"
log "dumping $PGDATABASE from $PGHOST:$PGPORT as $PGUSER"

WORKDIR=$(mktemp -d /var/lib/commons/backup/run.XXXXXXXX)
chmod 0700 "$WORKDIR"
dump="$WORKDIR/db.dump"
encrypted="$WORKDIR/db.dump.enc"

pg_dump --format=custom --compress=9 --no-password --file="$dump" || die "pg_dump failed"

if [ ! -s "$dump" ]; then
  die "pg_dump wrote an empty file"
fi
# A dump that cannot be listed is a dump that cannot be restored, and it is
# cheaper to find that out here than during a drill.
pg_restore --list "$dump" >/dev/null || die "the dump does not read back as a pg_dump archive"
log "dump written: $(du -h "$dump" | cut -f1), and it reads back"

passphrase_json=$(aws secretsmanager get-secret-value \
  --secret-id "$BACKUP_PASSPHRASE_SECRET" \
  --region "$BACKUP_REGION" \
  --query SecretString --output text) || die "cannot read the passphrase secret"
passphrase=$(python3 -c 'import json,sys; print(json.load(sys.stdin)["passphrase"])' <<<"$passphrase_json") \
  || die "the passphrase secret does not carry a passphrase"
if [ -z "$passphrase" ]; then
  die "the passphrase secret is empty"
fi

log "encrypting"
BACKUP_PASSPHRASE="$passphrase" openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt \
  -in "$dump" -out "$encrypted" -pass env:BACKUP_PASSPHRASE || die "encryption failed"
rm -f "$dump"
if [ ! -s "$encrypted" ]; then
  die "the encrypted file is empty"
fi

# --- Upload, then prune ----------------------------------------------------

tier_prefix() {
  case "$1" in
    six-monthly) printf '%s' "$BACKUP_SIX_MONTHLY_PREFIX" ;;
    *) printf '%s/%s' "$BACKUP_ROTATING_PREFIX" "$1" ;;
  esac
}

tier_keep() {
  case "$1" in
    half-hourly) printf '%s' "$BACKUP_KEEP_HALF_HOURLY" ;;
    three-hourly) printf '%s' "$BACKUP_KEEP_THREE_HOURLY" ;;
    daily) printf '%s' "$BACKUP_KEEP_DAILY" ;;
    weekly) printf '%s' "$BACKUP_KEEP_WEEKLY" ;;
    six-monthly) printf '%s' "$BACKUP_KEEP_SIX_MONTHLY" ;;
  esac
}

prune() {
  local prefix="$1" keep="$2" raw keys n excess i
  if [ "$keep" -le 0 ]; then
    return 0
  fi
  raw=$(aws s3api list-objects-v2 \
    --bucket "$BACKUP_BUCKET" \
    --prefix "$prefix/" \
    --region "$BACKUP_REGION" \
    --query 'sort_by(Contents,&Key)[].Key' \
    --output text) || {
    log "WARNING: cannot list $prefix; nothing pruned this run"
    return 0
  }
  if [ -z "$raw" ] || [ "$raw" = "None" ]; then
    return 0
  fi
  mapfile -t keys < <(printf '%s' "$raw" | tr '\t' '\n')
  n=${#keys[@]}
  excess=$(( n - keep ))
  if [ "$excess" -le 0 ]; then
    return 0
  fi
  log "pruning $excess of $n under $prefix, keeping the $keep most recent"
  for (( i = 0; i < excess; i++ )); do
    if ! aws s3api delete-object --bucket "$BACKUP_BUCKET" --key "${keys[$i]}" --region "$BACKUP_REGION" >/dev/null; then
      log "WARNING: could not delete ${keys[$i]}"
    fi
  done
}

for tier in "${tiers[@]}"; do
  prefix=$(tier_prefix "$tier")
  if [ "$tier" = "six-monthly" ]; then
    storage_class="DEEP_ARCHIVE"
  else
    storage_class="GLACIER_IR"
  fi
  key="$prefix/$slot_stamp.dump.enc"
  log "uploading s3://$BACKUP_BUCKET/$key ($storage_class)"
  aws s3 cp "$encrypted" "s3://$BACKUP_BUCKET/$key" \
    --region "$BACKUP_REGION" \
    --storage-class "$storage_class" \
    --only-show-errors || die "upload failed for the $tier tier"
done

for tier in "${tiers[@]}"; do
  prune "$(tier_prefix "$tier")" "$(tier_keep "$tier")"
done

publish_age
log "done"
