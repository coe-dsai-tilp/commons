# API

**Informal draft, 2026-12-09. Not yet the spec.** It fills in
[api-outline.md](api-outline.md), which was reviewed on 2026-12-09. Once this
draft is agreed, it becomes an OpenAPI file. Built on
[data-model.md](data-model.md) and [architecture.md](architecture.md). Items
marked _(assumed)_ are my assumptions and need confirmation. The points to
review are collected in section 7.

Contents:

1. Conventions
2. Authentication and authorisation
3. Common objects
4. Key flows
5. Endpoints
6. Out of scope now
7. For review

## 1. Conventions

### Base and format

- Base URL `https://<host>/api/v1`. HTTPS only. Reached through the edge
  (Cloudflare, then nginx or Caddy). Nothing in this API depends on the edge
  provider.
- Request and response bodies are JSON (`application/json`, UTF-8), except
  errors (`application/problem+json`) and the content files themselves.
- Field names are `snake_case`, as in the data model.
- `null` means "no value". An absent field in a `PATCH` means "unchanged".
- The real client IP is read from the configured header (decision 8) and
  written to AuditEvent. Clients cannot set it.

### Time

- Every timestamp is ISO 8601 with an explicit offset, for example
  `2027-01-10T09:00:00+05:30`.
- **Input without an offset is rejected** with `422 validation`. Input with
  another offset is accepted and converted.
- **Output is always `+05:30`** (universal IST rule, see
  [conduct.md](conduct.md)).
- Dates without a time (`date_of_birth`) are `YYYY-MM-DD`.
- Durations, where needed, are ISO 8601 (`PT15M`).

### Ids and addressing

| Thing | Path form | Accepted values |
|-------|-----------|-----------------|
| User, Org, Enrolment, Grant | `{id}` | UUID |
| Course | `{course}` | UUID, or `slug` |
| Run | `{run}` | UUID, or `ccc-rrr` (Course code and Run code, for example `a3f-0b2`). Also reachable as `/courses/{course}/runs/{rrr}` |
| Item | `{item_id}` | `ccc-rrr-ii`, for example `a3f-0b2-7c`. Must belong to the Run in the path, or `404` |
| Revision | `{rev_no}` | Integer, 1, 2, 3 ... |
| Role | `{name}` | Role name, for example `author` |
| Setting | `{key}` | Setting key, for example `email_pattern` |

Both forms of a Course or Run address the same resource. Responses always
carry the UUID and the short form, so clients can store either. There is no
redirect between the forms. A Run is also addressed by its `code` inside its
Course (`GET /courses/{course}/runs/{rrr}`, which accepts the Course `slug`).
The readable form is for public pages and search engines; the short form is
for API clients.

### Errors

Errors use RFC 9457 problem details:

```json
{
  "type": "https://<host>/problems/item-ids-in-use",
  "title": "Revision drops item ids that are in use",
  "status": 409,
  "detail": "3 item ids are referenced by attempts or progress.",
  "instance": "/api/v1/runs/a3f-0b2/revisions",
  "request_id": "01JF7X2Q9N3V8R6T4K5M0P1C2D",
  "item_ids": ["a3f-0b2-04", "a3f-0b2-05", "a3f-0b2-11"]
}
```

`type` is stable. Clients branch on it, never on `title` or `detail`. Extra
members (like `item_ids` above, or `errors` for validation) depend on the type.
Every problem carries the `request_id`.

| `type` (suffix) | Status | When |
|-----------------|--------|------|
| `validation` | 422 | Body or query fails validation. `errors` lists `{pointer, message}` |
| `unauthenticated` | 401 | No token, or the token is invalid or expired |
| `forbidden` | 403 | Signed in, the resource is visible, but the permission is missing |
| `not-found` | 404 | The resource does not exist, **or the caller may not see it** (decided) |
| `onboarding-required` | 403 | On-boarding is not finished, and the call needs it |
| `email-not-allowed` | 403 | The OIDC email does not match `email_pattern`, or is not verified |
| `user-suspended` | 403 | The caller's User is suspended |
| `identity-locked` | 409 | An identity field was changed after the lock |
| `invalid-transition` | 409 | The Run is not in a state that allows this action |
| `item-ids-in-use` | 409 | A revision would drop item ids already used. Lists `item_ids` |
| `enrolment-closed` | 409 | Outside the enrolment window |
| `run-full` | 409 | The Run has reached `capacity` |
| `already-enrolled` | 409 | An active Enrolment exists |
| `enrolment-required` | 403 | The item needs a `learner` grant |
| `sign-in-required` | 401 | The item is readable once signed in (for example audience `run_auditor`) |
| `not-yet-available` | 403 | The item's `starts_at` has not passed. Carries `available_from` |
| `precondition-required` | 428 | `If-Match` is missing on a call that needs it |
| `precondition-failed` | 412 | `If-Match` does not match the current `ETag` |
| `idempotency-key-reuse` | 422 | The same `Idempotency-Key` came with a different body |
| `rate-limited` | 429 | Carries `Retry-After` |
| `internal` | 500 | Unexpected. Only the `request_id` is useful |

**`404` versus `403`.** `404` hides resources the caller may not know exist:
a `draft` Run, someone else's Enrolment, a hidden post. Items of a visible Run
are known from the public outline, so a refusal to read one of them is a
`401` or `403` that says what would help (sign in, enrol, wait) _(assumed)_.

### Pagination

Lists are cursor based:

```
GET /api/v1/courses/a3f/runs?limit=20&cursor=eyJrIjoiLi4uIn0
```

```json
{"items": [ ... ], "next_cursor": "eyJrIjoiLi4uIn0"}
```

