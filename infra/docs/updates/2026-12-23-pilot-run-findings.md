# What a real pilot run found, 2026-12-23

The pilot stack was applied for real on a test account, the migration gate was
run, and a toy Go service and SvelteKit UI were brought up on the api instance
and exercised end to end: a browser request, through the Go service, into
Postgres, and back. Everything was destroyed afterwards.

This is what passed, what broke, and what has to change.

## What was run

- `terraform apply` of the pilot stack, on a test account.
- The migration gate (`modules/maintenance/scripts/migrate.sh`, run as the
  `${name}-migrate` document), on both databases.
- The toy Go service and the SvelteKit UI on the api instance, driven from a
  browser.
- `terraform destroy` afterwards, and the leftovers it does not remove.

## What passed

- **The apply.** Clean, once five buckets that an earlier partial run had
  already created were imported into state.
- **The gate.** All five stages ran on both databases, and the run ended
  `gate passed`.
- **The application.** It wrote a row and read it back through the UI.

## Four defects

Each one stopped the run.

### 1. The gate document ships with CRLF line endings

**Symptom.** The run fails with `cannot execute: required file not found` and
exit 127, before a single line of the script executes. The generated
`_script.sh` begins with `#!/bin/bash` followed by a carriage return, so the
kernel reads the interpreter as `/bin/bash\r`, which does not exist.

**Cause.** The document content is built from a checkout with Windows line
endings, so whatever the working tree carries is what the document carries.

**What the code should do.** Ship LF. A `.gitattributes` with
`*.sh text eol=lf`, and the document built from LF content, so a Windows
checkout cannot change what runs on the host.

### 2. The gate reads the host and port out of the master secret

**Symptom.** `url_for` dies with `KeyError: 'host'`.

**Cause.** The RDS managed master secret holds only `username` and `password`.
`url_for` builds the URL from `host`, `port` and the database name, which that
secret does not carry.

**What the code should do.** Pass host, port and database name in as document
parameters or module variables, instead of deriving them from the master
secret.

### 3. Postgres 16 and later need ADMIN OPTION to hand out a role

**Symptom.** The service logins stage fails with
`permission denied to grant role commons_app`, then the same for `forum_app`.

**Cause.** `commons_migrator` holds no ADMIN option on the group roles the
bootstrap creates, and since Postgres 16 a grantor needs it to grant the role
on.

**What the code should do.** The bootstrap grants each group role to
`commons_migrator` `WITH ADMIN OPTION` when it creates it.

### 4. Nothing makes the migration role the owner of the database

**Symptom.** `dbmate up` fails on the first migration with
`must be owner of database commons`.

**Cause.** The bootstrap hands `commons_migrator` the schema and the forum
database it creates, but not the core database. Creating an extension needs
database ownership.

**What the code should do.** `ALTER DATABASE ... OWNER TO commons_migrator` in
the bootstrap, for both databases.

## Three further gaps hit in the run

- **Docker and the registry on the worker.** Nothing installs Docker on the
  worker and nothing logs it in to the registry, so on a fresh apply the gate
  cannot pull its image.
- **The worker cannot read its secrets.** The worker role cannot read the
  master, api, forum_api or forum_worker secrets, so the gate fails at its
  first `get_secret`.
- **No migrations image.** There is no migrations image or Dockerfile in the
  repo, so the gate's prerequisite cannot be met from the repository as it
  stands.

## Left open on purpose

- **Application deploy.** Bringing the application image up is manual over
  SSM, with no document and no unit, so it is not reproducible from the repo.
- **The edge.** No proxy is installed on the edge, while its security group
  accepts 443 only from Cloudflare's ranges.

## How to reproduce

Apply the stack fresh, then run the gate with `Stage=all`. The four defects
fail in the order they are written: 1 before the script runs at all, 2 at
`url_for`, 3 at the service logins stage, 4 at `dbmate up`. The three gaps
surface around them: the Docker check and the missing image inside the gate
itself, and the secret grants at the first `get_secret`.
