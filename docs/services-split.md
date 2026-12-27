# Services split: summary

This note sums up the discussion of how to split the platform into services. It is a proposal, except where a section says it is decided. Aligned with the user's decisions of 2026-12-15 (`archive/docs/services-core-api-log.md`). Nothing here changes the code.

Status of the sources: the grouping, the authz cost and the cache points come from the session Q&A. The forum design is a draft in [forum/](forum/README.md).

## 1. What is decided

- The forum is a separate service from Core. Decided 2026-12-15 (HANDOVER.md, decisions).
- The forum holds posts, post reports, content problem reports and grievances, private by default. Breach incidents are not in it.
- The UI stays in `src/ui/`.
- Core is one service, built as modules. Each module has one public interface
  in code, and hot checks are stored functions, such as
  `access_check(user, permission, scope_chain)`. Identity plus RBAC may be
  lifted out later, when a second product needs it.
- RBAC stays in Core. There is no cache or invalidation to design now.
- The forum keeps its own audit trail. Core writes `audit_event` for its own
  actions.
- Core publishes no permission snapshot for the forum to use in an outage. An
  outage is acceptable for now (legal implications).
- Workers stay in Core's codebase and database, as a separate deployment, on
  Terraform-managed schedules.
- Internal calls are in a separate file, `docs/api-internal.md` (later
  `src/API/internal.json`), with one service credential per calling service.
- `grievance_officer` is a scoped role. `grievance.create` is open to every
  signed-in User. `infraction.record` goes to `forum_moderator` and
  `platform_admin`. `post.read` and the note permissions are new. Notes are
  ruled per note, with a short edit window. See
  [data-model.md](data-model.md), Role.

Everything else below is a proposal.

## 2. Proposed groups _(assumed)_

Split only where load, failure or data sensitivity really differs.

| Service | Owns | Key tables | Talks to |
|---|---|---|---|
| Core API | Identity, consent, RBAC, catalogue, enrolment, attempts, certificates | `app_user`, `role`, `role_grant`, `run`, `enrolment`, `attempt`, `certificate`, `audit_event` | Forum, Workers, Content delivery |
| Workers | Revision and question bank builds, erasure, scheduled tasks | none of its own; uses Core's database | Core (same database), Forum (erasure) |
| Content delivery | Web server and CDN for course files | none | Core (asks before serving protected files) |
| Forum | Posts, reports, grievances, staff notes | `thread`, `reply`, `attachment`, `thread_event`, `forum_user` | Core (permissions, names, notices, erasure) |

Workers may stay in the Core codebase and run as a separate process with access to Core's database. That is a separate deployment, not a true microservice.

Later, only if needed:

| Candidate | Split when |
|---|---|
| Notifications (email, Notices) | Several services send them |
| Audit log intake | The forum and others must write to one trail, or retention needs separate storage |
| Assessment (question banks, attempts) | Exams bring sharp load peaks or stricter security |
| Authz | Other services must check permissions while Core is down |

Do not split identity, consent, enrolment or certificates from each other. Erasure and permission checks cross all of them. A split would mean distributed transactions for little gain.

## 3. Where notes fall _(assumed)_

Notes sit in the forum, as a fifth thread type (`staff_note`) with staff-only visibility. `staff_note` is my proposal, not a user decision.

| Kind of note | Where it lives | Why |
|---|---|---|
| Run rejection reason | Core, on the Run | It must be saved with the state change. This fixes audit finding C-05 without waiting for the forum |
| Review discussion, learner removal, takedown discussion | Forum | A conversation about a record. It may lag without blocking anything |
| HEI verification remarks | Core for now, in `notes_json` | Verification is not fully designed |
| Identity correction and suspension case notes | Forum | Core's audit log still records the required reason |

If staff notes must be physically apart from learner-facing posts, make Notes its own service next to the forum, with the same rules for asking Core. That is only worth it for sensitive identity or verification notes.

## 4. Rules between services

1. Each service owns its data. No other service reads its tables.
2. Core is the single authority for users and permissions.
3. Core ids are stored in the forum as plain values with no foreign key. The forum does not verify them against Core's tables. It asks Core when it needs to know.
4. Erasure and suspension are published to every service that holds personal data. Core calls the forum's erasure endpoint (service scope `forum.erase`).
5. Names and notices go through Core: `POST /users/lookup` for display names, and `/internal/notices` to send Notices.
6. A service that cannot reach Core fails closed for private data. See [forum/scenarios/](forum/scenarios/) once written.

## 5. The forum and row-level security

- The forum has its own database and its own deployment, with no shared tables.
- Core tells the forum what the caller may see. The forum sets `forum.user_id` and `forum.grants` per transaction. The policies filter on these. If nothing is set, no rows come back.
- RLS covers `thread`, and also replies, attachments, history and the search index. Each follows the visibility of its thread.
- Writes are checked too (`WITH CHECK`).
- Staff notes are their own thread type, never a reply on a learner-visible thread.
- The forum does not use FORCE RLS, because SECURITY DEFINER triggers write the history and outbox rows. This differs from the first idea in the session (FORCE). See [forum/migrations.md](forum/migrations.md).
- RLS is a safety net against forgotten filters. It does not protect against a compromised service.

