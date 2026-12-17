# Forum data model

Companion to [README.md](README.md). The SQL is in
[src/forum/migrations/](../../src/forum/migrations/), so this page says what each table is for and why,
and does not repeat every column. Items marked _(assumed)_ need confirmation.

## Tables

```mermaid
erDiagram
    THREAD_TYPE ||--o{ THREAD : "sets rules for"
    THREAD ||--o{ REPLY : has
    THREAD ||--o{ ATTACHMENT : has
    REPLY ||--o{ ATTACHMENT : has
    THREAD ||--o{ THREAD_EVENT : "history of"
    THREAD ||--o{ THREAD : "post_report targets"
    REPLY ||--o{ THREAD : "post_report targets"
    THREAD ||--o{ OUTBOX : "tells"
    FORUM_USER
```

| Table | Purpose | Rows are |
|-------|---------|----------|
| `thread_type` | The five types and their rules: reference prefix, whether a Run is required, visibility, allowed statuses, deadlines, retention | Seeded by a migration. The application cannot change them |
| `thread` | The opening post of every type, with status, assignee, deadlines and resolution | Created and updated. Never deleted by the application |
| `reply` | A message in a thread. May be internal (handlers only) | Created, edited by its author in an open discussion, hidden or removed by a handler |
| `attachment` | A file on a thread or reply, with a scan status | Created. Only the worker changes the scan status |
| `thread_event` | History: create, status, assign, participants | Written by triggers only. Never changed |
| `outbox` | Messages for Core (Notices) and for the file store (purges) | Written by triggers. Read by the worker |
| `forum_user` | The display name of every User who appears in a thread | Upserted. Never holds a legal name |

Ids of Users, Runs, Courses and Orgs belong to Core and have no foreign key
here. The forum stores the Run, Course and Org ids on every thread that has a
Run, because the policies need all three to match a role scope.

## Thread types

| | `discussion` | `post_report` | `content_report` | `grievance` | `staff_note` |
|---|---|---|---|---|---|
| Reference | `DIS-2026-000001` | `RPT-…` | `CPR-…` | `GRV-…` | `NOT-…` |
| Run required | yes | yes | yes | no | no |
| Points at | nothing | `target_thread_id` or `target_reply_id` | `subject_type` and `subject_ref` (an item, for example) | optional `subject` | `subject` (run, course, user, enrolment) |
| Acknowledge within | none | none | none | 24 hours _(assumed)_ | none |
| Dispose within | none | none | none | 15 days _(assumed)_ | none |
| Retention | keep | none yet | none yet | none yet | none yet |

"None yet" means no figure is confirmed, so nothing is deleted. Legal advice
decides, as for audit events and `pii_archive`.

## Statuses

One list for all types: `open`, `in_progress`, `resolved`, `dismissed`,
`withdrawn`, `locked`, `hidden`, `removed`, `closed`. Each type allows a few:

| Type | Allowed statuses |
|------|------------------|
| `discussion` | `open`, `locked`, `hidden`, `removed` |
| `post_report`, `content_report`, `grievance` | `open`, `in_progress`, `resolved`, `dismissed`, `withdrawn` |
| `staff_note` | `open`, `closed` |

`resolved`, `dismissed`, `withdrawn`, `removed` and `closed` are final for the
clock: they set `closed_at`. Going back to `open` clears it. `removed` is
permanent.

```mermaid
stateDiagram-v2
    direction LR
    [*] --> open
    open --> in_progress: handler takes it
    in_progress --> resolved: handler, with a resolution
    in_progress --> dismissed: handler, with a resolution
    open --> resolved: handler, with a resolution
    open --> dismissed: handler, with a resolution
    open --> withdrawn: the author
    in_progress --> withdrawn: the author
    resolved --> open: handler reopens
    dismissed --> open: handler reopens
```

Discussions move `open`, `locked`, `hidden`, `removed` by a moderator only.
A resolution is required for `resolved` and `dismissed`. The database refuses
the change without it.

## Who may do what

The forum asks Core for permissions (see [api.md](api.md)). A permission has a
scope: a Run, a Course, an Org or the platform. A grant at a wider scope
covers the narrower ones. A **handler** is the person who works the thread.

| Type | Creates with | Handler holds | Reads (besides handler) | Replies |
|------|--------------|---------------|-------------------------|---------|
| `discussion` | `post.create` on the Run | `post.moderate` | `post.read` on the Run. Hidden and removed: the author and handlers only | `post.create` or `post.moderate`, while `open` |
| `post_report` | `post.read` on the Run | `report.handle` | The reporter and invited participants | Anyone who sees it, while `open` or `in_progress` |
| `content_report` | `content.read` on the Run | `run.write` | The reporter and invited participants | The same |
| `grievance` | Any signed-in User (`grievance.create`, not granted) | `grievance.handle`, at the scope the grievance is against | The complainant and invited participants | The same |
| `staff_note` | `note.create` _(assumed)_ | The author and the audience, per note | The author and the audience. `platform_admin` has `note.read` as audited oversight _(assumed)_ | The author and the audience (`note.reply`), while the note is `open` |

