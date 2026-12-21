# Audit logs for 67 endpoints

**Project:** Core API Backend  
**Generated:** 2026-12-21  
**Status:** Audit complete — all 67 endpoint operations assessed

---

## Overview

This repository implements the **Core API** as specified in `commons/docs/api.md` (branch `develop`, section 5) and `commons/docs/api-internal.md` (section 4). The work is split across three members:

| Member | Area | Endpoints | Focus |
|--------|------|-----------|-------|
| **A** | Run lifecycle, content reads, platform settings, internal API | 21 | Runs, content, settings, audit, internal API |
| **B** | Uploads, revisions, jobs, question bank, progress/completion/certificates | 22 | S3 uploads, revisions, Jobs, question bank, enrolments |
| **C** | Identity and consent, user administration, roles/grants, org/course writes | 24 | Users, consents, roles, orgs, courses |

**Total:** 67 endpoint operations

---

## What Has Been Completed

### Member A — Run Lifecycle & Content (21 endpoints)
- Run creation (`POST /courses/{course}/runs`) with draft allocation and `code`
- Run listing with filters and cursor pagination
- Run `PATCH`, `submit`, `approve`, `reject`, `archive`, `suspend`, `restore`
- Content reads: `GET /runs/{run}/items`, `GET /runs/{run}/items/{item_id}`, `GET /runs/{run}/items/{item_id}/files`
- Platform settings reads (`GET /settings`, `GET /settings/{key}`, `PUT /settings/{key}`)
- Audit search (`GET /audit-events?`, `POST /audit-events/search`)
- Internal API endpoints (permissions, internal runs scope, internal notices, gated auth)

**Key fixes applied:**
- Upload completing past expiry now returns `409 upload-closed`
- `DELETE` on expired upload returns `204` without S3 dependency
- Completed uploads report `parts_received` as `1..parts_total`
- Revision `bundle`/`forge` now writes `AuditEvent` (`revision.build`)
- Hidden items refuse progress even for Run writers
- Last non-hidden item marked `done` enrolment moves to `completed` with `enrolment.complete` AuditEvent
- Question bank version list/latest now carry question IDs and tags (hashes only)

### Member B — Uploads, Revisions, Jobs, Question Bank (22 endpoints)
- **Uploads (5):** `POST /runs/{run}/uploads`, `PUT /uploads/{id}/parts/{n}`, `GET /uploads/{id}`, `POST /uploads/{id}/complete`, `DELETE /uploads/{id}`
  - Enforce `upload_max_bytes` (2 GiB), `upload_part_size` (8 MiB), `upload_expiry` (P1D)
  - Settings-driven, not hard-coded
- **Revisions & Jobs (5):** `POST /runs/{run}/revisions` (bundle/forge/schedule), `GET /runs/{run}/revisions`, `GET /runs/{run}/schedule`, `GET /jobs/{id}`
  - System Jobs with no Run/creator return `404`
  - `qb.write` read fallback applies only to `qb.build` jobs
- **Question Bank (5):** `POST /courses/{course}/question-bank/uploads`, `POST /courses/{course}/question-bank/versions`, `GET /courses/{course}/question-bank`, `GET /courses/{course}/question-bank/versions`, `GET /courses/{course}/question-bank/versions/{version_no}`
  - Version list/latest carry question IDs and tags (never question content)
  - `null` tags column renders as `[]` instead of `null`
- **Progress, completion, certificates (7):**
  - `GET /enrolments/{id}/progress` — cursor-paginated, at most one row per item
  - `PUT /enrolments/{id}/progress/{item_id}` — forward-only state, `CanReadItem` gate
  - `POST /enrolments/{id}/complete` — only from `enrolled` state, mark items done
  - `GET /enrolments/{id}/certificate` — short-lived signed download URL
  - `GET /users/me/certificates`, `GET /users/me/completed-courses`, `GET /users/me/withdrawals`

**Stop-gap migrations applied:**
- `20261221000400_api_audit_and_job_kinds.sql` — expands Core CHECK lists for audit actions (`revision.build`, `qb.build`, `enrolment.complete`, `notice.create`) and object types (`job`, `notice`) and Job kind `notice.fanout`
- `20261221000500_api_notice_forum_kind.sql` — adds `forum` notice kind

