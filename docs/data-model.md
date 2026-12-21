# Data model

**Proposal.** Supersedes [data-model-v1.md](data-model-v1.md), which is kept for
history (this file was `data-model-v2.md`). Nothing here is decided except where it cites a decision in
[architecture.md](architecture.md) or a point the author stated in review.
Items marked _(assumed)_ are my assumptions and need confirmation.

Proposed store: PostgreSQL, in ap-south-1 (decision 1 in architecture.md).
Content (course bundles, question banks, uploads, certificates) lives in
private S3 in the same region. The database holds keys, hashes and metadata.

## What changed from v1

| Topic | v1 | v2 |
|-------|----|----|
| Operative unit | Course owns content; Run is an offering | **Run** is the operative unit for content, quizzes and audit. **Course** is a thin identity. Its current Runs are derived from Run status |
| Content | `module` and `item` tables | A **bundle** (ZIP) in S3 carrying its own manifest. No `module` or `item` tables |
| Item identity | `item_id` FK | A stable string `item_id` from the manifest, checked by membership in the current revision's `item_ids` |
| Versioning | Open question | `run.revisions`, an append-only array of patches and hot-fixes. Learners get the current revision. Org discipline, not platform freeze |
| Approval | Not modelled | A permission, `run.approve`, held by the `course_moderator` role. Authors get both roles by default, so self-approval is the default |
| Roles | Enum on Role grant | A `role` table: named collectors of permissions. RBAC now, ABAC-ready |
| Item ids | UUID FK | Short hex ids `ccc-rrr-ii`, platform-wide unique for now |
| Schedule | Not modelled | Per item `{starts_at, ends_at}` timestamps. Weeks are a UI notion |
| Quizzes | Questions in `item.body` | Separate versioned **question bank**. The bundle holds only a descriptor |
| Authoring | ZIP only | ZIP, or a git forge commit built into the bundle |
| Moderation | Gap | `forum_post` and `report` added |
| Role scopes | course, run, org, platform | course, run, org, platform _(course restored)_ |

Everything else (User, Role grant, Consent, Org, `user_org_verification`,
Certificate, AuditEvent, the constraints and the design notes of 2026-12-08)
carries over from v1 unchanged, and is restated below so this file stands
alone.

## Overview

One identity table, **User**, serves learners, creators and moderators. A
**Role grant** links a User to a role and a scope. The same User can be an
author in one Run and a learner in another.

```mermaid
erDiagram
    USER ||--o{ ROLE_GRANT : holds
    ROLE ||--o{ ROLE_GRANT : defines
    USER ||--o{ CONSENT : records
    USER ||--o{ NOTICE : receives
    USER ||--o{ ENROLMENT : makes
    USER ||--o{ USER_ORG_VERIFICATION : "verified by"
    ORG ||--o{ USER_ORG_VERIFICATION : verifies
    ORG ||--o{ ROLE_GRANT : "scope of"
    ORG ||--o{ COURSE : floats
    COURSE ||--o{ RUN : "offered as"
    COURSE ||--o{ ROLE_GRANT : "scope of"
    COURSE ||--o{ QUESTION_BANK : "bank versions"
    QUESTION_BANK ||--o{ QUESTION_BANK_ITEM : lists
    RUN ||--o{ ROLE_GRANT : "scope of"
    RUN }o--o{ QUESTION_BANK : "revisions reference"
    RUN ||--o{ ENROLMENT : has
    RUN ||--o{ ITEM_HIDE : "hides items"
    USER ||--o{ ITEM_HIDE : "hides or lifts"
    ENROLMENT ||--o{ ATTEMPT : produces
    ENROLMENT ||--o{ PROGRESS : tracks
    ENROLMENT ||--o| CERTIFICATE : earns
    RUN ||--o{ FORUM_POST : hosts
    FORUM_POST ||--o{ REPORT : "reported in"
    USER ||--o{ FORUM_POST : writes
    USER ||--o{ AUDIT_EVENT : "acts in"
    ORG ||--o{ AUDIT_EVENT : "scope of"
    RUN ||--o{ AUDIT_EVENT : "scope of"
    USER ||--o{ UPLOAD : creates
    RUN ||--o{ UPLOAD : "bundle for"
    COURSE ||--o{ UPLOAD : "bank for"
    UPLOAD ||--o| JOB : "used by"
    USER ||--o{ JOB : starts
    RUN ||--o{ JOB : "built by"
    COURSE ||--o{ JOB : "bank built by"
```

`FORUM_POST` and `REPORT` are the intended shape of the separate forum
service (see forum_post below). `PLATFORM_SETTING` and `ROLE` have no links
beyond those shown.

Reading it: an Org floats a **Course**, which is an identity. Its current Runs
are derived from Run status. Each **Run** (T1, T2, T3 ...) is operative: it has its own
author, source, content, quizzes, enrolments and certificates. The Course
archive is the query "Runs of this Course". A Run's content is a bundle, with
patches and hot-fixes appended to its `revisions` array. Attempts and progress
refer to items by a string `item_id`, not by a foreign key.

## Entities

Types are indicative. The SQL is in `src/migrations/` (see
[conduct-migrations.md](conduct-migrations.md)), where the User table is
`app_user`. Every table also has `id` (UUID), `created_at` and
`updated_at`, unless it is append-only (then no `updated_at`).

**`meta` everywhere** _(decided 2026-12-17)_. Every entity also has a `meta`
column (jsonb, `{}` by default) for minor matters, so developers can move
while the design is still maturing.

- It is indexed with GIN _(the index type is assumed)_.
- A field that settles moves to its own column.
- No secrets. Personal data only if erasure also removes it. On an
  append-only table it is set at insert _(both assumed)_.

### User

| Field                 | Type        | Notes                                                        |
|-----------------------|-------------|--------------------------------------------------------------|
| `oidc_subject`        | text, unique| Identity from the OIDC provider (decision 3)                 |
| `legal_name`          | text, null  | The name returned by OIDC, taken at on-boarding. Null until on-boarding finishes. Locked after on-boarding (decision 4). See note 3 |
| `display_name`        | text        | Mandatory. The name shown to others. 1 to 64 characters _(assumed)_, with at least one letter, so never a number alone: `Alpha123` is allowed, `123` is not. Not unique, not locked. Personal data. See note 5 |
| `date_of_birth`       | date, null  | Null until on-boarding finishes. Locked after on-boarding (decision 4) |
| `is_minor`            | boolean, null | Derived from DOB. Null until on-boarding finishes. Recomputed, never hand-set; the hourly task refreshes it at 18 |
| `guardian_email`      | text, null  | Required at on-boarding for a minor, to tell the guardian of an enrolment. Personal data |
| `apaar_abc_id`        | text, null  | Optional (decision 3). Format and validation to confirm. May be set at any time while never set. Changes are allowed until `apaar_locks_at` |
| `apaar_locks_at`      | timestamptz, null | Set when `apaar_abc_id` is first set: that time plus `onboarding_window`. After it, only the audited admin correction changes the id |
| `identity_locked_at`  | timestamptz, null | Set when the on-boarding window closes                 |
| `onboarding_ends_at`  | timestamptz | End of the "hot" window                                      |
| `onboarding_finished_at` | timestamptz, null | Set when on-boarding is first finished. Null until then. The API shows it as `onboarding.finished` and `onboarding.finished_at` |
| `email`               | text        | From OIDC. Checked against a configurable pattern (platform setting `email_pattern`). Verified by OIDC `email_verified` _(assumed)_ |
| `status`              | enum        | active, suspended, erasure_pending, erased _(assumed)_       |
| `meta`                | jsonb       | Unforeseen metadata. GIN-indexed. See note 4. While an erasure is pending, `meta.erasure_from` holds the status that an operator restores if the erasure is stopped _(assumed)_ |

