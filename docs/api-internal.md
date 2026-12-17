# Internal API

**Draft, 2026-12-15.** The calls between our own services: the forum, the
content host and the workers. They are not for public clients, so they are
kept out of [api.md](api.md) and out of `src/API/api.json`. The OpenAPI file
for them will be `src/API/internal.json` _(decided 2026-12-15; not yet built)_.
Rules, objects and errors not repeated here are those of api.md sections 1 to 3.
Items marked _(assumed)_ need confirmation.

Background: [services-split.md](services-split.md), and the decisions in
`archive/docs/services-core-api-log.md`. The forum's own side is in
[forum/api.md](forum/api.md).

## 1. Who calls

| Caller | Calls | Needs |
|--------|-------|-------|
| Forum | the permission, scope, lookup and notice calls below | one service credential |
| Content host | `GET /internal/gated-auth` | one service credential |
| Workers | Core's database directly, and the forum's erasure call | one service credential for the forum call |

## 2. Service credentials _(decided 2026-12-15)_

- **One credential per calling service.** The forum and the content host do
  not share one. A leak or a retirement affects one caller, the audit trail
  shows which service acted, and each credential is limited to its own calls.
- Each is a short-lived token from the OIDC provider (client credentials)
  _(assumed)_. Each has an allow-list of the calls it may make. A call outside
  it gets `403 forbidden`.
- A service credential is not a User. It holds no role grants. Its allow-list
  is the only permission it has _(assumed)_.
- The private network is a second layer, not a replacement for the token.
- Credentials are created and rotated by Terraform, outside this repository.

## 3. Failure rules

- A service that cannot reach Core fails closed for private data. The forum
  scenarios work out the detail.
- Core does not publish a permission snapshot for use during an outage
  _(decided 2026-12-15, because of legal implications)_. An outage is
  acceptable for now. So nothing here is cached beyond one request.
- Which calls the forum retries, and which it drops, is left to the forum
  design.

## 4. Calls

| Call | Used by | Purpose | Permission |
|------|---------|---------|------------|
| `GET /users/me/permissions?names=…` | Forum | What the caller may do, per scope. Uses the caller's own token | Signed in |
| `GET /internal/runs/{run}/scope` | Forum | Org, Course and Run ids, and the Run's `short` and `name` | Allow-list: forum |
| `POST /users/lookup` | Forum | Display names. With a service token it returns `display_name` only, never `name` | Allow-list: forum |
| `POST /internal/notices` | Forum | Send a Notice of kind `forum` to a User | Allow-list: forum |
| `GET /internal/gated-auth` | Content host | Check access to a protected file (api.md flow 3) | Allow-list: content host |

`GET /users/me/permissions` and `POST /users/lookup` sit on public paths and
also work for signed-in Users. They are listed here because the forum is their
only service caller _(assumed)_. `POST /users/lookup` for a User is in api.md
section 5.1.

A `suspended` User may file and follow their own grievances in the forum
_(decided 2026-12-17)_. So `GET /users/me/permissions` answers them too, with an
empty list, and marks them suspended _(the response shape is assumed)_.

### `GET /users/me/permissions`

Query `names`: a comma-separated list of permission names. The response lists
the permissions the caller holds, with roles expanded, and the scope of each
grant:

```json
{"items": [{"permission": "post.read", "scope": {"type": "run", "id": "…"}}]}
```

The forum keeps this for one request and never longer. Core checks each
permission with the stored function `access_check(user, permission,
scope_chain)` behind its one public interface _(decided 2026-12-15)_.

### `GET /internal/runs/{run}/scope`

```json
{
  "run": {"id": "…", "short": "a3f-0b2", "name": "Jan 2027 batch"},
  "course": {"id": "…", "short": "intro-signals", "code": "a3f", "title": "Introduction to Signals"},
  "org": {"id": "…", "name": "…"}
}
```

An unknown Run is `404 not-found`.

### `POST /internal/notices`

```json
{"user": "6f1c…", "kind": "forum", "ref": "…"}
```

Creates a Notice of kind `forum` (data model, notice) for that User. The text
is made by Core from `kind` and `ref`, so the forum sends no personal data
_(assumed)_. Returns `201`. Needs `Idempotency-Key`, since the forum retries
from its outbox.

## 5. Calls from Core

Core calls the forum, not the other way round. These are the forum's endpoints,
described in [forum/api.md](forum/api.md).

| Call | When | Credential scope |
|------|------|------------------|
| `POST /internal/erasures` on the forum | The `user.erasure` Job runs | `forum.erase` _(assumed)_ |
| `POST /internal/notes` on the forum | A Run is rejected (api.md section 3). Body `{run, author, audience, title, body}`, returns the thread id. Needs `Idempotency-Key` _(assumed)_ | `forum.note` _(assumed)_ |

## 6. Audit

Core writes `audit_event` for its own actions only. The forum keeps its own
trail, `thread_event` _(decided 2026-12-15)_. So there is no internal call for
writing audit events. A service credential's calls are audited in Core as
actions by the service, with the service name in `detail` _(assumed)_.
