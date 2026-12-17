# Forum scenario gap log

**Status.** Draft, 2026-12-16. Written by Claude for the user to resolve together. Nothing here is decided, except where a `> CLAUDE:` line says a Core decision of 2026-12-15 applies.
The forum docs were aligned to those Core decisions on 2026-12-16 (README, data-model, api, F4). No gap was closed by editing the migrations, `api.json` or UI. What was said and done since this log was written is in [Since this log was written](#since-this-log-was-written).

## What was done

- Seven scenarios were written in [docs/forum/scenarios/](../../docs/forum/scenarios/README.md): F1 discussion, F2 post report, F3 content report, F4 grievance, F5 staff note, F6 erasure, F7 Core down.
- Each step was walked through `docs/forum/data-model.md`, `api.md`, `ui.md`, the six migrations in `src/forum/migrations/` and `src/forum/api/api.json`.
- Each step is marked **covered** (the design handles it), **assumed** (the design handles it only by an assumption that is not yet confirmed) or **gap** (the design does not handle it).

## Counts

| Severity | Gaps |
|----------|------|
| High | 9 |
| Medium | 14 |
| Low | 9 |
| Total | 32 |

High means a legal duty, the safety of personal data, or a feature that cannot work. Medium means a flow works but badly or only by assumption. Low means a small hole. Severity is my judgment.

## What was not checked

- Nothing was run. The migration tests (`run.sh`) were not re-run, and `api.json` was not changed.
- The scenarios were walked by reading the SQL and the docs, not by trying each step against a database.
- The audit items M1 to M6 from the earlier Opus audit were not re-read here. Some gaps may overlap with them.
- The legal figures (24 hours, 15 days, publication of the Officer) are not verified.
- The UI has no code yet, so UI steps were checked against `ui.md` only.

## Since this log was written

A record of the discussion after the first version of this log. Dates are those of the decisions. `session-A` is the other Claude session, where the Core API discussion ran.

### Events, in order

1. **Services split summary.** Written to [docs/services-split.md](../../docs/services-split.md). Core API, Workers, Content delivery and Forum. Only "the forum is a separate service" was marked decided at that point.
2. **Core API discussion log.** [services-core-api-log.md](services-core-api-log.md) was seeded and handed to session-A. You made your decisions there.
3. **Core decisions reached the forum.** Core docs were updated by session-A, including the new [docs/api-internal.md](../../docs/api-internal.md). On your go-ahead, session-B aligned the forum docs.
4. **Notes rules.** You decided them, session-A recorded them in Core's docs and passed them on, and session-B aligned the forum docs.
5. **This update.** You asked for the conversation to be recorded here. There were no `> BVR` remarks in this file at the time.

### Decisions that touch the forum

| Topic | Decision | Gaps |
|-------|----------|------|
| Grievance Officer | `grievance_officer` is a scoped role, Org or platform. `grievance.handle` is checked at the scope the grievance is against. A complaint against an Org goes to its officer. One against the platform, or the officer's own Org, goes to a platform-scope officer | G6 |
| Filing a grievance | `grievance.create`: any signed-in User. Not a granted permission | G8 |
| Infractions | Not grievances. `infraction.record` is held by `forum_moderator` and `platform_admin`. The User gets a Notice and may appeal. The appeal is a grievance handled by someone other than the recorder | G11, G12, G26 |
| Bugs | Not grievances. Content problem reports or the product issue route | none |
| Audit | The forum keeps its own trail. It does not feed Core's `audit_event` | G2, G23 |
| Internal calls | `src/API/internal.json`, one service credential per calling service | G1 |
| Permission checks | One public interface per module. Hot checks as stored functions, e.g. `access_check(user, permission, scope_chain)`. RBAC stays in Core | G1 |
| Outage | Core publishes no permission snapshot. An outage is acceptable for now. No cache beyond one request | G7 |
| Workers | Stay in Core's codebase and database, as a separate deployment. Core calls `POST /internal/erasures` on the forum | G20 |
| Note audience | The author defines it. The author and audience read, and reply while the note is open | G4 |
| Editing | Only one's own writing, within 5 minutes (a setting), by the database clock. Then a correction is a new reply. Covers notes and note replies. Grievance and report text stays locked | G28 |
| `note.read` | `platform_admin` by default | G5 |

### What was changed

- **Forum docs:** `README.md`, `data-model.md`, `api.md`, `ui.md` (notes row), `scenarios/F4-grievance.md`, `scenarios/F5-staff-note.md`. `forumcheck.py` passed afterwards (18 endpoints, 201 examples).
- **Not changed:** `src/forum/` (migrations, `api.json`), `src/API/internal.json` (not built), F1 to F3, F6 and F7.
- **Committed:** nothing.

### Out of date in `src/forum/`

- The row-level security still tests three fixed note audiences (`authors`, `moderators`, `admins`).
- There is no edit window and no per-note reply rule.
- A grievance without a Run cannot store the Org it is against.
- There is no infraction record or appeal flow.

### Still open

- Are a handler's reads of grievances audited? (G23)
- Which Core calls does the forum retry, and which does it drop? (G7, G16)
- Where is an infraction stored, and does the forum record it?
- Who is told of a new thread, and through which Core call? (G1)
- Notes, each only assumed so far: a `note.create` permission; `platform_admin` reads audited; moderator hide and legal erasure outside the window; an "edited" mark with no history; audience as people, roles or both; who may change the audience; whether discussion posts follow the window.

### Suggested order _(my suggestion, not decided)_

Decide the High gaps first. Then `data-model.md` and the migrations, then `api.md` and `api.json`, then the UI. Docs before `src/`.

## How to leave remarks

Write your remarks as blockquote lines that start with `> BVR:`, directly under the gap they are about. Use `> BVR decision:` for the final call. Every gap below has an empty `> BVR:` line to start with.

```
    > BVR: your remark, in as many lines as you want.
    > BVR decision: option 2.
```

Find them all with:

```
grep -n '^> BVR' archive/docs/forum-scenario-gap-log.md
```

Only lines that start with `> BVR` are yours. I will put my replies in lines that start with `> CLAUDE:`, so the two never mix. A gap is resolved when it has a `> BVR decision:` line.

## Coverage by scenario

Steps not listed are covered. A = assumed, G = gap (the number is the gap below).

| Scenario | Step                           | Mark                                              |
|----------|--------------------------------|---------------------------------------------------|
| F1       | 1 to 4, 7                      | covered                                           |
| F1       | 5 (Notice to the author)       | A, G32                                            |
| F1       | 6 (edit)                       | covered, G3 for reported posts                    |
| F1       | alt: reply hidden              | G2                                                |
| F1       | alt: Run ends or is taken down | G19                                               |
| F1       | alt: delete own post           | G28                                               |
| F1       | alt: minor                     | G30                                               |
| F2       | 1 (reason)                     | G18                                               |
| F2       | 2, 4, 5, 7                     | covered                                           |
| F2       | 3 (notify moderators)          | G1                                                |
| F2       | 6 (hide, warn)                 | G2, G26                                           |
| F2       | 8 (tell the poster)            | G10                                               |
| F2       | 9 (tell the reporter)          | A                                                 |
| F2       | alt: moderator is the poster   | G12                                               |
| F2       | alt: unlawful content          | G17                                               |
| F2       | alt: edit after report         | G3                                                |
| F2       | alt: two reports               | G25                                               |
| F2       | alt: appeal                    | G11                                               |
| F3       | 1 to 3, 5, 6                   | covered (item ref is not checked against Core: A) |
| F3       | 4 (notify authors)             | G1                                                |
| F3       | 7                              | A                                                 |
| F3       | alt: authors do nothing        | G27                                               |
| F3       | alt: blocked file              | G29                                               |
| F4       | 1, 3, 6, 8, 9                  | covered (deadlines are A, legal to confirm)       |
| F4       | 2 (Run or Org)                 | G6                                                |
| F4       | 4 (notify, receipt)            | G1, G21                                           |
| F4       | 5 (acknowledge)                | G9                                                |
| F4       | 7 (invite)                     | G13                                               |
| F4       | 10 (Notice)                    | A                                                 |
| F4       | alt: missed deadline           | G9                                                |
| F4       | alt: unhappy                   | G11                                               |
| F4       | alt: about the Officer         | G12                                               |
| F4       | alt: suspended                 | G8                                                |
| F4       | alt: minor                     | G30                                               |
| F4       | any read by a handler          | G23                                               |
| F4       | report on deadlines            | G31                                               |
| F5       | 1, 3, 4 (read), 5, 6, 7, 8     | covered (the whole type is a proposal)            |
| F5       | 2 (audience)                   | G4                                                |
| F5       | 2 (subject scope)              | G5                                                |
| F5       | audience told                  | G1                                                |
| F5       | alt: typo                      | G28                                               |
| F5       | alt: access request            | G22                                               |
| F6       | 1, 2, 3, 4                     | covered                                           |
| F6       | 5 (reports, grievances kept)   | A                                                 |
| F6       | files, free text, subject refs | G14                                               |
| F6       | open threads, handlers         | G15                                               |
| F6       | completion, restore            | G20                                               |
| F6       | Notice to erased User          | G16                                               |
| F7       | 1 to 4, 8                      | G7                                                |
| F7       | 5, 6 (outbox)                  | G16                                               |
| F7       | stale grants                   | A, G24                                            |
| F7       | deadline clock                 | A                                                 |

## Gaps

Ordered by severity, then by scenario.

### G1. Nobody knows who to notify when a thread is created

**Severity:** High  
**Scenario and step:** F2 step 3, F3 step 4, F4 step 4, F5 step 4  
**What is missing:** The outbox row `thread.created` carries only the ref and type. The worker must find the people who hold `report.handle`, `run.write`, `grievance.handle` or `note.read` in the thread's scope. Those grants live in Core. api.md section 3 has no call that lists them, so no handler can be told that work arrived.  
**Affected files:** api.md section 3; `outbox` in `20261216000300_thread.sql`; api.json (no Core calls are in it)

**Options**
1. Add a Core call `POST /internal/notices` that takes a permission and a scope instead of a user, and lets Core fan out.
2. Add a Core call that lists users holding a permission in a scope. The worker then sends one Notice each. **(recommended)**
3. No push. Handlers poll the queue. Weakest for a 24-hour deadline.

> CLAUDE: Core now has `api-internal.md`, and `access_check(user, permission, scope_chain)` is a stored function (decided). Neither lists the holders of a permission in a scope. Option 2 still needs a new internal call, and `internal.json` is not built. Still open.

> CLAUDE (2026-12-16): `grievance.handle` is now scoped, and a complaint against an officer's own Org goes to a platform officer. So the holder lookup must follow the scope the grievance is *against*, not the Run alone.

> BVR:

### G2. Moderation of a reply, and edits, leave no history

**Severity:** High  
**Scenario and step:** F1 alt flow (hide a reply), F2 step 6, F2 alt (edit after report)  
**What is missing:** `thread_event` records only `create`, `status`, `assign`, `participants` of a thread. Hiding or removing a reply, editing a post or reply, and adding an internal reply write no event. A reply has no `moderated_by`. Scenario 07 says to keep moderation logs as evidence.  
**Affected files:** data-model.md (tables, `thread_event`); `thread_event.action` check and `reply_before_update` in `20261216000300_thread.sql`; api.md section 4

**Options**
1. Widen the `action` list: `reply_status`, `edit`, `reply_edit`, and write them from triggers on `reply` and `thread`. **(recommended)**
2. Only add `moderated_by` and `moderated_at` columns to `reply`. Simpler, but keeps no history of reversals.
3. Feed Core's `audit_event` instead (README, open question 3).

> BVR:

### G3. The author can edit a post after it is reported

**Severity:** High  
**Scenario and step:** F2 alt flow (poster edits after the report)  
**What is missing:** A discussion's author may edit it while it is `open`, with no edit history. A reported post can change under the moderator, and the evidence is lost. The report stores only a pointer to the post, and `target.excerpt` is read live.  
**Affected files:** data-model.md (rules the database enforces); api.md section 1 (`target.excerpt`); `thread_before_update`, `reply_before_update`

**Options**
1. Copy the reported text into the report at creation (a `target_snapshot` column). **(recommended)**
2. Keep an edit history table for posts and replies.
3. Block edits to a post that has an open report.

> CLAUDE (2026-12-16): Notes now have a 5-minute edit window. Whether discussion posts follow it is open. A window would narrow this gap but not close it, because a report can arrive within the window.

> BVR:

### G4. A note can only be written to an audience the author belongs to

**Severity:** High  
**Scenario and step:** F5 step 2 and alt flow (author writes to moderators)  
**What is missing:** `forum_can_create` for `staff_note` requires `forum_is_handler`, which for `moderators` needs `run.approve` and for `admins` needs `user.suspend`. An author with `note.write` cannot address the moderators or the admins. The ledger cannot carry a message upward, which is what a communication ledger is for.  
**Affected files:** data-model.md (Who may do what); `forum_can_create` and `forum_is_handler` in `20261216000400_rls.sql`

**Options**
1. Let `note.write` address any audience at or above the writer's. The author then cannot read a note they wrote, unless the author is in the audience (already true after role loss). **(recommended)**
2. Keep the rule, and add an escalation path outside notes.
3. Drop audiences and use one audience per scope.

> CLAUDE: Decided 2026-12-15 and 16: the author defines the audience. That removes the fixed audiences and the "author must belong to it" rule, so the gap is closed in principle. Not built. The data model, migrations and `api.json` still use the three fixed audiences. Whether the audience is people, roles or both is open.

> CLAUDE (2026-12-17): Also decided: a Run rejection creates a `staff_note` from the rejecting User to the Run's authors, through `POST /internal/notes`. Documented in `docs/forum/`, not built. It needs an audience of named people or of a role on one Run, which the current row-level security cannot express.

> BVR:

### G5. A note about a Course, User or Enrolment has no scope

**Severity:** High  
**Scenario and step:** F5 step 2, alt flow (note about a Course)  
**What is missing:** Scope columns come from `run`. The create body has only `run`. `subject` is free text. A note about a Course, an Org, a User or an Enrolment has no `run_id`, so only platform grants match it. Scoped authors and moderators never see it. Also, `GET /internal/runs/{run}/scope` is the only scope lookup, so the forum cannot find the Course or Org of an Enrolment or User.  
**Affected files:** api.md section 1 (create body) and section 3; api.json `CreateThread`; `thread_scope` check in `20261216000300_thread.sql`

**Options**
1. Add `course` and `org` to the create body, and a Core scope lookup per subject type. **(recommended)**
2. Allow only `run` and `course` subjects at scope level, and make User and Enrolment notes platform only.
3. Accept the limit: notes are platform only.

> CLAUDE (2026-12-16): Creating a note would need a scoped `note.create` _(assumed)_, because there is no note yet. This does not give a Course, User or Enrolment note a scope. Still open. With author-defined audiences, reading may no longer depend on scope, but creating does.

> BVR:

### G6. An Org-scoped Grievance Officer cannot receive a grievance

**Severity:** High  
**Scenario and step:** F4 step 3 and alt flow (no Run named)  
**What is missing:** The design says `grievance.handle` may be platform or Org scoped (README, open question 1). A grievance with no Run has no `org_id`, and the form (ui.md) has no Run field. `forum_has` then matches platform grants only. The Org officer never sees it.  
**Affected files:** README.md open question 1; ui.md (`/grievances/new`); `forum_is_handler` in `20261216000400_rls.sql`

**Options**
1. Decide one platform Officer. Say so in the README and drop Org scope for `grievance.handle`. **(recommended)**
2. Add an Org picker to the grievance form, and store `org_id` without a Run.
3. Route by the complainant's Org membership, looked up in Core.

> CLAUDE: Decided 2026-12-15: a scoped role (Org or platform). `grievance.handle` is checked at the scope the grievance is against, so option 2 (an Org picker, Org id without a Run) is the matching design. The forum docs now say so. Not done in the migrations, `ui.md` or `api.json`. A complaint about the officer's own Org goes to a platform-scope officer.

> CLAUDE (2026-12-16): Option 1 (one platform Officer), recommended above, is superseded by your decision.

> BVR:

### G7. Core down: no degraded mode and no problem type

**Severity:** High  
**Scenario and step:** F7 steps 1 to 4, 8  
**What is missing:** Every request needs a Core call for grants. Run creation needs another for scope. The new-user display name needs a third. No problem type means "Core unavailable" (the `ProblemType` list ends at `internal`, and no operation lists 503). The spec does not say which actions may run without Core. A grievance needs only the caller's identity, so it could, but the 24-hour clock is the forum's, not Core's.  
**Affected files:** api.md sections 1, 3, 5; api.json `ProblemType` and responses; data-model.md (Limits, grants not cached)

**Options**
1. Add `upstream-unavailable` (503, `Retry-After`) and a rule: file a grievance and read own threads without grants; everything else 503. **(recommended)**
2. Cache grants for a short time (30 to 60 seconds). Faster, but stale for revocations. Data-model.md rules this out today.
3. Fail everything with `internal`.

> CLAUDE: Core decided 2026-12-15 that it publishes no permission snapshot for outages, so option 2 (a short grant cache) is out. Options 1 and 3 remain. The retry-or-drop rule per Core call is still open.

> CLAUDE (2026-12-16): You also said an outage is acceptable for now. I suggest lowering this to Medium, and keeping only the problem type and the retry rules. Your call.

> BVR:

### G8. A suspended or erased User cannot file or follow a grievance

**Severity:** High  
**Scenario and step:** F4 alt flow (suspended complainant), F6 step 1  
**What is missing:** `user-suspended` applies to every forum call (api.md section 1). A learner suspended by a moderator, or whose erasure is pending, cannot complain about it, or read an answer to a grievance filed earlier. This is the case where a grievance matters most.  
**Affected files:** api.md section 1 (Authentication); api.json problem `user-suspended`

**Options**
1. Let `POST /threads` of type `grievance` and the reads of the caller's own grievances pass for suspended Users. **(recommended)**
2. Keep the block, and route suspension complaints through Core.
3. Leave as is and document it.

> CLAUDE (2026-12-16): `grievance.create` is open to every signed-in User. It does not say whether a suspended User may file, so this stays open.

> CLAUDE (2026-12-17): Decided: a suspended User may file and follow their own grievances (relayed by session-C). `docs/forum/` `api.md`, F4 and F6 now say so. This is option 1 for suspended Users. Erasure-pending Users are not covered, so that part stays open. Not built in `src/forum/`.

> BVR:

### G9. The 24-hour and 15-day rules are only partly enforced

**Severity:** High  
**Scenario and step:** F4 steps 5, 6 and alt flow (missed deadline)  
**What is missing:** (1) `acknowledged_at` is set only by a status change. A public reply by the Officer does not set it. (2) The `overdue` filter looks at `due_at`. A missed `ack_due_at` is not found. (3) No reminder or breach event exists in the outbox kinds. (4) A resolved grievance has no record that it was late.  
**Affected files:** data-model.md (Statuses); api.md section 2.1 (search `overdue`); `thread_before_update` and the `outbox.kind` check in `20261216000300_thread.sql`

**Options**
1. Set `acknowledged_at` on a handler's first public reply too. Add `ack_overdue` to the search. Add outbox kinds `thread.ack_due_soon` and `thread.overdue`. **(recommended)**
2. Keep status-only acknowledgement, and add only the search filter and kinds.
3. Leave the clock to the Officer and add nothing.

> BVR:

### G10. The poster's Notice has no content and no safe place to point

**Severity:** Medium  
**Scenario and step:** F2 step 8  
**What is missing:** A Notice is `{user, kind: forum, ref}`. The poster cannot open the private report, so the `ref` leads to a 404. The "what was done and why" text exists only in the resolution of the private thread. `thread.status` has no recipients and no resolution in its payload.  
**Affected files:** api.md section 3 (Notices) and 6; README open question 5; ui.md review point 4; `thread_after_write`

**Options**
1. Notice carries a short text and links to the post, never to the report. The worker builds it from the resolution. **(recommended)**
2. Invite the poster as a participant so the link works. Reveals the report thread.
3. Tell the poster only the outcome, with no reason.

> BVR:

### G11. A resolved grievance cannot be reopened by its complainant, and a reopened one is not re-timed

**Severity:** Medium  
**Scenario and step:** F4 alt flow (unhappy complainant), F2 alt flow (appeal)  
**What is missing:** Only a handler reopens (`resolved` to `open`). The trigger clears `closed_at`, but `due_at` stays, so a reopened grievance is at once overdue or keeps an old clock. No appeal route exists (scenario 07).  
**Affected files:** api.md section 2.1 (Transitions); `thread_before_update`

**Options**
1. Complainant may reopen once within N days. A reopen sets a new `due_at`. **(recommended)**
2. Handler-only reopen, with a new `due_at`. Appeal handled by a second handler.
3. Leave as is.

> CLAUDE (2026-12-16): An appeal against an infraction is now a grievance with a different handler. That covers infractions only, not reopening a resolved grievance.

> BVR:

### G12. No recusal when the handler is the subject

**Severity:** Medium  
**Scenario and step:** F2 alt flow (moderator is the poster), F4 alt flow (complaint about the Officer)  
**What is missing:** Scenario 07 says to route a report about a moderator to another moderator or an `org_admin`. `forum_is_handler` is true for every holder of the permission, including the poster or the person complained about. They see the thread and its internal replies.  
**Affected files:** scenario 07; `forum_is_handler`, `forum_thread_visible` in `20261216000400_rls.sql`

**Options**
1. Add a rule in the policy: the author of the target post cannot be a handler of the report. **(recommended)**
2. Check in the service only, and let an `org_admin` take over.
3. Accept and rely on process.

> CLAUDE (2026-12-16): Decided for one case: an appeal is never handled by the person who recorded the infraction. Reports about a moderator and complaints about the Officer are still open.

> BVR:

### G13. Participants are invited without the complainant's say

**Severity:** Medium  
**Scenario and step:** F4 step 7, F2 (poster invited)  
**What is missing:** A handler may invite up to ten Users, any id. The invitee sees the complainant's text, files and name. The complainant is not asked or told. For a grievance about a moderator this can reveal the complainant to that person.  
**Affected files:** api.md section 2.1 (participants); data-model.md (Who may do what)

**Options**
1. Participants see only a named part: a handler quote, not the thread. **(recommended)**
2. Require the complainant's consent per invitee.
3. Forbid participants on grievances.

> BVR:

### G14. Erasure leaves free text, user refs and files

**Severity:** Medium  
**Scenario and step:** F6 steps 4 and 5, alt flows (free text, files, notes)  
**What is missing:** `forum_anonymise_user` renames only. Post and reply bodies may hold personal data. Attachments (ID scans) stay. `subject_ref` of a `user` or `enrolment` subject stays. README open question 2 covers only the grievance body.  
**Affected files:** data-model.md (Display names and erasure); `forum_anonymise_user` in `20261216000500_cleanup.sql`

**Options**
1. On erasure, redact the User's reports and grievances and queue their files for purge. Keep discussion text. **(recommended)**
2. Redact everything the User wrote.
3. Keep all, and rely on the retention rule once legal sets it.

> BVR:

### G15. Open threads of an erased User or handler

**Severity:** Medium  
**Scenario and step:** F6 alt flows (open grievance, erased assignee)  
**What is missing:** A grievance by an erased User stays open with no one to answer. A thread assigned to an erased handler stays assigned. `thread_event` shows `Deleted user` as actor. Nothing reassigns or closes.  
**Affected files:** data-model.md; `forum_anonymise_user`

**Options**
1. On erasure, close the User's open threads as `withdrawn` and unassign threads of an erased handler. **(recommended)**
2. Only unassign, and leave the User's threads.
3. Leave as is.

> BVR:

### G16. The outbox has no retry state, and Notices are not idempotent

**Severity:** Medium  
**Scenario and step:** F7 steps 5 and 6, F6 alt flow (Notice to erased User)  
**What is missing:** `outbox` has `sent_at` only. No attempt count, last error, next try or dead-letter. A Notice to an erased User fails for ever. A retry after a timeout may send twice. api.md does not say the Notice call takes an `Idempotency-Key`.  
**Affected files:** `outbox` in `20261216000300_thread.sql`; api.md section 3

**Options**
1. Add `attempts`, `last_error`, `next_attempt_at` and a `failed` state. Use the outbox id as the `Idempotency-Key`. **(recommended)**
2. Use the key only, and cap retries in the worker.
3. Leave to the worker.

> BVR:

### G17. Post reports have no deadline, though removal timelines may apply

**Severity:** Medium  
**Scenario and step:** F2 compliance notes, alt flow (unlawful content)  
**What is missing:** Scenario 07 says IT Rules removal timelines apply. `thread_type` leaves `ack_hours` and `due_days` empty for `post_report`. No fast lane exists for unlawful content.  
**Affected files:** README.md (thread types); `thread_type` seed in `20261216000100_types.sql`; scenario 07

**Options**
1. Set deadlines after legal confirms. Add a flag `unlawful` on the report to use shorter ones. **(recommended)**
2. Leave empty and handle by process.
3. Same deadlines as a grievance.

> BVR:

### G18. A report has no reason field

**Severity:** Medium  
**Scenario and step:** F2 step 1  
**What is missing:** Scenario 07 lists reasons (abuse, copyright, privacy, other). The create body has `title`, `body`, `target` only. The UI says "a reason and a note". The reason cannot be filtered in the queue, or used for a fast lane.  
**Affected files:** api.md section 2.1 (Create body); ui.md (Inside a thread); api.json `CreateThread`; `thread` table

**Options**
1. Add a `reason` column and body field, with a check list in `thread_type`. **(recommended)**
2. Put the reason in `title` by convention.
3. Add `subject` of type `reason`.

> BVR:

### G19. The forum is not told when a Run ends or is taken down

**Severity:** Medium  
**Scenario and step:** F1 alt flow (Run taken down or ended)  
**What is missing:** Discussions stay open after the Run ends or an admin takes it down (scenario 12). Learners keep posting until their grants end. No event flows from Core to the forum.  
**Affected files:** api.md section 3; scenario 12

**Options**
1. Core calls a forum endpoint when a Run changes state, and the forum locks its discussions. **(recommended)**
2. The forum checks the Run's state on each write.
3. Do nothing, and let moderators lock.

> BVR:

### G20. The erasure call has no completion, and no undo

**Severity:** Medium  
**Scenario and step:** F6 alt flows (forum down, change of mind)  
**What is missing:** `POST /internal/erasures` returns 202. Core cannot learn that the forum finished. `forum_user_update` refuses rows with `erased_at`, but the worker policy may rewrite an erased row when it syncs names. There is no un-erase. The call is made after the grace period, so a restore is fine only if Core never calls early.  
**Affected files:** api.md section 2.5; `forum_user_worker` policy in `20261216000400_rls.sql`

**Options**
1. Add `GET /internal/erasures/{user}` for status, and a rule that the worker never touches an erased row. **(recommended)**
2. Fire and forget, with Core retrying until 202.
3. Add an un-erase call.

> CLAUDE (2026-12-17): Decided: no self-service erasure cancel. Only a `platform_admin` with server access can stop it, within `erasure_grace_period` (default `P7D`), before the forum is called. F6 says so now. Completion status of the forum call is still open.

> BVR:

### G21. The Grievance Officer is not published, and no receipt is specified

**Severity:** Medium  
**Scenario and step:** F4 steps 1 and 4  
**What is missing:** The IT Rules ask for the Officer's name and contact to be published _(legal to confirm)_. ui.md has no public page, and the forum needs sign-in. The receipt that carries the ref to the complainant is not in the Notice list.  
**Affected files:** ui.md (Screens); api.md section 3 (Notices)

**Options**
1. A public, unauthenticated page and endpoint for the Officer's contact. Add a `thread.created` Notice to the creator. **(recommended)**
2. Publish the contact in the platform UI footer only.
3. Leave to legal.

> BVR:

### G22. A person's right of access does not cover notes

**Severity:** Medium  
**Scenario and step:** F5 alt flow (access request)  
**What is missing:** A staff note about a User holds personal data of that User. The learner never sees it. The DPDP access path is not described. Also the note keeps the User id as subject after erasure.  
**Affected files:** data-model.md (What the forum does not hold); scenario 08

**Options**
1. Add an internal export call for a User's subject notes, used by the privacy officer. **(recommended)**
2. Make notes about Users out of scope of the forum.
3. Accept: legal decides.

> BVR:

### G23. A handler's read of a grievance is not audited

**Severity:** Medium  
**Scenario and step:** F4 steps 5 to 9  
**What is missing:** api.md section 4 says reads are not audited, and that I think a grievance read should be. It needs a new event type. It is also the review point 4 in api.md. Open since the design.  
**Affected files:** api.md sections 4 and 6; `thread_event.action` check

**Options**
1. Add an event `read` for grievances and notes, written by a trigger-safe function. **(recommended)**
2. Log reads in the service, not the database.
3. No audit.

> CLAUDE: Core decided 2026-12-15 that the forum keeps its own audit trail. This item (whether a handler's read is audited) is still open.

> CLAUDE (2026-12-16): Related: `platform_admin` reading a note would be audited _(assumed)_. An audited-read event could serve both.

> BVR:

### G24. A handler assigned the thread can lose the role

**Severity:** Low  
**Scenario and step:** F3 step 5, F7 alt flow (revoked role)  
**What is missing:** The service, not the database, checks that `assignee_id` holds the permission. A role revoked later leaves the thread assigned to someone who can no longer see it.  
**Affected files:** data-model.md (Handlers are told, not trusted)

**Options**
1. A worker job lists threads whose assignee lacks the grant and unassigns them. **(recommended)**
2. Check on read only.
3. Accept.

> BVR:

### G25. Two reports on one post are two threads

**Severity:** Low  
**Scenario and step:** F2 alt flow (two reporters)  
**What is missing:** No grouping, merge or count. The moderator decides twice.  
**Affected files:** `thread_target_*_idx`; api.md search fields

**Options**
1. Add `target` to the search and show a count in the queue. **(recommended)**
2. Merge the second report into the first as a reply.
3. Accept.

> BVR:

### G26. Resolving a report and acting on the post are separate calls

**Severity:** Low  
**Scenario and step:** F2 step 6  
**What is missing:** Hiding the post is a status change on the discussion or reply, and needs `post.moderate`. The report only holds a text resolution. No structured "action taken", and no way to record a warning to the poster. A holder of `report.handle` without `post.moderate` cannot act.  
**Affected files:** api.md section 2.1; `forum_is_handler`

**Options**
1. Add `action` to the resolution (`none`, `hidden`, `removed`, `warned`) and apply it in one call. **(recommended)**
2. Keep the two calls.
3. Make the two permissions always go together.

> BVR:

### G27. A content report has no deadline and no escalation link

**Severity:** Low  
**Scenario and step:** F3 alt flow (authors do nothing)  
**What is missing:** No due date. A learner who gets no answer files a grievance, with no link between the two threads.  
**Affected files:** README.md (types); `thread_type`

**Options**
1. Add a related thread field on `grievance`. **(recommended)**
2. Give `content_report` a soft due date.
3. Accept.

> BVR:

### G28. An author cannot delete a post, and records cannot be corrected

**Severity:** Low  
**Scenario and step:** F1 alt flow (delete own post), F5 alt flow (typo)  
**What is missing:** A discussion, report, grievance and note have no author delete. A wrong note cannot be corrected.  
**Affected files:** data-model.md (Who may do what)

**Options**
1. Author may retract a discussion (status `removed` by the author). **(recommended)**
2. Allow a correction reply that supersedes.
3. Accept.

> CLAUDE (2026-12-16): Decided for notes and note replies: the author edits within 5 minutes, then corrects with a new reply. Deleting a post, and correcting grievances and reports, are still open.

> BVR:

### G29. A blocked attachment tells nobody

**Severity:** Low  
**Scenario and step:** F3 alt flow (scan fails)  
**What is missing:** The worker sets `scan_status` `blocked`. No outbox kind exists for it, so the uploader does not know their evidence was refused.  
**Affected files:** `outbox.kind` check; api.md section 2.3

**Options**
1. Add `attachment.blocked` and a Notice. **(recommended)**
2. Show the status in the UI only.
3. Accept.

> BVR:

### G30. Minors: names and guardians

**Severity:** Low  
**Scenario and step:** F1 alt flow (minor posts), F4 alt flow (minor complainant)  
**What is missing:** Open already (README question 6, api.md review point 3). Minors' display names show to the whole Run. Whether a guardian is told or must consent is not set.  
**Affected files:** README.md; scenario 03

**Options**
1. Decide with the guardian work (decision 14). **(recommended)**
2. Hide minors' names behind a generic name.
3. Accept.

> BVR:

### G31. No report on deadline performance

**Severity:** Low  
**Scenario and step:** F4 compliance notes  
**What is missing:** Nothing counts grievances acknowledged or disposed in time. The UI states "no statistics page".  
**Affected files:** ui.md (Not built)

**Options**
1. A read-only query or view for the privacy officer. **(recommended)**
2. Build later.
3. Accept.

> BVR:

### G32. No way to follow a thread or mute notifications

**Severity:** Low  
**Scenario and step:** F1 step 5  
**What is missing:** Every reply sends a Notice to the author. No subscribe, no mute, no digest.  
**Affected files:** ui.md (Not built); api.md section 3

**Options**
1. Add a per-thread mute for the author. **(recommended)**
2. Defer, and use Core's Notice preferences.
3. Accept.

> BVR:

## Known open items, not counted as gaps

These were already open in the design. The scenarios only confirmed them.

- Retention is empty for every type except `discussion` (keep). Nothing is deleted. README open question 2.
- Grievance deadlines of 24 hours and 15 days are assumed. Legal to confirm.
- `staff_note` as a thread type was my proposal. You have since decided rules for notes in the forum. You have not said in so many words that the type is accepted.
- ~~Whether the forum feeds Core's audit log.~~ Decided 2026-12-15: it keeps its own.
- Attachment types, sizes and the bucket. README open question 4.