There is **no UIDAI number**, no Aadhaar number and no Aadhaar-derived value
in any column (decision 3).

**Note 5, `display_name`.** The server makes a friendly default when the User
row is made, such as `Maverick Manoj`: an adjective and the first given name,
with matching initials where possible. It comes from the `given_name` claim,
or else the first word of `name` that is not an initial _(assumed)_. The
surname is not used when the provider says which part it is. With no usable
name in Latin script, it is an adjective and an animal, such as `Curious Koel`.
The adjectives are a short, hand-picked list of kind words. A value over 64
characters is cut _(assumed)_. The User may shuffle or type their own at
on-boarding, or change it later, but cannot clear it. The database checks the
same rule as the API: not null, 1 to 64 characters and at least one letter, in
any script. Erasure replaces it with `erased user` _(assumed)_.

### Role grant

| Field         | Type        | Notes                                                       |
|---------------|-------------|-------------------------------------------------------------|
| `user_id`     | FK User     |                                                             |
| `role_id`     | FK Role     |                                                             |
| `scope_type`  | enum        | course, run, org, platform _(platform assumed)_             |
| `scope_id`    | UUID, null  | Points to the Course, Run or Org. Null for platform scope   |
| `granted_by`  | FK User, null | Null means the system granted it, for example the automatic platform `run_auditor` grant. Matches AuditEvent, where a null actor is a system action |
| `valid_from`, `valid_to` | timestamptz | `valid_to` null means open-ended                |

Authorisation checks read this table only. Roles are not stored on User.

Granting is qualified per role: a holder may grant a role only if they hold `role.grant:<role>` for it (for example `role.grant:author`), and only within their own scope.

API payload for POST and QUERY (note 5):

```json
{"user": USER_ID, "roles": [ROLE_1, ROLE_2]}
```

Scope is carried alongside, because a role without a scope is ambiguous. The
exact shape is in [api.md](api.md), section 5.2.

A `learner` grant always has an Enrolment. Granting `learner` through the API
creates or reactivates the Enrolment in the same transaction (see Enrolment).

A User may hold grants in several Orgs.

**Membership of an Org** means a Role grant scoped to that Org or to one of
its Runs _(assumed)_.

**Audit of grants.** Never delete a grant. End it with `valid_to`, and write an
AuditEvent (`role.grant`, `role.revoke`). Together they are the permission
history, with scope and `granted_by`. Do not duplicate it in `user.meta`: that
would be a second, mutable source of truth that falls under erasure.

### Role

A role is a named collector of permissions. Nothing else.

| Field         | Type        | Notes                                                       |
|---------------|-------------|-------------------------------------------------------------|
| `name`        | text, unique| See the list below _(names assumed)_                        |
| `permissions` | jsonb       | Array of permission strings                                 |

Rules:
- Code checks **permissions on a resource**, never role names. Then moving from
  RBAC to ABAC later only adds conditions to a check, for example the user is
  in the Run's Org, or the Run is in a given state.
- A role is data, so adding a role or changing its permissions during
  development needs no migration. Every change writes an AuditEvent
  (`role.update`) with the old and new permission lists.
- **Defaults.** A User who creates a Run gets `author` and `course_moderator`
  on it _(assumed: scope run)_. So the author can approve their own work by
  default. Tightening later means changing these defaults, not the schema.
- **Scope hierarchy.** A grant covers its scope and everything below it:
  platform, then Org, then Course, then Run. A check passes if the User holds
  the permission at the resource's Run, Course or Org, or at platform level.
- **This is what stops an arbitrary author from touching an arbitrary course.**
  Write permissions come only from a grant whose scope contains the resource.
  An author with a grant on Run T1 of Course C cannot write to T2, to C, or to
  another Org's Run. Creating a Run in C needs `run.create` at Course or Org
  scope. Creating a Course needs `course.create` at Org scope. Handing out
  grants needs `role.grant:<role>` at the same or a higher scope.

**Roles (exhaustive for now).** Permissions are indicative.

| Role | Scope | Permissions |
|------|-------|-------------|
| `run_auditor` | platform (default) | `content.read` (`open` Runs) and `preview.read` (`preview` Runs), read-only, within what the Run's access mode allows. Granted to every User at on-boarding, with `granted_by` null. Academic sense: someone who audits a course without credit. No attempts, posts or certificates |
| `learner` | run | `content.read`, `content.read_enrolled`, `attempt.create`, `post.create`, `post.read`, `certificate.read_own`. A stored grant, created on enrolment and ended on withdrawal. `content.read_enrolled` is held by this role only |
| `author` | run, course, org | `run.create` (course or org scope), `run.write`, `repo.read`, `revision.append`, `qb.write`, `run.submit`, `course.update` (course scope), `post.read`, `note.create` _(assumed)_ |
| `course_moderator` | run, course, org | everything `author` has, and `run.approve`, `run.reject`, `role.grant:author` and `role.grant:learner` within the scope (confirmed), `role.read` |
| `forum_moderator` | run, course, org | `post.read`, `post.create`, `post.moderate`, `report.handle`, `infraction.record` |
| `grievance_officer` | platform, org | `grievance.handle`, checked at the scope the grievance is **against**. An Org officer handles complaints against that Org. Complaints against the platform, or against the officer's own Org, go to a platform officer _(decided 2026-12-15)_ |
| `org_admin` | org | everything `course_moderator` has, and `course.create`, `role.grant:<role>` (any Org role), `run.takedown`, `run.restore`, `org.update`, `user.read`, `role.read`, `course.update` |
| `platform_admin` | platform | `setting.update`, `role.update`, `run.takedown` and `run.restore` anywhere (`run.restore` too), `user.suspend`, `user.correct_identity` (audited, with a reason), `user.read`, `role.read`, `note.create` _(assumed)_, `note.read` (oversight, see Notes below), `infraction.record`, `role.grant:org_admin`, `role.grant:platform_admin`, `role.grant:privacy_officer`, `role.grant:log_auditor`, `role.grant:unbounded_reader` |
| `log_auditor` | platform, org, run | `audit.read` (read-only). Needed for CERT-In log duty. Renamed from `auditor` to avoid confusion with `run_auditor` _(assumed)_ |
| `privacy_officer` | platform | `consent.read`, `erasure.process`, `incident.manage` (DPDP workflows), `user.read`, `audit.read` |
| `repo_reader` | run | `repo.read`: read the Run's forge repository and copy it into a new one. Granted by an `org_admin` _(name assumed)_ |
| `unbounded_reader` | platform, org, run | `query.unbounded`: exempt from the page maximum and depth caps, audited as `query.unbounded` _(assumed; api.md section 1)_ |

