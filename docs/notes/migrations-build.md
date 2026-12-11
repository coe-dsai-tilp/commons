# Database migrations: build notes

What was built on `feature/migrations`, merged into `develop` on 2026-12-11
(`e3356eb`). The rules are in [conduct-migrations.md](../conduct-migrations.md).
The schema follows [data-model.md](../data-model.md).

## Who did what

The main session wrote the conduct doc, the baseline and the test runner. Three
agents then wrote the tables in parallel.

| Part | Files in `src/migrations/` | Content |
|------|----------------------------|---------|
| Baseline | `...000000_baseline` | Time zone, `commons_app` role, shared trigger functions |
| Identity and roles | `...000100`, `...000110`, `...000600` | `app_user`, `org`, `user_org_verification`, `consent`, `notice`, `role`, `role_grant`, and 11 seeded roles |
| Courses and content | `...000200`, `...000210` | `course`, `run`, `question_bank`, `upload`, `job` |
| Learning and operations | `...000300` to `...000500`, `...000700` | `enrolment`, `attempt`, `progress`, `certificate`, `audit_event`, `platform_setting`, `idempotency_key`, revision triggers, seeded settings |

The schema dump is `src/schema.sql`.

## Basis

The tool and the deployment rules come from a shared chat on migration tools:
`dbmate`, plain SQL, migrations as a gate before deploy, expand then contract,
and a `lock_timeout` in each file.

## What the database enforces

- Name and date of birth lock after on-boarding.
- An erased user has no personal fields.
- `consent`, `audit_event` and `question_bank` are append-only.
- Users and role grants are never deleted.
- `run.revisions` is append-only.
- A revision cannot drop an item that attempts or progress use.

Other rules stay in the application, such as approval preconditions and the
reserved slug list.

## Checks

`src/migrations/tests/run.sh` applied the 10 migrations, rolled them back,
applied them again and ran the constraint checks on PostgreSQL 18 with `dbmate`
2.39.0. It passed. A two-session race test on the revision check also passed.
That test is not in the repository.

## Choices to confirm

All are _(assumed)_.

- The User table is `app_user`.
- An admin identity correction runs `SET LOCAL commons.identity_override = 'on'`.
- A user who never finished on-boarding can still fill an empty name and date of
  birth after the window.
- `is_minor` is set on every write. A periodic job must touch rows to refresh it.
- New attempt and progress rows must use an item in the latest revision.
- There is no unique constraint on email, duplicate grants or verifications.
- The migration user can create roles.

## Doc changes made

- `data-model.md`: the `idempotency_key` table, `job.params`,
  `question_bank.note` and `created_by`, bank versions unique within a Course,
  and `meta.erasure_from`.
- `api.md`: the `user.erasure_cancel` audit action.

## Decided after the build (2026-12-11)

- The first `platform_admin` is made by `src/bootstrap/platform_admin.sql`,
  which Terraform runs. It creates only if none exists.
- `platform_admin` can grant `privacy_officer`, `log_auditor` and
  `unbounded_reader`.
- `apaar_abc_id` locks after a window of `onboarding_window`, from the time it
  is first set.
- A Course has one question bank. Questions carry `key:value` tags, in
  `question_bank_item`, GIN-indexed.
- `audit_event` is partitioned by month, and `cleanup_expired()` removes expired
  rows. See conduct-migrations.md, Retention and cleanup.
- The deployment gate is suggested to be Terraform-managed. It is out of scope
  here.

## Open

1. The audit retention period of one year needs legal confirmation.
2. The scheduler for the hourly cleanup task is not chosen.
