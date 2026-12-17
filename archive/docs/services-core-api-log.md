# Core API service: discussion log

**Status.** Draft, 2026-12-16. Written by Claude to start a discussion. Nothing here is decided, except where an item says _Decided_ and names its source.

**Purpose.** Pin down what the Core API service is, what it keeps, what leaves it, and what it must offer to other services. Source for the wider split: [docs/services-split.md](../../docs/services-split.md).

**Not checked.** No latency or load was measured. Table and endpoint counts below come from `src/schema.sql` and `src/API/api.json` as they stand today. The forum needs from Core are assumptions until you accept them.

## How to leave remarks

Write remarks as blockquote lines under the item they concern.

- `> BVR:` is a remark or question.
- `> BVR decision:` is your final call on the item.

List all of them with:

```
grep -n '^> BVR' archive/docs/services-core-api-log.md
```

Every item below has an empty `> BVR:` line. Add more lines if needed. Claude answers under the same item with `> CLAUDE:`.

## 1. Facts to start from

| Fact | Value | Source |
|---|---|---|
| API operations | 76 in 62 paths, 153 schemas | `src/API/api.json` |
| Biggest tags | Users 13, Runs 12, Enrolments 7, Role grants 5, Uploads 5, Question banks 5, Roles 4, Revisions 4 | `src/API/api.json` |
| Other tags | Orgs, Catalogue, Courses, Content, Settings (3 each), Consents, Audit (2 each), Jobs, Health (1 each) | `src/API/api.json` |
| Core tables | `app_user`, `user_org_verification`, `consent`, `notice`, `role`, `role_grant`, `org`, `course`, `run`, `enrolment`, `progress`, `attempt`, `certificate`, `question_bank`, `question_bank_item`, `upload`, `job`, `idempotency_key`, `platform_setting`, `audit_event` (partitioned by month) | `src/schema.sql` |
| Migrations | 10 dbmate files, baseline to seed settings | `src/migrations/` |
| Out of Core scope | Forum, grievances, quiz grading, public certificate verification, guardian and HEI flows | `docs/api.md` section 6 |
| Internal endpoint not in `api.json` | gated-auth, used by the content host | `docs/api.md` flow 3 |

> BVR:

## 2. What the Core API service is

Proposal _(assumed)_: Core API is the one authority for identity, consent, roles and permissions, catalogue, enrolment, progress, certificates and the audit trail. Workers (revision builds, question bank builds, erasure) share its database. The content host and the forum call it.

Options:
- **A. One Core process, one database.** Workers are a second process on the same codebase. This is today's design.
- **B. Core split into smaller services** (identity, catalogue, learning). Not recommended: erasure, permission checks and enrolment cross all of them, so a split means distributed transactions for little gain.

Recommended: A.

> BVR: Leaning towards B, for extensibility.  The same
> design can be well adopted to other similar
> structures with a fair degree of ease!  Your
> thoughts?

> CLAUDE: Extensibility is a good aim, but I would meet it inside one
> service first, so I still recommend A with firm module boundaries.
>
> - **Why not B now.** Erasure, enrolment and every permission check each touch
>   identity, roles, catalogue and learning in one transaction. As separate
>   services they need sagas or distributed transactions, plus a network hop
>   on every permission check. The cost starts on day one. The benefit comes
>   only if the parts really change at different speeds.
> - **How A stays extensible.** Build Core as a modular monolith: identity and
>   consent, roles and permissions, catalogue, learning, audit. Each module
>   owns its tables, exposes a small internal interface, and does not read
>   another module's tables directly. Then a module can be lifted out later
>   (for example identity, consent and audit, which other products can reuse)
>   without a rewrite.
> - **When to split.** On a real trigger: a module needs independent scaling,
>   a different team or compliance boundary owns it, or a second product wants
>   to reuse it. The forum already shows the pattern, since it is separate and
>   calls Core.
> - **Cost of A with modules.** A little discipline now, such as no
>   cross-module joins in application code. Worth checking in review.