## 6. Splitting authz out (RBAC)

The question was whether RBAC can be its own service. It can. The roles and grants are two tables (`role`, `role_grant`). I would not split it yet.

Cost per request (rough figures from typical setups, nothing measured here):

| Case | Added per request |
|---|---|
| Today: indexed lookup in the same database | Under 1 ms |
| Authz service, same host | About 1 to 3 ms |
| Authz service, separate host, same region | About 2 to 10 ms |
| Cached answer in the API | Close to 0, but an ended grant works until the cache expires |

Where it hurts:
- **Content files.** One page with many files means many checks. Caching is nearly unavoidable.
- **Lists and searches.** Today the database joins to grants. After a split the API fetches the caller's allowed ids and passes them into the query. That is fine for few grants and poor for broad or very large sets. Filtering after the query breaks pagination.
- **Availability.** If authz is down, every protected request fails.

Database cost:
- The lookups are the same, run elsewhere. Caching can reduce them.
- A separate database adds a pool, backups and monitoring. A separate schema on the same server avoids most of that.
- `role_grant.user_id` and `granted_by` would lose their foreign keys to `app_user`.
- Creating something and granting a role on it would no longer be one transaction. Grant audit entries would need their own path.

Suggested approach _(assumed)_: keep RBAC in Core. Put every check behind one internal interface. Expose "may this user do X on Y?" for the forum and notes. The forum gets one authority and Core keeps its local joins. A later split is then cheaper.

Split it when several services need checks while Core is down, or authz must scale or release on its own.

## 7. Same host plus cache, and invalidation

The user's reading, which I confirmed: on the same host with a cache, single checks would not be noticeable. The extra work is invalidation, and it falls on writes, not on each check. Lists and searches still pay for passing allowed ids.

| Approach | Extra work per check | Extra work per change | Staleness |
|---|---|---|---|
| Expire after a short time (30 to 60 s) | None | None | Up to that time |
| Authz tells the API to drop the entry | None | One message per change | Near zero, unless a message is lost |
| API asks "has this changed?" | A call to authz | None | Zero, but the cache saves little |

Suggested _(assumed)_: send the message on each change, and keep a short expiry in case one is lost.

Events that make an entry stale:
- A grant given or ended.
- A role's permissions edited. This affects every holder.
- A user suspended or erased. This happens in Core, so Core must tell authz.
- A grant reaching its `valid_to`. Nothing is written at that moment, so no message fires. For a learner, the worker ends the Enrolment shortly after. The entry must expire no later than `valid_to`.

With several API instances, each with its own cache, each needs the message. Or they share one cache.

## 8. What the forum needs from Core _(assumed)_

Full list: [forum/api.md](forum/api.md), section 3. In short:

- New permissions: `post.read`, `grievance.handle`, `note.create` _(assumed)_,
  `note.read` (oversight). `note.reply` and `note.write` are rules on one note.
- New role: `grievance_officer`.
- Endpoints Core must offer or call: `/users/me/permissions`, `/internal/runs/{run}/scope`, `/users/lookup`, `/internal/notices`, `/internal/erasures`.
- Grievance deadlines of 24 hours to acknowledge and 15 days to dispose come from the IT Rules. Legal to confirm.

## 9. Open decisions (user)

Answered 2026-12-15: 3 (RBAC stays in Core), 4 (no cache now), 5 (the forum keeps its own trail), 6 (the Core changes are accepted, with the grievance changes in section 1) and 7 (Workers are a separate deployment). Still open: 1 and 2, and whether handler reads of grievances are audited (a forum question).

1. Is the forum a separate app and database as drafted? (The service is decided. The shape of the draft is not.)
2. Do staff notes live in the forum as `staff_note`, or in their own service, or stay in Core?
3. Keep RBAC in Core behind one interface, or split it now?
4. Cache invalidation: message plus short expiry, or expiry only?
5. Does the forum write its own audit trail, or feed Core's `audit_event`? Are handler reads of grievances audited?
6. Accept the Core changes in section 8.
7. Are Workers a separate deployment, or part of the Core process?

## 10. Not decided or not measured

- No latency was measured. Figures in section 6 are typical ranges.
- No deployment, hosting or network layout is chosen.
- The later candidates (notifications, audit intake, assessment) are not scheduled.
- How the forum behaves when Core is down is being worked out in the scenarios.

## 11. Content search

Content search finds material inside Runs, such as a page, a slide or a moment in a video, by meaning and by keyword. It is separate from catalogue search (`POST /courses/search`), which finds Courses.

It is built in the [pgdb](https://github.com/coe-dsai-tilp/pgdb) repository. Version 0.1.0 shares Core's database. It is being revamped so that search is an independent service with its own database, like the forum.

Core stays the authority for content and permissions. Not decided yet:

- How search gets content and changes from Core.
- How search knows what a caller may see.

The details will be in pgdb once decided.
