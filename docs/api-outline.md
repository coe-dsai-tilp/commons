# API outline

**Outline for review, not a spec.** It lists the conventions and the
resources, so we can agree on the shape before writing `api.md` (probably as an
OpenAPI file). Built on [data-model.md](data-model.md) and
[architecture.md](architecture.md). Items marked _(assumed)_ need confirmation.

## 1. Conventions

| Topic | Proposal |
|-------|----------|
| Base | `https://<host>/api/v1`, JSON, HTTPS only. Behind the edge. Real client IP from the configured header (decision 8) |
| Auth | OIDC (decision 3). Browsers: authorization code with PKCE. The API validates the access token. Anonymous calls are allowed only for public reads |
| Authorisation | One check per call: permission on a resource, using the scope hierarchy (platform, Org, Course, Run). Not role names |
| Hidden resources | A resource the caller may not even see returns `404`, not `403` _(assumed)_ |
| Time | ISO 8601 with the IST offset, for example `2027-01-10T09:00:00+05:30`. Input without an offset is rejected. Output is always `+05:30` |
| Ids | Entities by UUID. Courses by `slug`, Runs by `code` inside a Course, items by `ccc-rrr-ii`. Both forms work for a Run _(assumed)_ |
| Errors | RFC 9457 `application/problem+json`, with a stable `type` code and the `request_id` |
| Pagination | Cursor based: `?limit=&cursor=` |
| Concurrency | `ETag` and `If-Match` on mutable resources. Revisions are append-only, so no conflict there |
| Retries | `Idempotency-Key` header on every `POST` that creates something |
| Search | HTTP `QUERY` with a body for searches, with `POST …/search` as the fallback, if the edge or proxy does not pass `QUERY` _(to verify)_ |
| Audit | Every write creates an AuditEvent carrying the `request_id` |
| Rate limits | At the edge. The API returns `429` with `Retry-After` if it ever has to |
| Versioning | `/v1` in the path. Additive changes only inside a version |

## 2. Resources

Permission names are indicative and follow the Role table.

### Identity and consent

| Call | Purpose | Permission |
|------|---------|------------|
| `GET /users/me` | Profile, roles, and open on-boarding window | signed in |
| `POST /users/me/onboarding` | Finish on-boarding: sets `legal_name` from OIDC, checks the email pattern, locks identity at window end | signed in |
| `PATCH /users/me` | Edit `meta`. Identity fields only inside the window | signed in |
| `GET /users/me/consents`, `POST /users/me/consents` | List, or append a grant or withdrawal (append-only) | signed in |
| `POST /users/me/erasure` | Ask for erasure | signed in |
| `GET /users/{id}` | Read another User | `user.read` |
| `POST /users/{id}/suspend`, `POST /users/{id}/identity-correction` | Admin actions, audited, with a reason | `user.suspend`, `user.correct_identity` |

### Roles and grants

| Call | Purpose | Permission |
|------|---------|------------|
| `POST /role-grants` | Body `{"user": USER_ID, "roles": [ROLE_1, ...], "scope": {"type": ..., "id": ...}}` | `role.grant` at the scope |
| `QUERY /role-grants` | Same body shape as a filter | `role.read` |
| `POST /role-grants/{id}/end` | Sets `valid_to`. Grants are never deleted | `role.grant` |
| `GET /roles`, `PUT /roles/{name}` | List roles. Change a role's permissions, audited | `role.update` (platform) |

### Orgs, courses and runs

| Call | Purpose | Permission |
|------|---------|------------|
| `POST /orgs/{id}/courses` | Create a Course (allocates `code`) | `course.create` |
| `GET /courses/{slug}` | Teaser page: summary, outline, current Runs | public |
| `GET /courses/{slug}/runs?archive=true` | All Runs of the Course. Current Runs are those in `scheduled`, `enrolling`, `running` | public for visible Runs |
| `POST /courses/{slug}/runs` | Create a Run (allocates `code`), creator gets `author` and `course_moderator` | `run.create` |
| `GET /runs/{id}` | Run, with `current_rev` and access | by access mode |
| `PATCH /runs/{id}` | Name, dates, `certificate_rules`, `meta`, access mode and audience | `run.write` |
| `POST /runs/{id}/submit`, `/approve`, `/reject` | Go-live workflow | `run.submit`, `run.approve`, `run.reject` |
| `POST /runs/{id}/suspend`, `/restore` | Kill-switch. Needs a reason. Triggers removal of the public copy and a CDN purge | `run.takedown`, `run.restore` |

