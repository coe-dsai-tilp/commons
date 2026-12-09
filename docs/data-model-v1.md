# Data model (v1, superseded)

> **Superseded** by [data-model.md](data-model.md). Kept for history only. The
> Course → Module → Item model, `oidc_name`, the run pin and the role enum
> below are no longer current.

**Proposal.** Nothing here is decided except where it cites a decision in
[architecture.md](architecture.md). Items marked _(assumed)_ are my
assumptions from the conversation and need confirmation.

Proposed store: PostgreSQL, in ap-south-1 (decision 1 in architecture.md).
Object files (video, uploads, certificates) live in S3 in the same region.
The database holds only keys and metadata for them.

## Overview

One identity table, **User**, serves learners, creators and moderators.
Roles are not separate kinds of user. A **Role grant** links a User to a
role and a scope. The same User can be an author of one Course and a learner
in another Run.

```mermaid
erDiagram
    USER ||--o{ ROLE_GRANT : holds
    USER ||--o{ CONSENT : records
    USER ||--o{ ENROLMENT : makes
    USER ||--o{ USER_ORG_VERIFICATION : "verified by"
    ORG ||--o{ USER_ORG_VERIFICATION : verifies
    ORG ||--o{ ROLE_GRANT : "scope of"
    COURSE ||--o{ ROLE_GRANT : "scope of"
    COURSE ||--o{ RUN : "offered as"
    RUN ||--o{ ROLE_GRANT : "scope of"
    COURSE ||--o{ MODULE : contains
    MODULE ||--o{ ITEM : contains
    RUN ||--o{ ENROLMENT : has
    ENROLMENT ||--o{ ATTEMPT : produces
    ITEM ||--o{ ATTEMPT : "attempted in"
    ENROLMENT ||--o{ PROGRESS : tracks
    ITEM ||--o{ PROGRESS : "tracked on"
    ENROLMENT ||--o| CERTIFICATE : earns
    USER ||--o{ AUDIT_EVENT : "acts in"
```

Reading the hierarchy: **Course** contains **Module**, which contains
**Item**. A **Run** is one scheduled offering of a Course. Enrolments,
attempts, progress and certificates belong to a Run, not to the Course.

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
| `user_id`   | FK User   |                                                             |
| `role`        | enum        | learner, author, moderator, admin                           |
| `scope_type`  | enum        | course, run, org, platform _(platform assumed)_             |
| `scope_id`    | UUID, null  | Points to the Course, Run or Org. Null for platform scope   |
| `granted_by`  | FK User   |                                                             |
| `valid_from`, `valid_to` | timestamptz | `valid_to` null means open-ended                |

Authorisation checks read this table only. Roles are not stored on User.

API payload for POST and QUERY (note 5):

```json
{"user": USER_ID, "roles": [ROLE_1, ROLE_2]}
```

Scope (`scope_type`, `scope_id`) is carried alongside, because a role without
a scope is ambiguous. The exact shape, for example `{"user": ..., "roles":
[...], "scope": {"type": "run", "id": ...}}`, is to be fixed in the API
design.

### Consent (append-only)

| Field            | Type        | Notes                                                    |
|------------------|-------------|----------------------------------------------------------|
| `user_id`      | FK User   |                                                          |
| `notice_version` | text (URL)  | Permalink to the notice text the user saw. See note 6    |
| `notice_sha256`  | text        | Hash of that text, so tampering is detectable _(assumed)_ |
| `purpose`        | text        | One purpose per row                                      |
| `action`         | enum        | grant, withdraw                                          |
| `recorded_at`    | timestamptz | Server time (hardware-synced clock, decision 7)          |
| `source`         | enum        | web, app, api, guardian, import _(assumed)_              |
| `given_by`       | FK User, null | For a minor, the guardian _(assumed)_                |

The current state of a consent is the latest row per user and purpose.
Rows are never updated or deleted.

### Org (HEI)

| Field          | Type | Notes                                                           |
|----------------|------|-----------------------------------------------------------------|
| `name`         | text |                                                                 |
| `kind`         | enum | hei, partner, platform _(assumed)_                             |
| `external_ref` | text, null | Identifier in an external registry. To confirm            |

### user_org_verification

| Field          | Type        | Notes                                                      |
|----------------|-------------|------------------------------------------------------------|
| `user_id`    | FK User   |                                                            |
| `org_id`       | FK Org      | The HEI vouching for the user (decision 9)               |
| `method`       | enum        | digilocker, apaar, nad, manual _(assumed)_                 |
| `status`       | enum        | pending, verified, rejected, revoked                       |
| `verified_at`  | timestamptz, null |                                                      |
| `evidence_ref` | text, null  | Pointer to a reference only. No document copy by default   |

### Course

| Field         | Type  | Notes                                                           |
|---------------|-------|-----------------------------------------------------------------|
| `title`, `slug`, `summary` | text | `slug` unique                                       |
| `owner_org_id`| FK Org, null |                                                          |
| `status`      | enum  | draft, published, archived                                      |
| `version`     | int   | Content version. Versioning approach to confirm _(assumed)_    |

### Run

