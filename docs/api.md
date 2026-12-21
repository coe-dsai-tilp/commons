# API

**Informal draft, 2026-12-09. Not yet the spec.** It fills in
[api-outline.md](api-outline.md), which was reviewed on 2026-12-09. Once this
draft is agreed, it becomes an OpenAPI file. Built on
[data-model.md](data-model.md) and [architecture.md](architecture.md). Items
marked _(assumed)_ are my assumptions and need confirmation. The points to
review are collected in section 7.

**Still open (2026-12-16):** [legal check](../HANDOVER.md) that telling a
guardian suffices; guardian [message timing](#flow-4-enrol-and-withdraw); note
[audience, creation and oversight](data-model.md#role); whether
[discussion posts](forum/data-model.md) share the edit window.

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
  errors (`application/problem+json`), `PATCH` bodies
  (`application/merge-patch+json`), upload parts
  (`application/octet-stream`) and the content files themselves.
- A body the server cannot parse gets `400 malformed-request`. A body in a
  media type the endpoint does not take gets `415 unsupported-media-type`.
- Field names are `snake_case`, as in the data model.
- `null` means "no value". An absent field in a `PATCH` means "unchanged".
- The real client IP is read from the configured header (decision 8) and
  written to AuditEvent. Clients cannot set it.

### Time

- Every timestamp is ISO 8601 with an explicit offset, for example
  `2027-01-10T09:00:00+05:30`.
- **Input without an offset is rejected** with `422 validation`. Input with
  another explicit offset, including `Z`, names one instant, so it is accepted
  and converted.
- **Output is always `+05:30`** (universal IST rule, see
  [conduct.md](conduct.md)). Never `Z`.
- Dates without a time (`date_of_birth`) are `YYYY-MM-DD`.
- Durations, where needed, are ISO 8601 (`PT15M`).

### Ids and addressing

| Thing | Path form | Accepted values |
|-------|-----------|-----------------|
| User, Org, Enrolment, Grant, Upload, Job, Notice | `{id}` | UUID |
| Course | `{course}` | UUID or `slug` only. The 3-hex Course `code` is not accepted |
| Run | `{run}` | UUID, or `ccc-rrr` (Course code and Run code, for example `a3f-0b2`). Also reachable as `/courses/{course}/runs/{rrr}` |
| Item | `{item_id}` | `ccc-rrr-ii`, for example `a3f-0b2-7c`. Must belong to the Run in the path, or `404` |
| Revision | `{rev_no}` | Integer, 1, 2, 3 ... |
| Question bank version | `{version_no}` | Integer. One bank per Course, under `/courses/{course}/question-bank` |
| Role | `{name}` | Role name, for example `author` |
| Setting | `{key}` | Setting key, for example `email_pattern` |

Both forms of a Course or Run address the same resource. Responses always
carry the UUID and the short form, so clients can store either. There is no
redirect between the forms. A Run is also addressed by its `code` inside its
Course (`GET /courses/{course}/runs/{rrr}`, which accepts the Course `slug`).
The readable form is for public pages and search engines; the short form is
for API clients.

**Short forms.** The short form of a Course is its `slug`. The short form of a
Run is `ccc-rrr`.

**Patterns.**

- Course `slug`: lowercase letters, digits and hyphens, starting with a
  letter, 3 to 40 characters _(assumed)_. The pattern is
  `^[a-z][a-z0-9]*(-[a-z0-9]+)*$`. A slug that breaks the rule, or that is on
  the reserved list, gets `422 validation`. The reserved list is the
  `reserved_slugs` platform setting, which can only add to a fixed minimum
  list (`search`, `new`, `me`, `admin`, `api`, `runs`, `items`, `settings`,
  `courses`, `orgs`). Changing the setting does not rename existing Courses.
- Question tags are `key:value` strings,
  `^[a-z0-9_-]+:[a-z0-9_.-]+$` _(assumed)_.
- Course `code` and Run `code`: 3 lowercase hex digits.
- Item ids follow the `item_id_format` platform setting. The default is
  `^[0-9a-f]{3}-[0-9a-f]{3}-[0-9a-f]{2}$`. The OpenAPI file states the
  default pattern; a change of the setting changes the pattern.
- UUIDs are lowercase, in the 8-4-4-4-12 form.

**References.** A `*_id` foreign key of the data model appears in a response
as an embedded reference object, named without `_id`:

| Reference | Shape |
|-----------|-------|
| `user` (and `actor`, `by`, `created_by`, `approved_by`) | `{"id": "…"}` |
| `granted_by` | `{"id": "…"}`, or `null` for a system grant |
| `org` | `{"id": "…", "name": "…"}` |
| `course` | `{"id": "…", "short": "intro-signals", "code": "a3f", "title": "…"}` |
| `run` | `{"id": "…", "short": "a3f-0b2", "name": "…"}` |
| `scope` | `{"type": "run", "id": "…", "short": "a3f-0b2"}`. For platform scope `id` and `short` are `null`. For an Org, `short` is `null` |
| `job` | `{"id": "…", "href": "/api/v1/jobs/…"}` |

A role is referenced by its `name`, as a plain string. `item_id` is the item's
own identifier, not a foreign key, so it keeps its name. In request bodies a
reference is a scalar (a UUID or a short form). Its field name is kept from
the earlier decisions: `user` in role-grant bodies, `upload_id` and
`question_bank_id` in revision and bank bodies.

A user reference carries only `{id}`, never a name, because names are personal
data _(decided in review)_. Names of Users come from
`POST /users/lookup` (section 5.1). `course.title` and `run.name` are not
personal data _(decided 2026-12-11)_.

### Errors

Errors use RFC 9457 problem details:

```json
{
  "type": "https://commons.example/problems/item-ids-in-use",
  "title": "Revision drops item ids that are in use",
  "status": 409,
  "detail": "3 item ids are referenced by attempts or progress.",
  "instance": "/api/v1/runs/a3f-0b2/revisions",
  "request_id": "01JF7X2Q9N3V8R6T4K5M0P1C2D",
  "item_ids": ["a3f-0b2-04", "a3f-0b2-05", "a3f-0b2-11"]
}
```

`item-ids-in-use` arrives only as the `problem` of a failed Job, never as a
direct response.

`type` is stable. Clients branch on it, never on `title` or `detail`. Every
`type` is the fixed base `https://commons.example/problems/` plus the suffix
in the table below _(assumed placeholder: the real base is fixed before
release, and never depends on `<host>`)_. Extra members (like `item_ids`
above, or `errors` for validation) depend on the type. Every problem carries
the `request_id`.

| `type` (suffix) | Status | When |
|-----------------|--------|------|
| `malformed-request` | 400 | The body is not valid JSON, or a header is malformed |
| `validation` | 422 | Body or query fails validation. `errors` lists `{pointer, message}` |
| `unauthenticated` | 401 | No token, or the token is invalid or expired |
| `forbidden` | 403 | Signed in, the resource is visible, but the permission is missing |
| `not-found` | 404 | The resource does not exist, **or the caller may not see it** (decided) |
| `user-erased` | 410 | The User was erased. Returned to the erased User's own calls and to any `org_admin` who addresses them. Everyone else gets `404` |
| `unsupported-media-type` | 415 | The request `Content-Type` is not one the endpoint takes |
| `onboarding-required` | 403 | On-boarding is not finished, and the call needs it |
| `email-not-allowed` | 403 | The OIDC email does not match `email_pattern`, or is not verified |
| `user-suspended` | 403 | The caller's User is suspended |
| `identity-locked` | 409 | An identity field was changed after the lock |
| `invalid-transition` | 409 | The resource is not in a state that allows this action. For Runs, `approve` with unmet preconditions also gives `missing`, the list of what is not met, for example `["current_rev", "starts_at"]` |
| `item-ids-in-use` | 409 | A revision would drop item ids already used. Lists `item_ids` |
| `enrolment-closed` | 409 | Outside the enrolment window |
| `run-full` | 409 | The Run has reached `capacity` |
| `already-enrolled` | 409 | An active Enrolment exists |
| `enrolment-required` | 403 | The item needs `content.read_enrolled` (an enrolment) |
| `sign-in-required` | 401 | The item is readable once signed in (for example audience `run_auditor`) |
| `not-yet-available` | 403 | The item's `starts_at` has not passed. Carries `available_from` |
| `upload-too-large` | 413 | The declared `size_bytes` exceeds `upload_max_bytes`, or a part body exceeds `part_size` |
| `digest-mismatch` | 422 | A part's bytes do not match its `Content-Digest` |
| `upload-closed` | 409 | The upload is `expired` or `aborted` |
| `upload-incomplete` | 409 | `complete` was called with parts missing (lists `missing_parts`), or a revision names an upload that is still `open` |
| `upload-unusable` | 409 | The upload is already used by a Job, belongs to another Run or Course, or is a bank upload named in a revision (or the reverse) |
| `precondition-required` | 428 | `If-Match` is missing on a call that needs it |
| `precondition-failed` | 412 | `If-Match` does not match the current `ETag` |
| `idempotency-key-reuse` | 422 | The same `Idempotency-Key` came with a different body |
| `idempotency-in-progress` | 409 | A request with the same `Idempotency-Key` is still being processed |
| `reauthentication-required` | 401 | The token's `auth_time` is older than the call allows. Carries `WWW-Authenticate: Bearer error="insufficient_user_authentication", max_age=300` (RFC 9470) |
| `rate-limited` | 429 | Carries `Retry-After` |
| `internal` | 500 | Unexpected. Only the `request_id` is useful |

**`404` versus `403`.** `404` hides resources the caller may not know exist:
a `draft` Run, or someone else's Enrolment. Items of a visible Run are known
from the public outline, so a refusal to read one of them is a `401` or `403`
that says what would help (sign in, enrol, wait) (decided, section 7 item 7).

Every `401` carries `WWW-Authenticate: Bearer` (with `error="invalid_token"`
when a token was sent and refused).

### Pagination

Lists are cursor based:

```
GET /api/v1/courses/intro-signals/runs?limit=20&cursor=eyJrIjoiLi4uIn0
```

```json
{"items": [ ... ], "next_cursor": "eyJrIjoiLi4uIn0"}
```

- **Every collection `GET` is paged**, and so is every search, except three
  bounded lists that return everything in one `{"items": [...]}` with no
  cursor: `GET /runs/{run}/items` (at most the items of one Run),
  `GET /roles` and `GET /settings`. Content search (`POST /content/search`,
  section 5.6) returns its best matches in one `{"items": [...]}` too, at most
  100 _(assumed)_, because results ranked by meaning have no stable cursor.
  `GET /runs/{run}/schedule` is one object,
  not a list. The progress list is paged like the rest _(decided in review)_.
- `limit` defaults to 20 _(assumed)_. Its maximum is the platform setting
  `page_size_max` (default 100 _(assumed)_). The setting can only lower a hard
  ceiling of 100 that is fixed in code, never raise it. A `limit` above the
  maximum gets `422 validation`, and the problem body carries the current
  maximum.
- `next_cursor` is `null` on the last page. Cursors are opaque, signed, and
  expire after 24 hours _(assumed)_. A cursor is bound to its filter and sort;
  using it with others gets `422 validation`. For lists that are not public, a
  cursor is also bound to the caller, and another caller's cursor gets
  `422 validation`.
- **Depth caps.** One query returns at most `anonymous_result_cap` rows over
  all its pages for an anonymous caller (default 500 _(assumed)_), and
  `signed_in_result_cap` for a signed-in caller (default 5000 _(assumed)_).
  The last page then has `next_cursor: null` and `"truncated": true`. A caller
  narrows with filters instead.
- **No totals.** The API gives no count of matching rows. Counting costs a
  full scan, and it would help a scraper size its job _(decided in review)_.
- **`query.unbounded`.** A caller who holds this permission is exempt from
  the page maximum and both depth caps. It is meant for admins, org admins and
  people an Org authorises. It does not lift the edge rate limits or the
  `429`. See "Unbounded queries" below.
- **Continuous lists.** Paging is designed for continuous lists, such as
  infinite scroll. A classic numbered-page interface can still be built on it,
  but its "X of N" range indicator is unavailable, because there is no total.
  The UI shows "more" and "end of list" instead.
- Lists are sorted by `-created_at` unless the endpoint says otherwise.

#### Unbounded queries

- A call uses the exemption only when it asks for it: a `limit` above the page
  maximum, or `limit=all`. Without that, a holder of `query.unbounded` gets
  the normal default page.
- The permission is scoped (platform, Org or Run) and never widens what the
  caller may see. It only lifts how much comes back per call.
- No default role holds it. It sits in the role `unbounded_reader`, which an
  Org grants under `role.grant:<role>` _(assumed)_.
- Even then, one page holds at most 10,000 rows _(assumed)_.
- The call needs `auth_time` within the platform setting `unbounded_max_age`
  (default 3600 s _(assumed)_). Otherwise it gets `401 reauthentication-required`
  with `max_age` set to that value.
- Every such call writes an AuditEvent `query.unbounded`, with the endpoint
  and the filter.

### Search

- The UI uses `POST …/search` with a JSON body:

  ```json
  {
    "filter": {
      "org": "5b0e…",
      "run_status": {"in": ["enrolling", "running"]},
      "starts_at": {"gte": "2027-01-01T00:00:00+05:30", "lt": "2027-04-01T00:00:00+05:30"},
      "q": "signals"
    },
    "sort": ["-starts_at", "title"],
    "limit": 20,
    "cursor": null
  }
  ```

  It returns the same list shape as above. Search is read-only and needs no
  `Idempotency-Key`.
- **Filter grammar.** `filter` is an object of conditions, all of which must
  hold (AND):
  - `"field": value` is equality.
  - `"field": {"in": [v1, v2]}` matches any of the values.
  - `"field": {"gte": a, "lte": b, "gt": c, "lt": d}` is a range, for dates
    and numbers. Any subset of the four may be given.
  - `"q": "text"` is a case-insensitive text match on the endpoint's text
    fields.
  - Only the fields each endpoint names are allowed. An unknown field, or an
    operator a field does not take, gets `422 validation`.
- **Sort.** `sort` is a list of the endpoint's sortable fields. A leading `-`
  means descending. Ties are broken by `id`.
- A limited subset of the filters is also accepted as `GET` query parameters,
  for bots and `curl`. Each endpoint lists its subset.
- HTTP `QUERY` passes through Cloudflare and nginx, but is not used now.

| Search | Filter fields | Sortable fields (default first) |
|--------|---------------|---------------------------------|
| `POST /courses/search` | `org` (equality, `in`), `q` (title and summary), `run_status` (equality, `in`), `starts_at`, `ends_at`, `enrol_opens_at`, `enrol_closes_at` (ranges) | `title`, `created_at`, `starts_at` |
| `POST /role-grants/search` | `user`, `role` (equality, `in`), `scope_type`, `scope_id`, `active` (equality), `valid_from`, `valid_to` (ranges) | `-valid_from`, `created_at` |
| `POST /audit-events/search` | `actor`, `action` (equality, `in`), `object_type`, `object_id`, `org`, `run` (equality), `occurred_at` (range) | `-occurred_at` |

### Concurrency

- These resources are mutable and return a strong `ETag`: User (the caller's
  own profile), Org, Course, Run, Role, Setting.
- `PATCH` and `PUT` on them need `If-Match`. A missing `If-Match` gets
  `428 precondition-required`; a stale one gets `412 precondition-failed`.
- State actions (`submit`, `approve`, `reject`, `archive`, `suspend`,
  `restore`, `complete`, `withdraw`, `end`) are `POST`s. They take no
  `If-Match`; the server checks the state itself and answers
  `409 invalid-transition` (or the endpoint's own problem) when the state is
  wrong.
- `PATCH` bodies are JSON Merge Patch (RFC 7396), media type
  `application/merge-patch+json`.
- Revisions, consents and audit events are append-only, so they have no `ETag`
  and never conflict. Grants are never deleted; ending one sets `valid_to`.

### Retries

- `Idempotency-Key` (a client-made UUID) is optional, and honoured on every
  `POST` that creates a resource or starts a Job, and on every `POST` action.
  That includes revisions, uploads, enrolments, role grants, Runs, Courses,
  question bank versions, consents, on-boarding and erasure _(assumed)_.
  Without a key, a retried create may create twice.
- Keys are scoped to the caller _(assumed)_. The server keeps the key and the
  response for 24 hours _(assumed)_. A retry with the same key and body gets
  the stored response. The same key with a different body gets
  `422 idempotency-key-reuse`. A retry while the first request is still
  running gets `409 idempotency-in-progress`.
- Other calls (`GET`, `PUT`, `PATCH` with `If-Match`, `DELETE`, search) are
  safe to retry as they are.

### Audit and request ids

- Every response carries `X-Request-Id`. A value sent by the client or the
  edge is kept if it is 8 to 64 characters of `[A-Za-z0-9_-]`; otherwise the
  server replaces it with its own. So edge, proxy and API logs line up.
- Every write creates an AuditEvent with the actor, the object, the real client
  IP and the `request_id`, except upload part `PUT`s and marking a notice read
  _(assumed)_. The `action` names are the enum in section 3. Reads are not
  audited, except reads of personal data by someone other than its owner
  (`GET /users/{id}`, audit search) _(assumed)_.

### Rate limits and versioning

- Rate limits are applied at the edge. If the API has to limit, it returns
  `429 rate-limited` with `Retry-After`. There are no `RateLimit-*` headers.
- `/v1` is in the path. Inside a version, changes are additive only: new
  endpoints, new optional fields, new problem types, new enum values. Clients
  ignore unknown fields and treat unknown enum values as "other".

### Status codes

| Code | Use |
|------|-----|
| 200 | Read, update, or action with a body. **One case carries a Job:** an action that changes a resource and also starts a Job (`suspend`, `restore`, a `PATCH /runs/{run}` that changes `access_mode` or `access_audience`) returns the resource with an extra `job` member `{id, href}`. This is the only place a Job appears on a `200` |
| 201 | Created. `Location` points to the new resource, except where the endpoint says otherwise |
| 202 | Accepted for a worker. The body is a Job (see section 3). `Location` points to the Job, and `Retry-After` (seconds) says when to poll |
| 204 | Done, no body |
| 302 | Gated content: redirect to the content host (flow 3) |
| 410 | The User was erased: `user-erased` |
| 413 | Payload too large: `upload-too-large` |
| 4xx, 5xx | Problem details, as above |

## 2. Authentication and authorisation

### Tokens

- Identity is OIDC (decision 3). Browsers and apps use the authorization code
  flow with PKCE against the OIDC provider, then call the API with
  `Authorization: Bearer <access token>`.
- The access token is a JWT. Its claims include `sub`, `email`,
  `email_verified` and `name` _(assumed: the provider is configured to put
  them in the access token)_. The expected issuer (`iss`) and audience
  (`aud`) come from deployment configuration, not constants in code
  _(assumed: configuration, not an API-editable setting)_.
- **One issuer.** Users may sign in with GitHub, Google,
  Microsoft, Amazon or Meta (academic federations included). These do not all
  behave as OIDC providers: GitHub, Amazon and Meta have no standard ID token,
  and `auth_time` and `max_age` support differs. So the API trusts **one
  issuer**, an identity broker that federates the upstream providers and
  guarantees standard OIDC claims, `auth_time` and `max_age` _(assumed; the
  broker product is not chosen)_.
- **Broker choice** _(decided in review, subject to the Open point)_. The design
  assumes self-hosted Keycloak: one node for a pilot, two at go-live, the realm
  kept as code, and about Rs 5,000 to 10,000 a month at go-live
  _(estimate, unverified)_. Forgejo is for authors (the source of runs) and
  signs in through the broker. It is not the issuer: it is not built as an identity provider and
  probably lacks `max_age` and `auth_time`. A hosted service such as Auth0
  (free tier of about 25,000 monthly active users) is acceptable for a pilot
  only. **Open:** data residency. Auth0 has no India region to our knowledge,
  and the platform keeps personal data in ap-south-1, so a hosted issuer
  outside India needs a compliance decision before real learner data arrives.
  Swapping the broker is configuration only (`iss`, `aud`), as long as it gives
  the standard claims, `auth_time` and `max_age`.
- No session cookie on the API, so no CSRF handling. Tokens are held in memory
  by the client, not in `localStorage` _(assumed)_. The one cookie in the system
  is the content-host cookie for gated items (flow 3). It is read-only,
  path-scoped, and never accepted by the API.
- On **every** call the API:
  1. Verifies the token: signature against the provider's keys (cached),
     `iss`, `aud`, `exp`, `nbf`.
  2. Looks up the User by `sub` (`oidc_subject`).
  3. Refuses a `suspended` or `erasure_pending` User with
     `403 user-suspended`, except on their privacy calls _(decided in
     review)_: `GET /users/me`, their notices and marking them read, their
     consents (list and add), the erasure request, and `GET /jobs/{id}` for
     their erasure Job. A `suspended` User may also file and follow their own
     grievances in the forum _(decided 2026-12-17)_. An `erased`
     User gets `410 user-erased` on every call, including their own
     `GET /users/me`. Users are never deleted from the database, for security:
     a later audit may show malicious behaviour. A copy of the personal data is
     kept in an archive (data model, `pii_archive`). Erasure scrubs the personal
     fields, and the row stays, with its `oidc_subject`. So the token still
     resolves to it, and a new sign-in does not make a new User _(decided in
     review)_.
  4. An erased User addressed by someone else is `404 not-found`, except when
     the caller holds `org_admin`: then it is `410 user-erased` _(decided in
     review)_.
- The API stores no tokens. Logout is done at the provider. Access tokens are
  short-lived (minutes) _(assumed)_.
- **Anonymous calls** (no `Authorization` header) are allowed only on public
  reads: the catalogue (`GET /courses`, `POST /courses/search`, `GET /orgs`,
  `GET /orgs/{id}`, `GET /orgs/{id}/courses`), Course and Run pages
  (`GET /courses/{course}`, `GET /courses/{course}/runs`,
  `GET /courses/{course}/runs/{rrr}`, `GET /runs/{run}`), the outline and
  schedule of a visible Run, public items, `GET /runs/{run}/items/{item_id}/files`,
  and `/healthz`. A
  bad token is never treated as anonymous: it gets `401`.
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
`/users/me…` endpoints, `GET /jobs/{id}` for their own Jobs, and public
reads. Anything else gets `403 onboarding-required` _(assumed)_.

## 3. Common objects

Examples are trimmed. Every object also has `id`, `created_at` and, if
mutable, `updated_at`. AuditEvent has `occurred_at` instead. Roles and
settings are addressed by `name` and `key`.

**User** (`GET /users/me`)

```json
{
  "id": "6f1c…",
  "legal_name": "Asha Rao",
  "display_name": "Amazing Asha",
  "date_of_birth": "2004-05-17",
  "is_minor": false,
  "email": "asha@example.ac.in",
  "apaar_abc_id": null,
  "apaar_locks_at": null,
  "status": "active",
  "onboarding": {
    "finished": true,
    "finished_at": "2026-12-09T10:20:00+05:30",
    "ends_at": "2026-12-16T10:12:00+05:30",
    "identity_locked_at": null,
    "consent_notices": [
      {"purpose": "platform_use", "required": true, "language": "en",
       "notice_version": "https://github.com/…/blob/<sha>/notices/platform.md",
       "notice_sha256": "…"},
      {"purpose": "marketing", "required": false, "language": "en",
       "notice_version": "https://github.com/…/blob/<sha>/notices/marketing.md",
       "notice_sha256": "…"}
    ]
  },
  "grants": [
    {"id": "…", "role": "run_auditor",
     "scope": {"type": "platform", "id": null, "short": null},
     "valid_from": "…", "valid_to": null},
    {"id": "…", "role": "learner",
     "scope": {"type": "run", "id": "…", "short": "a3f-0b2"},
     "valid_from": "…", "valid_to": null}
  ],
  "notices": [
    {"id": "…", "kind": "run", "text": "Run a3f-0b2 is paused.",
     "created_at": "…", "read_at": null}
  ],
  "meta": {}
}
```

- `onboarding.finished` is true once `finished_at` is set.
- `onboarding.consent_notices` is the current privacy notice per consent
  purpose, the text the User must see before consenting. It comes from the
  platform setting `consent_notices` _(assumed)_. There is one entry per purpose
  and `language` (a BCP 47 tag). Each notice is offered in English and at least
  one Indian language _(decided in review; which language is open)_. The client
  picks one, and the Consent row's `notice_version` says which.
- `grants` lists the caller's active grants.
- `notices` lists the caller's unread Notices, newest first, at most 20
  _(assumed)_. All Notices are at `GET /users/me/notices`.
- The response carries an `ETag`, used by `PATCH /users/me`.
- `GET /users/{id}` returns the same object for another User, without
  `notices` and `onboarding.consent_notices`.

**Notice** (one message to one User)

```json
{
  "id": "…",
  "kind": "consent",
  "text": "The privacy notice for marketing changed. Please review it.",
  "created_at": "2027-02-01T10:00:00+05:30",
  "read_at": null
}
```

`kind` is `consent` (a notice changed and needs consent again), `run` (a Run
the User is enrolled in changed, for example it was paused), `account` (the
User's account changed, for example an identity correction or a suspension),
`incident` (a breach notice, scenario 09) or `forum` (an event in the forum service, sent by it through the internal API) _(assumed)_. Notices are stored
in a `notice` table (data model) _(assumed)_. They are made by the system;
there is no API to create one.

**Producers** _(decided 2026-12-16)_:

| Event | `kind` | Recipients |
|-------|--------|------------|
| Run suspend or restore | `run` | Its enrolled learners |
| Run rejected (below) | `run` | Holders of `author` on the Run |
| Change of `consent_notices` | `consent` | Every User |
| User suspend or unsuspend | `account` | That User |
| Identity correction | `account` | That User |
| A failed Job (below) | `incident` | Its starter, or the admins |
| A forum event, through `POST /internal/notices` | `forum` | The User concerned |

A Notice for one User is written by the call that causes it. For many
recipients, the call queues a `notice.fanout` Job and a worker writes the
Notices _(the split by one or many is assumed)_. The caller's response does not
carry this Job _(assumed)_.

**Rejection** _(decided 2026-12-17)_:

1. Each author of the Run gets a Notice with the reason.
2. A Job has the forum create one `staff_note` thread, from the User who
   rejected to the authors ([api-internal.md](api-internal.md) section 5). It
   retries until the forum answers _(assumed)_.
3. The Notice links to the thread (`link`), and the authors' answers are
   replies.

The Notice holds the reason itself, so it can be read when the forum is down
_(assumed)_. Each rejection starts a new thread _(assumed)_.

**Failed Jobs** _(decided 2026-12-17)_. A failed Job rolls back what it did,
and leaves an AuditEvent `job.fail` with a failure trace _(the action name is
assumed)_. There is no retry call and no Job list.

- Where the person who started it can do it again, their Notice says to try
  again. They may also open a note.
- Where they cannot (`run.purge`, `run.rebuild_public` after access was
  narrowed, `repo.create`, `user.erasure`, system Jobs), an admin resolves it
  by hand, following [sop-failed-jobs.md](sop-failed-jobs.md). The Notice goes to the `org_admin`s of the Org, or to the
  `platform_admin`s when there is no Org _(assumed)_.

**Consent purpose.** `purpose` is one of `platform_use` (required to finish
on-boarding) and `marketing` _(assumed)_. New purposes are added as enum
values (additive).

**Consent** (one ledger row)

```json
{
  "id": "…",
  "purpose": "marketing",
  "action": "grant",
  "notice_version": "https://github.com/…/blob/<sha>/notices/marketing.md",
  "notice_sha256": "…",
  "recorded_at": "2026-12-09T10:20:00+05:30",
  "source": "web",
  "given_by": null
}
```

**Consent state** (one per purpose)

```json
{
  "purpose": "marketing",
  "required": false,
  "granted": true,
  "recorded_at": "2026-12-09T10:20:00+05:30",
  "notice_version": "https://github.com/…/blob/<sha>/notices/marketing.md",
  "notice_sha256": "…",
  "current_notice": {"notice_version": "…", "notice_sha256": "…"},
  "needs_consent": false
}
```

`granted` and the notice fields come from the latest row for the purpose
(`granted` false and the fields null if there is none). `current_notice` is the
notice now offered. `needs_consent` is true when the latest grant was for an
older notice.

**Org**

```json
{
  "id": "…",
  "name": "Indian Institute of Example",
  "kind": "hei",
  "external_ref": null
}
```

Returned with an `ETag`. `external_ref` is shown only to holders of
`org.update` _(assumed)_.

**Role grant**

```json
{
  "id": "…",
  "user": {"id": "6f1c…"},
  "role": "author",
  "scope": {"type": "run", "id": "…", "short": "a3f-0b2"},
  "granted_by": {"id": "…"},
  "valid_from": "2026-12-09T11:00:00+05:30",
  "valid_to": null
}
```

`granted_by` is `null` for system grants, such as the platform `run_auditor`
grant made at first login (flow 1). The example above is a grant made by a User.

The create payload follows the data model's shape
`{"user": USER_ID, "roles": [ROLE_1, ...]}` plus `scope`. It creates one grant
per role (section 5.2).

**Role**

```json
{
  "name": "course_moderator",
  "permissions": ["run.approve", "run.reject", "role.grant:author", "role.grant:learner", "role.read"],
  "updated_at": "…"
}
```

Returned with an `ETag`. `name` follows `^[a-z][a-z0-9_]*$` _(assumed)_.

**Setting**

```json
{
  "key": "upload_part_size",
  "value": 8388608,
  "updated_by": {"id": "…"},
  "updated_at": "…"
}
```

Returned with an `ETag`. `value` is any JSON value, validated per key.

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

The Course's short form is its `slug`. Returned with an `ETag`. A Run summary
is the Run without `certificate_rules`, `meta`, `approved_by` and
`approved_at`. It does carry `meta.language`, as the Run does.

**Run**

```json
{
  "id": "…",
  "code": "0b2",
  "short": "a3f-0b2",
  "course": {"id": "…", "short": "intro-signals", "code": "a3f", "title": "Introduction to Signals"},
  "org": {"id": "…", "name": "…"},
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
  "repo_ssh_url": "ssh://git@<forge-host>:2222/<org_id>-a3f/0b2.git",
  "approved_by": {"id": "…"},
  "approved_at": "2026-12-12T16:40:00+05:30"
}
```

`public_base` is set only when the Run has a public copy (see flow 3).
`current_rev` is `null` for a `draft` with no revision yet. Dates may be
`null` while the Run is `draft`. `certificate_rules`, `meta`, `approved_by` and
`approved_at` are shown only to callers with `run.write` or `run.approve`
_(assumed)_. One key is for everyone who can see the Run: `meta.language`, a
BCP 47 tag such as `en-IN` _(assumed)_. Others get `meta` with that key only. `repo_ssh_url` is read-only and shown only to callers with
`run.write` _(assumed)_. It is not stored: it is the platform setting
`repo_ssh_url_base`, then `/<org_id>-<ccc>/<rrr>.git`. The repository exists
once the `repo.create` Job succeeds. Returned with an `ETag`. When an action also started a Job, the
response adds `"job": {"id": "…", "href": "/api/v1/jobs/…"}` (section 1,
status codes).

**Revision** (one entry of `run.revisions`)

```json
{
  "rev_no": 3,
  "at": "2027-01-14T18:05:00+05:30",
  "by": {"id": "…"},
  "note": "Fix typo in week 2 notes; extend quiz 1 deadline",
  "bundle_sha256": "9c1e…",
  "s3_prefix": "runs/…/3/",
  "item_ids": ["a3f-0b2-01", "a3f-0b2-02", "…"],
  "schedule": {"a3f-0b2-01": {"starts_at": "…", "ends_at": "…"}},
  "question_bank": {"id": "…", "version_no": 2},
  "source_repo": "https://github.com/org/intro-signals",
  "source_commit": "4be1…",
  "manifest": {"...": "only with ?include=manifest"}
}
```

`question_bank` is `null` when the revision names none.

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
  "read": {"allowed": true, "via": "public", "href": "https://<cdn-host>/public/runs/…/3/week-2/sampling/index.html", "expires_at": null}
}
```

Items marked `hidden` in the manifest are left out, except for authors and
moderators.

**ReadInfo** (the `read` member)

| Field | Notes |
|-------|-------|
| `allowed` | Boolean. Whether the caller may read the item now |
| `via` | `public`, `gated` or `none` |
| `href` | `public`: the stable CDN URL under `public_base`. `gated` in the outline: the API item URL `/api/v1/runs/{run}/items/{item_id}`. `gated` in an item read: the one-time start URL on the content host (flow 3). `none`: `null` |
| `expires_at` | Set only for a gated item read: when the start URL stops working (about 30 seconds). `null` otherwise |
| `reason` | Only for `none`: the problem type a read would return (`sign-in-required`, `enrolment-required`, `not-yet-available`) |
| `available_from` | Only with reason `not-yet-available` |

**Item read** (`GET /runs/{run}/items/{item_id}` as JSON)

```json
{
  "item_id": "a3f-0b2-07",
  "read": {
    "allowed": true,
    "via": "gated",
    "href": "https://<content-host>/g/start?t=<token>",
    "expires_at": "2027-01-17T10:00:30+05:30"
  }
}
```

**SignedUrl** (a single signed file URL)

```json
{"url": "https://…", "expires_at": "2027-01-17T10:05:00+05:30"}
```

Used by `…/files?path=` as JSON, and by the certificate download.

**Enrolment**

```json
{
  "id": "…",
  "user": {"id": "…"},
  "run": {"id": "…", "short": "a3f-0b2", "name": "Jan 2027 batch"},
  "status": "enrolled",
  "enrolled_at": "2026-12-20T12:00:00+05:30",
  "joined_rev": 2,
  "source": "self",
  "progress_summary": {"done": 14, "in_progress": 2, "total": 40}
}
```

**Progress**

```json
{
  "item_id": "a3f-0b2-07",
  "state": "in_progress",
  "last_position": 312,
  "updated_at": "2027-01-18T20:14:00+05:30"
}
```

**Certificate**

```json
{
  "serial": "C-2027-000123",
  "issued_at": "2027-04-12T10:00:00+05:30",
  "status": "valid",
  "download": {"url": "https://…", "expires_at": "…"}
}
```

**Upload** (`GET /uploads/{id}`, and the `201` of an upload create)

```json
{
  "id": "…",
  "run": {"id": "…", "short": "a3f-0b2", "name": "Jan 2027 batch"},
  "course": null,
  "size_bytes": 2013265920,
  "sha256": "9c1e5f…",
  "part_size": 8388608,
  "parts_total": 240,
  "parts_received": [1, 2, 3, 7],
  "status": "open",
  "expires_at": "2026-12-11T15:15:00+05:30",
  "job": null,
  "created_by": {"id": "…"}
}
```

- `run` is set for a bundle upload, `course` for a question-bank upload. The
  other is `null`.
- `sha256` is lowercase hex (`^[0-9a-f]{64}$`).
- `parts_total` is `size_bytes / part_size`, rounded up. Every part but the
  last must be exactly `part_size` bytes; the last may be shorter.
- `parts_received` is read from S3 (`ListParts`) and is empty once the
  upload is `complete`.
- `status` is `open`, `complete`, `aborted` or `expired`.
- `job` is the Job that used the upload, or `null`. An upload is used once.

**Question bank** (one per Course, from `GET /courses/{course}/question-bank`)

```json
{
  "course": {"id": "…", "short": "intro-signals", "code": "a3f", "title": "Introduction to Signals"},
  "latest": { "...": "Question bank version, without question_ids" }
}
```

**Question bank version**

```json
{
  "id": "…",
  "course": {"id": "…", "short": "intro-signals", "code": "a3f", "title": "Introduction to Signals"},
  "version_no": 2,
  "note": "Add week 3 questions",
  "sha256": "77ab…",
  "question_ids": [
    {"id": "q-001", "tags": ["label:algebra", "type:hard", "level:school-10"]}
  ],
  "created_by": {"id": "…"},
  "created_at": "…"
}
```

The `id` is the `question_bank_id` a revision names. A client gets it from
the result of the `qb.build` Job (`{"question_bank_id": "…", "version_no": 2}`)
or from the version list. `note` is the string given when the version was
created, or `null`. The questions, answer keys and `s3_key` are never
returned.

**Job** (`202` responses, and `GET /jobs/{id}`)

```json
{
  "id": "…",
  "kind": "revision.build",
  "status": "processing",
  "run": {"id": "…", "short": "a3f-0b2", "name": "Jan 2027 batch"},
  "course": null,
  "created_by": {"id": "…"},
  "created_at": "…",
  "started_at": "…",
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
Jobs are polled at their `Location` (webhooks are future, section 6).

`kind` is one of:

| `kind` | Started by | `result` on success |
|--------|------------|---------------------|
| `revision.build` | `POST /runs/{run}/revisions` (`bundle`, `forge`) | `{"rev_no": 4}` |
| `repo.create` | `POST /courses/{course}/runs` (the `201` carries `job`) | none _(assumed)_ |
| `repo.sync_access` | Grant, Run status or User status changes (see Forge) | none _(assumed)_ |
| `notice.fanout` | Run suspend or restore, a change of `consent_notices` | none _(assumed)_ |
| `qb.build` | `POST /courses/{course}/question-bank/versions` | `{"question_bank_id": "…", "version_no": 2}` |
| `run.purge` | `POST /runs/{run}/suspend` | `{"purged": true}` |
| `run.rebuild_public` | `POST /runs/{run}/restore`, any change of access (narrowing or widening), a new revision of a public Run, an item hide or lift | `{"rev_no": 4}` |
| `search.index` | System, when a revision becomes current, or when the embedding model changes _(assumed)_. Indexes one Run revision for content search (pgdb) | `{"search_index_id": "…", "rev_no": 4}` _(assumed)_ |
| `run.status_move` | System, at the Run's dates | `{"from": "scheduled", "to": "enrolling"}` |
| `certificate.issue` | System, when `certificate_rules` are met | `{"serial": "…"}` |
| `user.erasure` | `POST /users/me/erasure` | `{"erased": true}` |
| `system.identity_lock` | System, at `onboarding_ends_at` | `{"user": {"id": "…"}}` |

**AuditEvent**

```json
{
  "id": "…",
  "occurred_at": "2027-01-14T18:05:00+05:30",
  "actor": {"id": "…"},
  "action": "revision.append",
  "object": {"type": "run", "id": "…"},
  "org": {"id": "…", "name": "…"},
  "run": {"id": "…", "short": "a3f-0b2", "name": "Jan 2027 batch"},
  "client_ip": "203.0.113.7",
  "request_id": "01JF7X2Q9N3V8R6T4K5M0P1C2D",
  "detail": {"rev_no": 4}
}
```

The timestamp field is `occurred_at`. `actor` is `null` for system events.
Searches filter on `actor` (a User id).

**Audit `object.type` enum.** Closed. The values are `user`, `consent`,
`role_grant`, `role`, `org`, `course`, `run`, `upload`, `question_bank`,
`enrolment`, `certificate` and `setting`. The object is the thing the action
changes or reads. For example, `revision.append` has the Run, with `rev_no` in
`detail`, and `qb.append` has the question bank. `audit.search` and
`query.unbounded` have `object: null` (as has the `user.read` of a lookup,
section 5.1), and `detail` holds the endpoint and the
filter. Their `org` and `run` are still set when the search is limited to one,
so scoped auditors can see it. `object_id` is a UUID. For settings and roles,
which the API addresses by key or name, it is the row's UUID and `detail`
holds the key or name.

**Audit `action` enum.** Dotted, lowercase, `noun.verb`. The same names are
used in the data model and the scenarios.

| `action` | Written when |
|----------|--------------|
| `user.create` | The first authenticated call creates the User (flow 1) |
| `user.login` | The first call after a new sign-in, seen from the token's `auth_time` claim when the provider sends it. Otherwise login events come from the provider's own logs _(decided in review)_ |
| `user.onboard` | `POST /users/me/onboarding` |
| `user.update` | `PATCH /users/me` |
| `user.identity_lock` | System, when the on-boarding window closes |
| `user.identity_correct` | `POST /users/{id}/identity-correction` |
| `user.suspend`, `user.unsuspend` | The admin actions |
| `user.read` | `GET /users/{id}` by someone else, `POST /users/search`, `POST /users/lookup` |
| `user.erasure_request` | `POST /users/me/erasure` |
| `user.erasure_cancel` | An operator, by [sop-erasure-cancel.md](sop-erasure-cancel.md) |
| `user.erase` | The `user.erasure` Job finishes |
| `query.unbounded` | A call used the exemption from the page and depth limits. `detail` holds the endpoint and the filter |
| `consent.grant`, `consent.withdraw` | A consent row is appended |
| `role.grant`, `role.revoke` | A grant is created, or ended |
| `role.create`, `role.update` | `POST /roles`, `PUT /roles/{name}` |
| `org.update` | `PATCH /orgs/{id}` |
| `course.create`, `course.update` | Course create and `PATCH` |
| `run.create`, `run.update` | Run create and `PATCH` |
| `run.submit`, `run.approve`, `run.reject`, `run.archive` | The state actions |
| `run.suspend`, `run.restore` | The kill-switch (flow 5) |
| `run.move` | System status move (`run.status_move` Job) |
| `run.purge` | The public copy is removed and the CDN purged. `detail` holds the purge result |
| `item.hide`, `item.unhide` | `POST /runs/{run}/items/{item_id}/hide`, `/unhide`. On the Run. `detail` holds the item id and the reason |
| `upload.create`, `upload.complete`, `upload.abort` | Upload calls (not parts) |
| `revision.append` | A revision is appended |
| `qb.append` | A question bank version is appended |
| `enrolment.create`, `enrolment.reactivate`, `enrolment.withdraw`, `enrolment.remove` | Flow 4 |
| `enrolment.complete`, `enrolment.certify` | Section 5.7 _(assumed)_ |
| `certificate.issue` | The `certificate.issue` Job issues one |
| `setting.update` | `PUT /settings/{key}` |
| `audit.search` | An audit search or list |

Reserved for future scope: `certificate.revoke`, `consent.read`,
`incident.open`, `incident.close`.

Progress updates are not audited. The progress table keeps its own
timestamps, and `certificate.issue` records the outcome _(decided in review)_.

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
    A-->>B: User, onboarding.finished = false, consent notices
    B->>A: POST /users/me/onboarding (DOB, consents)
    A->>A: Check email_verified and email_pattern
    A->>D: Set legal_name from token, DOB, consents, onboarding_finished_at
    A-->>B: 200 User, onboarding.finished = true
    Note over D: At onboarding_ends_at a system job sets identity_locked_at
```

1. The User is created on the first authenticated call (just-in-time), not
   at the provider. `onboarding_ends_at` is `now()` plus the on-boarding
   window. The window length is a platform setting `onboarding_window` in the
   data model, for example `P7D`. `display_name` is filled at this step (data model,
   User, note 5).
2. The `run_auditor` grant at platform scope is created in the same
   transaction. Its `granted_by` is `null`, because the system grants it.
3. `GET /users/me` returns, in `onboarding.consent_notices`, the notice the
   User must see for each consent purpose: its `notice_version` (a commit
   permalink) and `notice_sha256`.
4. `POST /users/me/onboarding` checks `email_verified` and `email_pattern`.
   If either fails, it returns `403 email-not-allowed` and nothing is saved.
   Otherwise it sets `legal_name` from the token's name claim, saves
   `date_of_birth` (so `is_minor`), appends the consent rows, and sets
   `onboarding_finished_at`, all in one transaction. A grant of every
   `required` purpose is needed, or `422 validation`.
5. Inside the window, the User may submit on-boarding again: `legal_name` is
   re-read from the token, and `date_of_birth` can change _(assumed)_.
   `apaar_abc_id` has its own window: it may be set at any time while never
   set, and changed until `apaar_locks_at`, which is the first time it was set
   plus `onboarding_window`. After the window, a system job sets `identity_locked_at`, and
   any identity change returns `409 identity-locked`. Only the audited admin
   path (`POST /users/{id}/identity-correction`) can change it then.
6. A minor's on-boarding also takes `guardian_email`, else `422
   validation`. A minor may enrol, and the guardian is told (flow 4). The
   guardian model, with its own login and consent, is future work
   ([future.md](future.md)).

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
    C->>A: POST /runs/{run}/uploads (size_bytes, sha256)
    A->>S: CreateMultipartUpload (uploads bucket)
    A->>D: Upload row, status open
    A-->>C: 201 Upload (id, part_size, parts_total, expires_at)
    loop each part, client side split
        C->>A: PUT /uploads/{id}/parts/{n} (bytes, Content-Digest)
        A->>S: UploadPart
        A-->>C: 204, ETag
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
   Needs `revision.append`. `sha256` is the whole file's SHA-256 in lowercase
   hex. The API checks `size_bytes` against the platform setting
   `upload_max_bytes` (`413 upload-too-large` if over), opens an S3 multipart
   upload in the `uploads` bucket, writes an `upload` row, and returns `201`
   with the Upload: its `id`, `part_size`, `parts_total` and `expires_at`.
2. The client splits the file into parts of `part_size` and sends each with
   `PUT /uploads/{id}/parts/{n}`: raw bytes, and the header
   `Content-Digest: sha-256=:<base64 of the part's SHA-256>:` (RFC 9530).
   Parts are numbered 1 to `parts_total`. Every part but the last must be
   exactly `part_size` bytes; the last may be shorter. The API streams each
   part to S3 and answers `204` with the part's `ETag`. It refuses:
   - a part whose bytes do not match the digest: `422 digest-mismatch`;
   - a part number outside 1 to `parts_total`, a wrong length, or a missing
     `Content-Digest`: `422 validation`;
   - a body longer than `part_size`: `413 upload-too-large`;
   - any part after the upload is `expired` or `aborted`:
     `409 upload-closed`.

   Parts may be sent in any order and in parallel, and a part can be sent
   again. `GET /uploads/{id}` lists the parts received, so an interrupted
   upload resumes. Then `POST /uploads/{id}/complete` makes the API complete
   the S3 upload and returns `200` with the Upload. Parts still missing give
   `409 upload-incomplete` with `missing_parts`. Completing an upload that is
   already `complete` returns `200` again _(assumed)_. Clients have no write
   access to S3. They read gated files only through the content host (flow 3).
   Each part stays under the edge's
   request body limit, which is the reason for the split.
3. `POST /runs/{run}/revisions` with one of:

   ```json
   {"kind": "bundle", "upload_id": "…", "note": "…", "question_bank_id": null}
   {"kind": "forge", "source_commit": "4be1…", "note": "…", "question_bank_id": null}
   {"kind": "schedule", "schedule": {"a3f-0b2-07": {"starts_at": "…", "ends_at": "…"}}, "note": "…"}
   ```

   - `bundle` and `forge` return `202` with a Job (`revision.build`). For a
     `bundle` the upload must be `complete` (`409 upload-incomplete` if
     `open`, `409 upload-closed` if `aborted` or `expired`), unused, and
     created for this Run (`409 upload-unusable` otherwise, including a
     question-bank upload). The API writes a `job` row with status `queued`,
     and sends `{job_id}` to the build queue. It does not wait for the build.
     The worker checks the whole-file `sha256` and fails the Job with
     `validation` on a mismatch.
   - `question_bank_id` must name a version of the bank of the Run's Course, or
     `422 validation`.
   - `schedule` is synchronous: it copies the current revision, replaces the
     schedule entries given, validates them, appends, and returns `201` with
     the new Revision (`Location` `/runs/{run}/revisions/{rev_no}`). Item ids
     do not change, so the integrity check cannot fail.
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

For a `forge` revision, step 1 and 2 are skipped. The worker checks that
`source_commit` is a full SHA on a protected branch of the Run's own repository,
else `422 validation` on the Job. It then builds the bundle and records
`source_repo`, `source_commit` and `bundle_sha256`.

#### Forge

_(decided in review. Forgejo behaviour is untested.)_ The forge is a
self-hosted Forgejo, independent of the platform. It signs people in through the
platform's OIDC.

**Hosting.** In AWS under the same organisation, on the same EC2 instance if
possible, in its own container with its own database role _(assumed)_. SSH
listens on port 2222 of a separate network interface, with its own IP and a
security group that allows SSH only.

**Accounts** are linked on the OIDC subject, never on email or username.

**Layout.** One forge organisation per Course, named `<org_id>-<ccc>`, and one
private _(assumed)_ repository per Run, named `<rrr>`.

**Bots.** Two, with separate tokens.

- **Worker bot:** not a site administrator. It may create organisations, so it
  owns each Course organisation. It does the repository work.
- **Admin bot:** a site administrator, used only for suspension and erasure
  _(assumed)_.

Each token is a sops secret, accepted only from the worker's network. A leaked
token reaches everything its bot can: for the worker bot, every Course; for the
admin bot, the whole forge. Rotation is the only answer. It may be as frequent
as wanted; making the frequency a setting is future. Bots per Course or per Org
are future _(assumed)_.

**External access.**

- Web UI: HTTPS, signed in through OIDC.
- Git: SSH with the author's own key.
- Blocked at the reverse proxy: the forge API, git over HTTPS and any token
  credential.

**Roles on a repository.** Authors are added per Run, as collaborators.

| Platform side | Forge side |
|---------------|------------|
| `run.write` on the Run, from a grant at any scope (Run, Course, Org) | Write collaborator. Never Admin |
| `repo_reader` on the Run (granted by an `org_admin`, for example so the author of a new Run can copy an earlier one) | Read collaborator |
| Run `closed` or `archived` | Write collaborators demoted to Read |

Grants with a future start or end are caught by the nightly reconcile
_(assumed)_.

**New repository.** It starts empty, or as a copy of a repository the author can
read (`fork_of`). A Forgejo fork is not used: the worker clones the origin and
pushes to a new, empty repository. These details are _(assumed)_:

- The worker checks that the requester can read the origin.
- It does not mirror, and it does not copy `platform/rev-*` tags.
- It protects the new repository before adding authors.
- A retried Job finishes a half-filled repository.

**Fork history.** Each copy is recorded in `fork-history.yaml`, with the same
entries in a section of `README.md` that the worker maintains. The YAML file is
the source of truth and is protected from authors _(assumed: protected file
patterns)_. An entry has the origin repository, source commit, new Run and date,
and no personal names _(assumed)_. Uploads keep both.

**Branches and tags.** `main`, `release/*` and `hotfix/*` _(names assumed)_ are
protected: no force-push and no deletion. The worker tags every commit a Run
revision is built from, as `platform/rev-<rev_no>` _(name assumed)_, and the
tag is protected.

**Uploads.** A `bundle` upload is committed to the repository by the worker and
the revision is built from that commit. The worker commits on top of the latest
head and never force-pushes.

- The upload may delete files and folders. The integrity checks of step 4 and 5
  still apply.
- Hard rule: the size limit on uploads.
- Default rules, which business logic may override: the upload replaces the
  file tree, and videos do not go into the repository. The worker may change
  the upload on the way, for example to send videos to S3 instead.

**Direct pushes.** The size and video limits are a directive to authors, not an
enforced rule, for now. Git LFS is disabled, and authors are told not to use it.

**CI.** No CI runner now. If CI is enabled later, it must be guard-railed.

**Commit identity.** The person is the author, with a no-reply address. The bot
is the committer.

**Revocation cascade.** The worker applies each change as a `repo.sync_access`
Job _(name assumed)_. Suspension and erasure use the admin bot.

| Event | Effect on the forge |
|-------|---------------------|
| A grant giving `run.write` starts or ends | Collaborator added, or removed (kept as Read if a `repo_reader` grant remains) |
| `repo_reader` grant ends | Read collaborator removed |
| Run `closed` or `archived` | Write demoted to Read |
| User suspended | All collaborator entries, SSH keys, tokens and sessions removed or disabled |
| User unsuspended | Collaborator entries restored from grants. The user adds keys again |
| User erased | As for suspension, and the forge profile is scrubbed. See Erasure below |

OIDC covers web sign-in only, so keys and tokens must be removed explicitly.

**First sign-in.** A user gets a forge account at first sign-in to the forge.
Access granted before that is synced then: the broker's sign-in event for the
forge queues `repo.sync_access`, with delayed retries, and a nightly reconcile
catches the rest _(trigger assumed, untested)_.

**Authors' rights and erasure.** Authors have a right to their content. An
author's own copy is outside the platform's reach. Law may require consent as
the terminal condition, which the design already provides for. Handling of
erasure in the forge is a business decision, deferred. _Assumption and
fallback:_ access is removed and the profile scrubbed; git history and personal
forks are left as they are _(assumed)_. We rely on the platform's agility to
change this.

**Leaked secrets.** A secret pushed into history is removed by manual
intervention, raised through the grievance flow. There is no automatic removal.

**Backups.** Learners are served from S3, so the forge is not needed for serving.
It is the only platform-held copy of git history and unbuilt work. Operators
should back it up periodically, and authors should keep their own clones. S3
bundles should themselves be protected, for example by versioning _(assumed)_.

**Trial first.** Before the worker is built, try on a real instance: the admin
bot's actions, copying and file protection, the proxy rules, the second
interface and port 2222, organisation creation and collaborators _(assumed)_.


### Flow 3. Read resolution

Reads take one of two paths:

- **Public:** the CDN serves files from `public_base`. There is no API call
  per file, no signed URL and no schedule gate.
- **Gated:** `GET /runs/{run}/items/{item_id}` checks access and schedule,
  then redirects (`302`) to a start URL on the separate content host.

A client finds Runs through the catalogue (`GET /courses`,
`POST /courses/search`, `GET /courses/{course}/runs`), then calls
`GET /runs/{run}/items`. Each outline item says which path to use
(`read.via`) and the `href` (ReadInfo, section 3).

**Run visibility.** A `draft`, `submitted` or `suspended` Run is `404` to
everyone except holders of `run.write`, `run.approve` or `run.takedown` on
it. For everyone else, the Run's teaser (summary, outline, teaser items) is
always visible.

**Decision table for one item of a visible Run.** Rows are tried top to
bottom. The first that matches decides. The "Caller" column tests permissions
on the Run (section 2), never role names. The audience value `run_auditor` is
a Run setting; the check behind it is the permission.

| # | Caller | Run access | Item | Result |
|---|--------|------------|------|--------|
| 1 | Any | Any | Not in current `item_ids` | `404` |
| 2 | Holds `run.write` or `run.approve` | Any | Any, including `hidden` | Gated. No schedule gate |
| 3 | Any | Any | `hidden` | `404` |
| 4 | Any, including anonymous | Any | `teaser` | Public |
| 5 | Holds `content.read_enrolled` | Any | `starts_at` passed | Gated |
| 6 | Holds `content.read_enrolled` | Any | `starts_at` not passed | `403 not-yet-available` |
| 7 | Any, including anonymous | `open`, audience `all` | Any | Public |
| 8 | Any, including anonymous | `preview`, audience `all` | `preview` | Public |
| 9 | Holds `content.read` | `open`, audience `run_auditor` | `starts_at` passed | Gated |
| 10 | Holds `preview.read` | `preview`, audience `run_auditor` | `preview`, `starts_at` passed | Gated |
| 11 | Holds the permission of row 9 or 10 | `open` or `preview`, audience `run_auditor` | Matches row 9 or 10 but not started | `403 not-yet-available` |
| 12 | Anonymous | `open` or `preview`, audience `run_auditor` | Would match row 9 or 10 when signed in | `401 sign-in-required` |
| 13 | Any | Any | Anything else | `403 enrolment-required` (`401` if anonymous) |

Notes:

- `content.read_enrolled` is held only by `learner`. `content.read` and
  `preview.read` are held by `run_auditor`, which every on-boarded User has
  at platform scope. `learner` also holds `content.read`.
- Row 2 lets authors and moderators check their work before go-live.
- An item under an `item_hide` (data model) counts as `hidden` in rows 2 and
  3, in the public copy and in content search. Row 2 still shows it to staff,
  so they can fix it _(assumed)_.
- Rows 7 and 8 match the data model: public content has no schedule gate. An
  Org that wants the schedule to hold must use audience `run_auditor` or mode
  `closed`.
- `ends_at` of an item does not stop reading. It will bound attempts and
  progress when quizzes come in _(assumed)_.
- The access mode stays in force after `closed` and `archived`.
- A `learner` grant is active while the Enrolment is `enrolled`,
  `completed` or `certified`. Withdrawal ends it (flow 4).

**Public items through the API.** For an item the table resolves as Public,
`GET /runs/{run}/items/{item_id}` returns `200` with the Item read JSON,
`read.via` `public` and `read.href` on the CDN, whatever the `Accept` header.
There is no redirect, because the CDN URL is stable and the client should use
it directly.

**Gated items: proxy, cookie and a separate content host** _(decided in
review)_. Gated files are author-supplied HTML and JavaScript, so they are
served from a separate origin (`<content-host>`, for example `content.<domain>`),
never from the API's origin. No S3 URL ever reaches the client.

1. `GET /runs/{run}/items/{item_id}` checks access and schedule, then returns
   `302` to `read.href`, or, with `Accept: application/json`, `200` with the
   Item read JSON. `read.href` is a **start URL**
   `https://<content-host>/g/start?t=<token>` _(assumed shape)_. The token is
   signed and names the user, Run, revision, item and an expiry about 30
   seconds ahead _(assumed)_. It is not tracked for single use.
2. The reverse proxy verifies the token's signature locally, with no API call.
   It sets a cookie and redirects (`302`) to
   `/g/<run_id>/<rev_no>/<item path>/`. The cookie is `HttpOnly`, `Secure`,
   `SameSite=Lax`, scoped to that path, and valid for 5 minutes _(assumed)_.
3. Every later request (the page, `fig1.png`, `js/app.js`, a video range) sends
   the cookie, so relative URLs work without an `Authorization` header. For each
   request the proxy verifies the cookie locally (a bad cookie is refused
   without an API call), then asks the API through an internal auth subrequest
   (`auth_request` or `forward_auth`). The API checks permission, Run state,
   schedule, enrolment and suspension, and answers `200` with the S3 key in a
   header, or `401` or `403`. The proxy then fetches the object from private S3
   through a VPC gateway endpoint (the bucket policy allows only that endpoint,
   so no request signing) and streams it back. The API never reads the bytes.
4. The proxy caches an allow for 30 seconds per user and item _(assumed)_, so a
   suspension or withdrawal takes effect within that time. On every allowed
   request it re-issues the cookie, so the 5 minutes slide while the page is in
   use and a long video needs no client code.
5. Responses carry `Cache-Control: private, no-store`, so Cloudflare never
   caches gated files. The proxy limits requests and bandwidth per user, and
   Cloudflare rate-limits `/g/start`.

The internal auth endpoint (for example `GET /internal/gated-auth`) is on the
private network only and is not part of the public OpenAPI file. It is listed
in [api-internal.md](api-internal.md). A client that
is not a browser may send `Authorization: Bearer` to the content host instead
of the cookie _(assumed)_; the same auth subrequest applies.

This does not reopen decision 8. For clients that need one file at a time,
`GET /runs/{run}/items/{item_id}/files?path=<path inside the item>` returns
`302` to that file's address on the content host (the same start-URL flow), or
a SignedUrl as JSON with `Accept: application/json`. `path` is a query
parameter because OpenAPI cannot express a path parameter with several
segments. It must stay inside the item, or `404`.

Latency, as estimates: the first file of an item costs one extra redirect and
a new connection to the content host (about 100 to 200 ms in total). Later
files cost the cookie check and the auth subrequest (about 2 to 10 ms, less
with the cache).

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
   decides, not the status (decided, section 7 item 11). Else
   `409 enrolment-closed`.
3. Checks `capacity`, if set, against active Enrolments. Else `409 run-full`.
4. Checks there is no active Enrolment. Else `409 already-enrolled`.
5. Creates the Enrolment (`status` `enrolled`, `source` `self`, `joined_rev`
   = `current_rev`), or reactivates a `withdrawn` or `removed` one, because
   `(user_id, run_id)` is unique. Reactivation keeps the row and its
   progress, and sets `status` `enrolled`, `enrolled_at` now, `joined_rev`
   the current revision and `source` `self` _(assumed)_.
6. Creates the `learner` grant at Run scope, `granted_by` the User
   themselves _(assumed)_.
7. Writes AuditEvents `enrolment.create` (or `enrolment.reactivate`) and
   `role.grant`.

Returns `201` with the Enrolment for a first enrolment (`Location`
`/enrolments/{id}`), and `200` with the Enrolment for a reactivation.

**Grant by a moderator.** A holder of `role.grant:learner` (for example a
`course_moderator`) may grant `learner` through `POST /role-grants`. Every
`learner` grant has an Enrolment, so in the same transaction the API creates
the Enrolment (or reactivates a `withdrawn` or `removed` one) with `source`
`admin`. This path bypasses the enrolment window and `capacity`, and is
audited (`role.grant`, `enrolment.create` or `enrolment.reactivate`). The other checks hold: `learner` is granted at Run
scope only (`422 validation`), and an active Enrolment gives `409 already-enrolled`.

**Minors.** For a minor, both paths also send the guardian a message naming the
Run, after the transaction _(assumed)_. The guardian has no login, so it goes by
email from a `noreply` address. That email path is not designed yet (audit
finding C-09).

**Withdraw:** `POST /enrolments/{id}/withdraw`. Owner only. In one
transaction: `status` becomes `withdrawn`, the `learner` grant gets
`valid_to = now()`, AuditEvents are written. Progress and attempts stay. The
User keeps reading what `run_auditor` allows. Returns `200` with the
Enrolment.

**Removal** by a moderator is ending the `learner` grant through
`POST /role-grants/{id}/end`. The API then sets the Enrolment to `removed` in
the same transaction _(assumed)_. A `removed` User may enrol again later,
which reactivates the same row, as above.

### Flow 5. Takedown

**Suspend:** `POST /runs/{run}/suspend` with `{"reason": "..."}`. Needs
`run.takedown` (Org admin or platform admin). No `If-Match` (section 1).

1. In one transaction: `status` becomes `suspended`, the previous status is
   kept (`meta.suspended_from`), and an AuditEvent `run.suspend`
   records the reason.
2. From that moment the API returns `404` for the Run to everyone without
   `run.write`, `run.approve` or `run.takedown`. No new enrolments, attempts
   or progress.
3. A Job (`run.purge`) deletes the public copy and purges the CDN cache for
   `public/runs/<run_id>/` (by prefix, or by URL list if the provider plan
   lacks prefix purge). The response is `200` with the Run and its `job`
   member (section 1, status codes). Until the purge finishes, the CDN may
   still serve cached files. That latency is noted in
   [future.md](future.md).

**Restore:** `POST /runs/{run}/restore` with `{"reason": "..."}`. Needs
`run.restore`. The status returns to `meta.suspended_from`. If that status is
no longer valid for the dates, the Run goes to the status the dates imply
(section 5.4) _(assumed)_. A Job (`run.rebuild_public`) rebuilds the public
copy if the access settings call for it, and an AuditEvent `run.restore` is
written. The response is `200` with the Run and its `job` member.

## 5. Endpoints

Permission names follow the Role table in the data model. "Owner" means the
User the resource belongs to. All paths are under `/api/v1`.

The **Headers** column gives the request headers each call takes, by the rules
of section 1: `If-Match` is required on `PATCH` and `PUT` of a mutable
resource; `Idempotency-Key` is optional on every `POST` that creates, starts a
Job or acts. "None" means neither.

### 5.1 Identity and consent

| Call | Purpose | Permission | Headers |
|------|---------|------------|---------|
| `GET /users/me` | Profile, grants, on-boarding state, notices to show | Signed in | None |
| `POST /users/me/onboarding` | Finish (or redo, inside the window) on-boarding. Flow 1. `200` User | Signed in | `Idempotency-Key` (optional) |
| `GET /users/me/display-name-suggestions` | A few friendly names to pick from, made as in the data model, User, note 5: `{items: [string]}`. Saved with `PATCH /users/me` _(assumed)_ | Signed in | None |
| `PATCH /users/me` | Edit `meta` and `display_name` (at least one letter, never empty). `date_of_birth` only inside the window; `apaar_abc_id` until `apaar_locks_at`. `200` User | Signed in | `If-Match` |
| `GET /users/me/consents` | Current state per purpose, and the history | Signed in | None |
| `POST /users/me/consents` | Append a grant or withdrawal. `201` Consent | Signed in | `Idempotency-Key` (optional) |
| `GET /users/me/notices` | All Notices, newest first | Signed in | None |
| `POST /users/me/notices/{id}/read` | Set `read_at`. `204` | Owner | `Idempotency-Key` (optional) |
| `POST /users/me/erasure` | Ask for erasure. Sets `erasure_pending`. `202` Job (`user.erasure`) | Signed in | `Idempotency-Key` (optional) |
| `GET /users/{id}` | Read another User. Audited | `user.read` | None |
| `POST /users/search` | Find one User by exact email: `{email}`. `200` `{id, name}`, else `404`. Audited, rate-limited | `user.read` or a `role.grant:<role>` | None |
| `POST /users/lookup` | Names for several Users: `{ids}`. Returns only those the caller may see. One AuditEvent per call | `user.read`, or the caller can already see a grant naming the User | None |
| `POST /users/{id}/suspend`, `/unsuspend` | With a reason. Audited. `suspend` needs `active`, `unsuspend` needs `suspended`; other states get `409 invalid-transition`. `200` User | `user.suspend` | `Idempotency-Key` (optional) |
| `POST /users/{id}/identity-correction` | Change locked fields, with a reason. Audited. `200` User | `user.correct_identity` | `Idempotency-Key` (optional) |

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

`GET /users/me/consents` returns the state of every purpose, and one page of
the history (Consent rows, newest first):

```json
{
  "state": [ { "...": "Consent state, one per purpose" } ],
  "items": [ { "...": "Consent" } ],
  "next_cursor": null
}
```

The cursor pages `items` only. `state` is always whole.

`POST /users/me/consents` body, one row per call:

```json
{
  "purpose": "marketing",
  "action": "withdraw",
  "notice_version": "https://github.com/…/blob/<sha>/notices/marketing.md",
  "notice_sha256": "…"
}
```

It returns `201` with the Consent row. There is no `Location`: rows are read
through the list. The notice must be the current one for the purpose, or
`422 validation`. Withdrawing `platform_use` is not done here (`422
validation`); it is erasure, through `POST /users/me/erasure` (scenario 08)
_(assumed)_.

`POST /users/me/erasure` takes no body. It needs a recent sign-in: the token's
`auth_time` must be within the last 300 seconds _(assumed)_, or the call
returns `401 reauthentication-required` with `max_age=300` in
`WWW-Authenticate`, and the client sends the user back to the issuer with
`max_age=300` and retries. The same rule applies to
`POST /users/{id}/identity-correction` (the admin's own `auth_time`). It is
checked in the API, against the claim from the broker _(decided in review)_.

**Erasure cannot be undone by the User** _(decided 2026-12-17)_. There is no
cancel call. Only a `platform_admin` with server access can stop it, within the
grace period ([sop-erasure-cancel.md](sop-erasure-cancel.md)). Its length is
the platform setting `erasure_grace_period`, default `P7D`.

- The UI takes consent twice before it sends the request, and says that this
  is irreversible.
- The body is `{"confirm_irreversible": true}`, else `422 validation`, and the
  `user.erasure_request` AuditEvent records it _(the field is assumed)_.

`POST /users/search` matches the whole email, ignoring case _(assumed)_. `name`
is the legal name, null before on-boarding. It is audited as `user.read`.

`POST /users/lookup` takes 1 to 100 distinct ids _(assumed)_ and returns names
for lists such as grants and audit events:

```json
{"ids": ["6f1c2b7e-4a9d-4c51-8e3f-1b2a3c4d5e6f"]}
```

```json
{"items": [{"id": "6f1c2b7e-4a9d-4c51-8e3f-1b2a3c4d5e6f", "display_name": "Amazing Asha", "name": "Asha Rao"}]}
```

"May see" means the caller holds `user.read` over the User, or can read a grant
that names them (section 5.2) _(decided 2026-12-15)_. Other and unknown ids are left out, so the call
does not say which ids exist _(assumed)_. `display_name` is what lists show. It is
never null (data model, User, note 5). `name` is the legal
name. It is present only when the caller holds `user.read` over the User, and is
null before on-boarding and after erasure _(assumed)_. Each call writes one AuditEvent `user.read`, with
`object: null` and the ids returned in `detail` _(assumed)_.

`POST /users/{id}/suspend` is allowed only from `active`, and `/unsuspend` only from `suspended`. Other states get `409 invalid-transition`.

`POST /users/{id}/suspend` and `/unsuspend` body:

```json
{"reason": "Repeated abuse reported by the Org"}
```

`POST /users/{id}/identity-correction` body. At least one field besides
`reason`:

```json
{
  "legal_name": "Asha R. Rao",
  "date_of_birth": "2004-05-17",
  "reason": "Spelling error; checked against the degree certificate"
}
```

The AuditEvent `user.identity_correct` records the old and new values and the
reason. The User gets a Notice of kind `account`.

`user.read` is in the Role table, held by `platform_admin`, `privacy_officer`
and `org_admin` (for members of the Org) (decided, section 7 item 3).

### 5.2 Roles and grants

| Call | Purpose | Permission | Headers |
|------|---------|------------|---------|
| `POST /role-grants` | Create one or several grants. Body below. `201` with an array | `role.grant:<role>` at a containing scope | `Idempotency-Key` (optional) |
| `GET /role-grants/{id}` | One grant | `role.read` at a scope containing the grant's scope, or the grant's own User | None |
| `POST /role-grants/search` | Filter by `user`, `role`, `scope_type`, `scope_id`, `active`, `valid_from`, `valid_to` | `role.read` at the scope | None |
| `GET /role-grants?user=&role=&scope_type=&scope_id=&active=` | Bot subset of the search | `role.read` at the scope | None |
| `POST /role-grants/{id}/end` | Set `valid_to`, with a reason. Never deleted. `200` Role grant | `role.grant:<role>` | `Idempotency-Key` (optional) |
| `GET /roles`, `GET /roles/{name}` | List roles and their permissions. Not paged | Signed in | None |
| `POST /roles` | Create a role. Audited. `201` Role | `role.update` (platform) _(assumed)_ | `Idempotency-Key` (optional) |
| `PUT /roles/{name}` | Replace the permission list. Audited with old and new. `200` Role | `role.update` (platform) | `If-Match` |

`POST /role-grants` body:

```json
{
  "user": "6f1c…",
  "roles": ["author", "course_moderator"],
  "scope": {"type": "course", "id": "intro-signals"},
  "valid_from": null,
  "valid_to": null
}
```

- `roles` holds one or more role names. One grant is made per role.
- `scope.id` takes a UUID or the short form of a Course or Run. For platform
  scope it is `null`.
- `valid_from` null means now.
- The call is all or nothing: if any role is not grantable by the caller, no
  grant is made (`403`).
- It returns `201` with a JSON array of the Role grants made, in the order of
  `roles`. There is no `Location` header, because there may be several; each
  grant's `id` addresses it at `GET /role-grants/{id}`.
- A `learner` grant also creates or reactivates the Enrolment (flow 4).
- A User can always read their own grants through `GET /users/me`.
- `role.read` is in the Role table, held by `org_admin`, `course_moderator`
  and `platform_admin` at their scopes (decided, section 7 item 3).

`POST /role-grants/{id}/end` body: `{"reason": "..."}`.

`POST /roles` body, and `PUT /roles/{name}` body (without `name`):

```json
{"name": "teaching_assistant", "permissions": ["content.read", "role.read"]}
```

```json
{"permissions": ["run.approve", "run.reject", "role.grant:author", "role.grant:learner", "role.read"]}
```

A role name that already exists gets `422 validation` on create
_(assumed: no dedicated problem type)_. Unknown permission strings get
`422 validation`.

### 5.3 Orgs and courses

| Call | Purpose | Permission | Headers |
|------|---------|------------|---------|
| `GET /orgs` | All Orgs, by `name` | Public | None |
| `GET /orgs/{id}` | One Org | Public | None |
| `PATCH /orgs/{id}` | Edit `name`, `external_ref`. `200` Org | `org.update` | `If-Match` |
| `GET /orgs/{id}/courses` | The Org's catalogue. Holders of `course.update` also see Courses with no current Run | Public | None |
| `POST /orgs/{id}/courses` | Create a Course. Body `{slug, title, summary, meta}`. Allocates `code`. Slug rules and reserved slugs: section 1. `201` Course | `course.create` | `Idempotency-Key` (optional) |
| `GET /courses` | The catalogue: visible Courses that have a current Run, each with its current Runs. Sorted by `title` | Public | None |
| `GET /courses?org=&q=` | Bot subset of the search | Public | None |
| `POST /courses/search` | Catalogue search. Filters and sort in section 1 | Public | None |
| `GET /courses/{course}` | Teaser page: summary and current Runs | Public | None |
| `PATCH /courses/{course}` | Edit `title`, `summary`, `meta`. `slug` and `code` never change. `200` Course | `course.update` | `If-Match` |
| `GET /courses/{course}/runs?archive=true` | Runs of the Course. Without `archive`, current Runs only. With `archive=true`, every visible Run, current and past (`scheduled`, `enrolling`, `running`, `closed`, `archived`), newest first. `draft`, `submitted` and `suspended` never appear | Public, visible Runs only | None |
| `GET /courses/{course}/runs/{rrr}` | One Run by its code inside the Course. Same object as `GET /runs/{run}` | As for `GET /runs/{run}` | None |

Creating an Org is a platform admin task, done by seeding for now
_(assumed)_. `course.update` is in the Role table, held by `org_admin`, and by
`author` at Course scope (decided, section 7 item 3).

**Catalogue rules.**

- A Course is in `GET /courses` when at least one of its Runs is current
  (`scheduled`, `enrolling` or `running`).
- `POST /courses/search` defaults `run_status` to those three. It may ask for
  `closed` and `archived` too, to find the archive. `draft`, `submitted` and
  `suspended` are never matched, whoever asks.
- The Run filters (`run_status` and the date ranges) match a Course when one
  of its Runs meets all of them together _(assumed)_.
- Each result is a Course with its `current_runs`, as in
  `GET /courses/{course}`.
- `GET /orgs/{id}/courses` also lists Courses with no current Run, each with
  an empty `current_runs`, when the caller holds `course.update` on them
  _(decided 2026-12-17)_. That response is private and is not cached at the
  edge _(assumed)_.
- `GET /courses` and `GET /orgs` are cached at the edge like other catalogue
  pages (flow 3).

`PATCH /orgs/{id}` body (merge patch):

```json
{"name": "Indian Institute of Example, Kanpur", "external_ref": "AISHE-U-0123"}
```

`kind` is set when the Org is created and is not changed through the API
_(assumed)_.

### 5.4 Runs

| Call | Purpose | Permission | Headers |
|------|---------|------------|---------|
| `POST /courses/{course}/runs` | Create a `draft` Run. Allocates `code`. Creator gets `author` and `course_moderator` on it. `201` Run with `job` | `run.create` | `Idempotency-Key` (optional) |
| `GET /runs?status=&org=&course=` | The Runs the caller works on, in any status, paged, newest first | `run.write`, `run.approve` or `run.takedown` | None |
| `GET /runs/{run}` | The Run | Visible Runs | None |
| `PATCH /runs/{run}` | `name`, dates, `capacity`, `certificate_rules`, `meta`, `access_mode`, `access_audience`. `200` Run (with `job` if access changed) | `run.write` | `If-Match` |
| `POST /runs/{run}/submit` | `draft` to `submitted`. `200` Run | `run.submit` | `Idempotency-Key` (optional) |
| `POST /runs/{run}/approve` | `draft` or `submitted` to `scheduled` (or a later status, below). `200` Run | `run.approve` | `Idempotency-Key` (optional) |
| `POST /runs/{run}/reject` | `submitted` to `draft`, with a reason. `200` Run | `run.reject` | `Idempotency-Key` (optional) |
| `POST /runs/{run}/archive` | `closed` to `archived`. `200` Run | `run.write` _(assumed)_ | `Idempotency-Key` (optional) |
| `POST /runs/{run}/suspend` | Kill-switch. Flow 5. `200` Run with `job` | `run.takedown` | `Idempotency-Key` (optional) |
| `POST /runs/{run}/restore` | Kill-switch, undo. Flow 5. `200` Run with `job` | `run.restore` | `Idempotency-Key` (optional) |
| `POST /runs/{run}/items/{item_id}/hide` | Hide one item at once, without a new revision, with a reason. The item must be in the current revision. Audited. `200` with the hide and `job`. `409 conflict` if already hidden _(assumed)_ | `run.takedown` | `Idempotency-Key` (optional) |
| `POST /runs/{run}/items/{item_id}/unhide` | Lift the hide in force. Audited. `200` with the hide and `job`. `409 conflict` if none is in force _(assumed)_ | `run.restore` | `Idempotency-Key` (optional) |

`POST /courses/{course}/runs` body. Only `name` is required; every other field
may be set later by `PATCH`:

```json
{
  "name": "Jan 2027 batch",
  "starts_at": "2027-01-10T09:00:00+05:30",
  "ends_at": "2027-04-10T23:59:00+05:30",
  "enrol_opens_at": "2026-12-15T09:00:00+05:30",
  "enrol_closes_at": "2027-01-20T23:59:00+05:30",
  "capacity": null,
  "access_mode": "closed",
  "access_audience": null,
  "certificate_rules": null,
  "meta": {},
  "fork_of": null
}
```

`fork_of` sets how the Run's repository starts (see Forge, under flow 2). `null`
means empty. A Run id or `ccc-rrr` means a copy of that Run's repository, and
the caller needs `repo.read` on it, else `403 forbidden` _(assumed)_. A Job
`repo.create` does the work.

It returns `201` with the Run (`Location` `/runs/{short}`), a `job` member for
`repo.create`, `status` `draft`
and `current_rev` `null`. Absent fields default to `null`, and `access_mode`
defaults to `closed` _(assumed)_.

`POST /runs/{run}/reject` and `POST /runs/{run}/suspend`, `/restore` body:

```json
{"reason": "Licence of week 3 videos not cleared"}
```

`submit`, `approve` and `archive` take no body.

**Run states.** State actions write an AuditEvent. They take no `If-Match`
(section 1).

| From | To | By |
|------|----|----|
| `draft` | `submitted` | `run.submit` |
| `draft`, `submitted` | `scheduled`, or the status the dates imply | `run.approve`. Needs `current_rev` ≥ 1 and all dates set |
| `submitted` | `draft` | `run.reject` |
| `scheduled` | `enrolling` | System, at `enrol_opens_at` |
| `scheduled`, `enrolling` | `running` | System, at `starts_at` |
| `running` | `closed` | System, at `ends_at` (never, if self-paced) |
| `closed` | `archived` | `run.write` _(assumed)_ |
| Any but `draft` and `suspended` | `suspended` | `run.takedown` |
| `suspended` | The kept status, or the status the dates imply | `run.restore` |
| `scheduled`, `enrolling`, `running`, `closed` | The status the dates imply, forward or back | `run.write`, by changing a date |

- **Approve preconditions.** `current_rev` must be 1 or more, and
  `starts_at`, `enrol_opens_at` and `enrol_closes_at` must be set. A `null`
  `ends_at` counts as set: the Run is self-paced _(assumed)_. Otherwise the
  call gets `409 invalid-transition` with `missing`, the list of what is not
  set, for example `["current_rev", "enrol_opens_at"]`.
- **The status the dates imply** at a time `t`: `closed` if `ends_at` is set
  and `t >= ends_at`; else `running` if `t >= starts_at`; else `enrolling`
  if `t >= enrol_opens_at`; else `scheduled`.
- **Late approval.** Approving after `enrol_opens_at` goes straight to
  `enrolling` _(assumed)_, and after `starts_at` straight to `running`
  _(assumed)_, by the rule above. There is no extra system move.
- **Restore.** The status returns to `meta.suspended_from`. If that was
  `scheduled`, `enrolling` or `running` and the dates now imply a later
  status, the Run goes to that one instead _(assumed)_. `submitted` and
  `archived` return as they were.
- **`archived`** marks a `closed` Run as no longer maintained. It does not
  change access. The Course archive (`GET /courses/{course}/runs?archive=true`)
  lists every visible Run, current and past, and `closed` and `archived` alike.

System moves are made by a scheduled job (`run.status_move`), with a null
actor in AuditEvent (`run.move`). A wrong move returns
`409 invalid-transition`.

**`PATCH` rules.**

- `access_audience` must be null when `access_mode` is `closed`, and set
  otherwise (`422`).
- Changing `access_mode` or `access_audience` starts a Job
  (`run.rebuild_public`) that rebuilds or removes the public copy. Narrowing
  access also purges the CDN. The response is `200` with the Run and its
  `job` member.
- `certificate_rules` is validated against its JSON schema. Every change is
  audited with old and new values.
- Dates can change at any time. That is Org discipline (data model).
- **A date change moves the status** _(decided 2026-12-17)_. For a
  `scheduled`, `enrolling`, `running` or `closed` Run, the status is set to
  what the new dates imply, also backward. It is audited as `run.move`, and
  forge and public access follow the new status _(assumed)_.
- **Date history** _(decided 2026-12-17)_. Every `PATCH` of a date or time
  field records, per field, the old value, the new value, who and when. It is
  kept on the Run in `meta.date_history`, append-only, written by the server
  and not settable by clients _(the place is assumed)_. The same holds for
  dates and times in the item schedule _(assumed)_.

### 5.5 Uploads and revisions

| Call | Purpose | Permission | Headers |
|------|---------|------------|---------|
| `POST /runs/{run}/uploads` | Open a multipart upload. Flow 2. `201` Upload | `revision.append` | `Idempotency-Key` (optional) |
| `PUT /uploads/{id}/parts/{n}` | Send part `n` (raw bytes). Idempotent. `204` with `ETag` | The upload's creator | `Content-Digest` (required) |
| `GET /uploads/{id}` | The Upload: status and the parts received | The upload's creator | None |
| `POST /uploads/{id}/complete` | Complete the upload. `200` Upload | The upload's creator | `Idempotency-Key` (optional) |
| `DELETE /uploads/{id}` | Abort and delete the parts. `204` | The upload's creator | None |
| `POST /runs/{run}/revisions` | Append a revision: `bundle`, `forge` (`202`), or `schedule` (`201`) | `revision.append` | `Idempotency-Key` (optional) |
| `GET /runs/{run}/revisions` | History, newest first. `manifest` left out | `run.write` or `run.approve` | None |
| `GET /runs/{run}/revisions/{rev_no}?include=manifest` | One revision | `run.write` or `run.approve` | None |
| `GET /runs/{run}/schedule` | `item_id` to `{starts_at, ends_at}`, current revision. One object | As for the outline | None |
| `GET /jobs/{id}` | Job status | See below | None |

`POST /runs/{run}/uploads` body:

```json
{"size_bytes": 2013265920, "sha256": "9c1e5f…"}
```

It returns `201` with the Upload (section 3), `Location` `/uploads/{id}`.

- `size_bytes` above `upload_max_bytes` gets `413 upload-too-large`.
- `DELETE` of an upload already used by a Job gets `409 upload-unusable`.
  `DELETE` of an `aborted` or `expired` upload returns `204` again.

The limits are platform settings, not constants: `upload_max_bytes` (default
2 GiB), `upload_part_size` (default 8 MiB, at least 5 MiB because of S3, and
below the edge's body limit), and `upload_expiry` (default `P1D`, after which
an open upload is aborted). All are _(assumed)_ defaults. The `job` row
records the upload, and a second use is refused (`409 upload-unusable`). A
lifecycle rule aborts incomplete multipart uploads and deletes objects after 7
days _(assumed)_. The question bank uses the same bucket and endpoints, through
`POST /courses/{course}/question-bank/uploads`.

**`GET /jobs/{id}`** passes for the Job's creator; for `run.write` on the
Job's Run (Run jobs); or for `qb.write` on the Job's Course (`qb.build`).
System jobs with neither a Run nor a creator (`system.identity_lock`) are not
readable through the API (`404`) _(assumed)_.

**Question bank.** A Course has one. A revision may name a `question_bank_id`,
which is one version of it. The bank has its own upload flow, the same three
steps:

| Call | Purpose | Permission | Headers |
|------|---------|------------|---------|
| `POST /courses/{course}/question-bank/uploads` | Open a multipart upload. Parts go to `/uploads/{id}/parts/{n}`. `201` Upload | `qb.write` | `Idempotency-Key` (optional) |
| `POST /courses/{course}/question-bank/versions` | Body `{upload_id, note}`. `202` Job (`qb.build`) builds version n+1. The first is version 1 | `qb.write` | `Idempotency-Key` (optional) |
| `GET /courses/{course}/question-bank` | The latest version. `404` while there is none | `qb.write` or `run.write` in the Course | None |
| `GET /courses/{course}/question-bank/versions` | Versions, newest first, with hashes, question ids and tags. Never the questions | `qb.write` or `run.write` in the Course | None |
| `GET /courses/{course}/question-bank/versions/{version_no}` | One version | `qb.write` or `run.write` in the Course | None |

`POST …/versions` body:

```json
{"upload_id": "…", "note": "Add week 3 questions"}
```

The upload must be a `complete` bank upload of this Course, and unused. Parts
missing gives `409 upload-incomplete`. An expired or aborted upload gives
`409 upload-closed`. `409 upload-unusable` only for an upload that is already
used, belongs to another Run or Course, or is the wrong kind.
The Job's result carries the new `question_bank_id` and `version_no`
(section 3). The bank belongs to a Course. `qb.write` on it passes for an
`author` of any Run in that Course, or `author` at Course or Org scope
(section 7, item 12).

### 5.6 Reading content

| Call | Purpose | Permission | Headers |
|------|---------|------------|---------|
| `GET /runs/{run}/items` | Outline for the caller, with `read` per item. Flow 3. Not paged | Visible Run, anonymous allowed | None |
| `GET /runs/{run}/items/{item_id}` | Public item: `200` JSON. Gated item: `302` to the start URL on the content host, or `200` JSON with `Accept: application/json` | Flow 3 table | `Accept` (optional) |
| `GET /runs/{run}/items/{item_id}/files?path=` | One file of a multi-file item: `302` to its address on the content host, or a SignedUrl as JSON | Flow 3 table | `Accept` (optional) |
| `POST /content/search` | Search inside course content, by meaning or by keyword. Not paged (section 1, Pagination). Body and result below | Flow 3 table, per item. Anonymous allowed | None |

**Content search** _(assumed shape)_. The search layer is in pgdb (data
model, Content search). The API turns the query into a vector with the
current embedding model, then calls pgdb's `search_by_vector` or
`search_by_keyword` as the caller. Results hold only items the caller may
read, by the flow 3 table, from current revisions only.

```json
{"q": "fourier transform of a square wave", "mode": "meaning", "run": null, "limit": 20}
```

- `mode` is `meaning` (by vector) or `keyword` (exact terms, such as names,
  codes and formulas). `meaning` is the default.
- `run` limits the search to one Run. Null searches every Run the caller can
  see.
- `limit` defaults to 20, at most 100.

Each result is a chunk: `run`, `item_id`, `anchor` (where in the item, for
example `{"page_start": 12}`), `snippet` (at most 200 characters, never the
full text) and `score`. The client opens the item through
`GET /runs/{run}/items/{item_id}` as usual, so the read rules apply again.

### 5.7 Enrolment, progress, certificate

| Call | Purpose | Permission | Headers |
|------|---------|------------|---------|
| `POST /runs/{run}/enrolments` | Self-enrol. Flow 4. `201` new, `200` reactivated | Signed in, on-boarded | `Idempotency-Key` (optional) |
| `GET /users/me/enrolments` | The caller's Enrolments | Signed in | None |
| `GET /enrolments/{id}` | One Enrolment | Owner | None |
| `POST /enrolments/{id}/withdraw` | Withdraw. Flow 4. `200` Enrolment | Owner | `Idempotency-Key` (optional) |
| `GET /enrolments/{id}/progress` | Progress rows, paged (at most one per item) | Owner | None |
| `PUT /enrolments/{id}/progress/{item_id}` | `{state, last_position}`. `200` Progress | Owner, with `content.read_enrolled` on the Run | None _(assumed, see below)_ |
| `GET /enrolments/{id}/certificate` | The Certificate | Owner | None |
| `POST /enrolments/{id}/complete` | Body `{"mark_items_done": false}`. `200` Enrolment | Owner | `Idempotency-Key` (optional) |
| `GET /users/me/certificates` | The caller's Certificates | Signed in | None |
| `GET /users/me/completed-courses` | Enrolments that are `completed` | Signed in | None |
| `GET /users/me/withdrawals` | Enrolments that are `withdrawn` | Signed in | None |

- `PUT …/progress/{item_id}` body `{"state": "in_progress", "last_position": 312}`.
  It returns `200` with the Progress, whether the row was created or updated
  _(assumed)_. The item must be in the current `item_ids`, not `hidden`, and
  readable by row 5 of the flow 3 table. The insert takes a shared lock on
  the Run row, so it cannot race a revision append. `state` moves only
  forward (`not_started`, `in_progress`, `done`) _(assumed)_. A backward move
  is ignored and the current row returned. Because of that, the call takes no
  `If-Match`: two writers cannot lose a step _(assumed)_.
- **Enrolment states** _(decided 2026-12-16)_: `enrolled`, `completed`,
  `certified`, `withdrawn` and `removed`. Abandoning a course is withdrawing.
- An Enrolment becomes `completed` in either of two ways. The system sets it
  when every item of the current revision that is not `hidden` is `done`,
  checked on each progress write and by a nightly sweep. Or the learner marks
  it with `POST /enrolments/{id}/complete`, even with items unfinished. It
  stays `completed`, even if items are added later. The call gets
  `409 invalid-transition` unless the Enrolment is `enrolled` _(assumed)_.
- The UI offers to mark the unfinished items `done` in bulk while marking
  complete. It sends `mark_items_done: true` _(the field is assumed)_.
- `certified` is set when a Certificate is issued. Issue is a lower priority.
- `completed-courses` does not repeat `certified` ones _(assumed)_. The three
  lists are paged like any other _(assumed)_.
- An earned Certificate stays readable by its owner after withdrawal, removal or
  takedown _(decided in review)_.
- Moderators and authors see progress in aggregate only, through a later
  reporting endpoint. Reporting is out of scope now (section 6).
- The Certificate's `download` is a short-lived SignedUrl to the PDF. `404`
  while there is no certificate. Issuing is done by a worker (Job
  `certificate.issue`) when `certificate_rules` are met _(assumed)_.

### 5.8 Forum

Out of scope. The forum is a separate service with its own API, so this API
has no forum endpoints _(decided in review)_. That one service holds discussion
posts, reports on posts, content problem reports and grievances _(decided
2026-12-11; data model, forum_post)_. Security breach incidents are not in it:
they are tracked in a private ticket tracker. The two services share the User
identity (the same OIDC token) and the Run id. How the forum learns who may
read or post in a Run (for example an enrolment check call) is left to its own
design. The forum's own design is in [forum/](forum/README.md), which also lists
what it needs from this API (forum/api.md, section 3). The calls between
services are in [api-internal.md](api-internal.md), a separate file and, later,
`src/API/internal.json` _(decided 2026-12-15)_.

### 5.9 Platform

| Call | Purpose | Permission | Headers |
|------|---------|------------|---------|
| `GET /settings`, `GET /settings/{key}` | Read settings. Not paged | `setting.update` | None |
| `PUT /settings/{key}` | `{value}`. Validated per key. Audited with old and new. `200` Setting | `setting.update` | `If-Match` |
| `POST /audit-events/search` | Filter by `actor`, `action`, `object_type`, `object_id`, `org`, `run`, `occurred_at` | `audit.read` | None |
| `GET /audit-events?actor=&action=&object_id=&from=&to=` | Bot subset. `from` and `to` bound `occurred_at` (`gte`, `lt`) | `audit.read` | None |
| `GET /healthz` | Liveness. No data, no auth | None | None |

`log_auditor` at Org or Run scope sees only events whose `org_id` or `run_id`
falls inside the grant's scope. Platform-level events have both null and are
visible only to platform-scope `log_auditor`s. See section 7.

## 6. Out of scope now

- Quiz attempts and grading. Only question banks are in scope.
- Public certificate verification.
- Guardian and HEI verification flows.
- Grievances, which go to the forum service as private threads (section 5.8).
- Privacy officer workflows (erasure processing, incident management) beyond
  `POST /users/me/erasure`. Incidents are tracked in a private ticket tracker.
- Webhooks and an event stream. Jobs are polled.
- Reporting and analytics for authors and Orgs.
- The forum, including posts, reports, content problem reports and moderation.
  A separate service.

See [future.md](future.md).

## 7. For review

Points this draft had to decide or found missing. **Decided on all counts**
(2026-12-16). Related points still open are listed at the top of this
document.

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
8. **Multi-file items and uploads.** _Decided._ Gated multi-file items are read one
   file at a time through `…/files?path=`, or as a whole through the content
   host (item 19). Uploads go through the API in
   parts split by the client, and S3 is read-only for clients. Part size, the
   size cap and the upload expiry are platform settings. This adds an `upload`
   table (item 1 had none). (The path form became a `path` query parameter in
   item 19; this decision stands.)
9. **Schedule-only revisions** are synchronous. Bundle and forge revisions are
   jobs. _Decided._
10. **Rollback.** There is no "make revision n current again". A hot-fix is a
    new revision. Add a rollback later if needed; it would go through the same
    integrity check. _Decided._ No rollback for now.
11. **Enrolment window** decides, not the status: enrolment works in
    `scheduled`, `enrolling` or `running`, while the window is open. _Decided._
12. **Question bank write access.** _Decided._ Course-scoped. An `author` of any
    Run in the Course may write that Course's bank. It belongs to a Course
    (`question_bank.course_id`), not an Org, and its endpoints are under
    `/courses/{course}/question-bank`. The rule is a condition on the check,
    not a derived grant.
13. **Forum read** by `run_auditor`s on `open` Runs. _Decided._ Out of scope: the
    forum is a separate service.
14. **Minors.** _Decided, revised 2026-12-16._ The guardian model is future
    work ([future.md](future.md)). A minor may enrol, and the guardian is told
    (item 20).
15. **Forge access.** _Decided._ A non-admin bot owns one organisation per
    Course, and an admin bot handles suspension and erasure. External git is SSH
    only. See Forge, under flow 2.
16. **Catalogue.** _Decided 2026-12-16._ `GET /courses` lists the visible
    Courses that have a current Run, each with its current Runs, for anyone.
    `POST /courses/search` filters by `org`, `q` (title and summary),
    `run_status` and Run date ranges, and sorts by `title`, `created_at` or
    `starts_at`. `GET /courses?org=&q=` is its bot subset. `GET /orgs` lists
    the Orgs. All are public (section 5.3).
17. **A Job on a `200` or `201`.** _Decided 2026-12-16._ Run creation returns
    `201`. `suspend`, `restore`, and a `PATCH /runs/{run}` that changes
    `access_mode` or `access_audience`, return `200`. Each returns the Run plus
    a `job` member `{id, href}`. It is the one case where a Job appears outside
    a `202` (section 1, status codes).
18. **Reads by permission.** _Decided 2026-12-16._ A new permission
    `content.read_enrolled`, held only by `learner`. The flow 3 table now
    tests permissions only: `content.read_enrolled` for enrolled reads,
    `content.read` for `open` Runs with audience `run_auditor`, and
    `preview.read` for `preview` Runs with that audience. `certificate.read_own`
    is not checked: the owner reads the certificate (point 28). `attempt.create`, `consent.read`,
    `erasure.process` and `incident.manage` are reserved for future scope.
19. **Multi-file items and gated serving.** _Decided._ `…/files?path=` replaces
    `…/files/{path}`, because OpenAPI cannot express a path parameter with
    several segments. In a browser, the item read returns a start URL on a
    separate content host. A short-lived token there sets a path-scoped,
    `HttpOnly` cookie. The reverse proxy then checks each file with the API
    and streams it from private S3, so no S3 URL reaches the client (flow 3).
    Decision 8 stands.
20. **Minors at enrolment.** _Decided 2026-12-16._ A minor may enrol, and the
    guardian is told. This applies to self-enrolment and to a `learner` grant.
    The guardian's email is taken at on-boarding. The message is information,
    not a consent step.
21. **Learner grants and Enrolments.** _Decided 2026-12-16, on condition that
    every change is audited._ A `learner`
    grant through `POST /role-grants` creates the Enrolment with `source`
    `admin`, bypasses the window and `capacity`, and is audited. A
    `withdrawn` or `removed` User may enrol again: the same row is
    reactivated, and the call returns `200`. A first enrolment returns `201`.
    Both paths write AuditEvents for the Enrolment and the grant.
22. **Permission gaps.** _Decided 2026-12-16._ `platform_admin` gets
    `run.restore` (it had `run.takedown` only). `GET /jobs/{id}` for a
    `qb.build` Job passes for its creator or `qb.write` on its Course. New
    calls `POST /roles` (needs `role.update`) and `GET /role-grants/{id}`.
23. **Pagination limits.** _Decided._ The progress list is paged, and the
    Enrolment carries `progress_summary` for a progress bar. There are no
    counts. `page_size_max` can only lower a ceiling of 100. Depth caps apply
    to every caller (`anonymous_result_cap`, `signed_in_result_cap`). The
    permission `query.unbounded` lifts them, scoped, audited, and needing
    `auth_time` within `unbounded_max_age`. Cursors are signed.
24. **Reserved slugs.** _Decided._ A Course `slug` must match the format rule
    in section 1 and must not be on the reserved list. The list is the
    `reserved_slugs` setting, which can only add to a fixed minimum list.
    Changing it does not rename Courses.
25. **System grants.** _Decided._ `granted_by` on a role grant is nullable. Null
    means the system granted it, for example the platform `run_auditor` grant
    made at first login (flow 1). This matches AuditEvent, where a null actor
    means a system action.
26. **Wrong state.** _Decided._ `invalid-transition` (409) applies to any
    resource, not only Runs. Its description is "The resource is not in a
    state that allows this action". `POST /users/{id}/suspend` is allowed only
    from `active`. `POST /users/{id}/unsuspend` is allowed only from
    `suspended`. A User in `erasure_pending` gets `409 invalid-transition` on
    both. An `erased` User follows the `410 user-erased` and `404` rule of
    section 1.
27. **Audit object.** _Decided._ AuditEvent `object.type` is a closed enum
    (section 3, after the example). The object is the thing the action changes
    or reads. `audit.search` and `query.unbounded` have `object: null`, with the
    endpoint and filter in `detail`. Their `org` and `run` are set when the
    search is limited to one, so scoped auditors can see it. For settings and
    roles, `object_id` is the row's UUID and `detail` holds the key or name.
28. **Completion.** _Decided._ See section 5.7. Certificate rules and the issue
    trigger are future work.
29. **Run list for staff.** _Decided._ `GET /runs` serves authors, course
    moderators, org admins and platform admins.
30. **Finding a User.** _Decided._ `POST /users/search` by exact email. Names
    for known ids come from `POST /users/lookup` _(decided 2026-12-11)_.
31. **Role hierarchy.** _Decided._ `org_admin` includes `course_moderator`,
    which includes `author` (data model, Role). Forge access follows `run.write`
    at any scope. So org admins can write to every repository of their Org.
32. **Privacy rights.** _Decided._ Suspended Users keep their privacy calls,
    erasure can be cancelled (reversed 2026-12-17: only by an operator, section
    5.1), consent notices carry a language, and
    `privacy_officer` gets `audit.read`.
33. **Services.** _Decided 2026-12-15._ The internal API is a separate file,
    [api-internal.md](api-internal.md), with one service credential per
    calling service. Core is one service built as modules, each with one public
    interface. Identity and RBAC may be lifted out later. Permission checks use
    a stored function behind that interface. The forum keeps its own audit
    trail. Core publishes no permission snapshot for an outage. Workers stay in
    Core's codebase and database, on Terraform-managed schedules.
34. **Grievances and infractions.** _Decided 2026-12-15._ `grievance_officer` is
    scoped (Org or platform). `grievance.handle` is checked at the scope the
    grievance is against. Every signed-in User may raise one. `infraction.record`
    goes to `forum_moderator` and `platform_admin`, and an infraction can be
    appealed as a grievance. `post.read` and the note permissions are new
    (data model, Role).
35. **Notes.** _Decided 2026-12-15._ The author chooses the audience. The
    author and audience read and reply. Only the author edits the note, and
    each person edits only their own reply, within a 5 minute window. After
    it, a correction is a new reply (data model, Role, Notes).
