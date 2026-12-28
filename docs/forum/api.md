# Forum API

**Informal draft, 2026-12-16.** Companion to [README.md](README.md) and
[data-model.md](data-model.md). It is not yet an OpenAPI file. Items marked
_(assumed)_ need confirmation.

## 1. Conventions

The forum API follows [api.md](../api.md) section 1 of the platform API. In
short, so this page stands alone:

- Base URL `https://<host>/forum/api/v1` _(assumed)_. HTTPS only. JSON,
  `snake_case`, `null` means no value.
- Timestamps are ISO 8601 with an offset, and output is always `+05:30`.
- Errors are RFC 9457 problem details, with the same `type` base and the same
  `request_id`. The types of the platform API apply (`validation`,
  `unauthenticated`, `forbidden`, `not-found`, `precondition-required`,
  `precondition-failed`, `idempotency-key-reuse`, `rate-limited`, `internal`,
  `user-suspended`, `user-erased`). **A thread the caller may not see is a
  `404`**, never a `403`.
- Lists are cursor paged, `limit` default 20, no totals, newest activity first
  unless the endpoint says otherwise. Searches are `POST …/search` with the same
  filter grammar.
- `Idempotency-Key` is honoured on every `POST` that creates something.
- `If-Match` is required on `PATCH` of a thread or reply.
- Rate limits are at the edge. Posting limits per User _(assumed, to set)_.
- Every response carries `X-Request-Id`.

### Authentication

The same OIDC bearer token as Core. The forum checks the token itself, then
asks Core what the caller may do, and puts the answer in the database
transaction (data-model.md, Row-level security). A suspended or erased User
gets `user-suspended` or `user-erased`, as in Core.

One exception _(decided 2026-12-17)_: a suspended User may file and follow
their own grievances. That covers `POST /threads` of type `grievance`, and
reading and replying on grievances they filed, with their attachments
_(attachments assumed)_. Every other call still returns `user-suspended`,
including lists and searches that are not limited to their own grievances
_(assumed)_. Core answers `GET /users/me/permissions` for such a User with an
empty list and a suspended mark
([api-internal.md](../api-internal.md), section 4; the shape is assumed).
Erasure-pending Users were not part of this decision.

### Addressing

| Thing | Path form | Accepted values |
|-------|-----------|-----------------|
| Thread | `{thread}` | UUID, or the reference such as `GRV-2026-000012` |
| Reply, attachment | `{id}` | UUID |
| Run in a body or filter | `run` | UUID or `ccc-rrr`, as in Core |

### Objects

A User appears as `{"id": "…", "display_name": "…"}`. This differs from Core
on purpose: the forum shows display names to everyone who sees a thread, and
never a legal name. For an erased User the name is `Deleted user`.

**Thread**

```json
{
  "id": "5b0e…",
  "ref": "GRV-2026-000012",
  "type": "grievance",
  "run": {"id": "…", "short": "a3f-0b2", "name": "Spring 2027"},
  "subject": {"type": "item", "ref": "a3f-0b2-07"},
  "target": null,
  "audience": null,
  "author": {"id": "…", "display_name": "Quiet Otter"},
  "participants": [],
  "title": "Wrong name on my certificate",
  "body": "…",
  "status": "in_progress",
  "assignee": {"id": "…", "display_name": "Grievance Officer"},
  "ack_due_at": "2027-02-01T10:00:00+05:30",
  "due_at": "2027-02-16T10:00:00+05:30",
  "acknowledged_at": "2027-02-01T11:30:00+05:30",
  "resolution": null,
  "resolved_by": null,
  "resolved_at": null,
  "closed_at": null,
  "edited_at": null,
  "reply_count": 2,
  "last_activity_at": "2027-02-02T09:00:00+05:30",
  "created_at": "2027-02-01T10:00:00+05:30",
  "can": {"reply": true, "edit": false, "withdraw": true, "handle": false}
}
```

`run` is `null` when the thread has none (a grievance may have none). `target`
is `{"kind": "thread"|"reply", "id": "…", "excerpt": "…"}` for a post report,
with the excerpt only if the caller may see the post. `audience` is set for
notes. `assignee`, `resolution` and the deadlines are shown to the handler and
to the author. `reply_count` counts only the replies the caller sees.
`can` says what the caller may do now, so the UI need not work it out.