- `limit` defaults to 20, maximum 100 _(assumed)_.
- `next_cursor` is `null` on the last page. Cursors are opaque and expire
  after 24 hours _(assumed)_.
- No total counts. They are costly and rarely needed.

### Search

- The UI uses `POST …/search` with a JSON body:

  ```json
  {"filter": {...}, "sort": ["-created_at"], "limit": 20, "cursor": null}
  ```

  It returns the same list shape as above. Search is read-only and needs no
  `Idempotency-Key`.
- A limited subset of the filters is also accepted as `GET` query parameters,
  for bots and `curl`. Each endpoint lists its subset.
- HTTP `QUERY` passes through Cloudflare and nginx, but is not used now.

### Concurrency

- Mutable resources (User profile, Course, Run, Role, setting, Report) return
  an `ETag`.
- `PATCH`, `PUT` and state actions on them need `If-Match`. Missing gives
  `428`, stale gives `412`.
- `PATCH` bodies are JSON Merge Patch (RFC 7396) _(assumed)_.
- Revisions, consents, grants and audit events are append-only, so they have
  no `ETag` and never conflict.

### Retries

- Every `POST` that creates something takes an `Idempotency-Key` header
  (a client-made UUID).
- The server keeps the key and the response for 24 hours _(assumed)_. A retry
  with the same key and body gets the stored response. The same key with a
  different body gets `422 idempotency-key-reuse`.
- Other calls (`GET`, `PUT`, `PATCH` with `If-Match`, search) are safe to retry
  as they are.

### Audit and request ids

- Every response carries `X-Request-Id`. If the edge already set one, it is
  reused, so edge, proxy and API logs line up.
- Every write creates an AuditEvent with the actor, the object, the real client
  IP and the `request_id`. Reads are not audited, except reads of personal data
  by someone other than its owner (`GET /users/{id}`, audit search, consent
  reads) _(assumed)_.

### Rate limits and versioning

- Rate limits are applied at the edge. If the API has to limit, it returns
  `429 rate-limited` with `Retry-After`.
- `/v1` is in the path. Inside a version, changes are additive only: new
  endpoints, new optional fields, new problem types. Clients ignore unknown
  fields.

### Status codes

| Code | Use |
|------|-----|
| 200 | Read, update, or action with a body |
| 201 | Created. `Location` header points to the new resource |
| 202 | Accepted for a worker. The body is a Job (see section 3) |
| 204 | Done, no body |
| 302 | Gated content redirect to a signed URL |
| 4xx, 5xx | Problem details, as above |

## 2. Authentication and authorisation

### Tokens

- Identity is OIDC (decision 3). Browsers and apps use the authorization code
  flow with PKCE against the OIDC provider, then call the API with
  `Authorization: Bearer <access token>`.
- No session cookie, so no CSRF handling. Tokens are held in memory by the
  client, not in `localStorage` _(assumed)_.
- On **every** call the API:
  1. Verifies the token: signature against the provider's keys (cached),
     `iss`, `aud`, `exp`, `nbf`.
  2. Looks up the User by `sub` (`oidc_subject`).
  3. Refuses a `suspended`, `erasure_pending` or `erased` User with
     `403 user-suspended` (or `404` for erased) _(assumed)_.
- The API stores no tokens. Logout is done at the provider. Access tokens are
  short-lived (minutes) _(assumed)_.
- **Anonymous calls** (no `Authorization` header) are allowed only on public
  reads: the course catalogue, teasers, the outline and `public_base` of
  public Runs, and `/healthz`. A bad token is never treated as anonymous: it
  gets `401`.
- Workers and graders do not use this API with user tokens. They use IAM roles
  (data model, "Not roles").

### The permission check

Each call does one check: does the caller hold a permission on a resource.
Code never tests role names.

```
allowed(user, permission, resource):
    scopes = scopes_containing(resource)
             # Run   -> [run, its course, its org, platform]
             # Course-> [course, its org, platform]
             # Org   -> [org, platform]
    return exists grant g of user
           where g.valid_from <= now() < coalesce(g.valid_to, infinity)
             and (g.scope_type, g.scope_id) in scopes
             and permission in g.role.permissions
```

- **Granting roles.** `role.grant` is qualified by the role handed out, as
  `role.grant:<role>`. So `course_moderator` holds
  `role.grant:author` and `role.grant:learner`, and `org_admin` holds
  `role.grant:*` for Org roles. The target scope must lie inside a scope where
  the caller holds the permission.
- **State conditions** are applied after the permission check, in the
  endpoint: for example, a `draft` Run is visible only to holders of
  `run.write`, `run.approve` or `run.takedown` on it. This is where ABAC
  conditions will be added later.
- A failed check on a resource the caller may not see is `404`. On a visible
  resource it is `403`.

### On-boarding gate

Until on-boarding is finished, a signed-in User can call only the
`/users/me…` endpoints and public reads. Anything else gets
`403 onboarding-required` _(assumed)_.

## 3. Common objects

Examples are trimmed. Every object also has `id`, `created_at` and, if
mutable, `updated_at`.

**User** (`GET /users/me`)

```json
{
  "id": "6f1c…",
  "legal_name": "Asha Rao",
  "date_of_birth": "2004-05-17",
  "is_minor": false,
  "email": "asha@example.ac.in",
  "apaar_abc_id": null,
  "status": "active",
  "onboarding": {
    "finished": true,
    "ends_at": "2026-12-16T10:12:00+05:30",
    "identity_locked_at": null
  },
  "grants": [
    {"role": "run_auditor", "scope": {"type": "platform", "id": null}},
    {"role": "learner", "scope": {"type": "run", "id": "…", "short": "a3f-0b2"}}
  ],
  "meta": {}
}
```

