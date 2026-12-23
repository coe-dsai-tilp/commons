# Database dumps: what runs, and the restore drill

Decision D10a is the design. This is the runbook: what the timer does, how to
see whether it is working, and the one timed restore that turns "we have dumps"
into "we have restored one".

## What runs

`commons-pg-backup.timer` fires every thirty minutes on the worker and starts
`commons-pg-backup.service`, a oneshot. The script writes every tier the current
UTC half-hour belongs to:

| Tier | Written at (UTC) | Kept | Where |
|---|---|---|---|
| half-hourly | every run | 48 | `db-backups/rotating/half-hourly/` |
| three-hourly | `:00`, every third hour | 49 | `db-backups/rotating/three-hourly/` |
| daily | `00:00` | 31 | `db-backups/rotating/daily/` |
| weekly | Sunday `00:00` | 52 | `db-backups/rotating/weekly/` |
| six-monthly | 1 January and 1 July, `00:00` | all | `db-backups/six-monthly/` |

Each object is `pg_dump --format=custom`, compressed, checked with
`pg_restore --list` before upload, encrypted with the passphrase in the
`<name>/backup/dump-passphrase` secret, and named after the slot's timestamp.
The four rotating tiers go to Glacier Instant Retrieval; the six-monthly copies
go to Deep Archive. Pruning is by count, least recent first, in the script:
that is why the worker role holds list and delete on the prefix and not only
put.

The timer is a systemd timer and not a cron job because a cron job that fails is
silent. Here the failure is in `systemctl --failed`, in the journal, and in the
backup-age alarm whether the run failed or never happened.

## Is it working

```sh
systemctl status commons-pg-backup.timer
systemctl list-timers commons-pg-backup.timer
journalctl -u commons-pg-backup -n 100 --no-pager
systemctl --failed
```

In CloudWatch, the `Commons/Backup` `BackupAgeSeconds` metric should be under
1800. The `${name}-backup-age` alarm is in ALARM when it is over ninety minutes
or when nothing has been published at all, which is also what a stack looks like
before the install document has been run.

What is in the bucket:

```sh
aws s3 ls "s3://$(terraform output -json bucket_names | jq -r .archive)/db-backups/rotating/half-hourly/" | tail
```

## The drill

Do this once before anyone relies on the dumps, and again after any change to the
script or the passphrase. It creates no AWS resource: it restores into a scratch
database on the same cluster, which is what "a timed local restore" means here.

1. Note the time and pick the newest daily copy:

   ```sh
   aws s3 ls "s3://<archive-bucket>/db-backups/rotating/daily/" | tail -3
   ```

2. On the worker, as a logged SSM session:

   ```sh
   time commons-pg-restore db-backups/rotating/daily/<stamp>.dump.enc drill_<date>
   ```

   The script downloads, decrypts, checks the archive, creates the database,
   restores it with `--no-owner --no-privileges` (the default; pass
   `--with-owner` when the roles exist and ownership matters), prints row counts
   for `app_user`, `audit_event`, `job` and `upload`, and prints the elapsed
   seconds.

3. Compare the counts with the live database, and look at the newest
   `audit_event` row in the scratch copy. A dump that restores but is a day old
   is a different failure from one that does not restore.

4. Drop the scratch database:

   ```sh
   psql -d postgres -c 'DROP DATABASE "drill_<date>";'
   ```

5. Write the result below. The elapsed seconds are the RTO for this path, the
   way D9's hour is the RTO for an RDS point-in-time restore.

| Date | Dump | Rows restored | Elapsed | Who ran it | Notes |
|---|---|---|---|---|---|
| _not yet run_ | | | | | |

## The gap that is not tested

**Deep Archive retrieval.** A six-monthly copy is in Glacier Deep Archive. To
read one, it has to be restored first:

```sh
aws s3api restore-object \
  --bucket <archive-bucket> \
  --key db-backups/six-monthly/<stamp>.dump.enc \
  --restore-request '{"Days":3,"GlacierJobParameters":{"Tier":"Standard"}}'
```

That takes up to twelve hours for the Standard tier, and nobody has run it. The
drill above uses a rotating copy, which is in Glacier Instant Retrieval and
needs no restore. Until someone restores a six-monthly copy once, treat "the
six-monthly copies are readable" as untested. Harsh's answer of 2026-12-23
accepts that gap in writing; this is where it is written down.

## Two more limits, stated rather than discovered

- **Disk.** The dump is written to `/var/lib/commons/backup` and deleted after
  upload. A database larger than the free space on that volume cannot be dumped
  this way; the disk alarm is the warning, not the fix.
- **One passphrase for every dump.** Rotating the secret means the older objects
  need the older passphrase. Nothing re-encrypts them, so keep the old value
  until the oldest copy you still want has been restored or has expired.