**Reply**: `id`, `thread`, `author`, `body`, `internal`, `status`
(`visible`, `hidden`, `removed`), `edited_at`, `created_at`, `can`. A removed
reply shows no `body` to anyone but handlers.

**Attachment**: `id`, `thread`, `reply`, `name`, `content_type`, `size_bytes`,
`scan_status`, `created_at`.

**Event**: `id`, `actor`, `action`, `detail`, `at`.

## 2. Endpoints

### 2.1 Threads

| Call | Purpose | Who |
|------|---------|-----|
| `POST /threads` | Create a thread. Body below. `201` Thread | By type, see data-model.md. Grievance: any signed-in User |
| `GET /threads/{thread}` | One thread. `ETag` | Whoever sees it |
| `PATCH /threads/{thread}` | `title`, `body` of an open discussion, or `body` of a note within the edit window (5 minutes, a setting, checked by the database clock), by its author. `If-Match`. `200` Thread | The author |
| `GET /threads` | A short form of the search, for bots and `curl`. Takes `type`, `run`, `status`, `mine`, `assigned_to_me`, `overdue`, `q`, `limit`, `cursor` | Signed in |
| `POST /threads/search` | Search what the caller sees. Fields below | Signed in |
| `POST /threads/{thread}/status` | `{"status": "…", "resolution": "…"}`. See transitions. `200` Thread | Handler, or the author for `withdrawn` |
| `POST /threads/{thread}/assign` | `{"assignee": "<user id>" \| null}`. `200` Thread | Handler |
| `PUT /threads/{thread}/participants` | `{"users": ["<user id>", …]}`, at most 10. Invites people to a private thread, for example a staff member who gives facts on a grievance. Whom a report or grievance is about cannot be invited. `200` Thread | Handler |
| `GET /threads/{thread}/events` | History, oldest first. Paged | Handler |

**Create body**

```json
{
  "type": "post_report",
  "run": "a3f-0b2",
  "title": "Abusive reply",
  "body": "…",
  "target": {"kind": "reply", "id": "…"},
  "subject": null,
  "audience": null
}
```

`run` is required for `discussion`, `post_report` and `content_report`.
`target` is required for `post_report` and forbidden for the others. `audience`
is required for `staff_note` and forbidden for the others. `subject` is
`{"type": "run"|"item"|"course"|"user"|"enrolment", "ref": "…"}`, and optional
except where a type needs it _(a content report should name an item, assumed)_.
The forum asks Core for the Run's Course and Org (section 3).

**Search fields.** `type`, `status` (equality, `in`), `run`, `org`, `course`,
`author`, `assignee` (equality; `me` accepted), `created_at`, `due_at`,
`last_activity_at` (ranges), `overdue` (equality), `q` (title and body).
**Sort:** `-last_activity_at` (default), `due_at`, `-created_at`. Filters apply
inside what the caller may see, so they never widen it.

**Transitions** (`POST …/status`):

| From | To | Who | Needs |
|------|----|-----|-------|
| `open` | `in_progress` | Handler | Sets `acknowledged_at` |
| `open`, `in_progress` | `resolved`, `dismissed` | Handler | `resolution` (422 without) |
| `open`, `in_progress` | `withdrawn` | The author (reports, grievances) | None |
| `resolved`, `dismissed` | `open` | Handler | None |
| `open` | `locked`, `hidden`, `removed` | Moderator (discussions) | None |
| `locked`, `hidden` | `open` | Moderator | None |
| `open` | `closed` (and back) | Note handler | None |

Anything else is `409 invalid-transition`. A `removed` thread cannot change.

### 2.2 Replies

| Call | Purpose | Who |
|------|---------|-----|
| `GET /threads/{thread}/replies` | Replies, oldest first. Paged. Internal replies only for handlers | Whoever sees the thread |
| `POST /threads/{thread}/replies` | `{"body": "…", "internal": false}`. `201` Reply. `409 thread-closed` when the thread is not `open` or `in_progress` | Per data-model.md. `internal: true` only for handlers |
| `PATCH /replies/{id}` | `{"body": "…"}` of the caller's own reply in an open discussion, or of a note reply within the edit window. `If-Match` | The author |
| `POST /replies/{id}/status` | `{"status": "visible"\|"hidden"\|"removed"}` | Moderator of a discussion; handler of other types |

### 2.3 Attachments _(assumed)_

