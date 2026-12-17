# Forum service

**Design draft, 2026-12-16. Not yet decided or built.** Items marked
_(assumed)_ are my assumptions and need confirmation. Everything here is a
design under `docs/`. Nothing is implemented in `src/`.

The forum is a separate service from the platform (Core). It was put out of
scope of the platform API on 2026-12-10, and its scope was set on 2026-12-11:
one service for four cases. This folder designs its database, its API and its
UI, as [HANDOVER.md](../../HANDOVER.md) open item 9 asks. The rules in
[conduct.md](../conduct.md), [conduct-migrations.md](../conduct-migrations.md)
and [conduct-ui.md](../conduct-ui.md) apply.

## What is here

| File | Content |
|------|---------|
| [data-model.md](data-model.md) | Thread types, statuses, who sees what, row-level security, retention and erasure |
| [migrations.md](migrations.md) | How the forum database is built and checked. The SQL is in [src/forum/migrations/](../../src/forum/migrations/), the dump in [src/forum/schema.sql](../../src/forum/schema.sql) |
| [api.md](api.md) | The forum API, and what the forum needs from Core. The OpenAPI 3.2 file is [src/forum/api/api.json](../../src/forum/api/api.json) |
| [api-json-build.md](api-json-build.md) | How `api.json` is generated and checked |
| [ui.md](ui.md) | The forum screens, the links from the platform UI, and the stub data plan |
| [scenarios/](scenarios/README.md) | Seven forum scenarios (F1 to F7) that test this design. Their gaps are in [archive/docs/forum-scenario-gap-log.md](../../archive/docs/forum-scenario-gap-log.md) |

## Scope

One service holds five kinds of thread (the first four were decided on
2026-12-11, the fifth is proposed):

| Type | What it is | Who sees it |
|------|------------|-------------|
| `discussion` | A post in a Run, with replies | Run members |
| `post_report` | A report on a post (scenario 07) | The reporter and the forum moderators |
| `content_report` | A content problem report, for example missing captions (scenario 10) | The reporter and the Run's authors |
| `grievance` | A private complaint to the Grievance Officer (scenario 07) | The complainant and the Grievance Officer |
| `staff_note` | An internal note about a record, for staff only _(proposed, assumed)_ | Staff, by audience |

All five are one shape: a thread, replies, a type, a status, an assignee, a due
date and a resolution. Visibility, roles, deadlines and retention are set per
type, and visibility defaults to private.

**Not in the forum.** Security breach incidents (scenario 09) stay in the
private ticket tracker. The rejection reason of a Run stays on the Run in
Core, so it is saved with the state change (audit finding C-05).

## Decisions and assumptions

Decided earlier:

- A separate service, with its own API (api.md section 5.8).
- One service for four cases, private by default (2026-12-11).
- The platform UI only links to it (2026-12-15). So the forum has its own UI.
- The forum shows `display_name`, never the legal name (data model, User).

Proposed here, and not yet decided:

1. **Its own database** and its own deployment, with no shared tables. Core ids
   are stored without foreign keys.
2. **Row-level security (RLS)** on every table that holds threads, as a safety
   net under the service's own checks. Core tells the forum what the caller may
   do. The forum stores it for the transaction and the policies read it.
3. **`staff_note` is a fifth type** in the forum, instead of a separate notes
   service.
4. **Permissions and a role from Core.** The forum asks Core for these
   permissions. Three exist today: `post.create`, `post.moderate`,
   `report.handle`. The rest were decided for Core on 2026-12-15 (see
   [services-core-api-log.md](../../archive/docs/services-core-api-log.md),
   item 5, and Core's role table in [data-model.md](../data-model.md)):

   | Permission | Held by | Use |
   |------------|---------|-----|
   | `post.read` | learner, author, course_moderator, forum_moderator, org_admin | Read discussions of a Run, report a post |
   | `grievance.handle` | new role `grievance_officer`, scoped at Org or platform | Handle grievances. Checked at the scope the grievance is against |
   | `grievance.create` | every signed-in User. Not a granted permission | File a grievance, or an appeal |
   | `infraction.record` | forum_moderator, platform_admin | Record an infraction against a User |
   | `note.create` | _(assumed)_ | Create a note |
   | `note.read` | the author and the audience, per note. `platform_admin` as audited oversight _(assumed)_ | Read internal notes |
   | `note.reply`, `note.write` | per-note rules: author and audience reply while open. Only the author edits, within 5 minutes | Reply to, and edit, a note |
   | `content.read` | already exists | Report a content problem |
   | `run.write`, `run.approve`, `user.suspend` | already exist | Decide who handles a content report or reads a note of each audience |

   Notes follow per-note rules, not role grants (decided 2026-12-15 and 16):
   the author defines the audience. See [data-model.md](data-model.md),
   section 2. An infraction is not a grievance. The User gets a Notice and
   may appeal. The appeal is a grievance, and someone other than the recorder
   handles it. Bugs are not grievances. They are content problem reports or
   the product issue route.

   Core's role table is data (api.md, `PUT /roles/{name}`), so adding them is
   a data change, not a code change. `post.create` also goes to the staff roles
   that may reply (the forum moderator already has `post.moderate`).
5. **Names and notices go through Core.** The forum gets display names with
   `POST /users/lookup`, and asks Core to send Notices. See [api.md](api.md),
   section "What the forum needs from Core". Core's side is in
   [api-internal.md](../api-internal.md). The internal calls will be in
   `src/API/internal.json` (decided 2026-12-15, not built yet), with one
   service credential per caller.
6. **The forum keeps its own audit trail** (`thread_event`) _(decided
   2026-12-15)_. It does not feed Core's `audit_event`. Core does not publish a
   permission snapshot for outages, so the forum caches nothing beyond one
   request.

## Open questions

1. ~~Is the Grievance Officer one person for the platform, or one per Org?~~
   Decided 2026-12-15: a scoped role, at Org or platform. A complaint against
   an Org goes to that Org's officer. A complaint against the platform, or
   against the officer's own Org, goes to a platform-scope officer.
2. The grievance deadlines (acknowledge in 24 hours, dispose in 15 days) are
   the IT Rules 2021 figures _(assumed; legal to confirm)_. Retention for every
   type is left empty until legal advice, as for audit events.
3. ~~Does the forum write its own audit trail, or feed Core's?~~ Decided
   2026-12-15: its own. Still open: is a handler's read of a grievance
   audited? And which Core calls does the forum retry, and which does it
   drop?
4. File attachments: types and sizes are assumed (api.md). Where do the files
   live? A bucket of the forum's own is assumed.
5. Should a learner's report on a post tell the poster? The design tells the
   poster only what was done and why, as scenario 07 says, through a Notice
   when the report is resolved.
6. Guardians of minors (decision 14, future). Minors post under a display name.
   Whether a minor's grievance needs a guardian is open.