> BVR: Sounds logical.  Can I separate out the
> (identity + rbac) as a micro/service?  Brief.

> CLAUDE: Yes. Identity plus RBAC is the best first split, and the module
> boundary from item 2 is what makes it possible. Three things to settle:
>
> - **Scope chain.** A grant covers its scope and everything below it (Run,
>   Course, Org). To check a permission, RBAC must know a Run's Course and Org.
>   Either the caller passes the chain with the question, or RBAC keeps a
>   copy of the tree. Passing it is simpler.
> - **Cross-cutting rules.** Erasure, suspension, consent and the audit trail
>   touch identity, so the service owns them with `pii_archive`. Enrolment
>   creates a `learner` grant, so Core calls RBAC in that transaction. Make
>   that one call, and make it fail closed.
> - **Cost.** One network hop per permission check. Cache grants with a short
>   lifetime, and decide how revoking a grant invalidates the cache (item 7).
>
> Do it when a second product needs it. Until then, keep it a module.

> BVR: Can there be a decoupling at “api” (code) level?
> So that, there can be ‘module(s),’ that can simply be
> lifted off with a ‘credit’ notice/header, as and when
> required?

> CLAUDE: Yes. This is the usual way to make a module liftable. The rules:
>
> - **One public interface per module**, in code, such as an `access` module
>   with `check(user, permission, scope_chain)`. Other modules call only that
>   interface, never its tables or internals. A lint rule enforces it.
> - **Two implementations of the same interface.** One runs in-process. The
>   other is a thin client over HTTP, generated from the module's OpenAPI
>   file. Moving the module out means swapping which one is wired in. No
>   caller changes.
> - **Self-contained folder.** The module has its own migrations, tables,
>   tests and `NOTICE` file, and does not join into another module's tables.
>   Each file carries a short licence and credit header.
> - **Credit.** The header names the origin and the licence. The repository is
>   MIT, but the licence is not decided for the API, so settle it before
>   anything is lifted out _(assumed)_.
>
> This costs a little in structure now: interfaces, no cross-module joins, and
> data passed in, not fetched from another module's tables.

> BVR: Oh, so this can be a stored function/procedure
> in the migrations itself?

> CLAUDE: Yes, it can, as a third implementation behind the same interface.
> We already put rules in the database (identity lock, `is_minor`, append-only
> tables), so it fits.
>
> - **For.** It runs in the same transaction as the caller, so Enrolment and
>   the `learner` grant stay atomic. It is fast, with no network hop. Any
>   service that shares the database can call it, in any language. It ships
>   with the module's migrations.
> - **Against.** Logic in SQL is harder to test, review and debug, and the
>   module is tied to one PostgreSQL. Lifting it into its own service later
>   then needs an HTTP wrapper over the function and its own database.
>   Permissions on the function matter too: `commons_app` gets `EXECUTE`
>   and nothing on the tables behind it.
> - **My suggestion.** Use it only for small, pure, hot checks, such as
>   `access_check(user, permission, scope_chain)`. Keep the code-level
>   interface as the contract, and let the function be one way to implement
>   it. Keep workflows, such as erasure, in code.

> BVR decision: Okay, it’s “one public interface per
> module,” and hot checks as stored functions in the
> DB, e.g. `access_check(user, permission,
> scope_chain)`.

## 3. What Core must keep as sole owner

- Users, names, emails, consent, suspension, erasure state.
- Roles, grants and every permission decision.
- The audit trail (`audit_event`), including reasons that must be saved with a state change.
- Run rejection reasons (audit finding C-05), saved on the Run in the same transaction as the state change.

Open question: does the forum write its own audit trail, or feed `audit_event` through Core? See item 8.

> BVR:

> BVR decision: The forum has its own audit trail.

## 4. Endpoints Core must add for other services _(assumed)_

Full list: [docs/forum/api.md](../../docs/forum/api.md) section 3.