| Field          | Type         | Notes                                                     |
|----------------|--------------|-----------------------------------------------------------|
| `course_id`    | FK Course    | Which content version is pinned. To confirm               |
| `name`         | text         | For example "Jan 2027 batch"                              |
| `starts_at`, `ends_at` | timestamptz |                                                    |
| `enrol_opens_at`, `enrol_closes_at` | timestamptz | Self-enrolment window (see below)        |
| `capacity`     | int, null    |                                                           |
| `status`       | enum         | scheduled, open, running, closed                          |

### Module and Item

| Field          | Type        | Notes                                                      |
|----------------|-------------|------------------------------------------------------------|
| Module: `course_id`, `position`, `title` | | Ordered section or week                    |
| Item: `module_id`, `position`, `title`   | |                                            |
| Item: `kind`   | enum        | video, reading, quiz, assignment                           |
| Item: `storage_key` | text, null | S3 key for video or file content                      |
| Item: `body`   | jsonb, null | Reading text, quiz questions or assignment spec            |
| Item: `accessibility` | jsonb | Captions, transcripts, alt text (WCAG 2.1 AA, decision 6) |

### Enrolment

| Field        | Type      | Notes                                                         |
|--------------|-----------|---------------------------------------------------------------|
| `user_id`  | FK User |                                                               |
| `run_id`     | FK Run    | Unique with `user_id`                                       |
| `status`     | enum      | enrolled, completed, withdrawn, removed                       |
| `enrolled_at`| timestamptz |                                                             |
| `source`     | enum      | self, hei, admin _(assumed)_                                  |

### Attempt and Progress

| Field        | Type        | Notes                                                       |
|--------------|-------------|-------------------------------------------------------------|
| Attempt: `enrolment_id`, `item_id` | FK |                                               |
| Attempt: `submitted_at`, `answers` (jsonb), `score`, `graded_by` | | Many attempts per item |
| Progress: `enrolment_id`, `item_id` | FK | Unique pair                                     |
| Progress: `state` | enum   | not_started, in_progress, done                              |
| Progress: `last_position` | int, null | For example video seconds                       |

### Certificate

| Field           | Type        | Notes                                                    |
|-----------------|-------------|----------------------------------------------------------|
| `enrolment_id`  | FK Enrolment, unique |                                                 |
| `issued_at`     | timestamptz |                                                          |
| `serial`        | text, unique| Public verification number                               |
| `signature`     | text        | Signature over the legal name, course, run and date      |
| `storage_key`   | text        | S3 key of the rendered PDF                               |
| `status`        | enum        | valid, revoked                                           |

The legal name on the certificate comes from the locked User record.

### AuditEvent (append-only)

| Field          | Type        | Notes                                                     |
|----------------|-------------|-----------------------------------------------------------|
| `occurred_at`  | timestamptz | Hardware-synced clock (decision 7)                        |
| `actor_user_id` | FK User, null | Null for system events                             |
| `action`       | text        | For example login, role.grant, identity.update            |
| `object_type`, `object_id` | text, UUID |                                          |
| `client_ip`    | inet        | Real client IP read from the trusted Cloudflare header (decision 8) |
| `request_id`   | text        | Ties to origin and edge logs                              |
| `detail`       | jsonb       | No secrets and no unnecessary personal data               |

## Design notes (2026-12-08)

Decisions and open points from review, recorded before the scenarios were read.

1. **Time zone is always IST, by design, in every database.** Set the server
   and session time zone to `Asia/Kolkata`. Use `timestamptz` columns. The API
   states the offset (`+05:30`) explicitly. This is a universal rule for the
   whole software. See [conduct.md](conduct.md) and
   [architecture.md](architecture.md). Caveat: `timestamptz` stores an
   instant, so correctness depends on every client sending an offset. Never
   store naive local times.
2. **`person` is renamed `user`** everywhere: entity, foreign keys (`user_id`,
   `actor_user_id`) and the verification table (`user_org_verification`).
3. **OIDC name versus legal name.** Keep both. `oidc_name` is what the provider
   says. `legal_name` is the locked record. They should correlate, but a strict
   match is not possible (initials, order, transliteration, Indian name
   variants). Proposal _(assumed)_: a fuzzy comparison at on-boarding that
   flags a low score for review and never blocks. The real check is
   `user_org_verification`, where an HEI vouches for the legal identity
   through DigiLocker, APAAR or NAD. That replaces any separate verification
   of `legal_name`.
4. **`user.meta` jsonb** holds unforeseen but indexable metadata. Add a GIN
   index. Rules _(assumed)_: no secrets, no UIDAI-derived values, and anything
   that proves to be stable moves into a real column. Personal data in `meta`
   is still personal data for erasure and consent.
5. **Role grant payload** for POST and QUERY:
   `{"user": USER_ID, "roles": [ROLE_1, ...]}`. One request can grant or list
   several roles for a user. Scope travels with it (see the Role grant table).