**Where each permission is used.** The API (see [api.md](api.md)) checks
`content.read`, `content.read_enrolled` and `preview.read` in the read table
(flow 3). The Certificate endpoint checks ownership only. These are
**reserved for future scope** and checked by no endpoint today:
`certificate.read_own`,
`attempt.create` (quizzes), `consent.read`, `erasure.process` and
`incident.manage` (privacy officer workflows), and the forum permissions
`post.create`, `post.read`, `post.moderate`, `report.handle`, `grievance.handle`,
`infraction.record`, `note.create`, `note.read` (separate service, which asks
Core: see [api-internal.md](api-internal.md)). `grievance.create` is not a
granted permission: every signed-in User may raise a grievance _(decided
2026-12-15)_. An infraction is not a grievance. The User gets a Notice and may
appeal, and the appeal is a grievance handled by someone other than the person
who recorded it.
`role.update` also covers creating a role (`POST /roles`) _(assumed)_.

**Notes** _(decided 2026-12-15)_. A note and its conversation belong to the
team the author chooses. These are rules on one note, not role grants, so
they are not in the Role table:

| Action | Who | When |
|--------|-----|------|
| `note.read` | The author and the audience | While in the audience |
| `note.reply` | The author and the audience | While in the audience and the note is open |
| `note.write` (edit the note) | The author | Within the edit window |
| Edit a reply | The author of that reply | Within the edit window |

- The edit window is 5 minutes from creation, a setting. The database checks
  it with its own clock. After it, a correction is a new reply. An edited
  text shows that it was edited, and no earlier version is kept _(assumed)_.
- Hiding by a moderator and erasure under data protection law are not edits by
  the author, so the window does not limit them _(assumed)_.
- Creating a note needs a scoped permission, `note.create`, because there is no
  note yet _(assumed)_.
- `platform_admin` keeps `note.read` on any note for oversight, and each such
  read is audited _(assumed)_.
- Open: whether the audience is named people, roles or both; who may change
  it; and whether discussion posts follow the same window.

Not roles: public certificate verification (unauthenticated, future) and
machine access for workers and graders (IAM, not application roles). Future:
`hei_verifier`, `guardian`, `tenant_admin` (see [future.md](future.md)).

### Consent (append-only)

| Field            | Type        | Notes                                                    |
|------------------|-------------|----------------------------------------------------------|
| `user_id`        | FK User     |                                                          |
| `notice_version` | text (URL)  | Permalink to the notice text the user saw. See note 6    |
| `notice_sha256`  | text        | Hash of that text, so tampering is detectable _(assumed)_ |
| `purpose`        | enum        | One purpose per row: `platform_use` (required at on-boarding), `marketing` _(assumed)_. New purposes are added as values |
| `action`         | enum        | grant, withdraw                                          |
| `recorded_at`    | timestamptz | Server time (hardware-synced clock, decision 7)          |
| `source`         | enum        | web, app, api, guardian, import _(assumed)_              |
| `given_by`       | FK User, null | For a minor, the guardian _(assumed)_                  |

The current state of a consent is the latest row per user and purpose. Rows
are never updated or deleted. The notice now offered for each purpose is the
platform setting `consent_notices` _(assumed)_.

### notice

A message from the platform to one User, shown in the app: a changed privacy
notice, a paused Run, an account change, a breach notice. Made by the system
only _(assumed)_.

| Field          | Type        | Notes                                                    |
|----------------|-------------|----------------------------------------------------------|
| `user_id`      | FK User     |                                                          |
| `kind`         | enum        | consent, run, account, incident, forum _(assumed)_. `forum`: a forum service event, sent through `POST /internal/notices` ([api-internal.md](api-internal.md)) |
| `text`         | text        | Plain text, no personal data beyond what the User owns   |
| `read_at`      | timestamptz, null | Set when the User marks it read                    |
| `link`         | text, null  | Where to read more, such as a forum thread _(assumed)_   |

**Producers** _(decided 2026-12-16)_. Which events make a Notice, and the
`notice.fanout` Job for many recipients, are in [api.md](api.md) section 3.

**Delivery** _(decided 2026-12-16)_. Notices come from the platform. The view in
the app is enough, unless email is required. Then it is sent from a `noreply`
address. The guardian of a minor has no login, so their message needs email.

Not append-only (`read_at` changes), but `updated_at` is not needed. Rows are
erased with the User _(assumed)_.

### Org (HEI)

| Field          | Type | Notes                                                           |
|----------------|------|-----------------------------------------------------------------|
| `name`         | text |                                                                 |
| `kind`         | enum | hei, partner, platform _(assumed)_                              |
| `external_ref` | text, null | Identifier in an external registry. To confirm            |

### user_org_verification

| Field          | Type        | Notes                                                      |
|----------------|-------------|------------------------------------------------------------|
| `user_id`      | FK User     |                                                            |
| `org_id`       | FK Org      | The HEI vouching for the user (decision 9)                 |
| `method`       | enum        | `oidc_email` for now. digilocker, apaar, nad, manual are future _(assumed)_ |
| `status`       | enum        | pending, verified, rejected, revoked                       |
| `verified_at`  | timestamptz, null |                                                      |
| `evidence_ref` | text, null  | Pointer to a reference only. No document copy by default   |
| `notes_json`   | jsonb, null | Notes captured at verification time. Interim, until a concrete verification protocol exists. See comment below |

_Comment (2026-12-09):_ `notes_json` is a stop-gap. There is no concrete
verification protocol yet (see the open question on ID verification), so
free-form notes taken at verification time go here. Once the protocol is
fixed, promote the keys that prove stable into real columns and retire or
narrow this field. Same rules as `user.meta` _(assumed)_: no secrets, no
UIDAI-derived values, no document copies, and it counts as personal data
for erasure and consent.

### Course

A thin identity. It owns no content. It exists so the UI has one stable thing
to show for "this course".

| Field            | Type         | Notes                                                    |
|------------------|--------------|----------------------------------------------------------|
| `org_id`         | FK Org       | The Org that floats it                                   |
| `code`           | char(3), hex | First part of every item id. Unique platform-wide for now |
| `slug`           | text, unique | Stable URL identity                                      |
| `title`, `summary` | text       | Catalogue text                                           |
| `meta`           | jsonb        | Unforeseen metadata. GIN-indexed                         |

A Course `slug` is lowercase letters, digits and hyphens, starts with a letter,
and is 3 to 40 characters _(assumed)_. It must not be on the `reserved_slugs`
list (see api.md section 1). Changing that list does not rename Courses.

The **archive is a query**, not a stored list: Runs where `course_id` is this
Course. **Current Runs are many.** A Run is current while its status is `scheduled`,
`enrolling` or `running`. It is derived, not stored, so there is no flag to keep in
step. The UI shows all current Runs of a Course. `draft`, `submitted`, `closed`,
`archived` and `suspended` Runs are not current. Certificates snapshot the
course title at issue time.

### Run

The operative unit. T1, T2, T3 of a Course are three Runs. Content, schedule,
quizzes, enrolment, progress and certificates attach to a Run, and that is what
keeps them auditable.