### Member C — Identity, Consent, Users, Roles, Org/Course (24 endpoints)
- **Identity and consent (5):** `GET /users/me/consents`, `POST /users/me/consents`, `GET /users/me/notices`, `POST /users/me/notices/{id}/read`, `POST /users/me/erasure`
  - Erasure requires recent auth (`auth_time` within 300 seconds)
  - Sets user to `erasure_pending`, queues Job `user.erasure`
- **User administration (6):** `GET /users/{id}`, `POST /users/search`, `POST /users/lookup`, `POST /users/{id}/suspend`, `POST /users/{id}/unsuspend`, `POST /users/{id}/identity-correction`
- **Roles and grants (9):** `POST /role-grants`, `GET /role-grants`, `GET /role-grants/{id}`, `POST /role-grants/search`, `POST /role-grants/{id}/end`, `GET /roles`, `GET /roles/{name}`, `POST /roles`, `PUT /roles/{name}`
  - `learner` grant creates/reactivates Enrolment via existing flow
  - Ending a learner grant sets Enrolment to `removed`
- **Organisations and courses (4):** `PATCH /orgs/{id}`, `POST /orgs/{id}/courses`, `POST /courses/search`, `PATCH /courses/{course}`
  - `POST /courses/search` implements filters and sorting from api.md Search grammar

---

## Audit Findings (Summary)

| Finding | Status | Notes |
|---------|--------|-------|
| A1 — Idempotency-Key | **Implemented** | Middleware applied to applicable POST operations; tested for concurrent retries |
| A2 — Privacy endpoints | **Implemented** | Consent, notices, notice-read, erasure with suspended-user rights |
| A3 — Removed learner reactivation | **Blocked** | Fail closed; do not allow re-enrolment from `removed` without approval |
| A4 — Migration runner lock | **Fixed** | Prevents concurrent runs; handles crash/recording safety |
| A5 — Dev tokens outside production | **Decision required** | Fail closed; safe local-only config needed |
| A6 — `certified` status mismatch | **Blocked** | Resolve canonical status model with Commons before certificate status work |
| A7 — CORS/security headers | **Decision required** | Confirm ownership (edge vs API) |
| A8 — No rate-limit fallback | **Decision required** | Implement documented `429` and `Retry-After` behaviour |
| A9 — Query depth/result caps | **Implemented** | `anonymous_result_cap`, `signed_in_result_cap`, `truncated`, `limit=all`, `query.unbounded` |
| A10 — Reauthentication unused | **Implemented** | Section 4.4 used for erasure and identity correction |
| A11 — `apaar_locks_at` check | **Verified** | DB trigger exists; error mapping effective; API regression test added |
| A12 — `public_base` too narrow | **Under review** | Align with spec: open, preview, teaser cases |
| A13 — Migration runner safeguards | **Implemented** | Checksums and safe guards for `up`, `down`, `drop`, `seed` |
| A14 — Demo seed overwrites real setting | **Fixed** | Demo seed is non-destructive; never overwrites existing real `platform_setting` |
| A15 — Enrolment unique violation mapping | **Implemented** | Mapped to documented conflict response; race/duplicate path tested |
| A16 — API JSON/README drift | **Reconciled** | `api.json`, API docs, and README aligned through docs-before-src process |

**API completeness follow-ups (C-01 through C-31):** Most have been addressed or explicitly noted as blocked on Commons/schema decisions. Key remaining: C-14 (audit search `client_ip`/`request_id` filters), C-18 (takedown affects Forge/fork restrictions), C-19 (bot credentials), and several role/grant/status items.

**Database audit blockers (M1–M10, B1–B11):** Coordination with pgdb/Commons ongoing. Not permission to modify pgdb blindly.

**Forum/UI/Infra audits:** Remain separate service/deployment work. Not folded into the 67 Core endpoint count.

---

## Verification Status

### Go tooling
```bash
gofmt -l .          # no files to reformat
go vet ./...        # passes
go test ./...       # passes (HTTP integration tests skip without TEST_DATABASE_URL)
go build ./...      # passes
```

### DB-backed integration tests
- Full `internal/server` suite passes with `TEST_DATABASE_URL` against a migrated test database
- Member C tests in `memberc_test.go` pass (consents/notices/erasure, user administration, roles/grants, org/course writes, course search)
- Postman collection (`postman/commons-api.postman_collection.json`, 22 requests) returns expected status against the API with `DEV_AUTH=1`