6. **`notice_version` is a URL to git-versioned raw text**, hosted on GitHub to
   start with and possibly a self-hosted Forgejo later. This is a good choice:
   history is public and diffable, and a user can verify what they agreed to
   long after. Two refinements _(assumed)_:
   - Store a **permalink pinned to a commit SHA**, never a branch URL. A
     branch URL changes under the ledger.
   - Store the **SHA-256 of the text** (`notice_sha256`). If the host moves
     from GitHub to Forgejo, URLs change but the hash still proves the text.
   Mirror the notice repository somewhere we control, so a host outage or
   takedown does not break the evidence.

## Constraints and rules

**Identity lock (decision 4)**
- `legal_name` and `date_of_birth` can change only while `now() <
  onboarding_ends_at` and `identity_locked_at` is null.
- After the lock, a change needs an audited admin correction path _(assumed)_.
  The correction is itself an AuditEvent and needs a reason.
- Enforce this in the database (trigger or constraint), not only in the
  application.
- The window applies to everyone, including authors and moderators.

**Minors**
- `is_minor` is derived from `date_of_birth`. A minor who turns 18 changes
  status automatically.
- A minor's consent rows record the guardian in `given_by` _(assumed)_.
- Minors get no behavioural tracking or targeted content. This is a DPDP
  requirement to confirm against the Rules text.

**Identifiers**
- No UIDAI or Aadhaar number is stored, hashed or logged (decision 3).
- APAAR/ABC ID is optional and may be null.
- Verification evidence from DigiLocker, APAAR or NAD is stored as a
  reference, not as a copy of the document, unless a requirement says
  otherwise.

**Append-only tables**
- Consent and AuditEvent accept INSERT only. Revoke UPDATE and DELETE for
  the application role. Add a trigger as a second guard.
- Corrections are new rows.

**Deletion and retention**
- DPDP lets a user ask for erasure. CERT-In requires logs kept in India for
  a rolling 180 days. The two meet at AuditEvent.
- Proposed rule _(assumed)_: erase or anonymise User fields on request, but
  keep AuditEvent rows for the retention period with `actor_user_id` kept as
  an opaque key. After retention, purge.
- Certificates may need to stay verifiable. Keep `serial`, `signature` and
  `status`. Decide whether the name is kept (see open questions).
- Backups follow the same retention. The 3-2-1 log policy (decision 10)
  governs log copies, not the database.

**Self-enrolment**
- Enrolment is open to a User who meets the Run's rules, inside the
  enrolment window. This is a stated requirement from the platform survey
  (Moodle was ruled down for lacking it).

## How the SWAYAM-driven decisions map

| Decision (architecture.md)                    | Where it lands in the model                              |
|-----------------------------------------------|----------------------------------------------------------|
| 1 Data centre in India                        | PostgreSQL and S3 in ap-south-1                          |
| 3 OIDC, non-UIDAI ID, optional APAAR/ABC      | `User.oidc_subject`, `User.apaar_abc_id`             |
| 4 Legal identity and DOB lock                 | `User.identity_locked_at`, `onboarding_ends_at`, DB guard |
| 5 Consent and notice ledger                   | `Consent` table                                          |
| 6 WCAG 2.1 AA                                 | `Item.accessibility`, captions and transcripts required to publish |
| 7 Hardware clock sync                         | Server timestamps on `Consent` and `AuditEvent`          |
| 8 Real client information through Cloudflare  | `AuditEvent.client_ip`                                   |
| 9 ID verification through HEIs                | `Org`, `user_org_verification`                         |
| 10 3-2-1 log retention                        | Outside the DB: log shipping, with `AuditEvent` as one source |
| 11 Breach and incident workflow               | Not modelled yet. Needs an Incident entity later         |
| 12 Moderation and grievance workflow          | Not modelled yet. See open questions                     |

## Open questions

- **Run modelling.** Does a Run pin a content version of the Course, or follow
  the live Course? Can a Run be self-paced with no end date?
- **HEI modelling.** Is an HEI only an Org that verifies people, or also a
  tenant that owns Courses, Runs and cohorts? Can a User belong to several?
- **Forums and moderation.** Entities for threads, posts, reports and
  moderator actions. The moderator role exists, but its objects do not.
- **Grievance workflow.** Entities for complaints, status, deadlines and the
  officer. Needs the IT Rules timelines.
- **ID verification.** Which of DigiLocker, APAAR and NAD, in what order, and
  what each returns. What we may store from each.
- **Certificate verification.** Public verify page by `serial`? Signing key
  custody? What happens to a certificate after erasure?
- **Erasure versus audit.** Is the "opaque key" rule for AuditEvent enough
  for DPDP and CERT-In together? Needs legal review.
- **Guardian model.** How a minor's guardian is identified and recorded.
- **Platform choice.** If we adopt Open edX or Frappe Learning instead of
  building our own, this model maps onto theirs: User to their user,
  Course/Run to their course and course run (Open edX) or batch (Frappe),
  Enrolment to their enrolment. Consent, the identity lock, HEI verification
  and AuditEvent would still be extra tables or plugins. Check how far each
  platform lets us add them.
- **Multiple stores.** Open edX needs MySQL, MongoDB and Redis. If chosen,
  "PostgreSQL" in this document becomes an adaptation layer.