| Field            | Type         | Notes                                                    |
|------------------|--------------|----------------------------------------------------------|
| `course_id`      | FK Course    |                                                          |
| `org_id`         | FK Org       | Same Org as the Course                                   |
| `code`           | char(3), hex | Second part of every item id. Unique within the Course. Item ids are unique platform-wide for now |
| `name`           | text         | For example "Jan 2027 batch"                             |
| `starts_at`, `ends_at` | timestamptz, null | `ends_at` null for self-paced _(assumed)_. May be null while `draft`; approval needs them set, and a null `ends_at` counts as set |
| `enrol_opens_at`, `enrol_closes_at` | timestamptz, null | Self-enrolment window. May be null while `draft` |
| `capacity`       | int, null    |                                                          |
| `certificate_rules` | jsonb     | For example pass mark. Validated against a schema. A change is a visible revision _(assumed)_ |
| `meta`           | jsonb        | Unforeseen details. GIN-indexed. Authors are not kept here: they are the Users with an `author` grant on the Run |
| `revisions`      | jsonb        | Append-only array of updates. See below                  |
| `current_rev`    | int, null    | The revision learners are served. Null for a `draft` with no revision yet |
| `status`         | enum         | draft, submitted, scheduled, enrolling, running, closed, archived, suspended. `enrolling` was `open`, renamed so it does not clash with the access mode `open` _(assumed)_ |
| `access_mode`    | enum         | `open`, `preview` or `closed`. See Run access               |
| `access_audience`| enum, null   | `all` or `run_auditor`. Null when `closed`                  |
| `approved_by`, `approved_at` | FK User, timestamptz, null |                                  |

**Approval is a permission, not a mode.** Going live (`draft` to `scheduled`)
needs `run.approve`, held by `course_moderator`. An author holds that role by
default, so by default there is no separate review: the author takes the Run
live and `approved_by` is the author. To require a review later, stop granting
`course_moderator` to authors. Then the author moves the Run to `submitted`,
and a `course_moderator` of the Org approves or rejects it. Approval applies
once, before go-live, and revisions after that need none. Every transition
writes an AuditEvent.

**Write access.** Only an `author` grant whose scope contains the Run allows a
User to append revisions. Credits come from the same grants. See Role.

**Run access.** Who may read a Run's content, set by the Org (an `author`):

| `access_mode` | Content readable | By whom (`access_audience`) |
|---------------|------------------|-----------------------------|
| `open`        | All items, read-only | `all` visitors, or only `run_auditor`s |
| `preview`     | Items flagged `preview` in the manifest, read-only | `all` or `run_auditor`s |
| `closed`      | Nothing beyond the teaser | `learner`s only |

Attempts, posting and certificates need a `learner` grant in every mode. In any
mode the Run offers **teasers** for an informed decision: the Course summary,
the outline, and the items flagged `teaser` in the manifest. Teasers are visible
to everyone. The manifest carries two per-item flags, `teaser` and `preview`
_(assumed)_. A `draft`, `submitted` or `suspended` Run is visible only to its
authors and moderators.

**Kill-switch.** `status` = `suspended` is set by someone holding
`run.takedown` (the admin of the Org, or of the platform). It hides the Run and
blocks new attempts for any eventuality. It is reversible, needs a reason, and
is audited _(assumed)_.

### Run revisions

`run.revisions` is an append-only array. Each entry is a patch or hot-fix, not
a major or minor version change such as a module or chapter rewrite. That
distinction is the Org's discipline. The platform does not enforce it, and does
not freeze content. A Run's content can differ at `starts_at` and `ends_at`.

Entry fields:

| Field            | Notes                                                       |
|------------------|-------------------------------------------------------------|
| `rev_no`         | 1, 2, 3 ...                                                 |
| `at`, `by`       | When, and which User                                        |
| `note`           | What changed and why                                        |
| `bundle_sha256`  | Hash of the uploaded or built bundle                        |
| `s3_prefix`      | `runs/<run_id>/<rev_no>/` in ap-south-1                     |
| `manifest`       | Parsed from the bundle: modules, items, kinds, schedule, accessibility |
| `item_ids`       | Array of stable item ids. See below                         |
| `schedule`       | Map of `item_id` to `{starts_at, ends_at}`. Sources below   |
| `question_bank_id` | Question bank version used, if any                        |
| `source_repo`, `source_commit` | Optional authoring source in a git forge     |

**Integrity check (platform-enforced).** Content integrity is the Org's
responsibility, but database integrity is not negotiable. A revision append is
**refused** if any `item_id` already referenced by an attempt or progress row of
this Run's enrolments is missing from the new revision's `item_ids`.
- Items can be added. Items never referenced can be removed.
- To retire an item that has been used, mark it `hidden` in the manifest. Its id
  stays in `item_ids`.
- To hide an item at once, without a new revision, add an `item_hide` row
  (below). Lifting it shows the item again.
- Enforce it in the database, with a trigger on `run` that takes a row lock, so
  a concurrent attempt cannot slip in. Attempt and progress inserts take a
  shared lock on the Run row _(assumed)_.
- Changing text is allowed.
- Changing the schedule is allowed, including for items that have already
  started, and extending a deadline. Discipline is the Org's to enforce. If
  something goes awry in practice, the rules will be amended then.
- Same for question banks: a bank version is immutable. A revision points to a
  newer bank version, and old attempts keep the bank they used.

**Bundle.** A ZIP uploaded through the API, in parts, into the dedicated `uploads` bucket. Clients never write to S3. A
worker, never the API server, validates and extracts it _(assumed)_: path
traversal, symlinks, size and file-count caps, expansion ratio, malware scan,
file-type whitelist. Each file is an object at `s3_prefix` plus its path. Folder
paths are the S3 key prefixes. The malware scan and the accessibility check run
on every revision. A WCAG failure warns the Org and logs an event, and does not
block _(assumed, to confirm against the SWAYAM review)_.

**Item ids.** The format is `ccc-rrr-ii`: the Course `code` (3 hex), a hyphen,
the Run `code` (3 hex), a hyphen, and an intra-Run item number (2 hex). The
whole id is unique platform-wide for now, for example `a3f-0b2-7c`. The format
is a platform admin setting (`item_id_format`), so it can change later. The
backend allocates the item number on first appearance and carries it forward
through a path-to-id map in the manifest, so a renamed file keeps its id.
Authors do not choose ids _(assumed)_. Membership is checked with the jsonb `?`
operator on the current revision's `item_ids`. A foreign key is not possible.
If bad ids ever appear, add a derived table `run_item(run_id, rev_no, item_id)`.
Limits of the current format: 4096 courses, 4096 Runs per Course, and **256
items per Run**. Check that last figure against real courses.

**Schedule.** A map from `item_id` to `{"starts_at": ..., "ends_at": ...}`, as
timestamps with the IST offset. Weeks are a UI notion only; the UI converts
them to timestamps. The map comes from the UI, a `schedule.yaml` in the
bundle, file frontmatter, or a mix _(assumed: UI beats the metadata file, which
beats frontmatter; an item with no entry is available from `starts_at` of the
Run)_. Validation: every key must be in `item_ids`, and `ends_at` is after
`starts_at`.

**Authoring source** _(decided in review)_. Every Run has its own repository on
a self-hosted Forgejo, at `<org_id>-<ccc>/<rrr>`. It starts empty or as a copy
of the repository of a Run the author can read. `source_repo` and `source_commit` record the exact
commit a revision was built from. ZIP uploads are committed to the repository
first, so both fields are set for them too. A worker builds the bundle from that
commit into S3, and `bundle_sha256` records it. Learners are served only from S3
and never touch the forge. Large media (video) goes straight to S3 and is
referenced by the manifest, not committed to git (a default that business logic
may override). Access, branch protection and revocation are in
[api.md](api.md), Forge.

### item_hide

Hides one item of a Run at once, without a new revision. For example a
copyright notice or a harmful item, when suspending the whole Run is too much.
A hide in force counts as `hidden` everywhere the manifest flag is read: the
read rules (api.md flow 3), the public copy and content search. A row is never
deleted. It ends when it is lifted, once, so the history stays.

