# UI verification status and TODO

## Status

- [x] Review the supplied Commons documentation and iteration-2 UI prototype.
- [x] Derive the 67-entry scenario verification matrix.
- [x] Execute and rerun the 62 applicable browser assertions.
- [x] Document 54 passing and 8 failing assertions and five scope assessments.
- [x] Investigate failures and record four additional findings.
- [x] Prepare a correction proposal with requirement references and acceptance criteria.

See [verification report](ui-verification-report.md) for details, scope limits and findings F01-F08 and S01-S04.

## TODO

- [ ] Agree the shared UI source baseline with the team. Tested source is the supplied iteration-2 ZIP, not yet established as the shared repository baseline.
- [ ] Review proposed corrections and clarify re-authentication (F03) and the assumed forward-only progress rule (S01).
- [ ] Reject enrolment in unavailable drafts and guard suspended Run content and progress (F04, F05).
- [ ] Keep enrolment, scoped role grant and audit lifecycle consistent (F06-F08).
- [ ] Synchronise progress summaries and isolate progress by enrolment (F01, S02); implement agreed progress transitions (S01).
- [ ] Preserve per-user consent history and implement the agreed simulated re-authentication flow (F02, F03).
- [ ] Correct first draft revision build and retain independent Run revision histories during navigation (S03, S04).
- [ ] Retest each corrected issue, rerun the original applicable assertions, reassess scope entries, and run typecheck/build/smoke before review.
- [ ] Verify the agreed UI baseline and changes on develop after merging. Do not push directly to master.

## Scope

The initial review is complete. Fixes and integration remain pending. The assessment covers client-only mock behaviour, not real service delivery, authentication, database or CDN operations.