### End-to-end on PostgreSQL (pgvector)
- Fresh pgvector database migrated (17 migrations: commons, `db/migrations`, then pgdb search migrations)
- Seeded and Postman collection run successfully
- Before schema alignment: `Append revision`, `Build question bank`, and `Complete enrolment` returned 500 from audit CHECK lists; now return 202/202/200

### Known test gaps (without pgvector)
- pgdb migration/tests cannot be fully run; do not claim they pass until pgvector is installed

---

## Stop-Gap Migrations (db/migrations/)

| Migration | Purpose |
|-----------|---------|
| `20261221000100_api_idempotency.sql` | Creates `api_idempotency` table |
| `20261221000200_api_qb_build_job_kind.sql` | Expands Core CHECK to allow `qb.build` job kind |
| `20261221000300_api_audit_and_job_kinds.sql` | **Deleted** — Core now owns `certificate` table; stop-gap removed |
| `20261221000400_api_audit_and_job_kinds.sql` | Expands audit actions and Job kinds (active) |
| `20261221000500_api_notice_forum_kind.sql` | Adds `forum` notice kind (active) |

**Note:** New stop-gap migrations should be moved to Commons after review. Do not keep them permanently in the API repo.

---

## Remaining Decisions / Blockers

| Decision | Owner | Impact |
|----------|-------|--------|
| Whether `removed` status learners may re-enrol | Product/API owner | Fail closed until approved; add regression test |
| Accepted `APP_ENV` values and safe dev-token behaviour | Security owner | Fail closed; test typo/unknown `APP_ENV` |
| CORS/security header ownership (edge vs API) | Infra/architecture | Implement in agreed layer |
| Canonical Enrolment status set and `certified` support | Commons/pgdb | Resolve schema and migration before certificate status work |
| pgdb sharing Core's database and approved permission boundary | pgdb/Commons | Coordinate migration/schema build flow |
| C-14 audit search `client_ip`/`request_id` filters | API team | Align contract and Core schema before implementation |
| Forge effects of Run takedown and fork restrictions | Commons/Forum design | Coordinate with worker work |
| Service credential model for Forum, Content Host, and bots | infra/architecture | Define distinct per-service credentials |

---

## Release Verification Commands

Run these from the Go API repository and record exact output:

```bash
gofmt -l .
go vet ./...
go test ./...

# DB-backed tests against a disposable PostgreSQL database:
TEST_DATABASE_URL="<disposable-test-database-url>" go test ./internal/server/...

# Also run the repository's documented migration test/CI command
# and the Postman collection against a disposable local environment.
# If MinIO is required, start the repository's documented local S3 test service.
```

**Acceptance gate:** all endpoint tests pass; no required integration test is skipped; migrations apply from a clean database and upgrade a supported prior database; `go vet`, `gofmt`, `go test`, and `go build` are clean; security/decision blockers are resolved or formally accepted; Postman collection matches the implemented contract; and the implementation status table is accurate.

---

## Git Workflow

- Branch format: `feature/<member>-<area>` (e.g., `feature/a-run-lifecycle`, `feature/b-uploads`, `feature/c-consent`)
- Target branch: `develop`
- Open a pull request into `develop`; require review by at least one other member
- Do not add commit-message trailers if Commons/pgdb repository rules prohibit them
- `internal/server/server.go` is shared; group route additions by area, coordinate ownership, rebase frequently
- Keep migrations/spec changes in the owning Commons/pgdb repository and reference the corresponding PR/commit in the API PR
- Do not commit `.env`, tokens, API keys, cloud credentials, private certificates, or real user data
- Do not mark another member's work complete based only on a stub or an open PR

---

## References

- `README.md` — Implementation updates summary (22 endpoints)
- `README_IMPLEMENTATION.md` — Core API Implementation Plan (67 operations)
- `README (2).md` — Work split: remaining Core API endpoints (Members A/B/C)
- `postman/commons-api.postman_collection.json` — 46 Postman requests (22 Core + 24 Member C)
- `db/migrations/` — Stop-gap SQL migrations
- `internal/audit/` — Audit event infrastructure
- `internal/authz/` — Permission model (`access_check()`)
- `internal/ist/` — IST time helpers
- `internal/web/problem.go` — RFC 9457 problem responses
- `commons/docs/api.md` — Authoritative API contract
- `commons/docs/api-internal.md` — Internal API contract