| Field          | Type             | Notes                                                 |
|----------------|------------------|-------------------------------------------------------|
| `run_id`       | FK Run           |                                                       |
| `item_id`      | text             | Must be in the current revision's `item_ids`          |
| `reason`       | text             | Required. Shown to staff, not to learners _(assumed)_ |
| `hidden_by`    | FK User          | Holds `run.takedown` on the Run                       |
| `hidden_at`    | timestamptz      |                                                       |
| `lifted_by`    | FK User, null    | Holds `run.restore` on the Run                        |
| `lifted_at`    | timestamptz, null | Null while the hide is in force                      |
| `meta`         | jsonb            | For example a ticket reference                        |

- At most one hide in force per item (a partial unique index).
- Only `lifted_by`, `lifted_at` (once) and `meta` may change.
- A hide stays when a new revision is appended. If the new revision drops the
  item, the hide has nothing left to hide _(assumed)_.
- Hide and lift write `item.hide` and `item.unhide` AuditEvents on the Run, with
  the item id in `detail`, and start a `run.rebuild_public` Job.
- Authors and moderators (row 2 of flow 3) still see a hidden item, so they can
  fix it _(assumed)_.

### question_bank

A separate, versioned archive of questions. Kept server-side so answer keys
are never in the learner-facing bundle. **A Course has one question bank**
_(decided 2026-12-11)_. A row here is one version of it. What would have been
separate named banks are tags on the questions.

| Field          | Type         | Notes                                                      |
|----------------|--------------|------------------------------------------------------------|
| `course_id`    | FK Course    | A Run may use only the bank of its own Course              |
| `version_no`   | int          | Unique within the Course                                   |
| `note`         | text, null   | What changed in this version                               |
| `created_by`   | FK User      | Who added this version                                     |
| `sha256`       | text         | Hash of the archive                                        |
| `s3_key`       | text         | Server-only prefix. IAM access for the grading worker only |

### question_bank_item

The questions of one version, by id and tags. Never the question or the answer.
Append-only.

| Field              | Type             | Notes                                     |
|--------------------|------------------|-------------------------------------------|
| `question_bank_id` | FK question_bank | Unique with `question_id`                 |
| `question_id`      | text             |                                           |
| `tags`             | jsonb            | Array of `key:value` strings, GIN-indexed |

For example `["label:algebra", "tag:theory", "type:hard", "level:school-10"]`.
Keys are free _(assumed)_. Difficulty is a tag.

A quiz item in the bundle is only a descriptor (_assumed_): number of
questions, tags to match, time limit, and the sampler to use.

**Samplers.** The platform hosts named, versioned `QB_SAMPLER`s in its SDK. A
draw is fully identified by `{seed, sampler_name, sampler_version}`. Sampler
versions are never removed from the SDK. The SDK's file-system layout must
allow third-party integrations, so an older sampler can be loaded through a
plug-in path when needed. Otherwise old draws cannot be reproduced. The bank itself is known from the attempt's `rev_no`, because each
revision names its `question_bank_id`.

**Authorship and approval.** Write access comes from an `author` grant whose
scope contains the Run. Approval needs a User with the `course_moderator` role
who is a member of the Run's Org (`run.org_id`).

**Question-bank write access is Course-scoped.** `qb.write` on a bank passes for
a User who holds `author` on any Run of the bank's Course, or `author` at
Course or Org scope. This is one stated exception to the downward-only scope
rule, and it is a condition on the check, not a stored grant. Reading bank
metadata needs `qb.write` or `run.write` in the Course.

**Scope.** Quizzes are not in scope now, only the question bank (QB) and its
samplers. The quiz descriptor, `attempt` and grading are kept as the intended
shape for later. See [future.md](future.md).

### Enrolment

| Field            | Type      | Notes                                                       |
|------------------|-----------|-------------------------------------------------------------|
| `user_id`        | FK User   |                                                             |
| `run_id`         | FK Run    | Unique with `user_id`                                       |
| `joined_rev`     | int       | Revision current when the learner joined. Informational. Learners are served `current_rev` |
| `status`         | enum      | enrolled, completed (set by the system when all items not hidden are done, or by the learner; it stays), certified (a certificate is issued), withdrawn (also called abandoned), removed. See api.md section 5.7 |
| `enrolled_at`    | timestamptz |                                                           |
| `source`         | enum      | self, hei, admin _(assumed)_. `admin` when a `learner` grant is made through the API by someone else |

`(user_id, run_id)` is unique, so a User has at most one Enrolment per Run. A
`withdrawn` or `removed` Enrolment is reactivated on a new enrolment: the same
row goes back to `enrolled` and keeps its progress (api.md section
7 item 21). A `learner` grant made by a moderator creates or reactivates the
Enrolment with `source` `admin`, outside the window and `capacity`. Every change is audited. A minor
may enrol by either path, and the guardian is told (api.md section 7 item 20).

### Attempt and Progress

| Field        | Type        | Notes                                                       |
|--------------|-------------|-------------------------------------------------------------|
| Attempt: `enrolment_id` | FK |                                                              |
| Attempt: `item_id` | text  | Must be in the `item_ids` of the revision named by `rev_no` |
| Attempt: `rev_no` | int    | The revision the attempt was taken against. Never changes   |
| Attempt: `generated` | jsonb | `{seed, sampler_name, sampler_version}`. With the bank from `rev_no`, it reproduces the draw for audit or grievance |
| Attempt: `submitted_at`, `answers` (jsonb), `score`, `graded_by` | | Many attempts per item |
| Progress: `enrolment_id`, `item_id` | FK, text | Unique pair                                    |
| Progress: `state` | enum   | not_started, in_progress, done                              |
| Progress: `last_position` | int, null | For example video seconds                       |

### Certificate

| Field           | Type        | Notes                                                    |
|-----------------|-------------|----------------------------------------------------------|
| `enrolment_id`  | FK Enrolment, unique |                                                 |
| `issued_at`     | timestamptz |                                                          |
| `serial`        | text, unique| Public verification number                               |
| `signature`     | text        | Signature over the legal name, course name, run and date |
| `storage_key`   | text        | S3 key of the rendered PDF                               |
| `status`        | enum        | valid, revoked                                           |

The legal name comes from the locked User record.

### forum_post

> **Out of scope (2026-12-10).** The forum is a separate service. `forum_post`,
> `report`, the `forum_moderator` role and the `post.*` and `report.*`
> permissions are kept here only as the intended shape for that service.

The forum's database, API and UI are designed in [forum/](forum/README.md).

**The platform UI only links to it** _(decided 2026-12-15)_. It has no forum,
report or grievance screens of its own, only three links out: discussion,
content problem report and grievance _(which three, assumed)_. Reports on posts
are made inside the forum.

**One forum service for four cases** _(decided 2026-12-11)_: discussion posts,
reports on posts, content problem reports (scenario 10) and grievances
(scenario 07). They share one shape: a thread with replies, a type, a status,
an assignee, a due date and a resolution. Visibility, roles, deadlines and
retention are set per type, and visibility defaults to private.

| Type                   | Who sees it                       |
|------------------------|-----------------------------------|
| Discussion post        | Run members                       |
| Report on a post       | Reporter and moderators           |
| Content problem report | Reporter and authors              |
| Grievance              | Complainant and Grievance Officer |

Security breach incidents (scenario 09) are **not** in the forum. The forum may
be what was breached, and Users do not open or reply to incidents. They are
tracked in a private ticket tracker, and affected Users are told by Notice.

