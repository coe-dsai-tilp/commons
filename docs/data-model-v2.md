# Data model v2

**Proposal.** Supersedes [data-model.md](data-model.md) (v1), which is kept for
history. Nothing here is decided except where it cites a decision in
[architecture.md](architecture.md) or a point the author stated in review.
Items marked _(assumed)_ are my assumptions and need confirmation.

Proposed store: PostgreSQL, in ap-south-1 (decision 1 in architecture.md).
Content (course bundles, question banks, uploads, certificates) lives in
private S3 in the same region. The database holds keys, hashes and metadata.

## What changed from v1

| Topic | v1 | v2 |
|-------|----|----|
| Operative unit | Course owns content; Run is an offering | **Run** is the operative unit. A course is only a name that groups Runs |
| Content | `module` and `item` tables | A **bundle** (ZIP) in S3 carrying its own manifest. No `course`, `module` or `item` tables |
| Item identity | `item_id` FK | A stable string `item_id` from the manifest, checked by membership in `run_version.item_ids` |
| Versioning | Open question | `run_version`, pinned by enrolments |
| Quizzes | Questions in `item.body` | Separate versioned **question bank**. The bundle holds only a descriptor |
| Authoring | ZIP only | ZIP, or a git forge commit built into the bundle |
| Moderation | Gap | `forum_post` and `report` added |
| Role scopes | course, run, org, platform | run, org, platform |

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
    USER ||--o{ CONSENT : records
    USER ||--o{ ENROLMENT : makes
    USER ||--o{ USER_ORG_VERIFICATION : "verified by"
    ORG ||--o{ USER_ORG_VERIFICATION : verifies
    ORG ||--o{ ROLE_GRANT : "scope of"
    ORG ||--o{ RUN : owns
    RUN ||--o{ ROLE_GRANT : "scope of"
    RUN ||--o{ RUN_VERSION : "has versions"
    QUESTION_BANK ||--o{ RUN_VERSION : "pinned by"
    RUN_VERSION ||--o{ ENROLMENT : "pinned by"
    ENROLMENT ||--o{ ATTEMPT : produces
    ENROLMENT ||--o{ PROGRESS : tracks
    ENROLMENT ||--o| CERTIFICATE : earns
    RUN ||--o{ FORUM_POST : hosts
    FORUM_POST ||--o{ REPORT : "reported in"
    USER ||--o{ FORUM_POST : writes
    USER ||--o{ AUDIT_EVENT : "acts in"
```

Reading it: a **Run** belongs to an Org. Its content arrives as a series of
**run versions**, each a frozen bundle. An **Enrolment** pins to the run
version the learner joined. Attempts and progress refer to items by a string
`item_id`, not by a foreign key.

## Entities

Types are indicative. Every table also has `id` (UUID), `created_at` and
`updated_at`, unless it is append-only (then no `updated_at`).

### User

| Field                 | Type        | Notes                                                        |
|-----------------------|-------------|--------------------------------------------------------------|
| `oidc_subject`        | text, unique| Identity from the OIDC provider (decision 3)                 |
| `oidc_name`           | text, null  | Name as given by the OIDC provider. Not locked. See note 3   |
| `legal_name`          | text        | Locked after on-boarding (decision 4)                        |
| `date_of_birth`       | date        | Locked after on-boarding (decision 4)                        |
| `is_minor`            | boolean     | Derived from DOB. Recomputed, never hand-set                 |
| `apaar_abc_id`        | text, null  | Optional (decision 3). Format and validation to confirm      |
| `identity_locked_at`  | timestamptz, null | Set when the on-boarding window closes                 |
| `onboarding_ends_at`  | timestamptz | End of the "hot" window                                      |
| `email`               | text        | Contact. Verification state to confirm _(assumed)_           |
| `status`              | enum        | active, suspended, erasure_pending, erased _(assumed)_       |
| `meta`                | jsonb       | Unforeseen metadata. GIN-indexed. See note 4                 |

There is **no UIDAI number**, no Aadhaar number and no Aadhaar-derived value
in any column (decision 3).

### Role grant

| Field         | Type        | Notes                                                       |
|---------------|-------------|-------------------------------------------------------------|
| `user_id`     | FK User     |                                                             |
| `role`        | enum        | learner, author, moderator, admin                           |
| `scope_type`  | enum        | run, org, platform _(platform assumed)_                     |
| `scope_id`    | UUID, null  | Points to the Run or Org. Null for platform scope           |
| `granted_by`  | FK User     |                                                             |
| `valid_from`, `valid_to` | timestamptz | `valid_to` null means open-ended                |

Authorisation checks read this table only. Roles are not stored on User.

API payload for POST and QUERY (note 5):

```json
{"user": USER_ID, "roles": [ROLE_1, ROLE_2]}
```

Scope is carried alongside, because a role without a scope is ambiguous. The
exact shape is to be fixed in the API design.

An Org admin approves Runs in their Org. An author may not approve their own
Run _(assumed)_.

### Consent (append-only)

| Field            | Type        | Notes                                                    |
|------------------|-------------|----------------------------------------------------------|
| `user_id`        | FK User     |                                                          |
| `notice_version` | text (URL)  | Permalink to the notice text the user saw. See note 6    |
| `notice_sha256`  | text        | Hash of that text, so tampering is detectable _(assumed)_ |
| `purpose`        | text        | One purpose per row                                      |
| `action`         | enum        | grant, withdraw                                          |
| `recorded_at`    | timestamptz | Server time (hardware-synced clock, decision 7)          |
| `source`         | enum        | web, app, api, guardian, import _(assumed)_              |
| `given_by`       | FK User, null | For a minor, the guardian _(assumed)_                  |

The current state of a consent is the latest row per user and purpose. Rows
are never updated or deleted.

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
| `method`       | enum        | digilocker, apaar, nad, manual _(assumed)_                 |
| `status`       | enum        | pending, verified, rejected, revoked                       |
| `verified_at`  | timestamptz, null |                                                      |
| `evidence_ref` | text, null  | Pointer to a reference only. No document copy by default   |

### Run

The operative unit. Enrolment, schedule, progress and certificates attach to
a Run.

| Field            | Type         | Notes                                                    |
|------------------|--------------|----------------------------------------------------------|
| `org_id`         | FK Org       | Owner. Its admin approves versions                       |
| `course_name`    | text         | A label that groups Runs for later access. No table      |
| `name`           | text         | For example "Jan 2027 batch"                             |
| `starts_at`, `ends_at` | timestamptz | `ends_at` null for self-paced _(assumed)_          |
| `enrol_opens_at`, `enrol_closes_at` | timestamptz | Self-enrolment window                 |
| `capacity`       | int, null    |                                                          |
| `certificate_rules` | jsonb     | For example pass mark                                    |
| `current_version_id` | FK run_version, null | The approved version new enrolments join   |
| `status`         | enum         | draft, scheduled, open, running, closed, archived _(assumed)_ |

### run_version

One frozen bundle of content for a Run. A new upload is a new version.

| Field            | Type         | Notes                                                    |
|------------------|--------------|----------------------------------------------------------|
| `run_id`         | FK Run       | Unique with `version_no`                                 |
| `version_no`     | int          | 1, 2, 3 ...                                              |
| `state`          | enum         | draft, submitted, approved, rejected, superseded _(assumed)_ |
| `bundle_sha256`  | text         | Hash of the uploaded ZIP. Freezes the content            |
| `s3_prefix`      | text         | `runs/<run_id>/<version_no>/` in ap-south-1              |
| `manifest`       | jsonb        | Parsed from the bundle: modules, items, kinds, schedule, accessibility. GIN-indexed |
| `item_ids`       | jsonb        | Array of stable item ids, generated at freeze. See below |
| `schedule`       | jsonb        | Map of `item_id` to week offset. Sources below           |
| `question_bank_id` | FK question_bank, null | Pinned bank version, if the run has quizzes |
| `source_repo`, `source_commit` | text, null | Optional authoring source in a git forge. See below |
| `submitted_by`, `reviewed_by` | FK User, null |                                            |
| `review_comment` | text, null   | Required on rejection                                    |
| `reviewed_at`    | timestamptz, null |                                                     |

Only a `draft` version is editable. After approval the manifest, `item_ids`
and schedule are frozen.

**Bundle.** A ZIP uploaded by signed URL into a private quarantine prefix. A
worker, never the API server, validates and extracts it _(assumed)_: path
traversal, symlinks, size and file-count caps, expansion ratio, malware scan,
file-type whitelist. Each file is an object at `s3_prefix` plus its path. Folder
paths are the S3 key prefixes.

**Stable item ids.** At freeze, the backend builds the list of item ids. An
id comes from the manifest if the author gave one. Otherwise it is generated on
first appearance and carried forward across versions through a rename map, so a
renamed file keeps its id _(assumed)_. Membership is checked with the jsonb `?`
operator on `item_ids`. A foreign key is not possible. If bad ids ever appear,
add a derived table `run_item(run_version_id, item_id)` for real integrity.

**Schedule.** A map from `item_id` to a week offset. It comes from the UI, a
`schedule.yaml` in the bundle, file frontmatter, or a mix _(assumed: UI beats
the metadata file, which beats frontmatter; items with no entry fall in week
1)_. Dates are `starts_at` plus the offset, in IST. Validation: every key must
be in `item_ids`, and offsets are non-negative integers.

**Authoring source (in v2, per the author).** A git forge (GitHub to start,
a self-hosted Forgejo in India later) is a first-class way to author a Run.
`source_repo` and `source_commit` pin the exact commit a version was built
from. On approval, a worker builds the bundle from that commit into S3, and
`bundle_sha256` freezes it. A pull request can serve as the review trail
_(assumed)_. Learners are served only from S3 and never touch the forge. Large
media (video) goes straight to S3 and is referenced by the manifest, not
committed to git _(assumed)_. The plain ZIP upload remains the route for
authors without git, and then both fields are null.

### question_bank

A separate, versioned archive of questions. Kept server-side so answer keys
are never in the learner-facing bundle.

| Field          | Type         | Notes                                                      |
|----------------|--------------|------------------------------------------------------------|
| `org_id`       | FK Org       |                                                            |
| `name`, `version_no` | text, int | Unique pair                                              |
| `sha256`       | text         | Hash of the archive                                        |
| `s3_key`       | text         | Server-only prefix. IAM access for the grading worker only |
| `question_ids` | jsonb        | Ids available in this version, with tags and difficulty    |

A quiz item in the bundle is only a descriptor (_assumed_): bank name, number of
questions, tags, difficulty, time limit. The server draws the questions.

### Enrolment

| Field            | Type      | Notes                                                       |
|------------------|-----------|-------------------------------------------------------------|
| `user_id`        | FK User   |                                                             |
| `run_id`         | FK Run    | Unique with `user_id`                                       |
| `run_version_id` | FK run_version | The version the learner joined. Content never changes under them _(assumed)_ |
| `status`         | enum      | enrolled, completed, withdrawn, removed                     |
| `enrolled_at`    | timestamptz |                                                           |
| `source`         | enum      | self, hei, admin _(assumed)_                                |

### Attempt and Progress

| Field        | Type        | Notes                                                       |
|--------------|-------------|-------------------------------------------------------------|
| Attempt: `enrolment_id` | FK |                                                              |
| Attempt: `item_id` | text  | Must be in the enrolment's `run_version.item_ids`           |
| Attempt: `generated` | jsonb | Question ids drawn and the random seed. Makes every attempt reproducible for audit or grievance |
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
AuditEvent. A separate grievance entity under the IT Rules is still open.

| Field          | Type        | Notes                                                      |
|----------------|-------------|------------------------------------------------------------|
| `post_id`      | FK forum_post |                                                          |
| `reporter_id`  | FK User     |                                                            |
| `reason`       | enum, text  | For example abuse, copyright, privacy, other _(assumed)_   |
| `status`       | enum        | open, actioned, dismissed _(assumed)_                      |
| `handled_by`   | FK User, null | A moderator                                              |
| `resolution`   | text, null  | Required to close                                          |
| `due_at`       | timestamptz, null | Deadline from the IT Rules. To confirm               |

### AuditEvent (append-only)

| Field          | Type        | Notes                                                     |
|----------------|-------------|-----------------------------------------------------------|
| `occurred_at`  | timestamptz | Hardware-synced clock (decision 7)                        |
| `actor_user_id`| FK User, null | Null for system events                                  |
| `action`       | text        | For example login, role.grant, run.submitted, run.approved |
| `object_type`, `object_id` | text, UUID |                                          |
| `client_ip`    | inet        | Real client IP read from the trusted edge header (decision 8) |
| `request_id`   | text        | Ties to origin and edge logs                              |
| `detail`       | jsonb       | No secrets and no unnecessary personal data               |

## Design notes (2026-12-08)

Carried over from v1.

1. **Time zone is always IST, by design, in every database.** Set the server
   and session time zone to `Asia/Kolkata`. Use `timestamptz`. The API states
   the offset (`+05:30`). See [conduct.md](conduct.md). Never store naive local
   times.
2. **`person` is renamed `user`** everywhere.
3. **OIDC name versus legal name.** Keep both. A fuzzy comparison at
   on-boarding flags a low score for review and never blocks _(assumed)_. The
   real check is `user_org_verification` through an HEI.
4. **`user.meta` jsonb** for unforeseen but indexable metadata, GIN-indexed.
   Rules _(assumed)_: no secrets, no UIDAI-derived values, promote stable keys
   to columns. It counts as personal data for erasure and consent.
5. **Role grant payload:** `{"user": USER_ID, "roles": [ROLE_1, ...]}`.
6. **`notice_version` is a URL to git-versioned raw text** (GitHub first,
   possibly Forgejo later). Store a commit-SHA permalink and the SHA-256 of the
   text, and mirror the repository _(assumed)_.

## Design notes (v2)

1. **Run is the unit.** A course is a name, not an entity.
2. **The bundle is the source of truth for content.** The database keeps its
   hash, manifest and item ids. It never edits content.
3. **Item ids are strings, validated by jsonb membership.** Accepted cost: no
   foreign key.
4. **Quizzes use a separate question bank.** Each attempt records the questions
   drawn and the seed.
5. **Cross-Run queries** ("which Runs use this item") are manifest queries.
   Expected to be rare: takedowns, accessibility fixes, grievances.
6. **A git forge is an authoring route.** Commit SHA and bundle hash together
   make a version verifiable, the same idea as `notice_version`.
7. **No shared content across Runs.** Each Run carries its own copy, deduplicated
   by hash if storage matters. A `course` table can be added later if sharing
   is wanted, and nothing here blocks it.

## Constraints and rules

**Identity lock (decision 4)**
- `legal_name` and `date_of_birth` can change only while `now() <
  onboarding_ends_at` and `identity_locked_at` is null.
- After the lock, a change needs an audited admin correction path _(assumed)_,
  with a reason.
- Enforce it in the database (trigger or constraint), not only in the app.
- The window applies to everyone, including authors and moderators.

**Run versions**
- Only a `draft` `run_version` is editable. Approval freezes `bundle_sha256`,
  `manifest`, `item_ids` and `schedule`. Enforce it with a trigger.
- A rejected version returns to `draft` with a comment.
- An Org admin cannot approve a version they submitted.
- Every transition writes an AuditEvent.
- Accessibility check (decision 6) must pass before submission, or an admin
  records a time-bound exception _(assumed)_.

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
- All buckets are private. Learners get short-lived signed URLs, and only for
  items whose week has opened _(assumed)_.
- Question banks and answer keys are never served to learners.

**Deletion and retention**
- Erase or anonymise User fields on request. Keep AuditEvent rows for the
  retention period with `actor_user_id` as an opaque key _(assumed)_. After
  retention, purge. Needs legal review.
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
| 6 WCAG 2.1 AA                                 | `run_version.manifest` accessibility data, check before submission |
| 7 Hardware clock sync                         | Server timestamps on `Consent` and `AuditEvent`          |
| 8 Real client information through the edge    | `AuditEvent.client_ip`                                   |
| 9 ID verification through HEIs                | `Org`, `user_org_verification`                           |
| 10 3-2-1 log retention                        | Outside the DB: log shipping, with `AuditEvent` a source |
| 11 Breach and incident workflow               | Not modelled yet. Needs an Incident entity later         |
| 12 Moderation and grievance workflow          | `forum_post`, `report`. Grievance entity still open      |

## Open questions

- **Content sharing.** Confirm that Runs never share content. If they do, add
  a `course` table and a `course_version`.
- **Org-admin schedule edits.** Can the Org admin change the schedule, or only
  approve or reject?
- **Schedule granularity.** Week per item, or per module only?
- **Item id rules.** Exact format, and the rename map between versions.
- **Question bank.** Draw rules, reuse limits, and who authors and approves a
  bank version.
- **Forge authoring.** Decided to be in v2. Still open: the review model (pull
  request versus the Org admin gate alone), how media is referenced, and which
  forge account owns the repositories.
- **HEI modelling.** Only an Org that verifies people, or also a tenant? Can a
  User belong to several?
- **Grievance workflow.** Entities, status, deadlines and the officer, from the
  IT Rules.
- **ID verification.** Order of DigiLocker, APAAR and NAD, what each returns,
  and what we may store.
- **Certificate verification.** Public verify page by `serial`, signing key
  custody, and what happens after erasure.
- **Erasure versus audit.** Is the opaque-key rule enough for DPDP and CERT-In
  together?
- **Guardian model.** How a guardian is identified and recorded.
- **Platform choice.** If Open edX or Frappe Learning is adopted instead, this
  model becomes an adaptation layer. See v1 for the mapping.