A grievance is **against** an Org or the platform _(assumed: the form asks for
an Org, and no Org means the platform; the thread stores that Org id with or
without a Run)_. An Org's `grievance_officer` handles complaints against that
Org. A complaint against the platform, or against the officer's own Org, goes
to a platform-scope officer. An **appeal** against an infraction is a
grievance. The handler is never the person who recorded the infraction.
Where the infraction itself is stored is open: the forum has no record type
for it yet. `note.read` is decided for `platform_admin` only.

**Run rejection** _(decided 2026-12-17)_. A Core Job has the forum create one
`staff_note` from the rejecting User to the Run's authors, and the authors
answer by replying. No `note.create` check applies, because the call comes from
Core with a service credential _(assumed)_. Each rejection starts a new thread
_(assumed)_.

**Notes** _(decided 2026-12-15 and 16, in Core's data-model.md)_. The author
defines the audience. `note.read` and `note.reply` are rules on one note, not
role grants: the author and the audience may read it, and may reply while it
is open. `note.write` (edit the note) is the author only. Each person edits
only their own writing, within 5 minutes of creating it (a setting, checked by
the database clock). After that, a correction is a new reply. This applies to
notes and note replies. Grievance and report text stays locked.

Not decided _(assumed in Core's data-model.md)_: a `note.create` permission;
`platform_admin` oversight with audited reads; moderator hiding and legal
erasure outside the window; an "edited" mark with no history; whether the
audience is people, roles or both; who may change the audience; whether
discussion posts follow the window. The first draft here had three fixed
audiences (`authors`, `moderators`, `admins`) tested by permission. That is
superseded and needs a new design (see the gap log, G4). A learner can be the
subject of a note and never reads it.

Other rules the database enforces (triggers):

- A thread's type, Run, Course, Org, author, audience, subject and target never
  change.
- Only a handler changes the status, the assignee, the participants, the
  deadlines and the resolution. The author may withdraw a report or a
  grievance, and may edit an open discussion.
- The text of a thread is changed only by its author. A grievance or report
  text cannot be edited at all: it is a record. A note, and a reply to it, is
  edited only by its author, within the edit window (5 minutes, a setting).
- A report names a post in the same Run, and one the reporter can see.
- Replies marked `internal` are seen by handlers only, so a handler can think
  aloud without showing the complainant.

**Handlers are told, not trusted.** Whether `assignee_id` holds a person who
really has the permission is checked by the service, not the database, because
the grants live in Core.

## Row-level security

Every table that holds thread content has RLS on: `thread`, `reply`,
`attachment`, `thread_event`, `outbox` and `forum_user`. It is a safety net
under the service's own checks. It stops a forgotten filter from showing a
private grievance. It does not stop a compromised service, which can set any
user.

**The context.** At the start of every transaction the service asks Core what
the caller may do and stores it:

```sql
SELECT set_config('forum.user_id', '<uuid>', true),
       set_config('forum.grants', '[{"permission": "post.read", "scope_type": "run", "scope_id": "<uuid>"}]', true);
```

The `true` makes it local to the transaction, so a pooled connection never
carries one caller's context to the next. If nothing is set, no row is visible
and no write passes.

**Roles.**

| Role | Subject to RLS | Used for |
|------|----------------|----------|
| `forum_app` | yes | The API process. Cannot delete anything |
| `forum_worker` | no, it has an allow-all policy | The worker: outbox, scans, cleanup, erasure |
| the owner | no | Migrations, and the trigger functions that write history |

Login users are made by the infrastructure code, as in
[conduct-migrations.md](../conduct-migrations.md).

**Policies.** The rules sit in four SQL functions, used by every policy and by
the tests: `forum_is_handler`, `forum_thread_visible`, `forum_can_create` and
`forum_can_reply`. A reply, an attachment and a history row are visible only
when their thread is, because each policy selects the thread, and that select
is filtered by the thread policy. There are no tables that list participants
separately: participants are an array on the thread, so no policy refers to
another table that refers back.

**Limits.**

- The tables do not use `FORCE ROW LEVEL SECURITY`. The trigger functions run
  as the owner so that a learner who replies can still cause a history row and
  an outbox row. The application role is not the owner, so RLS applies to it.
  A test checks that it owns nothing and cannot bypass RLS.
- Policies cannot see the old and new values of an update. Rules about which
  column a person may change are triggers, as listed above.
- Grants are as fresh as the call to Core. The forum does not cache them
  across requests _(assumed)_.

## Display names and erasure

`forum_user` holds a User id and a `display_name`. It is filled from Core
(`POST /users/lookup`). A signed-in caller may add only their own row. The
worker fills the others.

When Core erases a User, it calls the forum. `forum_anonymise_user` renames
the User to "Deleted user" and records `erased_at`. Posts and replies stay
and show that name _(assumed, as in data model, Retention)_. Reports and
grievances stay until their retention ends, because the platform may need them
as a record. Whether a grievance body must be redacted at erasure is open
(README, open question 2).

## Retention and cleanup

`forum_cleanup_expired()` is for the worker and runs hourly with the other
worker tasks (schedules are Terraform, decided 2026-12-15). It deletes closed
threads past the type's `retention_days`, queues their files for removal, and
deletes sent outbox rows older than 30 days. With no retention set, it deletes
no thread.

## What the forum does not hold

- Legal names, dates of birth, emails, APAAR ids. Only a User id and a
  display name.
- Course or Run content.
- Breach incidents.
- A copy of Core's role grants.