The forum shows the User's `display_name` (see User), so that learners,
minors especially, do not post under their legal names _(assumed)_. The two
tables below predate this decision and cover only posts and reports.

New in v2 (closes a v1 gap). Needed by scenario 07 and the IT Rules workflow.

| Field          | Type        | Notes                                                      |
|----------------|-------------|------------------------------------------------------------|
| `run_id`       | FK Run      | Forum is per Run _(assumed)_                               |
| `parent_id`    | FK forum_post, null | Null for a thread starter                          |
| `author_id`    | FK User     |                                                            |
| `title`        | text, null  | Threads only                                               |
| `body`         | text        |                                                            |
| `status`       | enum        | visible, hidden, removed _(assumed)_                       |
| `moderated_by` | FK User, null |                                                          |

### report

A complaint about a post. Moderator actions are recorded here and in
AuditEvent. Grievances are a private thread type of the forum service; their
fields are not yet modelled.

| Field          | Type        | Notes                                                      |
|----------------|-------------|------------------------------------------------------------|
| `post_id`      | FK forum_post |                                                          |
| `reporter_id`  | FK User     |                                                            |
| `reason`       | enum, text  | For example abuse, copyright, privacy, other _(assumed)_   |
| `status`       | enum        | open, actioned, dismissed _(assumed)_                      |
| `handled_by`   | FK User, null | A moderator                                              |
| `resolution`   | text, null  | Required to close                                          |
| `due_at`       | timestamptz, null | Deadline from the IT Rules. To confirm               |

### job

Status of asynchronous work: revision builds, question-bank builds, takedown
and public-copy purges, public-copy rebuilds, system status moves,
certificate issue, erasure, the identity lock, and search indexing. Work is dispatched through an SQS queue
(message `{job_id}` only); this row is the source of truth for status. Not
append-only. Rows are deleted after 30 days _(assumed)_.

| Field        | Type          | Notes                                                  |
|--------------|---------------|--------------------------------------------------------|
| `id`         | uuid          |                                                        |
| `kind`       | text          | One of `revision.build`, `qb.build`, `run.purge`, `run.rebuild_public`, `repo.create`, `repo.sync_access`, `run.status_move`, `certificate.issue`, `user.erasure`, `system.identity_lock`, `notice.fanout`, `search.index`. The same enum as api.md section 3 |
| `status`     | text          | `queued`, `processing`, `succeeded`, `failed`          |
| `created_by` | FK User, null | Null for system jobs                                   |
| `run_id`     | FK Run, null  | Null for question-bank and system jobs                 |
| `course_id`  | FK Course, null | Set for question-bank jobs                           |
| `upload_id`  | FK upload, null | Unique, so an upload is used once                    |
| `params`     | jsonb         | The worker's input, such as revision kind, note, `source_commit` or enrolment. The queue message carries only `job_id` _(assumed)_ |
| `result`     | jsonb, null   | For example `{"rev_no": 4}`                            |
| `problem`    | jsonb, null   | RFC 9457 problem details on failure                    |
| `warnings`   | jsonb         | Non-blocking findings, such as WCAG                    |
| `attempts`   | int           | Times a worker received the message                    |
| `created_at`, `started_at`, `finished_at` | timestamptz | `started_at` and `finished_at` null until reached |

### upload

An upload through the API, split into parts by the client. The API holds the
S3 multipart upload; clients have no write access to S3.

| Field          | Type          | Notes                                                |
|----------------|---------------|------------------------------------------------------|
| `id`           | uuid          |                                                      |
| `created_by`   | FK User       |                                                      |
| `run_id`       | FK Run, null  | Null for question-bank uploads                       |
| `course_id`    | FK Course, null | Set for question-bank uploads                      |
| `s3_key`       | text          | Object in the `uploads` bucket                       |
| `s3_upload_id` | text          | S3 multipart upload id                               |
| `size_bytes`, `sha256` | bigint, text | Declared by the client. `sha256` is lowercase hex. The worker verifies the whole file |
| `part_size`, `parts_total` | int | Taken from the platform settings at creation   |
| `status`       | text          | `open`, `complete`, `aborted`, `expired`             |
| `expires_at`   | timestamptz   | `created_at` plus `upload_expiry`                    |

Received parts are read from S3 (`ListParts`), not stored. Rows are deleted
after 30 days _(assumed)_. Limits are platform settings: `upload_max_bytes`,
`upload_part_size`, `upload_expiry`.

### idempotency_key

Stored results for the `Idempotency-Key` header (api.md, Retries).

| Field             | Type          | Notes                                         |
|-------------------|---------------|-----------------------------------------------|
| `user_id`         | FK User       | Keys are scoped to the caller. Unique with `key` |
| `key`             | uuid          | Made by the client                            |
| `request_sha256`  | text          | A different body with the same key is refused |
| `response_status` | int, null     | Null while the first request is running       |
| `response_headers`, `response_body` | jsonb, null | Replayed on a retry |
| `expires_at`      | timestamptz   | 24 hours. The hourly cleanup deletes expired rows |

### AuditEvent (append-only)

| Field          | Type        | Notes                                                     |
|----------------|-------------|-----------------------------------------------------------|
| `occurred_at`  | timestamptz | Hardware-synced clock (decision 7)                        |
| `actor_user_id`| FK User, null | Null for system events                                  |
| `action`       | text        | Dotted lowercase `noun.verb`, from the one enum in api.md section 3. For example `user.login`, `role.grant`, `run.submit`, `run.approve` |
| `object_type`, `object_id` | text, UUID, null | `object_type` is a closed enum: `user`, `consent`, `role_grant`, `role`, `org`, `course`, `run`, `upload`, `question_bank`, `enrolment`, `certificate`, `setting`. Both are null for `audit.search` and `query.unbounded`. For settings and roles, `object_id` is the row's UUID and `detail` holds the key or name (api.md section 3) |
| `client_ip`    | inet, null  | Real client IP read from the trusted edge header (decision 8). Null for system events |
| `request_id`   | text, null  | Ties to origin and edge logs. Null for system events      |
| `detail`       | jsonb       | No secrets and no unnecessary personal data               |
| `org_id`       | FK Org, null | Set at INSERT from the event's target                    |
| `run_id`       | FK Run, null | Set at INSERT from the event's target                    |

`org_id` and `run_id` are set from the event's target and never updated. Platform-level events (for example `setting.update`) leave both null, and only platform-scope `log_auditor`s see them.

`audit_event` is partitioned by month (IST). Retention is at least one year
_(assumed; legal to confirm against CERT-In and the DPDP Rules)_. See
[conduct-migrations.md](conduct-migrations.md), Retention and cleanup.

### pii_archive (append-only)

_(decided 2026-12-15; legal advice later)_ The nature of the business needs
personal data kept for long, possibly for good. This table maps the opaque actor
key in audit events to the person, so old events stay attributable after the
User row is scrubbed. Name and fields _(assumed)_.

| Field           | Type        | Notes                                   |
|-----------------|-------------|-----------------------------------------|
| `actor_user_id` | UUID        | The User id, as used in `audit_event`. No foreign key, so the archive can be moved out of this database |
| `oidc_subject`  | text        |                                         |
| `legal_name`    | text, null  |                                         |
| `date_of_birth` | date, null  |                                         |
| `email`         | text        |                                         |
| `apaar_abc_id`  | text, null  |                                         |
| `display_name`  | text        |                                         |
| `captured_at`   | timestamptz | A new row each time any value changes, so history is kept |