**Role grant**

```json
{
  "id": "…",
  "user": "6f1c…",
  "role": "author",
  "scope": {"type": "run", "id": "…", "short": "a3f-0b2"},
  "granted_by": "…",
  "valid_from": "2026-12-09T11:00:00+05:30",
  "valid_to": null
}
```

The create payload follows the data model's shape
`{"user": USER_ID, "roles": [ROLE_1, ...]}` plus `scope`. It creates one grant
per role.

**Course**

```json
{
  "id": "…",
  "code": "a3f",
  "slug": "intro-signals",
  "org": {"id": "…", "name": "…"},
  "title": "Introduction to Signals",
  "summary": "…",
  "meta": {},
  "current_runs": [ { "...": "Run summary" } ]
}
```

**Run**

```json
{
  "id": "…",
  "code": "0b2",
  "short": "a3f-0b2",
  "course": {"id": "…", "code": "a3f", "slug": "intro-signals"},
  "name": "Jan 2027 batch",
  "status": "enrolling",
  "starts_at": "2027-01-10T09:00:00+05:30",
  "ends_at": "2027-04-10T23:59:00+05:30",
  "enrol_opens_at": "2026-12-15T09:00:00+05:30",
  "enrol_closes_at": "2027-01-20T23:59:00+05:30",
  "capacity": null,
  "access_mode": "preview",
  "access_audience": "all",
  "current_rev": 3,
  "public_base": "https://<cdn-host>/public/runs/…/3/",
  "certificate_rules": {"...": "..."},
  "meta": {},
  "approved_by": "…",
  "approved_at": "2026-12-12T16:40:00+05:30"
}
```

`public_base` is set only when the Run has a public copy (see flow 3).
`certificate_rules`, `meta`, `approved_by` and `approved_at` are shown only to
callers with `run.write` or `run.approve` _(assumed)_.

**Revision** (one entry of `run.revisions`)

```json
{
  "rev_no": 3,
  "at": "2027-01-14T18:05:00+05:30",
  "by": "…",
  "note": "Fix typo in week 2 notes; extend quiz 1 deadline",
  "bundle_sha256": "9c1e…",
  "s3_prefix": "runs/…/3/",
  "item_ids": ["a3f-0b2-01", "a3f-0b2-02", "…"],
  "schedule": {"a3f-0b2-01": {"starts_at": "…", "ends_at": "…"}},
  "question_bank_id": null,
  "source_repo": "https://github.com/org/intro-signals",
  "source_commit": "4be1…",
  "manifest": {"...": "only with ?include=manifest"}
}
```

**Outline item** (from `GET /runs/{run}/items`)

```json
{
  "item_id": "a3f-0b2-07",
  "title": "Sampling theorem",
  "kind": "video",
  "path": "week-2/sampling/",
  "flags": {"teaser": false, "preview": true},
  "starts_at": "2027-01-17T09:00:00+05:30",
  "ends_at": null,
  "read": {"allowed": true, "via": "public", "href": "https://<cdn-host>/public/runs/…/3/week-2/sampling/index.html"}
}
```

`read.via` is `public`, `gated` or `none`. For `none`, `read.reason` gives the
problem type that a read would return (`sign-in-required`,
`enrolment-required`, `not-yet-available`). Items marked `hidden` in the
manifest are left out, except for authors and moderators.

**Enrolment**

```json
{
  "id": "…",
  "run": {"id": "…", "short": "a3f-0b2"},
  "status": "enrolled",
  "enrolled_at": "2026-12-20T12:00:00+05:30",
  "joined_rev": 2,
  "source": "self"
}
```

**Job** (`202` responses)

```json
{
  "id": "…",
  "kind": "revision.build",
  "status": "processing",
  "created_at": "…",
  "finished_at": null,
  "result": null,
  "problem": null,
  "warnings": []
}
```

`status` is `queued`, `processing`, `succeeded` or `failed`. On success,
`result` names what was made (for example `{"rev_no": 4}`). On failure,
`problem` is a problem details object, the same as a synchronous error would
have been. `warnings` carries non-blocking findings, such as WCAG failures.
Jobs are polled at their `Location` _(assumed: polling now, webhooks are
future)_.

## 4. Key flows

### Flow 1. First login and on-boarding

```mermaid
sequenceDiagram
    participant B as Browser
    participant P as OIDC provider
    participant A as API
    participant D as DB
    B->>P: Authorization code + PKCE
    P-->>B: Access token (sub, email, email_verified, name)
    B->>A: GET /users/me (Bearer)
    A->>D: Find User by sub
    alt First call
        A->>D: Create User (status active, onboarding_ends_at = now + window)
        A->>D: Grant run_auditor at platform scope
        A->>D: AuditEvent user.create, role.grant
    end
    A-->>B: User, onboarding.finished = false, notice links
    B->>A: POST /users/me/onboarding (DOB, consents)
    A->>A: Check email_verified and email_pattern
    A->>D: Set legal_name from token, DOB, consents
    A-->>B: 200 User, onboarding.finished = true
    Note over D: At onboarding_ends_at a system job sets identity_locked_at
```

1. The User is created on the first authenticated call (just-in-time), not
   at the provider. `onboarding_ends_at` is `now()` plus the on-boarding
   window. The window length is a platform setting `onboarding_window` in the
   data model, for example `P7D`.
2. The `run_auditor` grant at platform scope is created in the same
   transaction.
3. `GET /users/me` returns the notice the User must see: its
   `notice_version` (a commit permalink) and `notice_sha256`, for each consent
   purpose.
