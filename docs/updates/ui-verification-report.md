# Commons – Grey-box UI verification and proposed corrections

**Status:** Initial verification completed; findings submitted for review  

## Part I – Testing report

## 1. Objective and contribution

The objective was to verify whether the team's updated grey-box prototype reflects the latest documented behaviour in the supplied Commons repository snapshot. The review builds upon the existing UI synchronisation work rather than redesigning the interface.

My contribution in this iteration was to:

- Study and cross-reference the Commons requirements, scenario documents and existing UI synchronisation checklist.
- Derive a verification matrix for all 14 numbered core scenarios, separating executable checks from deferred or external functionality.
- Implement and execute AI-assisted browser-based verification checks using Playwright and Chromium against the existing SvelteKit prototype.
- Reproduce discrepancies using controlled interactions, inspect corresponding frontend code and identify likely causes.
- Prepare a traceable defect register and correction proposal for review before implementation.

This iteration changes no application source, backend, API contract or repository branch. The implementation completed here is the test harness and analysis, not the proposed fixes.

## 2. Starting point and source of truth

| Source | Role in the review |
|---|---|
| [Commons repository – reviewed commit](https://github.com/coe-dsai-tilp/commons/tree/8ee6ee84868210c93612607df6c5764a366bedd9) | Identifies the reviewed requirements snapshot |
| [HANDOVER.md](https://github.com/coe-dsai-tilp/commons/blob/8ee6ee84868210c93612607df6c5764a366bedd9/HANDOVER.md) | Project conventions, documentation-first workflow and pending decisions |
| [docs/scenarios/](https://github.com/coe-dsai-tilp/commons/tree/8ee6ee84868210c93612607df6c5764a366bedd9/docs/scenarios) | User journeys, preconditions and expected outcomes |
| [docs/api.md](https://github.com/coe-dsai-tilp/commons/blob/8ee6ee84868210c93612607df6c5764a366bedd9/docs/api.md) | Expected permissions, transitions, operations and responses |
| [docs/data-model.md](https://github.com/coe-dsai-tilp/commons/blob/8ee6ee84868210c93612607df6c5764a366bedd9/docs/data-model.md) | Entity relationships, ownership and lifecycle |
| `docs/conduct-ui.md`, `docs/future.md`, `docs/forum/ui.md` | Grey-box conventions, scope and external-service handoffs |
| Prototype `docs/notes/ui-sync-checklist.md`, `src/ui/README.md`, Grey Box Prototype and Sync Checklist PDFs | Existing team contribution, intended screen mappings and known mock constraints |
| Prototype `src/ui/src/` | Implementation under test; used to explain observed differences, not to define expected behaviour |

**Source-of-truth decision:** Commons documentation specifies expected behaviour. The UI implementation is compared against that documentation. The team checklist explicitly treats documentation as authoritative over the generated API types, which may lag. Where a requirement is assumed, proposed, contradictory or future, it is flagged rather than silently treated as final.

### Reviewed versions

- Commons requirements: supplied `commons-develop.zip`; commit `8ee6ee84868210c93612607df6c5764a366bedd9` from ZIP archive comment.
- UI: supplied `ui-iteration-2 (1).zip`; SHA-256 `e0209c5c42acbe75c01ba10418a1e5834eddc6beeafd2c1105e90d3a9658c2c5`.
- The review is of these supplied snapshots, not a claim that the current remote branch has remained unchanged.

### Scope

There are **14 numbered core scenarios** in the scenario index; 15 scenario files exist because 04 was superseded by 04a. Separate forum scenarios are excluded except for the platform UI's links and handoffs. The grey-box is a client-only, in-memory prototype. Actual database mutations, authentication services, notifications, CDN, external forum processing, HEI integration and real worker jobs are not verified by this review.

## 3. How the testing was implemented

For each applicable scenario I identified the actor, preconditions, expected UI response and relevant rule; then selected normal, failure, boundary or role-based checks. Each check has an identifier in Appendix A. The 67 entries are derived verification checks, not 67 assignments specified in the documentation.

**Execution environment:** locally served SvelteKit static build, headless Chromium controlled by Python Playwright. The test suite used the prototype's provided fixtures rather than real user data. Its mock clock is fixed to 2026-12-11 10:00 IST.

1. Open the scenario route with the required persona using `?as=<persona>`.
2. Locate controls by visible text, accessible role or label; click buttons, fill forms, change personas and navigate as a user would.
3. Read rendered page text, status feedback, table rows, form/button states or link destinations and compare with the expected assertion.
4. Record scenario, check, expected result, observed result and PASS/FAIL or scope status in a structured result log.
5. Start independent flows from fresh page loads. Retain the same client-side session when checking linked screens, since the README explicitly says refresh resets the in-memory mock.
6. Repeat failed interactions with stronger before/after checks, positive controls and source inspection. Verify a state change and its effects, not merely a success or error label.

Example actual test logic (excerpt, names shortened for clarity):

```python
open_('/runs/run-t3/items/a3f-0b4-02', 'learner')
click('Mark done')
verify('05', 'Item progress indicator', 'State done',
       contains('State: done'), status())
link('My learning')
t3 = page.get_by_role('row').filter(has_text='T3: self-paced')
verify('05', 'Dashboard progress updates', 'T3 shows 2 of 4 done',
       '2 of 4 done' in t3.inner_text(), t3.inner_text())
```

The first assertion passed; the second failed. The detailed progress screen independently showed 2 of 4 while the dashboard showed 1 of 4. This established an inconsistency between UI screens, not a problem inferred only from code.

### Why these test techniques?

| Technique | Purpose / example |
|---|---|
| Scenario-based functional verification | Onboard, enrol, read, withdraw, suspend and restore |
| Negative and direct-route testing | Reject a missing guardian email, reject enrolment in hidden drafts |
| Role-based testing | Compare learner, visitor, author, administrator and auditor access |
| State-transition and cross-screen testing | Mark a lesson done and compare detail with dashboard |
| Same-session navigation | Ensure consent and revision changes survive page transitions |
| Before/after and positive controls | Check new audit event after a known action; distinguish it from seeded events |
| Basic accessibility inspection | Verify keyboard skip link, named controls and transcript presence; not a full accessibility audit |

The initial suite verifies representative assertions, not every boundary, state permutation or scenario alternative.

## 4. Results

| Scenario | Passed | Failed | Other |
|---|---:|---:|---|
| 01 – Self-enrolment | 5 | 0 | — |
| 02 – Onboarding | 5 | 0 | — |
| 03 – Minor learner | 4 | 0 | — |
| 04a – Publishing a Run | 7 | 0 | — |
| 05 – Progress and certificate | 4 | 1 | — |
| 06 – HEI verification | 0 | 0 | 1 deferred |
| 07 – Forum and grievance | 3 | 0 | 1 out of scope |
| 08 – Consent and erasure | 4 | 2 | — |
| 09 – Breach incident | 3 | 0 | 1 out of scope |
| 10 – Accessibility | 3 | 0 | 1 partial |
| 11 – Anonymous reading | 5 | 0 | — |
| 12 – Takedown | 7 | 2 | — |
| 13 – Auditor becomes learner | 2 | 3 | — |
| 14 – Three timelines | 2 | 0 | 1 partial |
| **Total** | **54** | **8** | **5** |

**67 entries = 62 executed pass/fail assertions + 5 scope assessments.** The executable assertion pass rate is 54/62 = 87.1%. This is not a requirement coverage or release-readiness metric. The same counts were obtained on rerun. A PASS means only that its specific assertion passed.

The project's existing typecheck and static build passed. Its 41 original smoke assertions were separately replayed successfully in Chromium; the native smoke command timed out in the review environment, so I do not claim that command passed. These smoke assertions are not added to the 67 checks.

### Original failed checks

| Defect ID | Test ID | Finding | Observed evidence |
|---|---|---|---|
| F01 | UI-023 | Stale dashboard progress | Lesson marked done; detail 2/4, dashboard 1/4 |
| F02 | UI-032 | Consent withdrawal lost on navigation | Withdrawn row disappears on return to Privacy without refresh |
| F03 | UI-037 | Missing demonstrated re-authentication branch | Both confirmations work, but directly enters erasure pending; no freshness/re-auth simulation |
| F04 | UI-051 | Direct enrolment in a hidden draft | Run page shows 404, yet T4 appears under My Learning |
| F05 | UI-056 | Suspended content and progress still accessible | Enrolled learner can read T3 and mark done after takedown |
| F06 | UI-060 | Enrolment lifecycle audit records missing | New enrolment confirmed; no new create/role event, and no withdrawal/reactivation audit |
| F07 | UI-061 | Scoped role grant not created | T2 enrolment exists; matching learner grant absent in Roles |
| F08 | UI-063 | Withdrawal does not end grant | Withdrawn enrolment; matching historical learner grant still has End action |

F03 is an interaction/contract clarification, not evidence of unsafe real authentication. F04 is a visibility/enrolment requirement (Scenarios 01/11/13, API Flow 4), initially grouped under Scenario 12; the original matrix IDs and counts are preserved for comparability.

### Additional targeted findings (separate from the original 67)

| ID | Scenario | Observation |
|---|---|---|
| S01 | 05 | Done can return to in-progress, contrary to the documented assumed forward-only rule. |
| S02 | 05 | T2 Welcome marked done by one learner appears done for a newly enrolled minor who never marked it. |
| S03 | 04a | Building revision 1 on a draft with pre-seeded revision history produces a 500 Internal Error screen. |
| S04 | 14 | T3 revision 3 is appended; after leaving and returning, history resets to revisions 2 and 1 while current revision remains 3. |

These findings were reproduced in supplemental checks and are not counted as part of the original eight failures.

## 5. Benefit to the project

- Detects contradictions between screens before integration with real services.
- Establishes a common interpretation of requirements between the UI, architecture and API teams.
- Makes defects reproducible and links each correction to its source requirement.
- Reveals shared causes (e.g., the enrolment/role/audit lifecycle) so the team can avoid isolated visual patches.
- Provides a baseline for regression testing after changes and helps avoid scope creep into future or external features.
- Enables review of the intended behaviour while the UI is still a lightweight grey-box.

The result is a verified subset of UI behaviour plus an actionable gap list; it does not establish that the entire product is complete.

## 6. Next steps and approval requested

Part II of this report documents all eight original failures and the four additional findings, with reproduction steps, evidence, source references, implementation options and acceptance criteria. I propose that the team review those changes before application implementation.

After agreement:

1. Confirm open documentation decisions, especially re-authentication and forward-only progress.
2. Work on the UI team's development branch, e.g. `develop` or a feature branch from it, not directly on master.
3. Make focused changes in the frontend shared mock store and relevant screens, staying within the existing SvelteKit grey-box design.
4. Retest each original failure and supplemental finding against its acceptance criteria.
5. Rerun all 62 original executable assertions, reassess the five scope entries, add stronger lifecycle and isolation checks, and run typecheck/build/smoke.
6. Provide a before/after result, review documentation and code diff, and obtain review before merging to the current-view branch.

**No corrections have yet been applied or pushed.** The proposed priorities and implementation approach are subject to approval.

## 7. Verification limits

- Initial decline verified the message rather than persistence of the consent record; unauthenticated refusal was not a real OIDC login.
- Guardian notification was UI feedback, not actual delivery.
- Original publish checks covered draft creation, validation and rejection; supplemental approval of T5 worked, but a real full ZIP build/publication was not verified.
- HEI integration deferred; forum and grievance link destinations only; actual incident submission out of scope.
- Accessibility: keyboard, labels, transcript placeholder and save feedback only. No real screen-reader testing or WCAG conformance claim.
- Initial pause notice and audit checks could match fixtures. Supplemental audit verification used a unique suspension reason and verified the new event.
- Auto-completion of every T3 item remains unverified (final item unavailable at the mock clock, so the automated step could not complete).
- Cross-scope author permissions and independent histories are not comprehensively verified. Tests use the supplied fixture personas and a single browser environment.


---

## Part II – Proposed grey-box UI corrections

**Status:** Proposed for review; not implemented  

## 1. Review purpose

This document converts the verified discrepancies into proposed, testable UI changes. Each proposal references the requirement, actual browser behaviour and relevant source. No real API, data model, authentication service or external service is to be implemented within this UI iteration.

Reference snapshot: Commons develop commit `8ee6ee84868210c93612607df6c5764a366bedd9`; prototype `ui-iteration-2 (1).zip`. Paths under `src/routes/` and `src/lib/` below are relative to `src/ui/`. Requirement paths are relative to the Commons repository. Part I's test IDs are retained.

## 2. Original failure register and proposed changes

### F01 (UI-023): Scenario 05 dashboard progress remains stale
- Requirement: scenario 05 main steps 1 and 4; API 5.7, section 7 item 23 (progress_summary for progress bar).
- Reproduce: learner > My learning > T3: self-paced > Reading a chart > Mark done > My learning > T3 detail.
- Before: dashboard and detail both 1 of 4. After: item State: done; dashboard still 1 of 4; detail 2 of 4, in the same SPA session.
- Source: `src/routes/runs/[id]/items/[item]/+page.svelte` mark() only changes db.progress; `src/routes/me/+page.svelte` renders e.progress_summary.done; detail computes done from db.progress.
- Suggested resolution: mock one enrolment-scoped progress update and consistent summary; preserve agreed completion rules. No backend work. Acceptance: the screens show 2 of 4 and the same item state, with no reload. Priority: medium, suggested.

### F02 (UI-032): Scenario 08 withdrawal is lost on normal navigation
- Requirement: scenario 08 withdraw flow steps 1-4; API 5.1 list and add consent; append-only ledger.
- Reproduce: learner > Privacy > Withdraw marketing > My learning > Privacy. Do not refresh.
- Before: two grants (platform_use and marketing). After withdrawal: a third row marketing withdraw appears, Allow marketing button appears. Returning: only the initial two rows remain; Withdraw marketing appears again. Persona stays learner.
- Source: `src/routes/me/privacy/+page.svelte` ledger = $state([...history]) local to the page; append() changes ledger only.
- Suggested resolution: store consent ledger by user in shared session stub; derive current action from latest entry. Acceptance: withdrawal remains after route changes; prior grant remains in history. Refresh persistence is NOT a requirement for this mock.

### F03 (UI-037): Scenario 08 simulated recent-sign-in / re-auth path missing
- Requirement: scenario 08 erasure step 3 says confirm after re-login and consent twice. API 5.1 says recent sign-in; assumed 300 seconds, 401 reauthentication-required for stale auth_time, then issuer redirect/retry. UI itself says "You will be asked to sign in again before the request is sent."
- Reproduce: learner > Privacy > tick first confirmation > second confirmation > Delete my account.
- First only: disabled. Both: immediately "202 erasure queued" and pending UI, remains /me/privacy. No sign-in step or stale-auth simulation.
- Source: same page erase() checks two boxes, changes status and audits directly. No auth freshness state.
- Finding is a missing simulated interaction/contradictory copy, not proof of unsafe production authentication. Confirm with the team whether to model a stale-session branch and how to present a fresh sign-in; API doesn't require every valid recent session to re-login. Section 5.1 contains a contradiction, "takes no body" versus subsequent confirm_irreversible body; flag for docs reconciliation, don't invent contract. Acceptance: demonstrate stale session requires re-auth before pending, and keep both confirmations/no self-cancel.

### F04 (UI-051): Nonpublic draft directly enrols (01/11/13; original matrix 12)
- Requirement: API Flow 4 step 2 requires visible Run and valid window; section 2/Flow 3 visibility; scenario 01 preconditions/steps 5,8, scenario 13 steps 3-4. Draft never public.
- Reproduce: start learner directly at /runs/run-t4/enrol?as=learner (boundary test for bookmarked/direct URL) > Accept and enrol > My learning.
- Form is exposed. Run page then says 404 not found, yet T4: draft appears as a current enrolment with Continue/Withdraw and 0 of 4 done. The 404 after action does not undo the mutation.
- Source: `src/routes/runs/[id]/enrol/+page.svelte` uses findRun without checking visibility; `src/lib/stub/db.svelte.ts` enrol() checks user/date/capacity but not hidden(run). Fixture T4 inherits dates permitting access; thus window alone is insufficient.
- Suggested resolution: reject hidden run on form route and in stub action before mutation; show non-availability. Acceptance: no T4 enrolment row, independent of entry path. High priority for prototype alignment, not actual API security claim.

### F05 (UI-056): Scenario 12 suspended lesson accessible to already-enrolled learner
- Requirement: scenario 12 steps 3-4; API Flow 5 step 2 specifies 404 for non-staff, no new enrolments, attempts or progress.
- Reproduce: org_admin > Runs > T3 > reason "Verification control: UI only" > Take down. Switch learner > My learning > T3 > Reading a chart > Mark done.
- Admin status suspended; lesson still says Served as: gated, shows content and progress buttons, click returns "Progress saved: done." Restore: status running, lesson again readable. Audit positive control: new run.suspend with unique test reason appears alongside older fixture event.
- Source: `src/lib/stub/db.svelte.ts` readable() returns for enrolled/staff before hidden(run) check; lesson mark() independently changes progress.
- Suggested resolution: apply hidden-run guard before learner enrolment bypass; retain proper staff access; guard writes. Acceptance: suspended learner cannot read or mark progress, catalogue hidden, restore grants previous access. High suggested priority. No claim about real CDN, API or forum behavior.

### F06 (UI-060): Scenario 13 no enrolment lifecycle audit entries
- Requirement: scenario 13 step 7; API Flow 4 steps 7 and Withdraw; section 7 item 21.
- Reproduce: log_auditor > Audit filter enrolment.create and role.grant (baseline); learner > T2 enrol; log_auditor > Audit filters again. Repeat after withdrawal/reactivation.
- Baseline: no enrolment.create, one historical author role.grant. After enrolling T2: learner dashboard row /me/enrolments/enr-3 exists, yet create still absent and role.grant only historical author. Withdrawal/reactivation filters also empty. Positive control: separate fresh run.suspend action creates a new event with test reason.
- Source: stub enrol() and dashboard withdraw() do not call audit(); admin Audit merges db.audit with seeded events.
- Suggested resolution: append paired lifecycle events only on successful changes to shared stub. Acceptance: new audit records with matching action, actor, object and reason where applicable; no events from refused enrolment. No actual audit DB tested.

### F07 (UI-061): Scenario 13 enrolment does not create Run-scoped learner grant
- Requirement: scenario 13 step 5; API Flow 4 step 6; scenario 01 step 8.
- Reproduce: org_admin > Roles baseline; switch learner > catalogue > Data literacy > T2 > enrol; My learning confirms; switch org_admin > Roles.
- Before and after: zero learner grant rows for run a3f-0b3 (T2), despite new enrolment enr-3. Seeded T3 grant row exists, providing a visible control.
- Source: enrol() only pushes/reactivates db.enrolments; never updates db.grants. Roles renders db.grants.
- Suggested resolution: mock enrolment and learner grant together; grant scoped to exact Run, do not replace default auditor grant. Acceptance: learner row for a3f-0b3, existing T3 grant unchanged.

### F08 (UI-063): Scenario 13 withdrawal does not end stored role grant
- Requirement: scenario 13 User withdraws alternative; API Flow 4 Withdraw, valid_to set, not deleted.
- Reproduce: org_admin > Roles (seeded T3 learner grant active, End); switch learner > My learning > T3 Withdraw. T3 moves to Withdrawn. Switch org_admin > Roles.
- After withdrawal: same Amazing Asha learner run a3f-0b4 row still offers End, despite "The learner grant has ended." Detail retained 1 of 4. Re-enrol T3: same /me/enrolments/enr-1, progress retained. Reactivation audit absent (F06).
- Source: dashboard withdraw() sets e.status only; no grant end-date or audit.
- Suggested resolution: update corresponding valid_to in same session transaction; preserve row and progress. Re-enrol creates a new active grant per Flow 4. Acceptance: ended historical grant date, no End action for it; re-enrol same enrolment, active learner grant, retained progress.

These are separate assertions but F06-F08 share one underlying lifecycle gap; implementing one consistent mocked lifecycle is preferred to three independent UI patches.

## 3. Additional findings and proposed changes

These four findings came from supplemental checks, not the original 67. Acceptance criteria are proposed and have not yet been executed against a corrected prototype.

### S01: Backward progress transition

- Requirement: `docs/api.md` Section 5.7, progress moves forward only (the rule is marked assumed).
- Reproduce: learner > T3 > Reading a chart > Mark done > Mark in progress.
- Actual: state changes from done to in_progress. The original test did not check this reverse transition.
- Root cause: item page mark() assigns the selected state directly to db.progress.
- Proposed: if the team confirms the assumed forward-only rule, implement allowed transitions in the same shared progress action as F01 and S02; render only applicable actions or display the expected refusal. Do not introduce reverse/reset semantics unless documented.
- Acceptance: an attempted downgrade cannot change a completed item; other allowed forward transitions work; corresponding summary is consistent.
- Review status: clarify assumed requirement before implementation.

### S02: Progress shared across learner personas

- Requirement: `docs/data-model.md`, Attempt and Progress (unique pair enrolment_id + item_id); `docs/api.md` Section 5.7, owner-scoped progress.
- Reproduce: learner enrols T2 > Welcome > Mark done. Switch to minor persona > enrol in T2 for the first time > Welcome. Same session, no reload.
- Actual: new minor sees State: done even though no progress was recorded by the minor.
- Root cause: shared `src/lib/stub/db.svelte.ts` db.progress is keyed only by item_id. Both learner and minor access the same value.
- Proposed: use an enrolment/item key and seed fixture progress under the correct enrolment. Resolve the active enrolment based on selected user and Run; compute summary per enrolment; preserve progress on withdrawal and reactivation.
- Acceptance: learner remains done; minor starts not_started; updating one leaves the other unaffected; same user's dashboard and detail agree; no cross-Run interference. Retain deliberate reset on full reload.
- Review priority: high for mock correctness (not evidence of a leak in production).

### S03: Internal Error when building first revision on a draft

- Requirement: `docs/scenarios/04a-alternate-run-publish.md` main steps 1–3; `docs/scenarios/14-course-three-timelines.md` independent revision records.
- Reproduce: author > T4 draft > Content, revisions and schedule. Draft starts with no current revision, yet history shows revisions 2 and 1. Enter note > Upload and build.
- Actual: feedback says 202 build queued for revision 1, then 500 Internal Error screen. Reproduced independently twice. No actual ZIP was uploaded to any service.
- Code: `src/routes/staff/runs/[id]/revisions/+page.svelte` clones shared seeded history and prepends a revision, with rows keyed by rev_no. For a newly built draft, duplicate revision 1 is a strongly supported explanation. The browser framework exception stack was not captured, so exact exception type is not claimed.
- Proposed: initialise draft history empty; use per-Run history and unique revision identity; keep deliberately failing build control and rollback behaviour distinct. Match the stub's existing simulated build/job status semantics.
- Acceptance: new draft begins with empty revision history; first simulated successful build creates exactly one revision 1, without Internal Error; subsequent revision has a distinct number; failed build does not add revision; seeded T3 history unaffected.
- Review priority: high for author workflow.

### S04: Revision history lost across navigations

- Requirement: `docs/scenarios/14-course-three-timelines.md` main steps 4 and 7; individual Run revision records retained.
- Reproduce: author > T3 revisions > enter T3 audit patch > Upload and build. Observe revision 3, then Back to run > Content, revisions and schedule.
- Actual: current revision remains 3 but revision history has reverted to revisions 2 and 1.
- Root cause: revisions page uses page-local `$state(structuredClone(history))`; route recreation resets history.
- Proposed: use shared per-Run revision history and associated simulated job records; derive current revision and displayed history consistently; update together only when the mock action succeeds.
- Acceptance: T3 revision 3 and note remain visible after normal navigation; T1/T2 histories unaffected; current revision matches history; failed revision rollback remains intact.
- Review priority: medium.

## 4. Proposed implementation plan (docs first)

The following groups avoid duplicate fixes to individual screens. Each group is an independently reviewable change, not a commitment to change approved data-model/API decisions.

| Work package | Findings | Proposed frontend implementation | Suggested priority |
|---|---|---|---|
| WP1 – Visibility and access guards | F04, F05 | Central hidden/suspended Run checks in shared stub; apply before enrolment/content/progress mutations; use the appropriate non-availability UI and preserve documented staff access | High |
| WP2 – Enrolment lifecycle | F06, F07, F08 | Shared enrol/withdraw/reactivate routines updating enrolment, scoped grants and mock audit records consistently; route all relevant screens through them | High |
| WP3 – Progress state | F01, S01, S02 | Shared progress keyed by enrolment/item; derive/update summary; document and enforce agreed transitions | High for isolation; S01 pending decision |
| WP4 – Consent and re-auth | F02, F03 | Shared per-user append-only mock consent ledger; model stale/fresh authentication interaction after review; maintain confirm/irreversible UX | Medium; F03 pending decision |
| WP5 – Per-Run revisions | S03, S04 | Initialise and preserve Run-specific revision/job histories and consistent current revision; remove conflicting seeded draft history | High for draft error |

### Dependency considerations

- WP1 must be applied before mutating progress or enrolment state so unavailable Runs cannot gain state from direct routes.
- WP2 and WP3 share enrolment identity. Review together to ensure withdrawal preserves progress and reactivation uses the existing row.
- WP4 must not implement real authentication or a policy new to the docs.
- WP5 should remain separate from real repository upload, scheduling, job or worker functionality.

## 5. Regression and acceptance checklist

For every approved change, compare before/after on the same fixture snapshot and record the result. Do not mark a defect resolved merely because the page no longer crashes or an error label appears.

| Work package | Retest (required) | Regression/added checks |
|---|---|---|
| WP1 | F04 direct draft; F05 suspended content and progress | Normal T2 enrolment; anonymous preview/read; author cannot take down; admin reason and restore; no hidden Run enrolment row even when URL is entered directly |
| WP2 | F06–F08; audit actor/action/object; role active/end date and reactivation | T2 consent acceptance; capacity/unauth refusal does not create records; withdraw retains progress; re-enrol uses same enrolment; grants for another Run unchanged |
| WP3 | F01 detail/dashboard equality; S02 independent learner progress; S01 if approved | Refresh resets as documented; same-session state retained; completion display; no premature certificate; test automatic completion when an available fixture permits it |
| WP4 | F02 consent withdrawal survives navigation; F03 stale-session re-auth after agreement | Two confirmations, no self-cancel, grant/withdraw ledger history, separate users' consent states; no pending change if re-auth abandoned |
| WP5 | S03 first build and S04 history retention | Failed build rollback, required note/name/reason, approve/reject, per-Run history independence, current revision matches record |

Overall exit criteria: every approved correction passes its targeted retest and relevant regression assertions; all original 62 executable assertions rerun with explicit results; five scope assessments reassessed, not falsely marked pass; typecheck and static build pass; smoke command/environment status recorded; remaining issues or blocked requirements explicitly documented. A broader accessibility or backend integration gate remains outside this review.

## 6. Decisions for team review

| Topic | Request for review |
|---|---|
| Re-authentication, F03 | Scenario 08 references re-login; API 5.1 requires recent sign-in, with assumed 300-second limit and challenge only when stale. Confirm the mock fresh/stale UX and whether scenario text should be clarified. Section 5.1 has both no-body and confirm_irreversible body statements; reconcile rather than assume payload. |
| Forward-only progress, S01 | Confirm the assumed monotonic progress rule before removing or blocking reverse transitions. |
| Priority | Approve or reorder the proposed work packages. They are suggestions based on workflow impact, not a production risk assessment. |
| Mock scope | Confirm that all corrections stay in frontend stub/session behaviour, with no real service integration and no reload persistence requirement. |
| Review workflow | Agree on the UI team's develop/feature branch and review before merge. |

## 7. Branch and review plan

1. Review and agree on this proposal. Record confirmed contract clarifications in the appropriate documentation according to HANDOVER.md.
2. Once authorised, start from the UI team's agreed development branch; do not push straight to master. Keep changes focused on each work package.
3. Use existing SvelteKit/Tailwind grey-box components, shared stub data and established UI conventions. Do not redesign or add brand styling.
4. Update documentation and test expectations when a decision is agreed; implement the corresponding mock functions and screen wiring.
5. Run targeted tests, full regression, typecheck, build and smoke; capture actual outcomes, including anything blocked.
6. Submit reviewable code diff and before/after report for team approval. Merge only after the agreed review.

**Current state:** analysis and proposal ready. No fixes, source changes, commits or pushes have been made. All changes in this document require review before implementation.

---

## Appendix A – Requirements traceability matrix

The following are the original 67 entries, with stable UI-001–UI-067 identifiers. Source references apply to all checks in the scenario group, except explicit cross-references. Descriptions are concise derived assertions, not verbatim requirements. Status-code text refers to mocked UI feedback, not real HTTP behaviour.

### Scenario 01

Source: `docs/scenarios/01-learner-self-enrols.md`; main/alternative flows; api.md Flow 4.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-001 | Decline | Decline feedback (no mutation not independently asserted) | Decline feedback shown; no ledger assertion | PASS |
| UI-002 | Accept consent | Run opens; enrolled confirmation | Enrolled confirmation visible | PASS |
| UI-003 | Progress after enrol | Enrolment detail exists | Status enrolled in detail | PASS |
| UI-004 | Full Run | 409 run full | Mock 409 run full | PASS |
| UI-005 | Unauthenticated enrolment | 401 or sign-in redirect | Mock 401 unauthenticated | PASS |

### Scenario 02

Source: `docs/scenarios/02-onboarding-identity-consent.md`; main/alternative flows; api.md 5.1 and Flow 1.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-006 | Consent required | Continue disabled | Continue disabled | PASS |
| UI-007 | DOB mandatory | 422 validation | Mock 422 DOB required | PASS |
| UI-008 | Invalid display name | 422 validation | Mock 422 display name needs a letter | PASS |
| UI-009 | Finish onboarding | Done with display name | Done, Ready Ravi | PASS |
| UI-010 | Locked identity visible | Identity locked and saved name | Locked identity shown and name input saved | PASS |

### Scenario 03

Source: `docs/scenarios/03-minor-learner.md`; main/alternative flows; api.md Flow 4 and item 20.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-011 | Guardian mandatory | 422 validation | Mock 422 guardian required | PASS |
| UI-012 | Minor onboarding | Onboarding completes | Done shown | PASS |
| UI-013 | Guardian notice shown | Guardian email and notification text | Guardian/email copy present | PASS |
| UI-014 | Minor can enrol | Enrolled message | Enrolled confirmation shown | PASS |

### Scenario 04a

Source: `docs/scenarios/04a-alternate-run-publish.md`; main/alternative flows; api.md 5.4 and section 3.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-015 | Missing draft name | 422 validation | Mock 422 name required | PASS |
| UI-016 | Draft creation | Draft displayed | New draft row displayed | PASS |
| UI-017 | Correct starting state | Draft / no revision | Draft status and no revision | PASS |
| UI-018 | Revision note required | 422 validation | Mock 422 note required | PASS |
| UI-019 | Failed build feedback | Rolled back; no new revision | Rollback feedback shown | PASS |
| UI-020 | Reject requires reason | 422 validation | Mock 422 reason required | PASS |
| UI-021 | Rejection | Draft with reason | Draft status and reason shown | PASS |

### Scenario 05

Source: `docs/scenarios/05-quiz-certificate-verification.md`; main steps 1, 4 and future scope; api.md 5.7.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-022 | Item progress indicator | State done | State done shown | PASS |
| UI-023 | Dashboard progress updates | T3 shows 2 of 4 done | Dashboard still 1/4; detail 2/4 | FAIL |
| UI-024 | Mark complete | Status completed | Status completed shown | PASS |
| UI-025 | No premature certificate | Not issued | Not issued shown | PASS |
| UI-026 | Completed section updated | T3 under Completed | Completed (2) section shown | PASS |

### Scenario 06

Source: `docs/scenarios/06-hei-verifies-for-credit.md`; future.md; prototype README.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-027 | Institution verification | Future UI placeholder; no actual HEI verification | Future label present | DEFERRED |

### Scenario 07

Source: `docs/scenarios/07-moderation-and-grievance.md`; forum/ui.md link handoffs; api.md 5.8.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-028 | Discussion handoff | Forum URL /runs/a3f-0b4/discussions | Expected discussion URL matched | PASS |
| UI-029 | Content report handoff | Forum URL includes run and item | Run/item URL matched | PASS |
| UI-030 | Grievance handoff | External grievance URL | Expected grievance URL matched | PASS |
| UI-031 | Actual forum processing | Separate service | Only placeholder service; processing not tested | OUT OF SCOPE |

### Scenario 08

Source: `docs/scenarios/08-consent-withdrawal-erasure.md`; withdrawal/erasure flows; api.md 5.1.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-032 | Consent history survives navigation | Withdrawn marketing preserved during same session | Withdrawn ledger state lost on return | FAIL |
| UI-033 | Withdraw optional consent | Withdrawal message and ledger entry | Withdrawal feedback and row present | PASS |
| UI-034 | Deletion confirmation | Disabled until two boxes ticked | Disabled before first confirmation | PASS |
| UI-035 | Second consent mandatory | Still disabled | Disabled after first confirmation | PASS |
| UI-036 | Simulated erasure | Pending UI with no cancellation | Pending UI and no self-cancel text | PASS |
| UI-037 | Re-authentication before deletion | Demonstrate documented re-auth path where required | No demonstrated re-auth path; queued immediately | FAIL |

### Scenario 09

Source: `docs/scenarios/09-breach-incident.md`; api.md section 3 and 5.1.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-038 | Runbook checklist | Checkbox interactive | First of seven checkboxes checked | PASS |
| UI-039 | Audit navigation | Audit link present | Audit link present; actual click not asserted | PASS |
| UI-040 | Learner denied | 403 forbidden | Mock 403 forbidden | PASS |
| UI-041 | Actual incident submission | Outside core UI | Private tracker; no real submission | OUT OF SCOPE |

### Scenario 10

Source: `docs/scenarios/10-screen-reader-learner.md`; main flow; api.md 5.1.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-042 | Keyboard skip link | First Tab focuses Skip to content | Skip to content focused | PASS |
| UI-043 | Video labels and transcript | Named playback/caption controls and transcript present | Named media controls and transcript present | PASS |
| UI-044 | Accessibility preference save | 200 saved | Mock 200 saved feedback | PASS |
| UI-045 | Actual screen-reader and real media | Manual assistive tech testing and media content needed | Actual assistive tech and media not verified | PARTIAL |

### Scenario 11

Source: `docs/scenarios/11-anonymous-reads-open-run.md`; main/alternative flows; api.md Flow 3.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-046 | Open unrestricted item | Public copy readable regardless of schedule | Public copy label present | PASS |
| UI-047 | Preview item (not teaser) | Readable preview content | Public copy and reading text shown | PASS |
| UI-048 | Nonpreview item | Blocked | Enrol to read shown | PASS |
| UI-049 | Closed item | Blocked | Enrol to read shown | PASS |
| UI-050 | Draft Run | 404 not found | Mock 404 shown | PASS |

### Scenario 12

Source: `docs/scenarios/12-admin-takes-down-run.md`; api.md Flow 5; UI-051: Flow 4 step 2.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-051 | Nonpublic draft direct enrol URL | Cannot enrol in a draft Run | Draft enrolment exists despite subsequent 404 (F04) | FAIL |
| UI-052 | Author permission | No Take down button | Take down button absent | PASS |
| UI-053 | Missing reason | 422 validation | Mock 422 reason required | PASS |
| UI-054 | Suspend status | Suspended | Suspended status shown | PASS |
| UI-055 | Catalogue after suspension | T3 excluded | T3 omitted from course listing | PASS |
| UI-056 | Enrolled learner direct item | Blocked after suspension | Gated content still opens (F05) | FAIL |
| UI-057 | Notice to learner | Paused notice visible | Paused notice visible | PASS |
| UI-058 | Audit event | run.suspend visible | run.suspend visible; supplemental new event verified | PASS |
| UI-059 | Restore | Running | Running status shown | PASS |

### Scenario 13

Source: `docs/scenarios/13-auditor-becomes-learner.md`; main/alternative flows; api.md Flow 4.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-060 | Enrolment audit event | enrolment.create event | No new enrolment.create (F06) | FAIL |
| UI-061 | Enrolment creates scoped grant | Learner grant for run a3f-0b3 | No scoped T2 grant (F07) | FAIL |
| UI-062 | Withdraw UI | T2 moved to Withdrawn | Withdrawn (1) shown | PASS |
| UI-063 | Withdrawal ends seeded grant | Until date and no End button | Seeded T3 grant still active (F08) | FAIL |
| UI-064 | Re-enrol | One T2 row after re-enrol | One T2 row after re-enrol | PASS |

### Scenario 14

Source: `docs/scenarios/14-course-three-timelines.md`; main/alternative flows; api.md 5.4.

| Test ID | Check | Expected | Observed | Result |
|---|---|---|---|---|
| UI-065 | Multiple Runs grouped | T2/T3 current and T1 archived | T1, T2, T3 and Archive displayed | PASS |
| UI-066 | Staff status filter | Only archived batch | T1 shown; T2 absent | PASS |
| UI-067 | Separate scoped Authors/independent revisions | Cross-scope restrictions and independent per-Run histories | Cross-scope restrictions not fully verified | PARTIAL |