A dedicated **data archival service**, separate from the API, runs periodically
(daily _(assumed)_) and appends the changed values. The `user.erasure` Job
writes a last row before it scrubs the User, so nothing is lost between runs.
The application role can neither read nor change the table. Reading it is an
owner task, done on a lawful request _(assumed)_. Retention has no end until
legal advice sets one.

### platform_setting

Platform-admin settings that we expect to change, held as data.

| Field          | Type        | Notes                                                      |
|----------------|-------------|------------------------------------------------------------|
| `key`          | text, unique| For example `item_id_format`, `email_pattern`, `onboarding_window`, `erasure_grace_period`, `upload_max_bytes`, `upload_part_size`, `upload_expiry`, `page_size_max`, `reserved_slugs`, `anonymous_result_cap`, `signed_in_result_cap`, `unbounded_max_age`, `repo_ssh_url_base`, `consent_notices` _(assumed: the current notice per consent purpose)_ |
| `value`        | jsonb       | For example `{"widths": [3, 3, 2], "radix": 16}`. `email_pattern` is one platform-wide pattern. For a few Orgs, join their patterns with `|` |
| `updated_by`   | FK User     | A platform admin                                           |

Each change writes an AuditEvent (`setting.update`) with the old and new value.

### Content search (in pgdb)

Search inside course content: lectures, PDFs, slides and video, by meaning
and by keyword. It is not catalogue search (`POST /courses/search`), which
matches Course titles and summaries only.

The search layer lives in [`pgdb`](https://github.com/coe-dsai-tilp/pgdb),
version 0.1.0. It was built by Keshaw on Rabeeh's search design (units, chunks,
vectors, keyword search, the indexes, model tracking and anchors). It builds on
Core and copies none of it:

- Four tables: `search_index` (one per Run revision and embedding model),
  `search_item`, `search_unit` and `search_chunk`. Details in pgdb
  `docs/data-model.md`.
- It points to Core's `run`, `app_user`, `role` and `role_grant`. Core never
  points back.
- It returns an item only to someone who may read it, by the flow 3 table,
  in the database. Only the current revision is searched. A suspended Run and
  a hidden item are never returned. Items under an `item_hide` must be left
  out too. pgdb does not do that yet (HANDOVER.md, Pending in src/).
- Indexing is a `search.index` Job. The Job row is the record, so indexing
  writes no AuditEvent of its own _(assumed)_.
- Search shares the Core database for now _(assumed)_. Whether it gets its own,
  as the forum does, is open (pgdb HANDOVER.md).

## Design notes (2026-12-08)

Carried over from v1.

1. **Time zone is always IST, by design, in every database.** Set the server
   and session time zone to `Asia/Kolkata`. Use `timestamptz`. The API states
   the offset (`+05:30`). See [conduct.md](conduct.md). Never store naive local
   times.
2. **`person` is renamed `user`** everywhere.
3. **Legal name (superseded 2026-12-09).** `legal_name` is the name returned
   by OIDC at on-boarding, and there is no separate `oidc_name` or fuzzy match.
   Verification for now is that the OIDC email matches a pattern the platform
   admin configures. Stronger methods (HEI, DigiLocker, APAAR, NAD) are future.
4. **`user.meta` jsonb** for unforeseen but indexable metadata, GIN-indexed.
   Rules _(assumed)_: no secrets, no UIDAI-derived values, promote stable keys
   to columns. It counts as personal data for erasure and consent.
5. **Role grant payload:** `{"user": USER_ID, "roles": [ROLE_1, ...]}`.
6. **`notice_version` is a URL to git-versioned raw text** (GitHub first,
   possibly Forgejo later). Store a commit-SHA permalink and the SHA-256 of the
   text, and mirror the repository _(assumed)_.

## Design notes (v2)

1. **Run is the unit.** T1, T2, T3 are Runs, each with its own author, source,
   content and quizzes, which keeps them auditable. **Course** is a thin entity:
   identity only. Current Runs are derived from status, and the archive is a
   query.
2. **The bundle is the source of truth for content.** The database keeps its
   hash, manifest and item ids. It never edits content.
3. **Item ids are strings, validated by jsonb membership.** Accepted cost: no
   foreign key.
4. **Quizzes use a separate question bank.** Each attempt records the questions
   drawn and the seed.
5. **Cross-Run queries** ("which Runs use this item") are manifest queries.
   Expected to be rare: takedowns, accessibility fixes, grievances.
6. **A git forge is an authoring route.** Commit SHA and bundle hash together
   make a revision verifiable, the same idea as `notice_version`.
7. **No shared content across Runs.** A copied repo can seed a new Run, but each
   Run carries its own copy, deduplicated by hash if storage matters.
8. **Revisions are relaxed, with one hard check.** Content integrity is the
   Org's discipline. The platform refuses only a revision that would orphan
   attempt or progress rows.
9. **Approval is the `run.approve` permission.** Authors hold `course_moderator`
   by default, so self-approval is the default. Tightening is a change of
   default grants and nothing else.
10. **RBAC now, ABAC later.** Roles are data that collect permissions. Code
    checks permissions on resources, so an attribute condition can be added
    later without a schema change.
11. **Content sharing is the moderator's call.** Each Run has its own repository.
    A new Run may copy one its author can read, so two Runs can still share
    history and commits.
    A platform service that manages a forge for beginners is future. See
    [future.md](future.md).
12. **Roll our own.** No Open edX or Frappe adoption. Decided 2026-12-09.

## Constraints and rules

**Identity lock (decision 4)**
- `legal_name` and `date_of_birth` can change only while `now() <
  onboarding_ends_at` and `identity_locked_at` is null.
- `apaar_abc_id` locks the same way, but its window starts when it is first set.
- After the lock, a change needs an audited admin correction path _(assumed)_,
  with a reason.
- Enforce it in the database (trigger or constraint), not only in the app.
- The window applies to everyone, including authors and moderators.

**Run revisions**
- `run.revisions` is append-only: entries are added, never edited or deleted.
  Content is not frozen. Revisions are patches and hot-fixes, and keeping them
  small is the Org's discipline.
- **Refused:** a revision that drops an `item_id` already used by an attempt or
  progress row of the Run. Enforced by a database trigger with a row lock.
- Every revision and every Run state transition writes an AuditEvent.
- Approval is the `run.approve` permission of `course_moderator`. Authors hold
  it by default. Changes to roles and grants are audited.
- Malware scan and accessibility check (decision 6) run on every revision. A
  WCAG failure warns and logs, and does not block _(assumed)_.

**Minors**
- `is_minor` is derived from `date_of_birth`.
- A minor's consent rows record the guardian in `given_by` _(assumed)_.
- No behavioural tracking or targeted content for minors. To confirm against
  the DPDP Rules text.

**Identifiers**
- No UIDAI or Aadhaar number is stored, hashed or logged (decision 3).
- APAAR/ABC ID is optional.
- Verification evidence is stored as a reference, not a copy.

**Append-only tables**
- Consent and AuditEvent accept INSERT only. Revoke UPDATE and DELETE for the
  application role. Add a trigger as a second guard.