4. `POST /users/me/onboarding` checks `email_verified` and `email_pattern`.
   If either fails, it returns `403 email-not-allowed` and nothing is saved.
   Otherwise it sets `legal_name` from the token's name claim, saves
   `date_of_birth` (so `is_minor`), and appends the consent rows, all in one
   transaction.
5. Inside the window, the User may submit on-boarding again: `legal_name` is
   re-read from the token, and `date_of_birth` and `apaar_abc_id` can change
   _(assumed)_. After the window, a system job sets `identity_locked_at`, and
   any identity change returns `409 identity-locked`. Only the audited admin
   path (`POST /users/{id}/identity-correction`) can change it then.
6. A minor's on-boarding needs a guardian. The guardian model is future, so
   for now a minor finishes on-boarding but cannot enrol. Minor management is
   future work ([future.md](future.md)).

### Flow 2. Revision upload

A revision is a bundle upload, a forge build, or a schedule-only patch. Bundle
and forge revisions are built by a worker, so they are asynchronous.

```mermaid
sequenceDiagram
    participant C as Client
    participant A as API
    participant S as S3
    participant Q as SQS
    participant W as Worker
    participant D as DB
    C->>A: POST /runs/{run}/uploads (size, sha256)
    A->>S: CreateMultipartUpload (uploads bucket)
    A->>D: Upload row, status open
    A-->>C: 201 upload_id, part_size, parts_total, expires_at
    loop each part, client side split
        C->>A: PUT /uploads/{id}/parts/{n} (bytes, sha256)
        A->>S: UploadPart
    end
    C->>A: POST /uploads/{id}/complete
    A->>S: CompleteMultipartUpload
    A->>D: Upload status complete
    C->>A: POST /runs/{run}/revisions (upload_id, note)
    A->>D: Job row, status queued
    A->>Q: Message {job_id}
    A-->>C: 202 Job
    Q->>W: Message {job_id}
    W->>D: Job processing
    W->>S: Fetch ZIP from the uploads bucket
    W->>W: Validate, scan, parse manifest, allocate item ids, check schedule, WCAG
    W->>S: Write files to runs/<run_id>/<rev_no>/
    W->>D: Append revision (trigger: integrity check under row lock)
    alt Integrity refused
        D-->>W: Refused, item ids in use
        W->>D: Job failed, problem item-ids-in-use
    else Appended
        W->>S: Public copy, if the Run is public
        W->>D: Move current_rev, AuditEvent revision.append
        W->>D: Job succeeded, rev_no
    end
    C->>A: GET /jobs/{id}
    A-->>C: Job status
```

Steps:

1. `POST /runs/{run}/uploads` with `{"size_bytes": ..., "sha256": ...}`.
   Needs `revision.append`. The API checks `size_bytes` against the platform
   setting `upload_max_bytes`, opens an S3 multipart upload in the `uploads`
   bucket, writes an `upload` row, and returns the `upload_id`, `part_size`
   and `parts_total`.
