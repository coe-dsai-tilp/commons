# UI verification changelog

## 2026-12-20

- Reviewed the supplied iteration-2 grey-box prototype against the Commons requirements snapshot at commit `8ee6ee84868210c93612607df6c5764a366bedd9`.
- Derived 67 verification entries across the 14 numbered core scenarios.
- Ran and repeated 62 browser assertions: 54 passed, 8 failed. Five other entries are scope assessments (two partial, one deferred, two out of scope).
- Reproduced the eight original failed checks. Found four additional discrepancies during targeted checks.
- Documented requirement references, observed behaviour, frontend causes, suggested corrections and acceptance criteria in [the verification report](ui-verification-report.md).
- Recorded remaining work in [status and TODO](ui-verification-status-todo.md).

No application source, API, database or real authentication changes are included in this update. This is a documentation and verification contribution.


## 2026-12-19

- Synced the grey-box prototype with the commons docs and HANDOVER.md: forum links (mock forum and reports removed), display names, minors with guardian email, erasure without cancel, Current/Completed/Certified/Withdrawn lists, rejection reason and notice, date history, failed jobs, courses with no current run, suspended user. See [the sync checklist](UI%20Sync%20Checklist.md).
- Pushed the prototype to src/ui. Type check, build and smoke tests (41/41) pass.