**Content access**
- All buckets are private. There are two paths:
  - **Gated:** learners, and `run_auditor`s of `closed` or non-`all` Runs, start
    at a URL on a separate content host, which sets a path-scoped cookie. A
    reverse proxy checks each file with the API and streams it from private
    S3. No S3 URL reaches the client. Only items whose `starts_at` has passed
    are served _(assumed)_. See [api.md](api.md) flow 3.
  - **Public, via CDN:** a Run with `access_mode` `open` or `preview` and
    `access_audience` `all` (and the teasers of every Run) is published by a
    worker to a separate public prefix, `public/runs/<run_id>/<rev_no>/`. The
    CDN serves it to anyone, signed in or not, which takes the load off the
    server. No signed URLs and no schedule gating apply on this path.
- The public prefix stays a private bucket. Only the CDN reads it, through the
  authenticated origin already in [architecture.md](architecture.md). It is
  never a public bucket.
- Revision paths contain `rev_no`, so objects are immutable. A new revision
  moves the `current_rev` pointer, and the pointer and catalogue pages get a
  short cache lifetime.
- Changing a Run to a narrower access, or suspending it, removes the public
  copy and purges the CDN cache. Audited.
- Public content holds no personal data and no answer keys.
- Question banks and answer keys are never served to learners or the CDN.

**Deletion and retention**
- Erase or anonymise User fields on request. The User row itself is never
  deleted, because a later audit may show malicious behaviour: status becomes
  `erased`, personal fields are scrubbed, and `oidc_subject` stays
  _(decided in review; needs legal review under DPDP)_. Keep AuditEvent rows for the
  retention period with `actor_user_id` as an opaque key _(assumed)_. Needs
  legal review.
- Erasure scrubs the live records only. The personal data stays in
  `pii_archive` (see above) _(decided 2026-12-15; legal advice later)_.
- Forum posts by an erased user are anonymised, not deleted _(assumed)_.
- Certificates keep `serial`, `signature` and `status` so they stay verifiable.

**Self-enrolment**
- Open to a User who meets the Run's rules, inside the enrolment window.

## How the SWAYAM-driven decisions map

| Decision (architecture.md)                    | Where it lands                                           |
|-----------------------------------------------|----------------------------------------------------------|
| 1 Data centre in India                        | PostgreSQL and S3 in ap-south-1                          |
| 3 OIDC, non-UIDAI ID, optional APAAR/ABC      | `User.oidc_subject`, `User.apaar_abc_id`                 |
| 4 Legal identity and DOB lock                 | `User.identity_locked_at`, `onboarding_ends_at`, DB guard |
| 5 Consent and notice ledger                   | `Consent`                                                |
| 6 WCAG 2.1 AA                                 | current revision's manifest accessibility data, checked on each revision |
| 7 Hardware clock sync                         | Server timestamps on `Consent` and `AuditEvent`          |
| 8 Real client information through the edge    | `AuditEvent.client_ip`                                   |
| 9 ID verification through HEIs                | Now: OIDC email pattern. Later: `Org`, `user_org_verification` |
| 10 3-2-1 log retention                        | Outside the DB: log shipping, with `AuditEvent` a source |
| 11 Breach and incident workflow               | Private ticket tracker, outside the forum. Not modelled  |
| 12 Moderation and grievance workflow          | Forum service. Grievance fields not modelled             |

## Decided in review (2026-12-09)

1. **Content sharing:** the moderator's call. Runs may share a commit. Forking
   is a forge action. A forge-management service is future.
2. **Patch versus major change:** Org discipline, not enforced.
3. **Tightening approval:** future. Nothing depends on it.
4. **Approve or reject:** the `course_moderator` role. The admin may also
   suspend a running Run (kill-switch).
5. **Schedule:** per item `{starts_at, ends_at}` as jsonb. Weeks are UI only.
6. **Item id:** `ccc-rrr-ii`, platform admin setting.
7. **Question bank:** platform SDK samplers, draw id `{seed, sampler_name,
   sampler_version}`.
8. **Forge:** Org side must use the same OIDC as the platform. A self-hosted
   Forgejo, described in api.md under Forge (revised in a later review).
9. **HEI:** an Org that verifies people, for now. A tenant is future. A User may
   belong to several Orgs.
10. **Grievance workflow:** outsourced to forge issues. Out of scope.
    _Superseded 2026-12-11:_ grievances are private threads in the forum
    service, since a learner may have no forge account and a complaint may hold
    personal data.
11. **ID verification:** OIDC and email for now. Other methods are future.
12. **Certificate verification:** future, a SWAYAM compliance milestone.
13. **Erasure versus audit:** accepted provisionally (opaque actor key).
14. **Guardian model:** future, a SWAYAM compliance milestone.
15. **Platform choice:** roll our own.
16. **Legal name:** the name returned by OIDC, with the email pattern check.

## Decided later in review (2026-12-09)

- **Deadline extensions and schedule edits:** all allowed. Org discipline.
  Rules will be amended if something goes awry.
- **Write access:** an `author` grant scoped to the Run (or its Course or Org).
  `run.meta.author` is not used.
- **Item id limits:** 256 items per Run and 4096 Runs per Course are fine for
  now.
- **Email pattern:** one platform-wide pattern. Several Orgs are joined with
  `|`.
- **Current Runs:** derived from status, not a flag.
- **Sampler retention:** never. Third-party plug-in path for older samplers.
- **Quiz:** not in scope now. Only the question bank.
- **Role list:** see Role.
- **Setting `onboarding_window`:** ISO 8601 duration, default `P7D`. Applies to Users who first log in after a change.
- **Setting `erasure_grace_period`** _(decided 2026-12-17)_: ISO 8601 duration,
  default `P7D` _(assumed)_. A platform admin may change it. It applies to
  erasures requested after the change _(assumed)_.

- **Learner grant:** stored. On-boarding default is `run_auditor`.
- **`course_moderator` grants `author`:** confirmed.
- **Auditor per Run:** acceptable for now.
- **"All" includes visitors who are not signed in.** Open-for-all content is
  served from the CDN, and that is acceptable.
- **Default `run_auditor` grant:** platform-wide. Its `granted_by` is null, because the system grants it.
- **Access after close:** the access mode stays in force when a Run is `closed`
  or `archived`. Some Runs can be read-only always, with no timed completion.
- **Jobs and uploads:** a `job` table and an SQS queue (with a dead-letter
  queue) for dispatch. Uploads go to a dedicated S3 bucket in the IaC.
- **Uploads:** go through the API in client-split parts. Clients have read-only
  access to S3. This needs an `upload` table. Size cap, part size and expiry
  are platform settings.
- **Question-bank write access:** Course-scoped. An author of any Run in the
  Course gets `qb.write` on that Course's bank. The bank belongs to a Course, not
  an Org. One bank per Course (2026-12-11).
- **Suspended Runs:** the status to restore is kept in `run.meta.suspended_from`,
  not a column.
- **Run access:** `access_mode` open, preview or closed, with audience `all` or
  `run_auditor`, and teasers always shown.
- **AuditEvent scope:** nullable `org_id` and `run_id`, set at write time, so scoped `log_auditor` grants can filter.
- **Role permissions added:** `user.read`, `role.read`, `course.update`, and `role.grant:<role>` per role.

## Proposed in the API review (2026-12-10)

The points of this review in [api.md](api.md) section 7 are decided
(2026-12-16) and mirrored above.

- **New or changed fields** (mechanical, from the same review):
  `user.onboarding_finished_at`, the `notice` table, the consent `purpose`
  enum, `upload.size_bytes` as bigint, `run.current_rev` and the Run dates
  nullable in `draft`, the full `job.kind` enum, and one AuditEvent `action`
  enum.

## Open questions

None at present. Deferred items are in [future.md](future.md).