2. The client splits the file into parts of `part_size` and sends each with
   `PUT /uploads/{id}/parts/{n}` (raw bytes, header `Content-Digest` with the
   part's SHA-256). The API streams each part to S3 and refuses a part whose
   digest does not match. Parts may be sent in any order and in parallel, and
   a part can be sent again. `GET /uploads/{id}` lists the parts received, so
   an interrupted upload resumes. Then `POST /uploads/{id}/complete` makes the
   API complete the S3 upload. Clients never write to S3 and only read through
   signed URLs. Each part stays under the edge's request body limit, which is
   the reason for the split.
3. `POST /runs/{run}/revisions` with one of:

   ```json
   {"kind": "bundle", "upload_id": "…", "note": "…", "question_bank_id": null}
   {"kind": "forge", "source_repo": "https://…", "source_commit": "4be1…", "note": "…"}
   {"kind": "schedule", "schedule": {"a3f-0b2-07": {"starts_at": "…", "ends_at": "…"}}, "note": "…"}
   ```

   - `bundle` and `forge` return `202` with a Job. For a `bundle` the upload
     must be `complete` and belong to this Run. The API writes a `job` row with
     status `queued`, and sends `{job_id}` to the build queue. It does not wait
     for the build. The worker checks the whole-file `sha256` and fails the
     Job with `validation` on a mismatch.
   - `schedule` is synchronous: it copies the current revision, replaces the
     schedule entries given, validates them, appends, and returns `201` with
     the new Revision. Item ids do not change, so the integrity check cannot
     fail.
4. A worker listening on the queue picks up the message, loads the `job` row
   and sets it `processing`. It validates the ZIP (path traversal, symlinks, size and
   file-count caps, expansion ratio, file-type whitelist), scans for malware,
   parses the manifest, allocates item numbers for new paths and carries ids
   forward through the path-to-id map, merges the schedule (UI, then
   `schedule.yaml`, then frontmatter), validates it, runs the WCAG check
   (warns only), and writes the files to `runs/<run_id>/<rev_no>/`.
5. The worker appends the revision. The database trigger refuses it if any
   item id used by an attempt or progress row is missing. Then the Job fails
   with `item-ids-in-use` and the list of ids, and nothing is appended. The
   author can keep those items and mark them `hidden` instead.
6. If the Run has a public copy, the worker writes it to
   `public/runs/<run_id>/<rev_no>/` **before** moving `current_rev`, so the
   public pointer never points at missing files.
7. `current_rev` moves to the new revision. Learners get it on their next
   read. Before go-live, the same flow builds the first revisions of a
   `draft` Run.

**Queue and storage** _(decided in review)_. Dispatch is an SQS standard queue
with a dead-letter queue (after 3 receives). The message carries only the job
id; the `job` row is the source of truth for status. The queue, the `uploads`
bucket and the worker's IAM role are part of the IaC. Workers reach SQS and S3
through VPC endpoints. A sweeper re-sends jobs left `queued` for more than 5
minutes (the send failed after the row was written). Workers are idempotent per
job id, so redelivery is safe. Messages in the dead-letter queue mark their job
`failed` with problem `internal`. See
[aws-sqs-pricing-and-gotchas.md](notes/aws-sqs-pricing-and-gotchas.md) for cost.

For a `forge` revision, step 1 and 2 are skipped. The worker fetches the
commit from the forge, builds the bundle, and records `source_repo`,
`source_commit` and `bundle_sha256`. The forge must accept the platform's
OIDC (data model, review decision 8). How the worker authenticates to a
private repository is left to the forge integration _(open, see section 7)_.

### Flow 3. Read resolution

Reads take one of two paths:

- **Public:** the CDN serves files from `public_base`. There is no API call
  per file, no signed URL and no schedule gate.
- **Gated:** `GET /runs/{run}/items/{item_id}` checks access and schedule,
  then redirects (`302`) to a short-lived signed S3 URL.

The client first calls `GET /runs/{run}/items`. Each outline item says which
path to use (`read.via`) and the `href`.

**Run visibility.** A `draft`, `submitted` or `suspended` Run is `404` to
everyone except holders of `run.write`, `run.approve` or `run.takedown` on
it. For everyone else, the Run's teaser (summary, outline, teaser items) is
always visible.

**Decision table for one item of a visible Run.** Rows are tried top to
bottom. The first that matches decides.

| # | Caller | Run access | Item | Result |
|---|--------|------------|------|--------|
| 1 | Any | Any | Not in current `item_ids` | `404` |
| 2 | Holds `run.write` or `run.approve` on the Run | Any | Any, including `hidden` | Gated. No schedule gate |
| 3 | Any | Any | `hidden` | `404` |
| 4 | Any, including anonymous | Any | `teaser` | Public |
| 5 | Active `learner` grant on the Run | Any | `starts_at` passed | Gated |
| 6 | Active `learner` grant on the Run | Any | `starts_at` not passed | `403 not-yet-available` |
| 7 | Any, including anonymous | `open`, audience `all` | Any | Public |
| 8 | Any, including anonymous | `preview`, audience `all` | `preview` | Public |
| 9 | `run_auditor` | `open`, audience `run_auditor` | `starts_at` passed | Gated |
| 10 | `run_auditor` | `preview`, audience `run_auditor` | `preview`, `starts_at` passed | Gated |
| 11 | `run_auditor` | `open` or `preview`, audience `run_auditor` | Readable by row 9 or 10 but not started | `403 not-yet-available` |
| 12 | Anonymous | `open` or `preview`, audience `run_auditor` | Would be readable by row 9 or 10 | `401 sign-in-required` |
| 13 | Any | Any | Anything else | `403 enrolment-required` (`401` if anonymous) |

Notes:

- Row 2 lets authors and moderators check their work before go-live.
- Rows 7 and 8 match the data model: public content has no schedule gate. An
  Org that wants the schedule to hold must use audience `run_auditor` or mode
  `closed`.
- `ends_at` of an item does not stop reading. It will bound attempts and
  progress when quizzes come in _(assumed)_.
- The access mode stays in force after `closed` and `archived`.
- A `learner` grant is active while the Enrolment is `enrolled` or
  `completed`. Withdrawal ends it (flow 4).

**Signed URLs.** `GET /runs/{run}/items/{item_id}` returns `302` with a
signed URL valid for 5 minutes _(assumed)_, or with
`Accept: application/json`, `{"url": ..., "expires_at": ...}`. An item that is
more than one file (a web page with images and scripts) is read file by file
through `GET /runs/{run}/items/{item_id}/files/{path}`, each a `302` to its own
signed URL _(assumed, see section 7)_.

**Public copy.** A worker keeps `public/runs/<run_id>/<rev_no>/` in step with
the access settings:

| Access | Public copy holds |
|--------|-------------------|
| `open`, audience `all` | All items except `hidden` |
| `preview`, audience `all` | `teaser` and `preview` items |
| Anything else | `teaser` items only |

`public_base` is returned only when the public copy holds something. Pointer
and catalogue responses are cached for a short time (60 seconds _(assumed)_).
Files under a `rev_no` are immutable and cached long.

### Flow 4. Enrol and withdraw

**Enrol:** `POST /runs/{run}/enrolments`, no body.

In one transaction the API:

1. Checks the User is active and on-boarding is finished.
2. Checks the Run is visible, and `enrol_opens_at <= now() < enrol_closes_at`.
   The status may be `scheduled`, `enrolling` or `running`: the window
   decides, not the status _(assumed)_. Else `409 enrolment-closed`.
3. Checks `capacity`, if set, against active Enrolments. Else `409 run-full`.
4. Checks there is no active Enrolment. Else `409 already-enrolled`.
5. Creates the Enrolment (`status` `enrolled`, `source` `self`, `joined_rev`
   = `current_rev`), or reactivates a `withdrawn` one, because
   `(user_id, run_id)` is unique _(assumed)_.
6. Creates the `learner` grant at Run scope, `granted_by` the User
   themselves _(assumed)_.
7. Writes AuditEvents `enrolment.create` and `role.grant`.

Returns `201` with the Enrolment.

**Withdraw:** `POST /enrolments/{id}/withdraw`. Owner only. In one
transaction: `status` becomes `withdrawn`, the `learner` grant gets
`valid_to = now()`, AuditEvents are written. Progress and attempts stay. The
User keeps reading what `run_auditor` allows.

**Removal** by a moderator is ending the `learner` grant through
`POST /role-grants/{id}/end`. The API then sets the Enrolment to `removed` in
the same transaction _(assumed)_.

### Flow 5. Takedown

**Suspend:** `POST /runs/{run}/suspend` with `{"reason": "..."}` and
`If-Match`. Needs `run.takedown` (Org admin or platform admin).

1. In one transaction: `status` becomes `suspended`, the previous status is
   kept (`meta.suspended_from`), and an AuditEvent `run.suspend`
   records the reason.
2. From that moment the API returns `404` for the Run to everyone without
   `run.write`, `run.approve` or `run.takedown`. No new enrolments, attempts,
   progress or posts.
3. A Job deletes the public copy and purges the CDN cache for
   `public/runs/<run_id>/` (by prefix, or by URL list if the provider plan
   lacks prefix purge). The response is `200` with the Run and the Job id.
   Until the purge finishes, the CDN may still serve cached files. That
   latency is noted in [future.md](future.md).

**Restore:** `POST /runs/{run}/restore` with `{"reason": "..."}`. Needs
`run.restore`. The status returns to the kept one, the public copy is
rebuilt if the access settings call for it, and an AuditEvent is written.

## 5. Endpoints

Permission names follow the Role table in the data model. "Owner" means the
User the resource belongs to. All paths are under `/api/v1`.

### 5.1 Identity and consent

| Call | Purpose | Permission |
|------|---------|------------|
| `GET /users/me` | Profile, grants, on-boarding state, notices to show | Signed in |
| `POST /users/me/onboarding` | Finish (or redo, inside the window) on-boarding. Flow 1 | Signed in |
| `PATCH /users/me` | Edit `meta`. `date_of_birth`, `apaar_abc_id` only inside the window | Signed in, `If-Match` |
| `GET /users/me/consents` | Current state per purpose, and the history | Signed in |
| `POST /users/me/consents` | Append a grant or withdrawal | Signed in |
| `POST /users/me/erasure` | Ask for erasure. Sets `erasure_pending`. `202` | Signed in |
| `GET /users/{id}` | Read another User. Audited | `user.read` |
| `POST /users/{id}/suspend`, `/unsuspend` | With a reason. Audited | `user.suspend` |
| `POST /users/{id}/identity-correction` | Change locked fields, with a reason. Audited | `user.correct_identity` |

`POST /users/me/onboarding` body:

```json
{
  "date_of_birth": "2004-05-17",
  "apaar_abc_id": null,
  "consents": [
    {"purpose": "platform_use", "action": "grant",
     "notice_version": "https://github.com/…/blob/<sha>/notices/platform.md",
     "notice_sha256": "…"}
  ]
}
```

The `notice_version` and `notice_sha256` sent must be the ones the server
offered, or `422`. The server sets `recorded_at` and `source` (from the
client the token was issued to) _(assumed)_.

`user.read` is in the Role table, held by `platform_admin`, `privacy_officer`
and `org_admin` (for members of the Org) _(assumed)_.

### 5.2 Roles and grants

| Call | Purpose | Permission |
|------|---------|------------|
| `POST /role-grants` | Create grants. Body below | `role.grant:<role>` at a containing scope |
| `POST /role-grants/search` | Filter by `user`, `role`, `scope`, `active` | `role.read` at the scope |
| `GET /role-grants?user=&role=&scope_type=&scope_id=&active=` | Bot subset of the search | `role.read` at the scope |
| `POST /role-grants/{id}/end` | Set `valid_to`, with a reason. Never deleted | `role.grant:<role>` |
| `GET /roles`, `GET /roles/{name}` | List roles and their permissions | Signed in |
| `PUT /roles/{name}` | Replace the permission list. Audited with old and new | `role.update` (platform), `If-Match` |

```json
{
  "user": "6f1c…",
  "roles": ["author", "course_moderator"],
  "scope": {"type": "course", "id": "intro-signals"},
  "valid_from": null,
  "valid_to": null
}
```

- `scope.id` takes a UUID or the short form of a Course or Run.
- `valid_from` null means now.
- The call is all or nothing: if any role is not grantable by the caller, no
  grant is made (`403`).
- A User can always read their own grants through `GET /users/me`.
- `role.read` is in the Role table, held by `org_admin`, `course_moderator`
  and `platform_admin` at their scopes _(assumed)_.

### 5.3 Orgs and courses

| Call | Purpose | Permission |
|------|---------|------------|
| `GET /orgs/{id}` | Name and kind | Public |
| `PATCH /orgs/{id}` | Edit | `org.update`, `If-Match` |
| `GET /orgs/{id}/courses` | The Org's catalogue | Public |
| `POST /orgs/{id}/courses` | Create a Course. Body `{slug, title, summary, meta}`. Allocates `code` | `course.create` |
| `GET /courses/{course}` | Teaser page: summary and current Runs | Public |
| `PATCH /courses/{course}` | Edit `title`, `summary`, `meta`. `slug` and `code` never change | `course.update`, `If-Match` |
| `GET /courses/{course}/runs?archive=true` | Runs of the Course. Without `archive`, current Runs only | Public, visible Runs only |
| `GET /courses/{course}/runs/{rrr}` | One Run by its code inside the Course. Same object as `GET /runs/{run}` | As for `GET /runs/{run}` |

Creating an Org is a platform admin task, done by seeding for now
_(assumed)_. `course.update` is in the Role table, held by `org_admin`, and by
`author` at Course scope _(assumed)_.

### 5.4 Runs

| Call | Purpose | Permission |
|------|---------|------------|
| `POST /courses/{course}/runs` | Create a `draft` Run. Allocates `code`. Creator gets `author` and `course_moderator` on it | `run.create` |
| `GET /runs/{run}` | The Run | Visible Runs |
| `PATCH /runs/{run}` | `name`, dates, `capacity`, `certificate_rules`, `meta`, `access_mode`, `access_audience` | `run.write`, `If-Match` |
| `POST /runs/{run}/submit` | `draft` to `submitted` | `run.submit` |
| `POST /runs/{run}/approve` | `draft` or `submitted` to `scheduled` | `run.approve` |
| `POST /runs/{run}/reject` | `submitted` to `draft`, with a reason | `run.reject` |
| `POST /runs/{run}/archive` | `closed` to `archived` | `run.write` _(assumed)_ |
| `POST /runs/{run}/suspend`, `/restore` | Kill-switch. Flow 5 | `run.takedown`, `run.restore` |

**Run states.** State actions take `If-Match` and write an AuditEvent.

| From | To | By |
|------|----|----|
| `draft` | `submitted` | `run.submit` |
| `draft`, `submitted` | `scheduled` | `run.approve`. Needs `current_rev` ≥ 1 and all dates set |
| `submitted` | `draft` | `run.reject` |
| `scheduled` | `enrolling` | System, at `enrol_opens_at` |
| `scheduled`, `enrolling` | `running` | System, at `starts_at` |
| `running` | `closed` | System, at `ends_at` (never, if self-paced) |
| `closed` | `archived` | `run.write` |
| Any but `draft` and `suspended` | `suspended` | `run.takedown` |
| `suspended` | The kept status | `run.restore` |

System moves are made by a scheduled job, with a null actor in AuditEvent. A
wrong move returns `409 invalid-transition`.

**`PATCH` rules.**

- `access_audience` must be null when `access_mode` is `closed`, and set
  otherwise (`422`).
- Changing `access_mode` or `access_audience` starts a Job that rebuilds or
  removes the public copy. Narrowing access also purges the CDN. The response
  carries the Job id.
- `certificate_rules` is validated against its JSON schema. Every change is
  audited with old and new values.
- Dates can change at any time. That is Org discipline (data model).

### 5.5 Uploads and revisions

| Call | Purpose | Permission |
|------|---------|------------|
| `POST /runs/{run}/uploads` | Open a multipart upload. Flow 2 | `revision.append` |
| `PUT /uploads/{id}/parts/{n}` | Send part `n` (raw bytes, `Content-Digest`). Idempotent | The upload's creator |
| `GET /uploads/{id}` | Status and the parts received | The upload's creator |
| `POST /uploads/{id}/complete` | Complete the upload | The upload's creator |
| `DELETE /uploads/{id}` | Abort and delete the parts | The upload's creator |
| `POST /runs/{run}/revisions` | Append a revision: `bundle`, `forge` (`202`), or `schedule` (`201`) | `revision.append` |
| `GET /runs/{run}/revisions` | History, newest first. `manifest` left out | `run.write` or `run.approve` |
| `GET /runs/{run}/revisions/{rev_no}?include=manifest` | One revision | `run.write` or `run.approve` |
| `GET /runs/{run}/schedule` | `item_id` to `{starts_at, ends_at}`, current revision | As for the outline |
| `GET /jobs/{id}` | Job status | The Job's creator, or `run.write` on its Run |

`POST /runs/{run}/uploads` returns:

```json
{
  "upload_id": "…",
  "part_size": 8388608,
  "parts_total": 240,
  "expires_at": "2026-12-10T15:15:00+05:30"
}
```

The limits are platform settings, not constants: `upload_max_bytes` (default
2 GiB), `upload_part_size` (default 8 MiB, at least 5 MiB because of S3, and
below the edge's body limit), and `upload_expiry` (default `P1D`, after which
an open upload is aborted). All are _(assumed)_ defaults. The `job` row
records the upload, and a second use is refused. A lifecycle rule aborts
incomplete multipart uploads and deletes objects after 7 days _(assumed)_.
Question banks use the same bucket and endpoints, through
`POST /courses/{course}/question-banks/{name}/uploads`.

**Question banks.** A revision may name a `question_bank_id`. Banks have their
own upload flow, the same three steps:

| Call | Purpose | Permission |
|------|---------|------------|
| `POST /courses/{course}/question-banks/{name}/uploads` | Open a multipart upload. Parts go to `/uploads/{id}/parts/{n}` | `qb.write` |
| `POST /courses/{course}/question-banks/{name}/versions` | Body `{upload_id}`. `202` Job builds version n+1 | `qb.write` |
| `GET /courses/{course}/question-banks`, `…/{name}/versions` | Names, versions, hashes and question ids. Never the questions | `qb.write` or `run.write` in the Course |

Banks belong to a Course. `qb.write` on a bank passes for an `author` of any Run
in that Course, or `author` at Course or Org scope (section 7, item 12).

### 5.6 Reading content

| Call | Purpose | Permission |
|------|---------|------------|
| `GET /runs/{run}/items` | Outline for the caller, with `read` per item. Flow 3 | Visible Run, anonymous allowed |
| `GET /runs/{run}/items/{item_id}` | `302` to a signed URL, or JSON with `Accept` | Flow 3 table |
| `GET /runs/{run}/items/{item_id}/files/{path}` | One file of a multi-file item | Flow 3 table |

### 5.7 Enrolment, progress, certificate

| Call | Purpose | Permission |
|------|---------|------------|
| `POST /runs/{run}/enrolments` | Self-enrol. Flow 4 | Signed in, on-boarded |
| `GET /users/me/enrolments` | The caller's Enrolments | Signed in |
| `GET /enrolments/{id}` | One Enrolment | Owner |
| `POST /enrolments/{id}/withdraw` | Withdraw. Flow 4 | Owner |
| `GET /enrolments/{id}/progress` | All Progress rows | Owner |
| `PUT /enrolments/{id}/progress/{item_id}` | `{state, last_position}` | Owner, with an active `learner` grant |
| `GET /enrolments/{id}/certificate` | `{serial, issued_at, status, download_url}` | Owner |

- `PUT …/progress/{item_id}`: the item must be in the current `item_ids`,
  not `hidden`, and readable by row 5 of the flow 3 table. The insert takes a
  shared lock on the Run row, so it cannot race a revision append. `state`
  moves only forward (`not_started`, `in_progress`, `done`) _(assumed)_.
- Moderators and authors see progress in aggregate only, through a later
  reporting endpoint _(assumed, see section 7)_.
- `download_url` is a short-lived signed URL to the PDF. `404` while there is
  no certificate. Issuing is done by a worker when `certificate_rules` are
  met _(assumed)_.

### 5.8 Forum

Out of scope. The forum is a separate service with its own API, so this API
has no forum endpoints _(decided in review)_. The two services share the User
identity (the same OIDC token) and the Run id. How the forum learns who may
read or post in a Run (for example an enrolment check call) is left to its own
design.

### 5.9 Platform

| Call | Purpose | Permission |
|------|---------|------------|
| `GET /settings`, `GET /settings/{key}` | Read settings | `setting.update` |
| `PUT /settings/{key}` | `{value}`. Validated per key. Audited with old and new | `setting.update`, `If-Match` |
| `POST /audit-events/search` | Filter by `actor`, `action`, `object_type`, `object_id`, `from`, `to` | `audit.read` |
| `GET /audit-events?object_id=&from=&to=` | Bot subset | `audit.read` |
| `GET /healthz` | Liveness. No data, no auth | None |

`log_auditor` at Org or Run scope sees only events whose `org_id` or `run_id`
falls inside the grant's scope. Platform-level events have both null and are
visible only to platform-scope `log_auditor`s. See section 7.

## 6. Out of scope now

- Quiz attempts and grading. Only question banks are in scope.
- Public certificate verification.
- Guardian and HEI verification flows.
- Grievances (forge issues).
- Privacy officer workflows (erasure processing, incident management) beyond
  `POST /users/me/erasure`.
- Webhooks and an event stream. Jobs are polled.
- Reporting and analytics for authors and Orgs.
- The forum, including posts, reports and moderation. A separate service.

See [future.md](future.md).

## 7. For review

Points this draft had to decide or found missing. Items 1 to 5 are decided and
recorded in the data model.

1. **Jobs and uploads.** _Decided._ A `job` table (now in the data model), an
   SQS queue with a dead-letter queue for dispatch, and a dedicated `uploads`
   bucket in the IaC. Superseded in part by item 8: uploads now go through the
   API, so there is a small `upload` table.
2. **AuditEvent scope columns.** _Decided._ AuditEvent gets nullable `org_id` and `run_id`, set at write time, so scoped `log_auditor` grants can filter.
3. **Missing permissions.** _Decided._ `user.read`, `role.read`, `course.update` and `role.grant:<role>` per role are now in the Role table.
4. **New setting.** _Decided._ `onboarding_window` is an ISO 8601 duration, default `P7D`, and a platform setting in the data model. It applies to Users who first log in after a change.
5. **`meta.suspended_from`** keeps the status to restore. _Decided._ It stays in
   the Run's `meta`, not a column.
6. **Run short form** `ccc-rrr` in paths (`/runs/a3f-0b2`). _Decided._ Allowed
   alongside the outline's `code` inside a Course
   (`/courses/<slug>/runs/<rrr>`), which stays for human-readable public
   URLs (SEO).
7. **`401`/`403` on items** of a visible Run, instead of `404`, because the
   outline already shows them. _Decided._ `404` stays for a Run the caller
   cannot see at all.
8. **Multi-file items and uploads.** _Decided._ Gated multi-file items keep one
   signed URL per file through `…/files/{path}`. Uploads go through the API in
   parts split by the client, and S3 is read-only for clients. Part size, the
   size cap and the upload expiry are platform settings. This adds an `upload`
   table (item 1 had none).
9. **Schedule-only revisions** are synchronous. Bundle and forge revisions are
   jobs. _Decided._
10. **Rollback.** There is no "make revision n current again". A hot-fix is a
    new revision. Add a rollback later if needed; it would go through the same
    integrity check. _Decided._ No rollback for now.
11. **Enrolment window** decides, not the status: enrolment works in
    `scheduled`, `enrolling` or `running`, while the window is open. _Decided._
12. **Question bank write access.** _Decided._ Course-scoped. An `author` of any
    Run in the Course may write that Course's banks. Banks belong to a Course
    (`question_bank.course_id`), not an Org, and their endpoints are under
    `/courses/{course}/question-banks`. The rule is a condition on the check,
    not a derived grant _(assumed)_.
13. **Forum read** by `run_auditor`s on `open` Runs. _Decided._ Out of scope: the
    forum is a separate service.
14. **Minors.** _Decided._ Minor management is future work (guardian model in
    [future.md](future.md)). Until then a minor finishes on-boarding but
    cannot enrol.
15. **Forge access** by the worker to private repositories: a deploy key, a
    forge app, or the author's token.
