# State summary

As of 2026-12-14. Written so a new agent can pick up cold. Read
[HANDOVER.md](HANDOVER.md) next.

## Project

A MOOC platform design, in `/home/bvraghav/src/tilp/commons`. Remote
`gh:coe-dsai-tilp/commons`. Git flow: work on `feature/*`, merge to `develop`,
`master` is main and has not been touched. The docs are the authority. Code
follows them.

## Git

- Branch `develop`, last pushed commit `26e5a7c`. It is in step with
  `origin/develop`.
- **There are uncommitted changes**, about 24 files, made by another Claude
  session ("Ui-build.md gaps"). They add `course.title` and `run.name` to the
  API references, `POST /users/lookup`, forum wording, and matching changes to
  `api.json`, the generator and the UI. Details in HANDOVER.md. They have not
  been reviewed or committed by the user.
- `docs/notes/tools/check.sh` is new and uncommitted.
- Commits carry **no trailers**. See the rules in HANDOVER.md.

## What exists

| Area | Where | State |
|------|-------|-------|
| Design docs | `docs/` | Done for now. `api.md` is the API authority, `data-model.md` the data authority |
| API description | `src/API/api.json` | OpenAPI 3.2, generated. 61 paths, 75 operations (76 with the lookup). Never hand-edit |
| Migrations | `src/migrations/` | 10 files, PostgreSQL, `dbmate`. Dump in `src/schema.sql`. Checks pass |
| First admin | `src/bootstrap/platform_admin.sql` | Run by Terraform after `dbmate up`. Idempotent |
| UI prototype | `src/ui/` | SvelteKit and Tailwind, stub data, 32 smoke checks pass. Concept proof for cross-team alignment |
| Build notes | `docs/notes/` | `migrations-build.md`, `ui-build.md`, `api-json-build.md`, the completeness audit |
| Conduct | `docs/conduct*.md` | General, migrations, UI |

## Checks, last run 2026-12-14 on the working tree

- API: OAS 3.2 schema validation 0 errors, cross-check FAILURES 0, Redocly
  valid, Spectral no errors.
- Migrations: apply, roll back all, re-apply, constraint checks, bootstrap
  twice. `OK: 10 migrations`.
- UI: type check 0 errors, build passes, 32 of 32 smoke checks.

## Key design decisions (short)

- API `/api/v1`, OIDC with PKCE through an identity broker, RFC 9457 problems,
  cursor pagination, `ETag` and `If-Match`, optional `Idempotency-Key`.
- PostgreSQL and S3 in ap-south-1. Time zone is always IST.
- A **Run** is the operative unit. A Course is a thin identity. Content is a
  bundle in S3 with revisions in `run.revisions`.
- Roles are data. Code checks permissions on resources. Hierarchy: `org_admin`
  includes `course_moderator` includes `author`.
- Forge: self-hosted Forgejo, SSH only, one repository per Run. Not tested.
- **One question bank per Course**, versioned, with per-question `key:value`
  tags (decided 2026-12-11).
- **One forum service** for posts, reports, content problems and grievances.
  Separate from this platform. Breach incidents stay out (private tracker).
- Names of Users are not in references. `POST /users/lookup` returns them.
- `apaar_abc_id` locks `onboarding_window` after it is first set.
- Audit events are partitioned by month and kept at least a year _(assumed)_.

## Open

See HANDOVER.md, "Open decisions".