| Call | Purpose | Who |
|------|---------|-----|
| `POST /threads/{thread}/attachments` | `{"name", "content_type", "size_bytes", "sha256", "reply": "<id>"\|null}`. `201` Attachment and `upload`, a short-lived SignedUrl for one `PUT` | The thread's or reply's author |
| `GET /attachments/{id}` | The Attachment. `download` is a SignedUrl, only when `scan_status` is `clean` | Whoever sees the thread, or the internal reply |

Limits _(assumed)_: 10 MiB each, five per reply, PDF, PNG, JPEG and plain
text. The worker scans every file. `blocked` files are never served.

### 2.4 Reference and the caller

| Call | Purpose |
|------|---------|
| `GET /thread-types` | The five types, their allowed statuses and deadlines. Not paged |
| `GET /me/capabilities?run=` | What the caller may create and handle, in that Run or on the platform: `{"create": ["discussion", …], "handle": ["post_report", …]}`. For the UI, so it shows the right buttons. Not a security check |

### 2.5 Calls from Core

Service to service, with a client-credentials token _(assumed)_. Not for
browsers.

| Call | Purpose |
|------|---------|
| `POST /internal/erasures` | `{"user": "<id>"}`. Renames the User to `Deleted user`. `202`. Idempotent |
| `POST /internal/notes` | Creates one `staff_note` when a Run is rejected (decided 2026-12-17, [api.md](../api.md) section 3). Body `{run, author, audience, title, body}`: `author` is the User who rejected, `audience` the Run's authors. `201` with the thread id. Needs `Idempotency-Key`. Credential scope `forum.note`. The body shape, status and scope name are _(assumed)_ |

## 3. What the forum needs from Core

Core's side is [api-internal.md](../api-internal.md) (decided 2026-12-15;
the OpenAPI file `src/API/internal.json` is not built yet). One service
credential per calling service. Core does not publish a permission snapshot
for outages, so nothing here is cached beyond one request. The forum's own
audit trail stands. `grievance.create` is open to every signed-in User, so the
forum does not ask Core for it. `infraction.record` and the infraction record
itself are not in this API yet _(open)_.

| Need | Call to Core | Notes |
|------|--------------|-------|
| What may the caller do | `GET /users/me/permissions?names=post.read,post.create,post.moderate,report.handle,grievance.handle,infraction.record,run.write,run.approve,content.read,note.create,note.read,user.suspend` with the caller's token | Returns `{"items": [{"permission", "scope": {"type", "id"}}]}`, with roles expanded. The forum stores it as `forum.grants`. Never cached beyond the request |
| Where a Run sits | `GET /internal/runs/{run}/scope` with a service token | Returns the Run, Course and Org ids and the Run's `short` and `name`. The forum stores them on the thread |
| Display names | `POST /users/lookup`, service token | Returns `display_name` for the ids given. Needs a service permission _(assumed)_ |
| Notices | `POST /internal/notices` `{"user", "kind": "forum", "ref"}` | New Notice kind `forum`. The outbox drives it: a resolved report tells its reporter, and the poster is told what was done and why (scenario 07) |
| Erasure | Core calls `POST /internal/erasures` | Part of the `user.erasure` Job |

## 4. Audit

Every handler action is a `thread_event`: create, status, assign and
participants. The history is shown to handlers, not to the author. The forum
keeps its own trail and does not feed Core's audit log _(decided 2026-12-15)_.
Reads are not audited _(assumed)_. I think a handler's read of a grievance should be,
because it holds personal data. That needs a new event type, so it is a
question for review (section 6, point 4).

## 5. Errors specific to the forum

| `type` (suffix) | Status | When |
|-----------------|--------|------|
| `thread-closed` | 409 | A reply to a thread that is not `open` or `in_progress` |
| `invalid-transition` | 409 | A status change the table above does not allow |
| `target-not-found` | 422 | A report names a post that is not in this Run, or that the caller cannot see |
| `attachment-blocked` | 409 | The file failed the scan |
| `upload-too-large` | 413 | The declared size is over the limit |

A missing resolution, an over-long text, or a missing `run` is `422 validation`.

## 6. For review

1. The base path `/forum/api/v1`, and whether the forum shares the host with
   Core _(assumed)_.
2. `GET /users/me/permissions` as the way the forum learns grants. The
   alternative is a signed claim in the token, which goes stale.
3. Whether `display_name` may appear to anyone who sees a thread, including
   minors' names, as designed.
4. Whether handlers may read a grievance without it being audited. I think not.