### Content upload and revisions

The upload is a three-step flow, because the worker, not the API server,
unpacks the bundle.

1. `POST /runs/{id}/uploads` returns a signed URL into the quarantine prefix.
2. The client `PUT`s the ZIP to S3 directly.
3. `POST /runs/{id}/revisions` with `{"upload_id": ..., "note": ...}`, or
   `{"source_repo": ..., "source_commit": ...}` for a forge build, or a
   schedule-only patch. It returns `202` with a status resource.

| Call | Purpose | Permission |
|------|---------|------------|
| `GET /runs/{id}/revisions`, `GET /runs/{id}/revisions/{n}` | History. Status of one: `processing`, `ready`, `failed` with an error report | `run.write` |
| `409` on revision | The integrity check refused it, because it drops an item id already used. The problem body lists the item ids | |
| `GET /runs/{id}/schedule` | Item id to `{starts_at, ends_at}`, current revision | by access mode |

### Reading content

Two paths, as in the architecture:

- **Public:** `open` or `preview` Runs with audience `all`, and every Run's
  teasers. The API only returns the CDN base URL (`public_base`). The CDN serves
  the files. No API call per file.
- **Gated:** `GET /runs/{id}/items/{item_id}` checks access and the schedule,
  then returns a short-lived signed URL (`302`, or JSON).

| Call | Purpose | Permission |
|------|---------|------------|
| `GET /runs/{id}/items` | Outline for the caller: items they may read now | by access mode |
| `GET /runs/{id}/items/{item_id}` | Signed URL | `content.read`, `preview.read` or learner |

### Enrolment, progress, certificate

| Call | Purpose | Permission |
|------|---------|------------|
| `POST /runs/{id}/enrolments` | Self-enrol inside the window. Creates the `learner` grant | signed in |
| `GET /users/me/enrolments` | The caller's enrolments | signed in |
| `POST /enrolments/{id}/withdraw` | Withdraw. Ends the `learner` grant | owner |
| `PUT /enrolments/{id}/progress/{item_id}` | State and last position | owner, learner |
| `GET /enrolments/{id}/certificate` | The caller's certificate PDF link | owner |

### Forum

| Call | Purpose | Permission |
|------|---------|------------|
| `GET /runs/{id}/posts`, `POST /runs/{id}/posts` | Read, write | `content.read`, `post.create` |
| `POST /posts/{id}/reports` | Report a post | `post.create` |
| `PATCH /reports/{id}` | Action or dismiss, with a resolution | `report.handle` |
| `POST /posts/{id}/moderate` | Hide or remove | `post.moderate` |

### Platform

| Call | Purpose | Permission |
|------|---------|------------|
| `GET /settings/{key}`, `PUT /settings/{key}` | `item_id_format`, `email_pattern`. Audited | `setting.update` |
| `QUERY /audit-events` | Filter by actor, object, time | `audit.read` |
| `GET /healthz` | Liveness, unauthenticated, no data | none |

## 3. Key flows to specify

1. **First login and on-boarding:** OIDC login, create the User, grant
   `run_auditor` at platform scope, present the notice, record consent, close
   the window.
2. **Revision upload:** the three steps above, including the worker's
   validation report and the integrity refusal.
3. **Read resolution:** public path for anonymous visitors, gated path for
   everyone else. One decision table: access mode, audience, grant, schedule.
4. **Enrol and withdraw:** the `learner` grant created and ended with the
   Enrolment.
5. **Takedown:** `suspend`, removal of the public copy, CDN purge, audit.

## 4. Out of scope now

Quiz attempts and grading, public certificate verification, guardian and HEI
verification flows, and grievances (forge issues). Webhooks and events are
future. See [future.md](future.md).

## 5. For review

- **HTTP `QUERY`:** confirm the edge and proxy pass it, or use `POST …/search`
  everywhere.
- **Session or bearer token** for the first-party web app. Cookies need CSRF
  handling. Bearer tokens in a browser need care with storage.
- **Addressing:** UUID, or `slug` and `code`, in URLs, or both.
- **Spec format:** write `api.md` by hand, or an OpenAPI file with a short
  readable summary.
- **`404` versus `403`** for resources the caller cannot see.