| Endpoint | Used by | Purpose | In `api.json` now |
|---|---|---|---|
| `GET /users/me/permissions` | Forum | What the caller may see and do, per scope | No |
| `GET /internal/runs/{run}/scope` | Forum | Org and Course of a Run, for visibility | No |
| `POST /users/lookup` | Forum | Display names for ids | No |
| `POST /internal/notices` | Forum | Send a Notice to a user | No |
| `POST /internal/erasures` | Forum | Core tells the forum to erase, or the forum reports done | No |
| `GET /internal/gated-auth` | Content host | Check protected file access | No (described in flow 3) |

Questions:
- Should these live in `src/API/api.json` under an `Internal` tag, or in a second file (`src/API/internal.json`)?
- One service credential per caller (forum, content host), or one shared?

> BVR: I am rooting for `src/API/internal.json`.  Not
> sure though.  And cant understand the tradeoff
> between one service cred per caller vs one shared.
> Elaborate.

> CLAUDE: **File.** I agree with `src/API/internal.json`. The internal calls
> have a different audience (our own services), a different login (a service
> credential, not a user's OIDC token) and a different release pace. A
> separate file keeps them out of public client generators and public docs,
> and lets the two contracts be versioned alone. The cost is two files to
> generate and check, and shared schemas such as `Problem` need a common
> source. Item 11 is the same question.
>
> **Credentials.** The choice is between blast radius and effort.
>
> - **One per caller** (forum, content host). A leak or a retirement affects
>   one caller, which you revoke alone. The audit trail shows which service
>   acted. Each can be limited to its own endpoints: the forum could not call
>   `gated-auth`. Rotation is independent. The cost is more secrets to
>   create and rotate, which Terraform can manage.
> - **One shared.** One secret, simple to set up. But one leak exposes every
>   internal call, the audit trail cannot tell callers apart, and no caller
>   can be limited to less.
>
> Suggestion: one per caller, using short-lived tokens from the OIDC provider
> (client credentials) with an allow-list of endpoints per caller. This also
> answers audit finding C-19, bots with no non-interactive sign-in.

> BVR decision: `src/API/internal.json` and one service
> cred per caller.

## 5. Permissions and roles Core must add _(assumed)_

- New permissions: `post.read`, `grievance.handle`, `note.read`, `note.write`.
- New role: `grievance_officer`.
- These touch `docs/data-model.md`, the `role` seed migration, the Role table in `docs/api.md`, and `api.json`.

Questions:
- Is `grievance_officer` a platform-wide role only, or can it be scoped to an Org?
- Does `note.read` go to `platform_admin` by default?

> BVR: Grievances can be from learner to org, and from
> either to the platform (bugs?)  Also there can be
> grievances from platform to any user
> (forum-infractions?)  So, I am not very sure
> `grievance.handle` and `grievance_officer` put
> together cover that?  Suggest.

> CLAUDE: Not quite, and the cases are not all grievances. I would split them.
>
> - **Grievance** is a complaint by a User, learner or staff, **about** a party
>   that holds power over them: an Org, or the platform. It goes to the
>   handler for that party. So `grievance_officer` must be a scoped role, at
>   Org or at platform, and `grievance.handle` is checked at the scope the
>   grievance is **against**. An Org's officer handles complaints against that
>   Org. Complaints against the platform go to a platform-scope officer. A
>   complaint against the officer's own Org moves up to platform scope.
> - **Bugs** are not grievances. They are content problem reports or product
>   issues, which already have their own route.
> - **Infractions** (platform or moderator against a User, for forum conduct)
>   are a different case: the User is the subject, not the complainant. Add a
>   permission such as `infraction.record`, held by `forum_moderator` and
>   `platform_admin`. The User gets a Notice and may **appeal**, and the
>   appeal is a grievance handled by someone other than the person who
>   recorded it.
> - **Who may raise one.** Any signed-in User, so a `grievance.create` check
>   is needed for signed-in Users, apart from `post.create`.
>
> So: keep `grievance_officer` and `grievance.handle`, make both scoped (Org or
> platform), add `grievance.create` and `infraction.record`. This also answers
> forum gap G6, an Org-scoped officer who could not receive a grievance.
> `note.read` stays with `platform_admin` by default, as asked in the
> questions above.

> BVR decision: Accepted as proposed by CLAUDE above (rephrased by CLAUDE at
> BVR's request).
> - `grievance_officer` is a scoped role, at Org or at platform scope.
> - `grievance.handle` is checked at the scope the grievance is against. A
>   complaint against an Org goes to that Org's officer. A complaint against
>   the platform, or against the officer's own Org, goes to a platform-scope
>   officer.
> - New permissions: `grievance.create` (any signed-in User) and
>   `infraction.record` (`forum_moderator`, `platform_admin`).
> - An infraction is not a grievance. The User gets a Notice and may appeal,
>   and the appeal is a grievance handled by someone other than the recorder.
> - Bugs are not grievances. They use content problem reports or the product
>   issue route.
> - `note.read` goes to `platform_admin` by default.
> And inform the forum service discussion in session-B
> about it.

## 6. RBAC: keep in Core or split

Today the check is one indexed lookup in the same database, under 1 ms. A separate authz service adds about 1 to 3 ms on the same host and 2 to 10 ms across hosts (typical ranges, not measured). Lists and searches are the hard part: Core joins to grants today, and a split makes the API pass allowed ids into each query.

Recommended _(assumed)_: keep RBAC in Core. Put every check behind one internal interface. Expose "may this user do X on Y?" to other services. Split later if several services need checks while Core is down.

> BVR: Decipher from previous decision(s), and ask if
> still required.

> CLAUDE: Read from the earlier decisions, item 6 is mostly answered.
>
> - **Item 2 decision.** One public interface per module, and hot checks as
>   stored functions such as `access_check(user, permission, scope_chain)`.
>   So RBAC stays in Core, behind that one interface. This is the
>   recommendation above.
> - **Other services.** The forum asks Core "may this user do X on Y?"
>   through the internal API in `src/API/internal.json` (item 4), with one
>   credential per caller. The list and search joins stay in Core's database.
> - **Splitting later.** The item 2 notes already say identity plus RBAC can be
>   lifted out when a second product needs it. Nothing more is needed now.
>
> Left over: the 2 to 10 ms latency figures were never measured. They matter
> only if RBAC is ever split.
>
> **Is item 6 still required?** I suggest closing it with this decision:
> "RBAC stays in Core as a module behind the one public interface; split when
> a second product needs it." Items 8 and 11 are also answered by earlier
> decisions (the forum keeps its own audit trail; the internal file is
> `src/API/internal.json`). Shall I mark all three closed?

> BVR decision: CLOSED (inferred by CLAUDE from the item 2 decision, at BVR's
> request). RBAC stays in Core as a module behind the one public interface,
> with hot checks as stored functions such as `access_check(user, permission,
> scope_chain)`. Other services ask Core through `src/API/internal.json`.
> Identity plus RBAC may be lifted out when a second product needs it.

## 7. Cache and invalidation

Needed only if RBAC is split, or if the forum caches Core's permission answers. The forum caches per request today _(assumed)_.

Events that make an entry stale: a grant given or ended; a role's permissions edited; a user suspended or erased; a grant reaching `valid_to`.

Options:
- **A. Short expiry only** (30 to 60 s). Simple. An ended grant works for up to that time.
- **B. Message on each change, plus short expiry.** Near zero staleness. One more moving part. Recommended _(assumed)_ if a cache exists at all.

> BVR:

> BVR decision: CLOSED (inferred by CLAUDE, at BVR's request). Not relevant
> now. RBAC is not split (item 6) and the forum caches only per request, so no
> shared cache or invalidation is needed. Revisit if RBAC is split, or if a
> service starts caching Core's permission answers.

## 8. Audit across services

- Core's `audit_event` is partitioned by month and holds scope columns (`org_id`, `run_id`) so scoped auditors can filter.
- The forum has its own `thread_event` history.

Options:
- **A. The forum keeps its own trail only.** Simple. Two places to look.
- **B. The forum also sends events to Core, which writes `audit_event`.** One trail. Core must accept an internal write and the forum must retry on failure.
- Related: are handler reads of grievances audited at all?

> BVR:

> BVR decision: CLOSED (inferred by CLAUDE from the item 3 decision, at BVR's
> request). Option A. The forum keeps its own audit trail, and Core keeps
> `audit_event` for its own actions. No internal write endpoint for audit
> events is added. Whether handler reads of grievances are audited is a forum
> question, left to the forum design.

## 9. Failure behaviour: Core down

The forum must fail closed for private data when it cannot reach Core. The forum scenarios work this out: [docs/forum/scenarios/](../../docs/forum/scenarios/) once written.

Questions for Core:
- Should Core publish a cached permission snapshot the forum may serve for a short time during an outage?
- Which Core calls must be retried by the forum, and which are dropped?

> BVR: 

> BVR decision: DO NOT publish a cached permission
> snapshot.  It’d have legal implicaitons.  Outage is
> acceptable, for now.

## 10. Workers

Today: separate process, same database, SQS queue with a dead-letter queue for dispatch.

Options:
- **A. Keep in the Core codebase and database, as a separate deployment.** Recommended _(assumed)_.
- **B. Own service with its own API.** Only worth it if another service needs to start jobs.

The forum needs one Worker task: erasure of a user's forum data. Core would call `POST /internal/erasures` on the forum.

> BVR:

> BVR decision: CLOSED (inferred by CLAUDE from the item 2, item 4 and
> scheduling decisions, at BVR's request). Option A. Workers stay in the Core
> codebase and database, as a separate deployment. Their schedules are managed
> by Terraform. A worker may call other services only through the internal
> API with its own credential. Core calls `POST /internal/erasures` on the
> forum for forum data. Revisit if another service needs to start jobs.

## 11. Splitting `api.json` and `docs/api.md`

`docs/api.md` is about 2,000 lines. `src/API/api.json` has 76 operations. Adding internal endpoints grows both.

Options:
- **A. Keep one file each, add an `Internal` tag.**
- **B. Add a second internal file and doc** (`src/API/internal.json`, `docs/api-internal.md`), so public clients never see service endpoints. Recommended _(assumed)_.

> BVR:

> BVR decision: B

## 12. Work to do once items are decided

Nothing starts without your go-ahead. Likely order, docs first:

1. Update `docs/data-model.md` and `docs/api.md` for the new permissions, role and internal endpoints.
2. Add a seed migration for the new role and permissions.
3. Update `src/API/api.json` and re-run the checks (validate, refcheck, Redocly, Spectral).
4. Align `docs/services-split.md` with your decisions.

> BVR Decision: Yes.  Fork self and sub agents for
> subtasks.

> CLAUDE (2026-12-15): Docs steps done, following "docs first, src later".
> - Step 1: `docs/data-model.md` (Role table, notice kind `forum`, permission
>   notes) and `docs/api.md` (pointers, Notice kind, section 7 points 33 and
>   34). New `docs/api-internal.md` for the internal calls.
> - Step 4: `docs/services-split.md` aligned.
> - Not done: steps 2 and 3 (seed migration, `api.json`, `internal.json`),
>   which are `src/` work. They are listed in `HANDOVER.md` under "Pending in
>   src/".
> - Not touched: `docs/forum/` (session-B's). `docs/forum/README.md` still says
>   six permissions are proposed, and `grievance.handle` at platform scope.
>   Item 11 decision B and the open items 1, 2 and the grievance read audit
>   are unchanged.

