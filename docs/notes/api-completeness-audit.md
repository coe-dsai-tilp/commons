# API completeness audit

**Obsolete (2026-12-16).** Do not update this file. It is merged into
[api-audit-log.md](../../archive/docs/api-audit-log.md#part-1-api-completeness-audit).

Date: 2026-12-11. Line numbers refer to commit `98df98a`.

**Decided after the audit** (api.md section 7 points 28 to 32): C-02, C-03,
C-04, C-10 to C-13 and C-17. C-01 is future work. C-20 is decided
(2026-12-15): the hourly task refreshes `is_minor`
([conduct-migrations.md](../conduct-migrations.md)). The rest are open. The text
below is as audited.

This note asks one question: can every actor carry out every scenario and
lifecycle end to end through the API? It reads [api.md](../api.md) as the
authority, with [data-model.md](../data-model.md), the
[scenarios](../scenarios/), [architecture.md](../architecture.md),
[future.md](../future.md), [future-swayam.md](../future-swayam.md), the other
notes and `src/API/api.json`. Read it with those files. It cites them and does
not repeat them. Items already recorded as decided, open, out of scope or
future are not reported again. They are listed at the end, and cited where
they bear on a gap.

## Summary

Most flows work end to end for the actor who started them and who holds the
ids. The gaps sit in four places.

- **Certificates.** Scenario 05 cannot finish. The certificate rules have no
  schema and no trigger, and a learner can lose access to a certificate they
  earned.
- **Finding things.** Staff cannot list Runs that are not public, and no one
  can find a User except by UUID. Reasons for a rejection, and side-effect
  Jobs, reach no one who needs them.
- **Privacy rights.** The consent notice has no language. A suspended User
  cannot use any privacy right. Erasure cannot be cancelled. The privacy
  officer cannot read AuditEvents. The recorded grievance channel (forge
  issues) is out of reach for learners.
- **Forge.** Access follows only Run-scope grants. So the author who creates
  a Run is not a collaborator on its repository. Takedown has no forge
  effect.

There is one blocker, 19 should-have findings and 11 minor findings. Each
suggestion below is a suggestion only. Inferred findings say so.

## Findings by severity

| Id | Severity | Actor | Flow | Finding |
|----|----------|-------|------|---------|
| C-01 | blocker | learner, author, worker | Scenario 05; api.md 5.7 | Certificates cannot be issued: no rules schema, no trigger |
| C-02 | should-have | learner | Scenario 05; flow 4 | `completed` is never set, and the certificate becomes unreadable after withdrawal, removal or takedown |
| C-03 | should-have | author, course_moderator, org_admin, platform_admin | Scenarios 04a, 12; api.md 5.3 | Staff cannot list `draft`, `submitted` or `suspended` Runs, or Courses with no current Run |
| C-04 | should-have | org_admin, course_moderator, platform_admin, privacy_officer | api.md 5.1, 5.2 | No way to find a User's id |
| C-05 | should-have | author | Scenario 04a | The author cannot read why a Run was rejected |
| C-06 | should-have | anonymous, learner | Scenario 01 step 3 | A Run's language and certificate rules are not shown before enrolment |
| C-07 | should-have | author, learner | Scenario 04a; api.md 5.4 | A date change after a system move has no way back (for example a deadline extension) |
| C-08 | should-have | author, org_admin, platform_admin, worker | api.md 3 (Job) | Failed side-effect Jobs: no retry, no list, some not returned |
| C-09 | should-have | learner, every User | Scenarios 08, 12; api.md 3 (Notice) | Notices have no stated producer and no fan-out Job; email has no path |
| C-10 | should-have | suspended or erasure-pending User | api.md 2 (Tokens) | A suspended User cannot use any privacy right or read why |
| C-11 | should-have | learner | Scenario 08 | Erasure cannot be cancelled in the grace period |
| C-12 | should-have | learner | Scenarios 01, 02 | Consent notices have no language |
| C-13 | should-have | privacy_officer | Scenario 09 | The privacy officer cannot read AuditEvents |
| C-14 | should-have | log_auditor, incident lead | Scenario 09 | Audit search cannot filter by client IP or request id |
| C-15 | should-have | learner, anonymous, privacy_officer | Scenarios 02, 07 | No reachable channel for grievances, corrections and rights requests |
| C-16 | should-have | learner, author, org_admin | Scenario 10 | No accessibility report call; WCAG warnings reach no Org reader |
| C-17 | should-have | author, worker | api.md Forge | Forge access ignores Course- and Org-scope grants and time-bound grants |
| C-18 | should-have | org_admin, platform_admin, author | Scenario 12; api.md Forge | A takedown has no forge effect, and `fork_of` can copy a taken-down Run |
| C-19 | should-have | bots | api.md 1, 2 | Bots have no non-interactive credential |
| C-20 | should-have | learner | Scenario 03; flow 4 | `is_minor` is never recomputed, so a User stays blocked after 18 |
| C-21 | minor | platform_admin | data-model Role table | Some default roles have no default granter; first `platform_admin` not stated |
| C-22 | minor | author, org_admin | api.md 5.3, 5.4 | Draft Runs, Courses and Orgs cannot be ended |
| C-23 | minor | author | Scenario 12; api.md 5.4, 5.5 | Revision and `PATCH` rules by Run status are not stated |
| C-24 | minor | every User | api.md 3 (Consent) | No rule for a required consent whose notice has changed |
| C-25 | minor | partial User, worker | Scenario 02 | Partial Users who never on-board are never cleaned up |
| C-26 | minor | every User | Flow 1 | Refreshing `User.email` from the token is not stated |
| C-27 | minor | repo_reader, author | api.md Forge, 5.4 | `repo_ssh_url` and `fork_of` are not readable where needed |
| C-28 | minor | log_auditor | api.md Forge, 3 (AuditEvent) | Forge access changes write no AuditEvent |
| C-29 | minor | author | api.md 5.5 | No list of open uploads |
| C-30 | minor | author | Scenario 04a; flow 2 | Bundle validation failures have no problem type |
| C-31 | minor | platform_admin | api.md 5.2 | No list of valid permission strings |

## Blocker

### C-01. Certificates cannot be issued as specified

- **Severity:** blocker.
- **Actor and flow:** learner, author (who sets the rules), worker. Scenario
  05, steps 4 to 6.
- **Gap:** Issue is a system Job, run "when `certificate_rules` are met
  _(assumed)_". Nothing defines the rules. api.json types them as an open
  object. The only example is a pass mark, which needs scores, and quizzes are
  out of scope. Nothing says what starts the Job: a progress write, a sweep,
  or the Run closing. Nothing says what happens to learners who met the old
  rules when the rules change. The two docs also disagree on what a change is:
  a visible revision (data model), or an audited `PATCH` (api.md). So no
  author can write valid rules, and no learner can get a certificate.
- **Evidence:**
  - api.md section 3, Job kinds, line 887;
  - api.md 5.7, lines 1869 to 1871;
  - api.md 5.4, `PATCH` rules, lines 1768 to 1769;
  - api.md section 6, line 1897 (quizzes out of scope);
  - data-model.md, Run, line 305;
  - `src/API/api.json`, schemas `Run` and `RunPatch`, `certificate_rules`;
  - scenario 05, lines 16 and 27 to 29.
- **Suggestion:**
  - Define a v1 schema for `certificate_rules` that uses progress only, for
    example "every non-hidden item `done`" or "at least n items `done`".
    Reserve score keys for the quiz scope.
  - State the trigger. For example, check the rules in the progress `PUT`
    transaction and queue `certificate.issue`, with a sweep when the Run
    closes.
  - State whether a rules change re-checks learners.
  - Put the schema in api.json.

## Should-have

### C-02. `completed` is never set, and certificates can become unreadable

- **Severity:** should-have.
- **Actor and flow:** learner. Scenario 05 step 6, flow 4.
- **Gap:**
  - The Enrolment status has `completed`, and the `learner` grant stays
    active while it is `completed`. No call or Job sets it.
  - The certificate call needs `certificate.read_own` on the Run, which only
    the `learner` grant carries.
  - Withdrawal and removal end that grant. A learner who withdraws after the
    certificate is issued, or who is removed, can no longer download it.
  - After a takedown the Run is `404` to learners, while scenario 12 says
    existing certificates stay valid. Whether the certificate call still
    works then is not stated.
- **Evidence:**
  - data-model.md, Enrolment, line 468;
  - api.md flow 3, lines 1320 to 1321;
  - api.md 5.7, line 1857;
  - data-model.md, Role table, line 181;
  - api.md flow 4, lines 1429 to 1438;
  - api.md flow 5, lines 1448 to 1450;
  - scenario 12, lines 40 to 41.
- **Inferred:** the takedown case is inferred from the `404` rule.
- **Suggestion:** State that `certificate.issue` sets the Enrolment to
  `completed`. Let the owner read their own certificate whatever the grant
  or Run status, unless it is revoked. A `GET /users/me/certificates` list
  would also help.

### C-03. Staff cannot list non-public Runs, or Courses with no current Run

- **Severity:** should-have.
- **Actor and flow:**
  - course_moderator: there is no review queue of `submitted` Runs
    (scenario 04a step 7).
  - org_admin and platform_admin: they cannot find `suspended` Runs to
    restore (scenario 12, "Reinstated").
  - authors with a Course or Org grant: they cannot find `draft` Runs, or a
    new Course before it has a current Run.
- **Gap:**
  - The Course Run list and the Course search exclude `draft`, `submitted`
    and `suspended` "whoever asks".
  - `GET /courses` and `GET /orgs/{id}/courses` list only Courses with a
    current Run.
  - The creator has the id from the `201`. Holders of Run-scope grants see
    them in `GET /users/me`. Others have no list.
  - org_admin and platform_admin lack `audit.read`, so they cannot find a
    takedown in the AuditEvents either.
- **Evidence:**
  - api.md 5.3, lines 1636 and 1641, and lines 1652 to 1654;
  - api-json-assumptions.md, Paths (`GET /orgs/{id}/courses` follows
    `GET /courses`);
  - data-model.md, Role table, lines 184 to 186;
  - scenario 04a, lines 38 to 41;
  - scenario 12, lines 31 to 32.
- **Suggestion:** Add a staff listing, for example `POST /runs/search` with a
  `status` filter, that returns only Runs where the caller holds `run.write`,
  `run.approve` or `run.takedown`. Let `GET /orgs/{id}/courses` include
  Courses with no current Run for holders of `course.update`.

### C-04. No way to find a User's id

- **Severity:** should-have.
- **Actor and flow:**
  - org_admin: adding an author.
  - course_moderator: granting `learner` (flow 4, grant by a moderator).
  - platform_admin: suspending a User (scenario 09 step 3).
  - privacy_officer: acting on a request that names an email.
- **Gap:**
  - Grants, grant searches and User reads all take a UUID.
  - A user reference carries only `{id}`, by decision.
  - No call maps an email to a User. The id must come out of band.
  - `course_moderator` also lacks `user.read`, so a grant list shows them
    only UUIDs.
- **Evidence:**
  - api.md, lines 109 to 110 (user references);
  - api.md 5.1 table, lines 1478 to 1489;
  - api.md 5.2, lines 1586 to 1593;
  - api.md section 1, Search table, line 279;
  - data-model.md, Role table, line 184.
- **Suggestion:** Add an exact-match lookup, for example `POST /users/lookup`
  with `{email}`. It would return `{id}` only, be open to holders of a
  `role.grant:<role>` or `user.read`, and be audited as `user.read`. It
  would allow no partial match, to avoid enumeration.

### C-05. The author cannot read why a Run was rejected

- **Severity:** should-have.
- **Actor and flow:** author. Scenario 04a step 7 and "Rejected".
- **Gap:**
  - `POST /runs/{run}/reject` takes a reason.
  - The Run object has no field for it, so the reason lives only in the
    AuditEvent.
  - Authors do not hold `audit.read`.
  - The scenario expects the author to get the reason, edit and submit
    again.
- **Evidence:**
  - api.md 5.4, lines 1680 and 1714;
  - api.md section 3, Run, lines 640 to 668;
  - data-model.md, Role table, line 182;
  - scenario 04a, lines 40 to 41 and 64 to 65.
- **Inferred:** that the reason is stored only in the AuditEvent is inferred
  from the suspend pattern (api.md lines 1445 to 1447) and the lack of a
  field.
- **Note:** Keeping a takedown reason only in the AuditEvent is deliberate
  (scenario 12, lines 52 to 53). It is not reported here.
- **Suggestion:** Show the latest review outcome to `run.write` holders, for
  example `review: {action, reason, by, at}` on the Run. Or send a Notice of
  kind `run` to the Run's authors.

### C-06. A Run's language and certificate rules are not shown before enrolment

- **Severity:** should-have.
- **Actor and flow:** anonymous visitor and learner. Scenario 01 step 3.
- **Gap:**
  - The scenario shows "Run dates (IST), language and certificate rules"
    before the learner enrols.
  - Neither the Run nor the Course has a language field.
  - `certificate_rules` and `meta` are shown only to `run.write` and
    `run.approve` holders.
- **Evidence:**
  - scenario 01, line 23;
  - data-model.md, Course (lines 266 to 288) and Run (lines 290 to 312);
  - api.md section 3, Run, lines 640 to 672. Neither doc has a language
    field.
- **Suggestion:** Add a `language` field (BCP 47) to the Run, or to the
  Course. Show `certificate_rules`, or a readable summary, to everyone who can
  see the Run.

### C-07. A date change after a system move has no way back

- **Severity:** should-have.
- **Actor and flow:** author and learner. Scenario 04a, "deadline extension.
  Allowed".
- **Gap:**
  - Dates may change at any time, but the state table has only forward
    system moves.
  - "The status the dates imply" is used only at approval and restore.
  - So if `ends_at` is extended after the Run went `closed`, it stays
    `closed`: it is out of the current list, and its authors are demoted to
    Read in the forge.
  - If `starts_at` moves later after the Run went `running`, it stays
    `running`.
- **Evidence:**
  - api.md 5.4, lines 1725 to 1735, lines 1742 to 1751 and line 1770;
  - api.md Forge, line 1187 and line 1235;
  - scenario 04a, lines 68 to 69.
- **Inferred:** yes, from the absence of a rule.
- **Suggestion:** On a date `PATCH`, recompute the status the dates imply for
  `scheduled`, `enrolling`, `running` and `closed` Runs, and allow the
  backward move, audited as `run.move`. Or refuse a date change that
  contradicts the status, with `409 invalid-transition`.

### C-08. Failed side-effect Jobs: no retry, no list, some not returned

- **Severity:** should-have.
- **Actor and flow:** author, org_admin, platform_admin and worker. Every
  Job kind.
- **Gap:**
  - **No retry.** No call retries a failed `repo.create`, `run.purge`,
    `run.rebuild_public`, `repo.sync_access`, `certificate.issue` or
    `user.erasure`.
  - **Not returned.** Jobs started as side effects of
    `POST /role-grants/{id}/end` and `POST /users/{id}/suspend` are not
    returned to the caller. System Jobs (`run.status_move`,
    `certificate.issue`) have no creator. A `run.write` holder may read
    them, but only by id.
  - **No list.** There is no Job list, and Job rows go after 30 days.
  - **Effects.** A failed `repo.create` leaves the Run with no repository,
    and bundle revisions are committed to it. A failed `run.purge`, or a
    failed `run.rebuild_public` after access was narrowed, may leave content
    public. A failed build uses up its upload, so the author must upload
    again.
- **Evidence:**
  - api.md section 3, Job, lines 870 to 889;
  - api.md 5.5, line 1785 and lines 1808 to 1811;
  - api.md 5.1, line 1488;
  - api.md 5.2, line 1580;
  - api.md section 7 item 17 (lines 1964 to 1968);
  - api.md flow 2, lines 1131 to 1138;
  - api.md, Run, line 675;
  - api.md Forge, lines 1209 to 1211;
  - data-model.md, job, lines 544 and 554 (`upload_id` unique).
- **Inferred:** the effects of each failure are inferred.
- **Suggestion:**
  - Add `GET /jobs?run=&kind=&status=` for `run.write` holders and admins.
  - Add `POST /jobs/{id}/retry` for `failed` Jobs, under the permission of
    the call that started the Job.
  - Return a `job` member wherever a call starts a Job.
  - Alert operators on the dead-letter queue.
  - Let a build that fails for an internal reason release its upload.

### C-09. Notices have no stated producer and no fan-out Job; email has no path

- **Severity:** should-have.
- **Actor and flow:** learners and every User. Scenario 12 step 6, scenario
  08 step 7, and a changed privacy notice.
- **Gap:**
  - The Notice kinds are defined, and Notices are made "by the system".
  - Only identity correction is stated to make one.
  - Flow 5 (suspend and restore) makes no `run` Notice for enrolled
    learners.
  - `PUT /settings/consent_notices` makes no `consent` Notice.
  - User suspension makes no `account` Notice.
  - No Job kind does the fan-out to many Users.
  - The scenarios promise email, but the architecture has no email path.
    Outbound access is a recorded open question. Incident Notices depend on
    the incident workflow, which is out of scope.
- **Evidence:**
  - api.md section 3, Notice, lines 515 to 520;
  - api.md, lines 1566 to 1567 (identity correction);
  - api.md flow 5, lines 1442 to 1463;
  - api.md, Consent state, lines 556 to 560;
  - api.md section 3, Job kinds, lines 876 to 889;
  - scenario 12, line 26;
  - scenario 08, line 35;
  - architecture.md, Open questions, line 150;
  - future-swayam.md, line 725.
- **Suggestion:** List the producers in api.md:
  - Run suspend and restore make `run` Notices for enrolled learners.
  - A change of `consent_notices` makes `consent` Notices.
  - User suspend and unsuspend make `account` Notices.

  Add a Job kind for fan-out, for example `notice.fanout`. Settle email as
  part of the outbound-access question.

### C-10. A suspended User cannot use any privacy right

- **Severity:** should-have.
- **Actor and flow:** a `suspended` User, and an `erasure_pending` User.
  Scenarios 08 and 09.
- **Gap:**
  - A `suspended` User gets `403 user-suspended` on every call. They cannot
    withdraw a consent, ask for erasure, read their consents or Notices, or
    read the `account` Notice that would say why they were suspended.
  - An `erasure_pending` User may only read `GET /users/me` and their Job.
- **Evidence:**
  - api.md section 2, Tokens, lines 385 to 388;
  - api.md, Notice kinds, line 517;
  - scenario 08, lines 55 to 56 ("withdrawal as easy as giving consent");
  - scenario 09, lines 23 to 24 (an admin may suspend affected Users);
  - future-swayam.md section 1.7, line 484 (DPDP rights requests within 90
    days).
- **Inferred:** whether DPDP requires this for a suspended account is a
  legal question. The docs name the rights only in general terms.
- **Suggestion:** Exempt these calls from the suspension block, for the owner
  only:
  - `GET /users/me`;
  - `GET /users/me/consents`;
  - `POST /users/me/consents`, for withdrawals only;
  - `GET /users/me/notices` and marking a Notice read;
  - `POST /users/me/erasure`;
  - `GET /jobs/{id}` for their own Jobs.

### C-11. Erasure cannot be cancelled in the grace period

- **Severity:** should-have.
- **Actor and flow:** learner. Scenario 08, "Learner changes their mind in
  the grace period. Restore the User."
- **Gap:**
  - No call cancels erasure.
  - `unsuspend` on an `erasure_pending` User gets `409`, by decision.
  - The User cannot see when erasure will run.
  - The length of the grace period is a recorded open question and is not
    reported.
- **Evidence:**
  - scenario 08, lines 42 and 62;
  - api.md section 7 item 26, lines 2009 to 2015;
  - api.md 5.1, line 1486;
  - api.md section 3, Job kinds, line 888.
- **Suggestion:** Add `POST /users/me/erasure/cancel`, for the owner with a
  recent `auth_time`, while the Job waits out the grace period. It would
  return the User to `active`, with a new audit action such as
  `user.erasure_cancel`. Show `erasure_due_at` on the User.

### C-12. Consent notices have no language

- **Severity:** should-have.
- **Actor and flow:** learner. Scenario 02 step 4, scenario 01 compliance
  notes.
- **Gap:**
  - The user "picks a language" for the privacy notice, and the docs want
    English plus at least one Indian language.
  - The server offers one current notice per purpose, and refuses any other
    with `422`.
  - The Consent row has no language, so the ledger cannot show which text
    the User saw.
  - This is a DPDP duty the docs name.
- **Evidence:**
  - scenario 02, line 23;
  - scenario 01, lines 63 to 64;
  - future-swayam.md section 3.2, lines 742 to 745;
  - api.md, lines 493 to 495, 1505 to 1507 and 1533 to 1534;
  - `src/API/api.json`, schemas `ConsentNotice`, `ConsentInput` and
    `Consent`.
- **Suggestion:**
  - Let `consent_notices` hold one notice per purpose and language.
  - Let `GET /users/me` take a language.
  - Accept any current notice for the purpose.
  - Record `language` on the Consent row.

### C-13. The privacy officer cannot read AuditEvents

- **Severity:** should-have.
- **Actor and flow:** privacy_officer. Scenario 09, precondition and step 5.
- **Gap:**
  - The scenario assumes "a `log_auditor` or the `privacy_officer` can read
    AuditEvents".
  - The role holds `consent.read`, `erasure.process`, `incident.manage` and
    `user.read`, but not `audit.read`.
  - Its own workflows are out of scope, but audit search is in scope.
- **Evidence:**
  - data-model.md, Role table, line 188;
  - scenario 09, lines 17 and 26 to 27;
  - api.md 5.9, lines 1886 to 1887.
- **Suggestion:** Add `audit.read` to `privacy_officer`. Or state that the
  privacy officer also holds `log_auditor` at platform scope, and say who
  grants it (see C-21).

### C-14. Audit search cannot filter by client IP or request id

- **Severity:** should-have.
- **Actor and flow:** log_auditor and the incident lead. Scenario 09, steps 3
  and 5 (CERT-In).
- **Gap:**
  - AuditEvents carry `client_ip` and `request_id`, and `X-Request-Id`
    exists "so edge, proxy and API logs line up".
  - The search filters do not include either field, and the filter schema
    is closed.
  - An incident lead with an attacker's IP, or a request id from an edge
    log, must page through every event in a time range. Past the depth caps
    that also needs `query.unbounded`.
- **Evidence:**
  - api.md section 1, Search table, lines 277 to 281;
  - api.md section 1, Audit and request ids, lines 314 to 317;
  - api.md, AuditEvent, lines 902 to 903;
  - api.md 5.9, lines 1886 to 1887;
  - api-json-assumptions.md, Types and formats (search filters are closed);
  - scenario 09, lines 23 and 26 to 27.
- **Suggestion:** Add `client_ip` (equality, or a CIDR range) and
  `request_id` (equality) to the audit search filters and to the `GET`
  subset.

### C-15. No reachable channel for grievances, corrections and rights requests

- **Severity:** should-have.
- **Actor and flow:**
  - learner: a correction request after the lock (scenario 02);
  - anonymous visitor or learner: a grievance (scenario 07);
  - privacy_officer: rights requests.
- **Gap:**
  - Grievances are out of scope and go to forge issues. That is recorded.
    The new point is that the recorded channel does not reach the people
    who need it.
  - Repositories are private, with author and `repo_reader` collaborators
    only. The forge API is blocked.
  - The docs name no place where a learner or a visitor can open an issue.
  - Scenario 02 has the user "file a correction request", and no call takes
    one.
  - The Forge design sends leaked secrets "through the grievance flow".
  - The 90-day clock for rights requests has nothing to record it.
- **Evidence:**
  - api.md section 6, line 1900;
  - data-model.md, Decided in review, item 10 (line 771);
  - future.md, "Grievance workflow";
  - scenario 07, lines 3 and 39 to 40;
  - api.md Forge, lines 1158 to 1159, 1178 to 1179, 1181 to 1187 and 1255
    to 1256;
  - scenario 02, lines 47 to 48;
  - future-swayam.md section 1.7 (IT Rules grievance officer; DPDP 90 days)
    and section 3.2, line 747.
- **Inferred:** that learners cannot open forge issues is inferred. The docs
  do not say where grievance issues live.
- **Suggestion:** Name the grievance repository, and who may open issues
  there. For example, an issues-only repository that any signed-in forge
  user may write to. Or add a minimal `POST /users/me/requests`, with a
  `kind` (correction, access, erasure, grievance), a received time and a due
  date, readable by `privacy_officer`. The full workflow can stay future.

### C-16. No accessibility report call; WCAG warnings reach no Org reader

- **Severity:** should-have.
- **Actor and flow:** learner, author and org_admin. Scenario 10, "An item
  lacks alt text or captions"; RPwD and WCAG 2.1 AA.
- **Gap:**
  - A learner should report an inaccessible item "with one click", and the
    authors should be notified. No call takes such a report, and the forum
    is out of scope.
  - A WCAG failure "warns the Org and logs an event". The warnings are in
    Job `warnings` and the manifest. Only the Job's creator and `run.write`
    or `run.approve` holders can read those, and Job rows go after 30 days.
    `org_admin` holds neither permission.
  - No audit action records the WCAG event.
- **Evidence:**
  - scenario 10, lines 13 to 15, 34 to 36 and 53;
  - data-model.md, lines 362, 390 and 544;
  - api.md, Job, lines 872 to 873;
  - api.md 5.5, lines 1782 and 1808 to 1811;
  - api.md, audit action enum, lines 922 to 954;
  - data-model.md, Role table, line 185.
- **Suggestion:**
  - Add a report call, for example `POST /runs/{run}/items/{item_id}/reports`
    with a kind and free text. It would be readable by `run.write` holders,
    and send a Notice to the authors.
  - Show the WCAG result of each revision to `org_admin`.
  - Add an audit action, for example `revision.wcag_warn`.

### C-17. Forge access ignores Course- and Org-scope grants and time-bound grants

- **Severity:** should-have.
- **Actor and flow:** author and worker. Forge (flow 2), scenario 14.
- **Gap:**
  - **Wider grants.** The forge maps only `author` on the Run to a Write
    collaborator. An author grant may sit at Course or Org scope.
    `run.create` is only at those scopes, so the author who creates a Run
    usually has no Run-scope grant: they pass every API check, but cannot
    push to the new repository. Run creation makes no grant, and scenario
    14 says the creator "gets grants".
  - **Time-bound grants.** `repo.sync_access` runs when a grant changes. A
    grant whose `valid_from` or `valid_to` lies ahead changes forge access
    when it is made, not when the time comes. The same gap leaves an
    Enrolment `enrolled` after its `learner` grant expires.
  - **Interfaces.** The broker's sign-in event and the nightly reconcile
    have no named interface or Job kind. Workers use IAM, not this API.
- **Evidence:**
  - api.md Forge, lines 1181 to 1187, 1228 to 1238 and 1242 to 1245;
  - api.md 5.4, lines 1704 to 1710;
  - api.md 5.2, lines 1586 to 1600;
  - api.md, Job kinds, line 882;
  - api.md, line 407;
  - data-model.md, Role grant, line 119, and Role table, line 182;
  - scenario 14, lines 24 to 26, 31 to 32 and 52 to 54.
- **Inferred:** yes, from the mapping table, which names only Run-scope
  grants.
- **Suggestion:**
  - Define how Course- and Org-scope `author` and `repo_reader` grants map to
    the forge. For example, map them to a team on the Course's forge
    organisation, which covers Runs made later.
  - Or grant the creator `author` on the new Run.
  - Queue `repo.sync_access`, and end the Enrolment, at each `valid_from` and
    `valid_to`.
  - Name the reconcile as a Job kind, and name the queue or internal
    endpoint the broker event uses.

### C-18. A takedown has no forge effect, and `fork_of` can copy a taken-down Run

- **Severity:** should-have.
- **Actor and flow:** org_admin, platform_admin and author. Scenario 12,
  Forge.
- **Gap:**
  - The revocation cascade has rows for `closed` and `archived`, but none for
    `suspended`. The Job table says Run status changes trigger
    `repo.sync_access`, so the effect of a takedown is undefined.
  - Collaborators keep their access to the forge copy. That may be right for
    a content fix. It may not be right for a licence dispute or a legal
    notice.
  - `fork_of` checks only `repo.read` on the origin. So a taken-down Run can
    seed a new Run that goes through approval again.
- **Evidence:**
  - api.md Forge, lines 1231 to 1238;
  - api.md, Job kinds, line 882;
  - api.md flow 5, lines 1442 to 1456;
  - api.md 5.4, lines 1704 to 1706;
  - scenario 12, lines 13 to 14.
- **Inferred:** yes.
- **Suggestion:** Add `suspended` and restore rows to the cascade. For
  example, keep authors so they can fix the content, and remove
  `repo_reader` access. Refuse `fork_of` from a `suspended` Run, unless the
  caller holds `run.takedown`.

### C-19. Bots have no non-interactive credential

- **Severity:** should-have.
- **Actor and flow:** bots, for example a log shipper that pulls AuditEvents,
  or an Org script that syncs grants.
- **Gap:**
  - The `GET` filter subsets exist "for bots and `curl`".
  - The only token flow is the authorization code flow with PKCE.
    api.json has only `oidc` and `bearer`.
  - A bot must use a person's token. If it has a User of its own, that User
    must on-board like a person: date of birth, consent and `email_pattern`.
  - Workers use IAM instead, and the forge bots are forge-side only.
- **Evidence:**
  - api.md section 1, line 274;
  - api.md section 2, lines 350 to 352 and 407 to 408;
  - api.md, On-boarding gate, lines 439 to 443;
  - api.md Forge, lines 1161 to 1171;
  - `src/API/api.json`, `components.securitySchemes`.
- **Inferred:** partly. The broker may support a client credentials flow or
  refresh tokens, but the docs do not say so.
- **Suggestion:** State the bot story. Either add service clients
  (client credentials), each mapped to a non-person User that is exempt from
  on-boarding and holds grants as usual. Or put bots out of scope and drop
  "for bots" from section 1.

### C-20. `is_minor` is never recomputed

- **Severity:** should-have.
- **Actor and flow:** learner who on-boarded under 18. Flow 4, scenario 03,
  "Minor turns 18".
- **Gap:**
  - `is_minor` is "recomputed, never hand-set", but only on-boarding sets it.
  - After the window, the identity lock stops the User from doing on-boarding
    again.
  - No Job recomputes it. So a User who on-boarded at 17 stays blocked from
    enrolment after 18.
  - The guardian model is future and is not reported.
- **Evidence:**
  - data-model.md, User, line 98;
  - api.md flow 1, lines 998 to 1011;
  - api.md flow 4, lines 1398 to 1399;
  - api.md, Job kinds, lines 876 to 889;
  - scenario 03, lines 44 to 45.
- **Inferred:** that nothing recomputes it is inferred from the absence of a
  rule or Job.
- **Suggestion:** Derive `is_minor` at read time from `date_of_birth` (an
  IST date). Or add a daily system Job that clears it, with an AuditEvent.

## Minor

### C-21. Some default roles have no default granter

- **Severity:** minor.
- **Actor and flow:** platform_admin. Data-model Role table.
- **Gap:**
  - `platform_admin` may grant only `org_admin` and `platform_admin`.
  - `org_admin` may grant Org roles.
  - No default holder can grant a platform-scope `log_auditor`, a
    `privacy_officer` or a platform-scope `unbounded_reader`. A
    `platform_admin` can only do it after adding the grant permission to its
    own role through `PUT /roles`.
  - How the first `platform_admin` is made is not stated. Only Orgs are
    seeded.
- **Evidence:**
  - data-model.md, Role table, lines 185 to 190;
  - api.md section 2, lines 427 to 431;
  - api.md 5.3, line 1644.
- **Inferred:** the bootstrap gap is inferred.
- **Suggestion:** Add the three grant permissions to `platform_admin`. Or, if
  separation of duties is meant, say who grants them (for example by
  seeding). State that the first `platform_admin` is seeded.

### C-22. Draft Runs, Courses and Orgs cannot be ended

- **Severity:** minor.
- **Actor and flow:** author and org_admin.
- **Gap:**
  - A `draft` Run can go only to `submitted` or be approved. It cannot be
    suspended.
  - A draft made by mistake stays for good, with a repository and a Run
    code. A Course has at most 4096 codes (`char(3)`, hex).
  - Courses and Orgs have no status and no end. A Course drops out of the
    catalogue when it has no current Run.
- **Evidence:**
  - api.md 5.4, lines 1725 to 1735;
  - data-model.md, Run, line 300;
  - data-model.md, Org (lines 238 to 244) and Course (lines 266 to 288);
  - api.md 5.3 and 5.4 tables (no `DELETE`).
- **Suggestion:** Allow `DELETE` of a `draft` Run that has no revisions, or
  add an `abandoned` end state, audited. Note Course and Org retirement in
  future.md.

### C-23. Revision and `PATCH` rules by Run status are not stated

- **Severity:** minor.
- **Actor and flow:** author. Scenario 12, "Reinstated" after a fix.
- **Gap:** Flow 5 stops enrolments, attempts and progress on a `suspended`
  Run. It does not say whether an author may append a revision, upload, or
  `PATCH` a `suspended` or `archived` Run. The fix-then-restore path depends
  on it.
- **Evidence:**
  - api.md flow 5, lines 1448 to 1450;
  - api.md 5.4, `PATCH` rules, lines 1760 to 1770;
  - api.md 5.5, lines 1774 to 1785;
  - scenario 12, lines 31 to 32.
- **Suggestion:** State, per status, which of `PATCH`, uploads and revisions
  are allowed. For example: all statuses but `archived`. On a `suspended`
  Run, nothing is published until restore.

### C-24. No rule for a required consent whose notice has changed

- **Severity:** minor.
- **Actor and flow:** every User, after a change of the `platform_use`
  notice.
- **Gap:**
  - `needs_consent` becomes true.
  - Nothing says whether the User may go on, is stopped at a gate, or is
    only nudged.
  - Granting `platform_use` again through `POST /users/me/consents` seems
    allowed, since only withdrawal is refused, but this is not stated.
- **Evidence:**
  - api.md, lines 556 to 560;
  - api.md, On-boarding gate, lines 439 to 443;
  - api.md flow 1, lines 1002 to 1003;
  - api.md 5.1, lines 1535 to 1537.
- **Suggestion:** State the rule. For example, a stale required consent
  blocks writes with a new `403 consent-required` until it is granted again,
  and reads go on.

### C-25. Partial Users who never on-board are never cleaned up

- **Severity:** minor.
- **Actor and flow:** a User who signs in and never finishes on-boarding.
  Scenario 02, "User leaves mid-way".
- **Gap:**
  - The scenario deletes such a User "after a set time".
  - The API never deletes Users, by decision.
  - No Job scrubs them, so the email from the token stays for good.
- **Evidence:**
  - scenario 02, lines 45 to 46;
  - api.md section 2, lines 389 to 393;
  - data-model.md, Deletion and retention, lines 726 to 734;
  - api.md, Job kinds, lines 876 to 889.
- **Suggestion:** Add a system Job that scrubs a partial User after a set
  time, kept as a setting. It would work as erasure does: the row and the
  `oidc_subject` stay.

### C-26. Refreshing `User.email` from the token is not stated

- **Severity:** minor.
- **Actor and flow:** every User. Flow 1.
- **Gap:**
  - `email` comes from OIDC.
  - Flow 1 re-reads `legal_name` inside the window, but says nothing about
    `email`.
  - If the address changes at the provider, it is unclear whether the User
    follows, and whether `email_pattern` is checked again. C-04 and C-09
    depend on it.
- **Evidence:**
  - data-model.md, User, line 103;
  - api.md section 2, lines 353 to 354;
  - api.md flow 1, lines 998 to 1005.
- **Inferred:** yes.
- **Suggestion:** State that `email` is refreshed from a verified claim at
  each new sign-in, audited as `user.update`, with `email_pattern` checked
  again.

### C-27. `repo_ssh_url` and `fork_of` are not readable where needed

- **Severity:** minor.
- **Actor and flow:** repo_reader and author. Forge, "New repository".
- **Gap:**
  - `repo_ssh_url` is shown only to `run.write` holders. A `repo_reader`,
    who holds only `repo.read`, cannot get the clone address from the API.
  - `fork_of` is accepted at Run creation but not returned on the Run. The
    copy is recorded only in the repository's `fork-history.yaml`.
- **Evidence:**
  - api.md, Run, lines 672 to 674;
  - data-model.md, Role table, line 189;
  - api.md 5.4, lines 1700 to 1706;
  - api.md Forge, lines 1198 to 1202.
- **Suggestion:** Show `repo_ssh_url` to `repo.read` holders. Return
  `fork_of` (a Run reference, or `null`) to `run.write` and `repo.read`
  holders.

### C-28. Forge access changes write no AuditEvent

- **Severity:** minor.
- **Actor and flow:** log_auditor. Forge, revocation cascade.
- **Gap:**
  - The audit action enum has no `repo.*` action, and `repo.sync_access`
    returns no result.
  - A log_auditor cannot see when a User gained or lost Write on a
    repository, or when a repository was created or copied.
  - The forge's own logs may hold it, outside the AuditEvent search.
- **Evidence:**
  - api.md, audit action enum, lines 922 to 954;
  - api.md, Job kinds, lines 881 to 882;
  - api.md Forge, lines 1228 to 1238.
- **Suggestion:** Add audit actions such as `repo.create` and `repo.sync`,
  with the collaborator changes in `detail`.

### C-29. No list of open uploads

- **Severity:** minor.
- **Actor and flow:** author. Flow 2.
- **Gap:** Uploads are reached by id only. A client that loses the id (a
  crash, a second device) cannot resume or abort the upload. It waits for
  `upload_expiry`.
- **Evidence:**
  - api.md 5.5, lines 1776 to 1780 and 1797 to 1802;
  - data-model.md, upload, lines 561 to 581.
- **Suggestion:** Add `GET /runs/{run}/uploads?status=open`, for the
  creator.

### C-30. Bundle validation failures have no problem type

- **Severity:** minor.
- **Actor and flow:** author. Scenario 04a, "ZIP fails validation"; flow 2
  step 4.
- **Gap:**
  - The author should get an "error report".
  - A failed Job carries a problem "the same as a synchronous error", but no
    problem type covers a malware hit, a zip bomb, a bad path or a bad
    manifest.
  - `validation` errors use JSON Pointers, which do not address files in a
    ZIP.
- **Evidence:**
  - scenario 04a, lines 56 to 59;
  - api.md flow 2, lines 1112 to 1118;
  - api.md, Job, lines 870 to 872;
  - api.md section 1, problem table, lines 138 to 171.
- **Inferred:** that `validation` would be used is inferred.
- **Suggestion:** Add a problem type such as `bundle-invalid`, with a list of
  `{path, rule, message}`.

### C-31. No list of valid permission strings

- **Severity:** minor.
- **Actor and flow:** platform_admin editing roles. api.md 5.2.
- **Gap:**
  - `POST /roles` and `PUT /roles/{name}` refuse unknown permission strings.
  - `GET /roles` lists roles, not permissions, and api.json gives a pattern,
    not a list.
  - An admin must learn the valid strings from the docs.
- **Evidence:**
  - api.md 5.2, lines 1581 to 1583 and 1614 to 1625;
  - `src/API/api.json`, schema `Permission`.
- **Suggestion:** Add `GET /permissions`, listing each permission and
  whether an endpoint checks it or it is reserved.

## Checks with no finding

- **Permissions.** Every permission that is not reserved is checked by at
  least one endpoint. The API checks `repo.read` only on `fork_of`; its main
  use is in the forge. The reserved permissions are recorded (data-model.md,
  lines 192 to 199).
- **Question banks and progress.** Create, read and update work end to end
  for their actors.
- **Synchronous errors.** Each problem type in the table reaches the client
  in the response.
- **`system.identity_lock`.** It is unreadable by design (api.md, lines 1810
  to 1811).

## Coverage by actor

| Actor | What works end to end | Findings |
|-------|-----------------------|----------|
| anonymous | Catalogue, Course and Run pages, public items (scenario 11) | C-06, C-15 |
| learner | On-board, enrol, read, progress, withdraw, consent, erasure request | C-01, C-02, C-06, C-07, C-10, C-11, C-12, C-15, C-16, C-20, C-24 |
| author | Create a Run, upload, revise, submit, approve (by default) | C-03, C-05, C-07, C-08, C-17, C-22, C-23, C-27, C-29, C-30 |
| course_moderator | Approve, reject and grant, given the ids | C-03, C-04 |
| org_admin | Grants, takedown and restore, given the ids | C-03, C-04, C-16, C-18 |
| platform_admin | Settings, roles, User suspension, identity correction | C-03, C-04, C-21, C-31 |
| privacy_officer | `GET /users/{id}` only; its workflows are out of scope | C-04, C-13, C-15 |
| log_auditor | Audit search, scoped | C-14, C-28 |
| repo_reader | `fork_of`, and Read in the forge | C-27 |
| unbounded_reader | Lifted caps, audited | C-21 |
| bots | `GET` subsets, with a person's token | C-19 |
| workers | Each Job kind is defined | C-08, C-17 |

## Recorded items relied on, not reported again

- Quizzes, attempts and grading: api.md section 6; future.md "Quiz".
- Certificates:
  - public verification and signing key custody: future.md; scenario 05,
    lines 55 to 56;
  - certificates after erasure: scenario 08, line 63;
  - `certificate.revoke` is reserved: api.md, line 956.
- Minors and the guardian model: api.md section 7 items 14 and 20;
  future.md.
- HEI verification and `user_org_verification` flows: api.md section 6;
  future.md.
- Grievances through forge issues: api.md section 6; data-model.md
  decision 10. C-15 builds on this.
- Privacy officer workflows and the Incident entity:
  - api.md section 6;
  - data-model.md, line 752;
  - scenario 09, lines 45 to 49.
- Webhooks: api.md section 6. C-08 does not ask for them.
- Reporting and analytics: api.md section 6, and 5.7, lines 1867 to 1868.
- The forum: api.md section 6 and 5.8.
- Org creation by seeding: api.md, line 1644.
- Forge items:
  - forge erasure and authors' rights: api.md, lines 1247 to 1253;
  - bot token rotation as a setting: lines 1169 to 1171;
  - the forge-management service: future.md.
- Per-Run notice and consent at enrolment: scenario 01, lines 71 to 72.
- Length of the erasure grace period: scenario 08, line 62.
- Outbound access, including email: architecture.md, Open questions.
- Takedown purge latency: future.md.
- A removed learner may enrol again: api.md section 7 item 21; flow 4.
- Two OIDC logins for one human: scenario 02, lines 50 to 51.
- api.json:
  - `limit=all` is not representable;
  - the internal gated-auth endpoint is left out;
  - doc defects 1 to 10;
  - the proposed section 7 points.

  All are in api-json-assumptions.md.

## Text conflicts met on the way

These are not counted as findings.

- **Forking.** Scenario 14 (lines 28 to 29) and data-model.md decision 1
  (lines 757 to 758) say forking is a forge action that the platform does
  not manage. api.md now manages it through `fork_of` (lines 1189 to 1196 and
  1704 to 1707).
- **WCAG failures.** Scenario 04a (lines 62 to 63) blocks submission on a
  WCAG failure until "an admin records a time-bound exception".
  data-model.md (line 390) and scenario 10 (lines 13 to 15) say a failure
  does not block. If 04a stands, a call to record the exception is missing.
- **`certificate_rules` changes.** data-model.md (line 305) calls a change a
  visible revision. api.md (line 1768) calls it an audited `PATCH`. See
  C-01.
- **Partial Users.** Scenario 02 deletes them; api.md says Users are never
  deleted. See C-25.

## Not checked

- Forgejo behaviour: untested, as api.md itself says (line 1147).
- Legal texts: not checked against the primary sources. This note relies on
  the docs' own summaries in future-swayam.md and the scenarios.
- api.json was read for the schemas cited. The generator and validators in
  `docs/notes/tools/` were not run.
- Not read for this audit: competitor-frappe.md, competitor-survey.md,
  edge-providers.md and edge-provider-yotta.md. data-model-v1.md and
  api-outline.md were skimmed only, as superseded.
