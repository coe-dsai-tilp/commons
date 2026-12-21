# API audit and assumptions

Merged on 2026-12-16 from `docs/notes/api-completeness-audit.md` and
`docs/notes/api-json-assumptions.md`. Part 1 is the completeness audit
(findings C-01 to C-31). Part 2 holds the assumptions and doc defects from the
`api.json` build.

## Discussion

Write under `> BVR:`. I answer with `> CLAUDE:`.

> BVR: Regroup everything such that any issue thatჲ™s
> wanting for "issuance" of a "certificate," gets lower
> priority.  A good heuristic is the certificate
> "issuance" is a lower priority objective.

> CLAUDE: Done. In Part 1, "Findings by priority" now has three groups: open,
> lower priority (certificate issuance) and decided. The C-01 detail moved
> after the minor findings.
> - Only **C-01** waits wholly on issuance.
> - **C-06** is split: the language part stays open, and the certificate rules
>   part is lower priority _(assumed)_.
> - **C-02** concerns certificates too, but it is already decided.
> - **C-08** stays open: certificate issue is just one of its task kinds.

### D1. C-09: who creates Notices, and do they go by email?

> CLAUDE: Yes, let us start here. It blocks the guardian message and the forum
> Notices. I propose _(assumed)_:
> 1. The API call that causes an event names its producer: Run suspend and
>    restore (`run`), a change of `consent_notices` (`consent`), User suspend
>    and unsuspend (`account`). The forum asks through `POST /internal/notices`.
> 2. A Job `notice.fanout` writes Notices when there are many recipients.
> 3. Email is a second channel, sent by a worker through AWS SES. It carries a
>    short line and a link, and no personal detail.
> 4. The guardian has no login, so their message is email only.
>
> Accept, or change which points?

> BVR: Would it be nice to have notices in the forum,
> just like notes?

> CLAUDE: Possible, but I would keep Notices in Core. Three reasons:
> 1. Some Notices are legal ones (privacy changes, breaches, suspension). They
>    must not depend on the forum being up.
> 2. A suspended or erasure-pending User must still read them. Core already
>    allows that.
> 3. A note is a conversation with a chosen audience. A Notice is one-way, to
>    one User, with a read mark. They share little.
>
> What we can take from notes: a Notice may carry a link, and where a reply
> makes sense it opens a forum thread (a grievance or an appeal). The forum
> keeps sending its own events through `POST /internal/notices`.
>
> Keep Notices in Core with a link _(assumed)_, or did you want staff to
> write announcements to a Run? That would be a new forum feature.

> BVR: Example of a notice?

> CLAUDE: One per kind _(wording is mine, links assumed)_. Each is shown in
> the app to one User, unread until they mark it.
>
> | `kind` | Example text | Link |
> |---|---|---|
> | `consent` | "The privacy notice changed on 1 Jan 2027. Please read it." | The notice permalink |
> | `run` | "Intro to Signals (a3f-0b2) is paused. Your progress is kept." | The Run |
> | `account` | "Your legal name was corrected by an administrator." | Profile |
> | `incident` | "A security incident on 3 Feb 2027 affected your email address." | Advice page |
> | `forum` | "A moderator hid your post. Reason: off topic. You may appeal." | The thread |
>
> Only the identity correction is written as a producer in `api.md` today.
> That gap is C-09.

> BVR (Decision): The notices may be legal.
> `consent_notices`.  So they are platform originated,
> and if required, a `noreply` emailid shall be
> generated for the purpose.  However, unless emails
> are required, the platform view shall be deemed
> sufficient.

> CLAUDE: Recorded in `data-model.md` (notice, "Delivery"), `api.md` (flow 4)
> and `HANDOVER.md`:
> - Notices come from the platform.
> - The view in the app is enough, unless email is required.
> - Email, when required, goes from a `noreply` address.
>
> I read one case as "required": the guardian message, since a guardian has no
> login. Any others? My guess is none for now _(assumed)_.
>
> Still open from my proposal: **point 1** (which calls make Notices) and
> **point 2** (the `notice.fanout` Job). Without them C-09 stays open. Accept
> both?

> BVR: I donჲ™t understand both the questions.  Give me pointers.

> CLAUDE: In plain terms.
>
> **Point 1: what makes a Notice appear?** A Notice does not write itself. Some
> action must create it, and `api.md` names only one (identity correction). So:
>
> | When this happens | Who gets a Notice |
> |---|---|
> | A Run is paused or resumed | Its enrolled learners |
> | The privacy notice changes | Every User |
> | A User is suspended or reinstated | That User |
> | Something happens in the forum | The User concerned |
>
> **Point 2: what if there are very many recipients?** A privacy change may
> mean lakhs of Notices. The admin's click should not wait for all of them.
> So the click only queues a background task (a Job, here `notice.fanout`), and
> a worker writes the Notices afterwards. For one or a few Users, they are
> written at once.
>
> Pointers: audit finding C-09 (below, in this file), `api.md` section 3
> ("Notice" and "Job") and flow 5, `data-model.md` "notice" and "job".
>
> Do you want these four events to make Notices, with a background task for the
> large ones? "Yes" is enough.

> BVR: Point 1: Agreed.  Sensible defaults is the
> heuristic.  And for point 2: Agreed.

> CLAUDE: Recorded, and **D1 (C-09) is closed**. Changed `api.md` section 3
> (Notice producers, Job kind `notice.fanout`), `data-model.md` (notice, job)
> and `HANDOVER.md`. By "sensible defaults" I took _(assumed)_: one recipient
> is written at once, many go through the Job, and the caller does not see
> that Job.
>
> Next is **D2 (C-08)**: when a background task fails, nobody can retry it or
> list the failures. I propose: an admin can list failed Jobs and retry one,
> and the person who started it gets a Notice. Agree?

> BVR:

## Part 1. API completeness audit

Date: 2026-12-11. Line numbers refer to commit `98df98a`.

**Decided after the audit** (api.md section 7 points 28 to 32): C-02, C-03,
C-04, C-10 to C-13 and C-17. C-01 is future work. C-20 is decided
(2026-12-15): the hourly task refreshes `is_minor`
([conduct-migrations.md](../../docs/conduct-migrations.md)). C-09 is decided
(2026-12-16, D1 above), and so is C-02 (same day, see its section). The rest are open. The text
below is as audited.

This note asks one question: can every actor carry out every scenario and
lifecycle end to end through the API? It reads [api.md](../../docs/api.md) as the
authority, with [data-model.md](../../docs/data-model.md), the
[scenarios](../../docs/scenarios/), [architecture.md](../../docs/architecture.md),
[future.md](../../docs/future.md), [future-swayam.md](../../docs/future-swayam.md), the other
notes and `src/API/api.json`. Read it with those files. It cites them and does
not repeat them. Items already recorded as decided, open, out of scope or
future are not reported again. They are listed at the end, and cited where
they bear on a gap.

### Summary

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

### Findings by priority

Regrouped on 2026-12-16. Certificate issuance is a lower priority objective,
so whatever waits on it comes last.

#### Open (17)

| Id | Severity | Actor | Flow | Finding |
|----|----------|-------|------|---------|
| C-06 | should-have | anonymous, learner | Scenario 01 step 3 | Language: closed (`meta.language`). Certificate rules: lower priority |
| C-14 | should-have | log_auditor, incident lead | Scenario 09 | Audit search cannot filter by client IP or request id |
| C-15 | should-have | learner, anonymous, privacy_officer | Scenarios 02, 07 | No reachable channel for grievances, corrections and rights requests |
| C-16 | should-have | learner, author, org_admin | Scenario 10 | No accessibility report call; WCAG warnings reach no Org reader |
| C-18 | should-have | org_admin, platform_admin, author | Scenario 12; api.md Forge | A takedown has no forge effect, and `fork_of` can copy a taken-down Run |
| C-19 | should-have | bots | api.md 1, 2 | Bots have no non-interactive credential |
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

#### Lower priority: waits on certificate issuance

| Id | Severity | Actor | Flow | Finding |
|----|----------|-------|------|---------|
| C-01 | blocker | learner, author, worker | Scenario 05; api.md 5.7 | Certificates cannot be issued: no rules schema, no trigger |

The certificate rules part of C-06 belongs here too.

#### Decided (13)

| Id | Severity | Actor | Flow | Finding |
|----|----------|-------|------|---------|
| C-02 | should-have | learner | Scenario 05; flow 4 | `completed` is never set, and the certificate becomes unreadable after withdrawal, removal or takedown |
| C-03 | should-have | author, course_moderator, org_admin, platform_admin | Scenarios 04a, 12; api.md 5.3 | Staff cannot list `draft`, `submitted` or `suspended` Runs, or Courses with no current Run |
| C-04 | should-have | org_admin, course_moderator, platform_admin, privacy_officer | api.md 5.1, 5.2 | No way to find a User's id |
| C-05 | should-have | author | Scenario 04a | The author cannot read why a Run was rejected |
| C-07 | should-have | author, learner | Scenario 04a; api.md 5.4 | A date change after a system move has no way back (for example a deadline extension) |
| C-08 | should-have | author, org_admin, platform_admin, worker | api.md 3 (Job) | Failed side-effect Jobs: no retry, no list, some not returned |
| C-09 | should-have | learner, every User | Scenarios 08, 12; api.md 3 (Notice) | Notices have no stated producer and no fan-out Job; email has no path |
| C-10 | should-have | suspended or erasure-pending User | api.md 2 (Tokens) | A suspended User cannot use any privacy right or read why |
| C-11 | should-have | learner | Scenario 08 | Erasure cannot be cancelled in the grace period |
| C-12 | should-have | learner | Scenarios 01, 02 | Consent notices have no language |
| C-13 | should-have | privacy_officer | Scenario 09 | The privacy officer cannot read AuditEvents |
| C-17 | should-have | author, worker | api.md Forge | Forge access ignores Course- and Org-scope grants and time-bound grants |
| C-20 | should-have | learner | Scenario 03; flow 4 | `is_minor` is never recomputed, so a User stays blocked after 18 |

### Should-have

#### C-02. `completed` is never set, and certificates can become unreadable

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

> BVR: Yes.  But
>  * Completed states are: `certified`, `completed`, `abandoned`
>  * And correspondingly there are `GET
>    /users/me/certificates`, `GET
>    /users/me/completed-courses`, `GET
>    /users/me/abandoned-courses`
>  * A course is marked `certified` upon issuance of
>    certificate.
>  * A user may mark a course `complete` if enrolled
>    to learn only, without certification.
>  * A user may wilfully have `abandoned` after
>    enrolment.

> CLAUDE: This is how I read it. I have not changed `docs/` yet, because of the
> three questions below.
>
> | Enrolment state | How it is reached | Listed at |
> |---|---|---|
> | `enrolled` | Enrol | `GET /users/me/enrolments` |
> | `completed` | The learner marks it (learning only) | `GET /users/me/completed-courses` |
> | `certified` | A certificate is issued (lower priority) | `GET /users/me/certificates` |
> | `abandoned` | The learner leaves it | `GET /users/me/abandoned-courses` |
> | `removed` | A moderator removes the learner | Not listed |
>
> A certificate stays readable after removal or takedown, as already decided.
>
> 1. **Is `abandoned` the new name for `withdrawn`?** I think so: both mean the
>    learner leaves. Then `withdraw` becomes `abandon`.
> 2. **Does `completed` still happen by itself** when every item is done, as
>    `api.md` 5.7 says now, or only when the learner marks it? I suggest both.
> 3. **May a learner mark `complete` with items unfinished?** I suggest yes,
>    since it is their own record and certification checks its own rules.
>
> "All three as suggested" is enough.

> BVR: `withdrawn` stays.  `abandon` is the same.
> `completed` may be marked by both the system and the
> learner.  And a learner may mark `completed` with
> items unfinished.  UI, must offer to mark items
> finished on userჲ™s behalf in bulk though.

> CLAUDE: Recorded in `api.md` (5.7, AuditEvent actions), `data-model.md`
> (Enrolment) and `HANDOVER.md`. **C-02 is closed.**
> - States: `enrolled`, `completed`, `certified`, `withdrawn`, `removed`.
> - `completed` is set by the system or the learner, unfinished items allowed.
> - The UI offers to mark unfinished items done in bulk.
> - I kept your `abandoned-courses` name for the list of `withdrawn` ones
>   _(assumed)_.
>
> One consequence for later: if certificate rules are based on progress, bulk
> marking would let anyone meet them. The rules (C-01) should then rest on
> something the learner cannot set, such as scores.

> BVR: If `withdraw` exists, then Iჲ™d suggest `GET
> /users/me/withdrawals` instead of `abandoned-courses`.

> CLAUDE: Agreed. It matches the state name, so there is one word for one
> thing. Changed in `api.md` 5.7. This replaces the `abandoned-courses` name
> above.

> BVR: Done Decided.

#### C-03. Staff cannot list non-public Runs, or Courses with no current Run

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
  - Part 2 of this file, Paths (`GET /orgs/{id}/courses` follows
    `GET /courses`);
  - data-model.md, Role table, lines 184 to 186;
  - scenario 04a, lines 38 to 41;
  - scenario 12, lines 31 to 32.
- **Suggestion:** Add a staff listing, for example `POST /runs/search` with a
  `status` filter, that returns only Runs where the caller holds `run.write`,
  `run.approve` or `run.takedown`. Let `GET /orgs/{id}/courses` include
  Courses with no current Run for holders of `course.update`.

> BVR: Agreed.

> CLAUDE: Closed. The Run half was already in `api.md` (`GET /runs`). The
> Course half was missing, so I added it: `GET /orgs/{id}/courses` now shows
> Courses with no current Run to holders of `course.update`.

> BVR:

#### C-04. No way to find a User's id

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

> BVR (Decision): Agreed. Go ahead.

> CLAUDE: Nothing to change: `api.md` already has it as `POST /users/search`
> (5.1). One difference from the suggestion: it returns `{id, name}`, not
> `{id}` only, so staff can check they found the right person.
>
> All of "Decided (10)" is already in `api.md`, apart from what I added for
> C-03 today. The findings still needing you are under "Open (20)".

> BVR: All 35 items in api.md are decided.

> CLAUDE: Yes. Section 7 has 35 points, all decided. Two things are not
> covered by that:
> - The related points listed under "Still open" at the top of `api.md`.
> - This audit's **20 open findings** (C-05 onward). They came from a separate
>   pass and are not section 7 points.
>
> I had the counts wrong above: it is 20 open and 10 decided, not 19 and 11.
> C-02 was already in the decided table. Both headings are now fixed.
>
> Next in line is C-05: the author cannot read why a Run was rejected. Shall I
> take the open ones one at a time like this, should-have first?

> BVR:

#### C-05. The author cannot read why a Run was rejected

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

> BVR: Send a notice, with a link to forum (type=notes)
> where the notice becomes a new thread, and the
> responses that follow become `reply`’s.

> CLAUDE: Recorded, and **C-05 is closed**. On rejection:
> 1. Each author gets a Notice with the reason.
> 2. A Job creates one forum note from the rejecting moderator to the authors.
> 3. The Notice links to it, and their answers are replies.
>
> I assumed the Notice also carries the reason, so a forum outage cannot hide
> it. The forum needs a new call, `POST /internal/notes`. It is in
> `api-internal.md`, but `docs/forum/` is session-B's and does not have it yet.
> Shall I tell session-B?
>
> Next is C-06: a Run's language and certificate rules are not shown before
> enrolment. The certificate part is lower priority. I suggest showing the
> language on the Run page now. Agree?

> BVR: Instead of step 2,3.  The notice is appended
> with a preseeded link, such that clicking on the link
> creates a new thread, and the author is redirected to
> the new thread, where the reply may be written.  No
> reply would just assume that the notice was accepted
> as is, and the audit trail would still be complete.

> CLAUDE: Better, and simpler. Rewritten in `api.md` section 3. The Job and
> `POST /internal/notes` are gone, so Core never calls the forum for this.
> My assumptions:
> - The thread is the author's own note, seeded with the reason, to the
>   moderator and the other authors.
> - A second click opens the same thread.
>
> The forum still needs that prefilled link, and `docs/forum/` is session-B's.
> Shall I tell session-B? And the C-06 question stands (show the Run's
> language now?).

> BVR: No.  This is getting messier.  Let’s follow as
>    per the earlier note here:
> 1. Each author gets a Notice with the reason.
> 2. A Job creates one forum note from the rejecting moderator to the authors.
> 3. The Notice links to it, and their answers are replies.

> CLAUDE: Done. `api.md` section 3 now has exactly your three steps, and
> `POST /internal/notes` is back in `api-internal.md`. The preseeded link is
> dropped.
>
> Still open: may I tell session-B to add the call to `docs/forum/`? And C-06:
> show the Run's language on the Run page?

> BVR:

#### C-06. A Run's language and certificate rules are not shown before enrolment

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

> BVR: Every entity should have some extra metadata as
> json, for such minor issues.  And to provide autonomy
> to the developer until the design takes a few
> iterations and matures.  Use a `meta` col jsonb type
> with appropriate indexing.

> CLAUDE: Recorded in `data-model.md`: every entity gets `meta` jsonb with a
> GIN index. The Run's language goes there as `meta.language`, and `api.md`
> shows that one key to everyone _(assumed)_. The rest of `meta` stays with
> staff. The language half of C-06 is closed; certificate rules stay lower
> priority.
>
> Next is C-07: if `ends_at` is extended after a Run has `closed`, it stays
> closed, though scenario 04a says an extension is allowed. I suggest that a
> date change recomputes the status from the dates, for `scheduled`,
> `enrolling`, `running` and `closed` Runs. Agree?

> BVR:

#### C-07. A date change after a system move has no way back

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

> BVR: Yes.  Also `PATCH` on dates must record the date
> change history for all date/time fields.

> CLAUDE: Recorded in `api.md` 5.4, and **C-07 is closed**.
> - A date change sets the status the new dates imply, forward or back.
> - Every date or time change keeps old value, new value, who and when, in
>   `meta.date_history` on the Run, written by the server _(assumed)_. This
>   includes the item schedule _(assumed)_.

> BVR:

#### C-08. Failed side-effect Jobs: no retry, no list, some not returned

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

> BVR: A failed job is like a transaction rollback with
> an audit trail and notice.  The notice contains
> instructions saying try again.  That’s the retry on
> the user’s part.  Also, an author may always create a
> note for such use cases.  Book keeping at platform
> level is just to log the audit trail and a "failure
> trace."  Makes sense?

> CLAUDE: Yes, for anything a person started and can start again, such as a
> build or an upload. No retry call and no Job list are needed. It does not
> work where "try again" is not possible:
> - **Security:** `run.purge`, or `run.rebuild_public` after access was
>   narrowed. Content may stay public, and a second suspend gets `409`.
> - **Legal:** `user.erasure`. The User has no account left to retry from.
> - **No one to tell:** system Jobs, such as `notice.fanout`.
> - **No call to repeat:** `repo.create`.
>
> For these four cases only, I suggest the worker retries by itself and alerts
> the operators if it still fails. The rest is as you say: roll back, audit,
> failure trace, and a Notice saying try again. Agree? I will record both
> together.

> BVR: All cases are for an org-admin/ platform-admin
> to resolve manually.  Under current capabilities.  We
> have methods to notify them.  E.g. Note from platform
> to admins?

> CLAUDE: Recorded in `api.md` section 3, and **C-08 is closed**. I used a
> Notice, not a note: the platform is not a User who can author or answer one.
> The admin may open a note from it.
> - It goes to the Org's admins, or platform admins when there is no Org
>   _(assumed)_.
> - "Current capabilities" do not cover every case. The API has no call to
>   redo a purge or an erasure, so those need someone with server access. I
>   noted a runbook as pending in `HANDOVER.md`.

> BVR:  Right.  But, this would be a rare occasion.  So
> an SOP for this shall be useful, at server level.

> CLAUDE: Written: `docs/sop-failed-jobs.md`. The operator fixes the cause,
> then sets the Job back to `queued`; the existing sweeper re-sends it. It is
> untested, since the workers are not built.

> BVR:

#### C-09. Notices have no stated producer and no fan-out Job; email has no path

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

> BVR: I guess fanout has already been adressed.
> Please check.  If not already done, agreed with your
> suggestions.

> CLAUDE: Checked: it is done. `api.md` section 3 lists the producers and has
> the `notice.fanout` Job. Nothing to change. Two parts are still not designed:
> the `noreply` email path, and breach Notices, which wait on the incident
> workflow.

> BVR:

#### C-10. A suspended User cannot use any privacy right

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

> BVR: Audit across docs, if this has already been
> taken care of.

> CLAUDE: It is taken care of in Core: `api.md` section 2 and point 32 let a
> suspended or erasure-pending User make their privacy calls. I added one line
> saying so to scenario 08. The generated `api.json` will be checked when `src/`
> is regenerated.
>
> One gap remains in the forum: a suspended User cannot file a **grievance**,
> not even about the suspension (`docs/forum/scenarios/F4-grievance.md`). I
> suggest the forum lets them file and follow their own grievances. Agree? It
> is session-B's doc.

> BVR:  Agree.  Message session-B, about the decision,
> and request to update docs.

> CLAUDE: Sent to session-B; delivered to its inbox, not yet read. I recorded
> the decision in `api.md` section 2 and `api-internal.md`, since Core must
> also answer the forum's permission call for a suspended User.
>
> I sent only this decision. `POST /internal/notes` (C-05) and the erasure
> cancel change (C-11) also touch `docs/forum/`. Shall I send those too?

> BVR: Yes.

> CLAUDE: Sent both to session-B; delivered to its inbox, not yet read.

> BVR:

#### C-11. Erasure cannot be cancelled in the grace period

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

> BVR: Negative.  Instead, let the UI take a double
> "consent" on erasure.  Erasure is irreversible,
> without platform-admin/ server level intervention.
> And audit trail must express the same.  SOP to be
> written for the same.

> CLAUDE: Recorded, reversing the earlier "erasure can be cancelled". C-11
> stays in the decided list.
> - The cancel call is removed. The UI takes consent twice.
> - The request carries `confirm_irreversible`, so the audit trail shows it
>   _(assumed)_.
> - SOP: `docs/sop-erasure-cancel.md`, for a `platform_admin` with server
>   access, within the grace period.
>
> The grace period's length is still not decided, and the SOP depends on it.
> `docs/forum/scenarios/F6-erasure.md` needs the same change (session-B's).

> BVR: Create a platform setting with a sensible
> default, and a platform admin can set it as
> necessary.

> CLAUDE: Added `erasure_grace_period`, default `P7D` (7 days, like the
> on-boarding window). A platform admin can change it; a change applies to
> later requests _(assumed)_.

> BVR:

#### C-12. Consent notices have no language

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

> BVR: 

#### C-13. The privacy officer cannot read AuditEvents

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

#### C-14. Audit search cannot filter by client IP or request id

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
  - Part 2 of this file, Types and formats (search filters are closed);
  - scenario 09, lines 23 and 26 to 27.
- **Suggestion:** Add `client_ip` (equality, or a CIDR range) and
  `request_id` (equality) to the audit search filters and to the `GET`
  subset.

#### C-15. No reachable channel for grievances, corrections and rights requests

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

#### C-16. No accessibility report call; WCAG warnings reach no Org reader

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

#### C-17. Forge access ignores Course- and Org-scope grants and time-bound grants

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

#### C-18. A takedown has no forge effect, and `fork_of` can copy a taken-down Run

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

#### C-19. Bots have no non-interactive credential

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

#### C-20. `is_minor` is never recomputed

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

### Minor

#### C-21. Some default roles have no default granter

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

#### C-22. Draft Runs, Courses and Orgs cannot be ended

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

#### C-23. Revision and `PATCH` rules by Run status are not stated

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

#### C-24. No rule for a required consent whose notice has changed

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

#### C-25. Partial Users who never on-board are never cleaned up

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

#### C-26. Refreshing `User.email` from the token is not stated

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

#### C-27. `repo_ssh_url` and `fork_of` are not readable where needed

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

#### C-28. Forge access changes write no AuditEvent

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

#### C-29. No list of open uploads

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

#### C-30. Bundle validation failures have no problem type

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

#### C-31. No list of valid permission strings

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

### Lower priority: certificate issuance

#### C-01. Certificates cannot be issued as specified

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

### Checks with no finding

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

### Coverage by actor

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

### Recorded items relied on, not reported again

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

  All are in Part 2.

### Text conflicts met on the way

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

### Not checked

- Forgejo behaviour: untested, as api.md itself says (line 1147).
- Legal texts: not checked against the primary sources. This note relies on
  the docs' own summaries in future-swayam.md and the scenarios.
- api.json was read for the schemas cited. The generator and validators in
  `docs/notes/tools/` were not run.
- Not read for this audit: competitor-frappe.md, competitor-survey.md,
  edge-providers.md and edge-provider-yotta.md. data-model-v1.md and
  api-outline.md were skimmed only, as superseded.

## Part 2. api.json: assumptions and doc defects

Notes on `src/API/api.json`, the OpenAPI 3.2 description of the API.
`docs/api.md` is the authority for the API and `docs/data-model.md` for
entity fields. Choices that neither doc settles are marked _(assumed)_.
The file covers all of section 5. How to rebuild and check it is in
[api-json-build.md](../../docs/notes/api-json-build.md). This note holds the findings: the
choices made and the validation results.

### Open points for review

- The error rules per operation: which 401, 403 and 409 problem types each call lists.
- The anonymous `security` lists, and the `x-permission` text for `GET /jobs/{id}`, which api.md gives only as "See below".
- The example values filled into the section 3 objects (`tools/apigen/objects.json`).
- Invented example details: `meta.locale`, and an `externalValue` placeholder for the upload-part body.
- The placeholders listed under Scope, and `info.version` `1.0.0-draft`.

### Points not yet confirmed

api.md section 7 points 16, 17, 18, 20, 21 and 22 are proposed, not
confirmed. The file keeps them and marks each place that rests on one with
"(assumed)" and the point number.

- Point 16, catalogue: the Catalogue tag, `listOrgs`, `listCourses`, `searchCourses` and `listOrgCourses`.
- Point 17, a Job on a `200`: `info.description` (Jobs), the Run `job` member, RunWithJob, `updateRun`, `suspendRun` and `restoreRun`. The Job on the `201` of Run creation is confirmed and is not marked.
- Point 18, reads by permission: the flow 3 table in `readItem`, `readItemFile`, `recordProgress`, `getCertificate`, and the ProblemType text of `enrolment-required`.
- Point 20, minors: `enrolInRun` and `createRoleGrants` (`403 minor-enrolment-blocked`).
- Point 21, learner grants and reactivation: `createRoleGrants` (Enrolment with `source` `admin`), `enrolInRun` (the `200` reactivation) and the EnrolmentSource text.
- Point 22, permission gaps: `restoreRun` (`platform_admin`), `getJob` (the `qb.write` rule), `createRole` and `getRoleGrant`.

`x-permission` copies the api.md Permission column as is, so these marks are
in the descriptions, not in `x-permission`.

### Scope

- The internal `GET /internal/gated-auth` endpoint is left out of the public file. It is called only by the content host. _(assumed)_
- Forum, quizzes and webhooks are left out, as api.md section 6 puts them out of scope. _(assumed)_
- The server URL, the problem base `https://commons.example/problems/`, the OIDC discovery URL, the contact and the licence are placeholders. _(assumed)_
- The licence placeholder names MIT because the repository is MIT. The API licence is not decided. _(assumed)_
- A contact placeholder is given so that linters stop warning. _(assumed)_

### Types and formats

- Every instant in a response matches a `+05:30` pattern. Input instants need an explicit offset, `Z` or `+hh:mm`. _(assumed)_
- Slugs are 3 to 64 characters. _(assumed)_ A new Course slug follows the api.md rule: `^[a-z][a-z0-9]*(-[a-z0-9]+)*$`, 3 to 40 characters, not reserved. The fixed reserved list and `reserved_slugs` are in the description, not the schema. _(assumed)_
- Role names and setting keys follow `^[a-z][a-z0-9_]*$`. _(assumed)_
- `source_commit` is a full 40 or 64 hex SHA. _(assumed)_
- `limit` defaults to 20. _(assumed)_ The schema maximum is the fixed ceiling of 100; the `page_size_max` setting and the `query.unbounded` rules are in the descriptions. A page for `query.unbounded` holds at most 10,000 rows. _(assumed)_
- Nullable scalars use type arrays, such as `["string", "null"]`. Nullable objects use `anyOf` with `{"type": "null"}`. _(assumed)_
- Enums are closed in the schemas. Clients are told to treat unknown values as other, per the versioning rule. _(assumed)_
- Response objects allow extra members, for additive change. Request bodies are open too, except search filters, which are closed because unknown fields get 422. _(assumed)_
- `capacity` has a minimum of 0. _(assumed)_
- `ScheduleEntryInput` needs both `starts_at` and `ends_at`. _(assumed)_
- `QuestionInfo` needs `id`, `tags` and `difficulty`. _(assumed)_
- `note` is required in every kind of revision create. _(assumed)_
- `note` may be null or absent in a question bank version create, giving a null `note`. _(assumed)_
- Job `warnings` are open objects, as their shape is not fixed. _(assumed)_
- Setting values are typed per known key: `item_id_format`, `email_pattern`, `onboarding_window`, `upload_max_bytes`, `upload_part_size`, `upload_expiry`, `page_size_max` (1 to 100), `reserved_slugs` (an array of slugs), `anonymous_result_cap`, `signed_in_result_cap`, `unbounded_max_age` (integer seconds), `consent_notices` and `repo_ssh_url_base`. _(assumed)_
- `ReadInfo.reason` holds a full problem type URI, not the bare slug. _(assumed)_
- `public_base` is always present in a Run and null when the public copy holds nothing. _(assumed)_
- `RoleGrant.scope_id` in a search filter takes a UUID or a short form, like the `GET` parameter. _(assumed)_

### Objects

- `id`, `created_at` and `updated_at` are added where api.md examples trim them, per section 3. _(assumed)_
- Job and Progress have `updated_at`, by the data model rule for mutable tables. _(assumed)_
- A Revision has no `id`; it is addressed by `rev_no`. _(assumed)_
- `User.legal_name`, `date_of_birth` and `is_minor` are null before on-boarding, as the data model now says.
- `User.grants` holds full RoleGrant objects. _(assumed)_
- `AuditEvent.client_ip` and `request_id` may be null for system events. _(assumed)_
- `apaar_abc_id` is allowed in an identity correction, as a locked field. _(assumed)_
- `ScopeInput.id` may be null or absent for platform scope. _(assumed)_
- A RunList holds full Run objects. _(assumed)_
- `Run.repo_ssh_url` is shown only to callers with `run.write`, so it is optional in Run and RunSummary. _(assumed)_
- `RoleGrant.updated_at` is added, by the rule that mutable objects carry it: `valid_to` changes. _(assumed)_
- `Revision.source_repo` and `source_commit` are set for `bundle` revisions too, since the upload is committed first. They are null only when no source is recorded. _(assumed)_
- Job `result` is null for `repo.create` and `repo.sync_access`. _(assumed)_
- `Enrolment.progress_summary` is required (decision 23).
- The Course search Run filters match a Course when one of its Runs meets all of them together. _(assumed)_

### Paths

- `GET /enrolments/{id}/progress` is paged like the rest, as api.md now decides.
- `GET /orgs/{id}/courses` follows the `GET /courses` rules, limited to the Org. _(assumed)_
- `GET /courses/{course}/question-banks` is sorted by name. _(assumed)_
- `GET /role-grants` returns only grants the caller may read. _(assumed)_
- `files?path=` on a public item answers as for a gated item; clients should prefer `public_base`. _(assumed)_
- `/healthz` returns 200 with no body, or 500. _(assumed)_
- `Location` holds an absolute path that includes `/api/v1`. _(assumed)_
- `Retry-After` is in seconds on 202 and 429. _(assumed)_
- `If-Match` is a required header on the PATCH and PUT calls that need it. _(assumed)_
- `X-Request-Id` as a request header has no pattern, since a bad value is replaced, not refused. _(assumed)_
- The `Accept` header parameter is documented, though OpenAPI ignores header parameters named `Accept`. _(assumed)_
- A body-less POST with a reused `Idempotency-Key` gets `422 idempotency-key-reuse` when the key was used for a different request. _(assumed)_
- `POST /uploads/{id}/complete` on an aborted or expired upload gets `409 upload-closed`. _(assumed)_
- Withdrawing an Enrolment that is not `enrolled` gets `409 invalid-transition`. _(assumed)_
- `GET /courses/{course}/runs/{rrr}` and `GET /runs/{run}/items/{item_id}/files` allow anonymous callers, as section 2 now says.
- The on-boarding gate exempts every `/users/me...` call, including `GET /users/me/enrolments`, plus `GET /jobs/{id}` and anonymous reads. `POST /runs/{run}/enrolments` needs on-boarding. _(assumed)_
- `GET /courses?org=&q=` and `GET /courses` are one operation, `listCourses`, with optional `org` and `q`. _(assumed)_
- `POST /users/{id}/suspend` and `/unsuspend` share the permission `user.suspend`, as the one table row gives. _(assumed)_
- Ending a grant that is already ended gets `409 invalid-transition`, as `end` is a state action in section 1. _(assumed)_
- `POST /courses/{course}/question-banks/{name}/versions` lists `upload-incomplete` and `upload-closed` as well as `upload-unusable`, as the upload rules in section 5 now say.
- The `run.write`, `revision.append` and similar permission text is copied as is into `x-permission`, backticks removed. For `GET /jobs/{id}` api.md says "See below"; the file spells out the rule. _(assumed)_
- An `erasure_pending` User gets `403 user-suspended` but may still call `GET /users/me` and poll their erasure Job. _(assumed)_
- `fork_of` on Run creation without `repo.read` on the origin Run gets `403 forbidden`. _(assumed)_
- After a late approval or a restore, a Run goes to the status its dates imply, as `run.status_move` would. _(assumed)_
- `302` responses have no body. Their `Location` is the content host start URL. _(assumed)_
- `PUT /uploads/{id}/parts/{n}` is marked `idempotent`. Search `POST`s are marked `safe`. _(assumed)_
- The part body is `application/octet-stream`, described as a string with `contentMediaType`. Its example is an `externalValue` placeholder URL. _(assumed)_

### Error responses

- Every operation lists 429 `rate-limited` and 500 `internal`, `/healthz` included. _(assumed)_
- Every operation but `/healthz` lists 401 `unauthenticated` (with `WWW-Authenticate`), 403 `user-suspended`, 410 `user-erased`, and 404 `not-found`. 403 also lists `onboarding-required` unless the call is exempt, and `forbidden` where a permission is checked on a visible resource. _(assumed)_
- A call with a body lists 400 `malformed-request`, 415 and 422 `validation`. A call with query parameters lists 422 `validation`. _(assumed)_
- A call that takes `Idempotency-Key` lists 400, 409 `idempotency-in-progress` and 422 `idempotency-key-reuse`. A call that takes `If-Match` lists 400, 412 and 428. _(assumed)_
- Each status has one shared response component; the per-operation `description` override lists the problem types that apply. 409 picks a component by its main type (InvalidTransition, UploadConflict, EnrolmentConflict, IdentityConflict, or Conflict). _(assumed)_
- `POST /users/me/erasure` and `POST /users/{id}/identity-correction` use the ReauthenticationRequired 401. The two item reads use the SignInRequired 401. _(assumed)_
- Every paged signed-in call also lists `reauthentication-required` under its 401, for a `query.unbounded` caller whose sign-in is older than `unbounded_max_age`. _(assumed)_

### Examples

- Response examples come from the api.md section 3 objects. The `ჲ¦` placeholders are filled with the fixed example ids, hashes from `h(prefix)` and IST times, and `id`, `created_at` and `updated_at` are added where the schemas need them. The result is frozen in `tools/apigen/objects.json`. _(assumed)_
- Host placeholders (`<cdn-host>`, `<content-host>`, `https://ჲ¦`) become `cdn.commons.example` and `content.commons.example`. The certificate `download` URL is on the content host. _(assumed)_
- In the User example, the platform `run_auditor` grant has `granted_by` null, which means a system grant.
- The `PATCH /users/me` example sets `meta.locale`. api.md names no `meta` key. _(assumed)_
- Request examples are the section 5 bodies, with ids filled in. Search examples follow section 1. _(assumed)_

### OpenAPI 3.2 choices

- The file uses `openapi: 3.2.0`, tag `summary` and `kind`, a server `name`, Example `dataValue`, and Reference `description` overrides on responses. _(assumed)_
- `components.mediaTypes` is not used, so the 3.1 copy for Spectral needs no inlining. _(assumed)_
- Anonymous reads use `security: [{}, {"oidc": []}, {"bearer": []}]`. `/healthz` uses `security: []`. _(assumed)_
- Shared object examples are in `components.examples` only when an operation refers to them. List examples are inline. _(assumed)_
- `$self`, `jsonSchemaDialect`, `webhooks`, the `QUERY` method, `itemSchema`, `querystring` parameters, tag `parent` and `additionalOperations` are not used. _(assumed)_
- `security` is placed after `servers` and before `tags`. _(assumed)_
- OAuth scopes are not used. The permission model is described in `info.description` and the security scheme descriptions. _(assumed)_

### Doc defects

Earlier defects are fixed in the docs. These are open and need a decision.
The file follows the reading given here.

1. The api.md section 7 intro says "Items 1 to 14 are decided ... Item 15 is open. Items 16 and later are proposed". Item 15 and several later items (19, 23 to 27) are marked _Decided_.
2. Point 17 says Run creation and the other calls "return `200` with the Run plus a `job` member". Run creation returns `201`. The file uses `201`.
3. The Revision example in api.md section 3 has `source_repo` `https://github.com/org/intro-signals`. Each Run's repository is on the platform forge (`<org_id>-<ccc>/<rrr>`), and its URL form (https or ssh) is not given. The file keeps the example.
4. A question bank version `note` may be null, but the create body `{upload_id, note}` does not say whether `note` is optional. The file makes it optional.
5. A `limit` above the maximum gets a problem that "carries the current maximum", but no member is named. The file adds none.
6. `unbounded_max_age` defaults to "3600 s", while other durations are ISO 8601 strings (`P7D`). The file types it as integer seconds.
7. The Run summary is defined as the Run without four members, so it would include `repo_ssh_url`. The file allows it there, optional.
8. The Course archive is "newest first" but no sort key is given (`starts_at` or `created_at`).
9. data-model.md says the Role grant payload is for "POST and QUERY", but the API uses `POST .../search`, not `QUERY`.
10. The data-model prose on jobs does not name `repo.create` and `repo.sync_access`, though its table has them.

One limit of the file remains: `limit=all`, for holders of `query.unbounded`, is
not in `api.json`, which types `limit` as an integer. The description says so.

The OAS 3.2.0 text names a 3.1 dialect id; 3.2.1 fixes it. This is a spec
defect, noted for the record.

### Tools and results

- Official OAS 3.2 schemas: `schema/2026-11-12` and `schema-base/2026-11-12`, checked with Python jsonschema 4.26.0 (Draft 2020-12) and referencing 0.37.0. Result: 0 errors. _(assumed)_
- Redocly CLI 2.88.0, `recommended` rules, with `no-invalid-media-type-examples` set to `allowAdditionalProperties: true` (`tools/redocly.yaml`). Result: valid, 0 warnings. Without that option Redocly reports about 210 false example warnings, because it closes the open objects and their `if`/`then` branches. _(assumed)_
- Spectral 6.17.1 does not support 3.2, so it lints a 3.1.1 copy made by `tools/to31.py` (`dataValue` to `value`, tag `summary` and `kind` and server `name` dropped). Result with `spectral:oas`: 0 problems. A planted bad example was caught, so the run is real. _(assumed)_

### Cross-check results

- `tools/crosscheck.py`: 76 section 5 call entries (the `GET /courses?org=&q=` row repeats `GET /courses`) map to the 75 operations, and every operation maps back to a row. 0 failures. _(assumed)_
- Every Permission column string (23) appears in an `x-permission`. The Headers column matches `x-idempotency`, `x-if-match` and the parameters on every row. _(assumed)_
- The 32 problem types of the section 1 table equal the ProblemType enum. Every slug used in api.md text and in the file's response descriptions is in the enum. _(assumed)_
- 75 operationIds, all unique and lowerCamelCase. 1449 `$ref`s, 0 unresolved. 0 components unreachable from the paths. _(assumed)_
- 919 examples (request, response, problem and parameter) validate against their schemas with format checks. The 19 schema-level `examples` also validate. _(assumed)_
- Counts: 61 paths, 75 operations, 152 schemas, 17 tags, 20 responses, 41 parameters, 7 headers, 16 examples, 2 security schemes. _(assumed)_

## Part 3. Implementation audit of the Go API (`../api`)

Added 2026-12-21. The file already held Parts 1 and 2 (the spec audit), so this
audit is appended as Part 3 and nothing above it was changed.

### Scope and method

- Target: `/home/bvraghav/src/tilp/api`, branch `develop`, HEAD `81bf883`.
  Compared with `docs/api.md`, `docs/api-internal.md`, `docs/api-outline.md`,
  `docs/data-model.md` and `src/API/api.json`.
- Three read-only passes: contract conformity, security and auth, data layer
  and tests. Findings come from reading code. Only `go build ./...`,
  `go vet ./...`, `gofmt -l .` and `go test ./...` were run.
- Not run: the DB-backed integration tests (`TEST_DATABASE_URL` was not set,
  so they skipped), `cmd/migrate`, and any request against a live server.
- The contract pass listed `api.json` paths by script and did not read the
  whole file. The security pass did not read `VisibleRun` and `ViewFor` in
  `internal/catalogue`. Read them before shipping any draft-run route.
- Build state: build, vet and gofmt are clean. `go test ./...` passes. Ten
  packages have no tests: `cmd/api`, `cmd/migrate`, `audit`, `authz`,
  `catalogue`, `config`, `db`, `enrolments`, `settings`, `users`.
- Counts: 4 high, 12 medium, 14 low. IDs A1 to A30. `S:` is `docs/api.md`.

### How to leave remarks

Write under `> BVR:` or `> BVR decision:` below a finding. I answer with
`> CLAUDE:`. Find open remarks with `grep -n '^> BVR' archive/docs/api-audit-log.md`.

### High

#### A1. Idempotency-Key is not implemented

S:307-318 says the header is honoured on every creating or action `POST`. The
Go code ignores it and stores no key. The `idempotency_key` table exists in
`20261211000400_ops.sql:124`. The problem kinds exist only as dead code
(`internal/web/problem.go:46-47`). The README admits the gap. Retrying an enrol
returns 409 `already-enrolled`, not the first 201.

#### A2. Privacy endpoints are not built

`consents`, `notices`, `notices/{id}/read` and `erasure` (S:1550-1554) are
missing. S:392-395 requires them to work for a suspended User. The README lists
them under "not built".

#### A3. A removed learner can re-enrol themselves

`internal/enrolments/enrolments.go:128-163` reactivates a row in `removed` as
well as `withdrawn`. There is no status filter and no guard in the schema.
Scenario: staff remove a learner, the learner `POST`s `/runs/{run}/enrolments`
and gets the seat back with `source='self'` and a new learner grant. Which
statuses may reactivate is a spec question. I did not check it against api.md.

#### A4. `migrate up` takes no lock

`cmd/migrate/main.go:36,100-112`. Two concurrent runs both read `applied` and
run the same block. Non-transactional blocks have already run when the version
row is written in a second transaction (`:151-158`). A crash between the two
leaves a migration applied and unrecorded, so the next `up` runs it again.

### Medium

#### A5. Dev tokens are reachable outside "production"

`internal/config/config.go:627-629` refuses `DEV_AUTH=1` only when `APP_ENV` is
exactly `production`. `APP_ENV` defaults to `development` (`:611`). With a
leftover flag, `Authorization: Bearer dev:<name>` is accepted (`token.go:271`)
and gives full impersonation. A typo such as `prod` fails open.

#### A6. A `certified` enrolment is treated as inactive

`enrolments.go:31` sets `activeStatuses` to enrolled and completed. S:1386 says
certified is also active. A certified row skips the already-enrolled check
(`:133`), takes the reactivation branch (`:159`), resets to enrolled and gets a
second learner grant. Capacity (`:141`) also ignores certified rows. Withdraw
returns 409 for certified (`:257`). Ties to the lower-priority certificate
issuance group.

#### A7. No CORS and no security headers

`internal/server/server.go:601-606` applies only RequestID, ClientIP, AccessLog
and Recover. The docs do not say who owns CORS, HSTS or `nosniff`. If the edge
does not add them, they are absent. Needs a decision, not a proven breach.

#### A8. No rate-limit fallback

S:331-334 says the API returns `429 rate-limited` with `Retry-After` if it has
to limit. The kind is missing from `problem.go` and no limiter exists. A client
that reaches the origin directly can send many requests. Each new `sub` writes
user, grant and audit rows (`middleware.go:406`), though a broker-signed token
is needed.

#### A9. Query depth limits are missing

S:214-245: no `anonymous_result_cap`, `signed_in_result_cap`, `truncated`,
`limit=all` or `query.unbounded`. Lists are bounded only by the 100-row page
limit.

#### A10. Re-authentication is unused

There is no `reauthentication-required` path. `auth_time` is read
(`token.go:93`) and never checked. It matters once erasure and identity
correction exist.

#### A11. `apaar_locks_at` is not enforced in `PATCH /users/me`

`internal/users/handlers.go:344` checks only the date of birth. S:1549 says
`apaar_abc_id` is editable until `apaar_locks_at`. A database trigger may cover
it. I did not read the migrations for that.

#### A12. `public_base` is narrower than the spec

`internal/catalogue/model.go:269-272` sets it only for open or preview Runs
with audience "all". S:1453 says the public copy always holds teaser items.

#### A13. The migrate tool has no checksums and no guards

An edited, applied migration is not detected. `down` undoes one migration with
no confirmation and walks versions in sorted order, so it can undo a commons
migration while an API one is still applied. `up` applies unapplied migrations
older than the latest applied one without saying so. `drop` and `seed` have no
environment guard, and `drop` uses `WITH (FORCE)` on whatever `DATABASE_URL`
points at (`main.go:68`).

#### A14. `migrate seed` overwrites a real setting

`db/seed/demo.sql:14-23` uses `ON CONFLICT DO UPDATE` on `platform_setting`, so
`consent_notices` is replaced with demo hashes. Running it against a shared
database changes a live setting.

#### A15. Unique violation on `enrolment(user_id, run_id)` is not mapped

`IsUniqueViolation` exists (`internal/db/db.go:421`) and is unused in
`enrolments.go:154-157`. The run row lock (`:100`) serialises enrolments per
run, so I found no race. A path that inserts without the lock would give a 500.

#### A16. Spec drift in `api.json` and the README

- `api.json` still lists `POST /users/me/erasure/cancel`. S:1617-1620 and
  S:2179-2181 say cancel was removed on 2026-12-17.
- `api.json` lacks `GET /users/me/display-name-suggestions` (S:1548),
  `POST /enrolments/{id}/complete`, `/users/me/certificates`,
  `/users/me/completed-courses`, `/users/me/withdrawals` and
  `GET /users/me/permissions`.
- The README claims sections 1, 5.3, 5.4 and flow 4 / 5.7 and reads fuller than
  it is. Section 5.3 has 7 reads and `GET /runs/{run}`, no writes. Section 5.7
  has 4 of 11 calls.

### Low

- **A17.** `If-Match: *` always passes (`internal/web/etag.go:28`). The spec
  does not mention it. Lost updates on `/users/me` skip the precondition. The
  row is locked, so impact is small.
- **A18.** The ETag is `id|updated_at.UnixNano` (`etag.go`). Two writes inside
  one microsecond could collide. Writes are serialised by `FOR UPDATE`.
- **A19.** `ClientIP` trusts the first entry of `CLIENT_IP_HEADER`
  (`middleware.go:70`). Safe only if the origin accepts Cloudflare alone, which
  nothing enforces (see infra audit X2). Audit `client_ip` can be forged
  otherwise.
- **A20.** A cached JWKS key keeps working for up to one hour, or for a whole
  broker outage (`token.go:196-199`).
- **A21.** No per-handler timeout. `WriteTimeout` is 60s (`cmd/api/main.go`),
  so slow queries hold pool connections.
- **A22.** The cursor secret is random per start when unset
  (`config.go:639-642`). Cursors break on restart and across instances. It
  warns and does not stop, even in production.
- **A23.** First sign-in stores `claims.Email` without checking
  `email_verified` (`middleware.go:403-410`). Onboarding checks it later
  (`users/handlers.go:102`).
- **A24.** `ReadBody` passes `nil` to `http.MaxBytesReader` (`json.go:347`), so
  the connection is not told to close. Routes that never read the body are not
  bounded.
- **A25.** A wrong method on a real path returns 404, not 405.
- **A26.** `GET /courses/{course}` counts a Course visible if it has a Run in
  any public status, closed and archived included (`catalogue/handlers.go:331`).
  The catalogue lists only current Runs (S:1752).
- **A27.** `PATCH /users/me` validates the body before the `If-Match` check, so
  a bad body with no header gives 422, not 428. It also accepts
  `guardian_email`, which S:1549 does not list.
- **A28.** `ListMine` runs two correlated subqueries per row and the schema has
  no index on `enrolment(user_id, created_at)`. `ListCourseRuns` calls
  `ViewFor` once per Run (`handlers.go:410`).
- **A29.** Time handling: `Enrol` uses Go `time.Now()` for the window
  (`enrolments.go:104`) and SQL `now()` for `enrolled_at`. `ist.Time` turns a
  zero time into `null`. Malformed settings fall back to defaults silently
  (`settings.go:127-130`).
- **A30.** `cacheFor` sends `Vary: Authorization` with `public, max-age=60`, so
  a CDN may not cache at all. The pending-core backfill rewrites every
  `app_user` row under an exclusive lock, and its `down` drops the column.

### Test coverage

- Only `auth`, `identity`, `ist`, `web` and `server` have tests. The four
  integration tests (`TestFlowOnboardEnrolWithdraw`, `TestPatchMe`,
  `TestUserStatusRules`, `TestTokensAndPublicReads`) skip without
  `TEST_DATABASE_URL`, so a plain `go test` runs none of them.
- No test for: capacity or double-enrol concurrency (high risk), reactivation
  or `removed` (would have caught A3), `GET /enrolments/{id}` ownership,
  `ListMine` pagination, catalogue lists, the migrate parser, or idempotency.
- RBAC is unexercised: no live route calls `authz`. The `access_check` SQL
  (`20261220000000_api_pending_core.sql:35-48`) is parameterised and sound.
  `unnest` pads unequal arrays with NULL. Go always builds equal lengths
  (`authz.go:489-496`).

### Missing against the spec

Not built, as the README says: roles and grants, staff actions on Run, uploads
and revisions, content reads and the gated-auth decision table, consents and
notice lists, user admin and lookup, settings, audit search, `user.login`,
`/internal/*`, certificates and progress. `GET /healthz` returns 503 on a
failed ping, which the spec does not say.

### Checked and clean

- Tokens: RS256 only, `iss`, `aud`, `exp`, `nbf` with 60s leeway. Failure
  reasons are logged and not sent.
- IDOR on `/enrolments/{id}` and withdraw: both go through `owned(...)`.
- SQL: every query read is parameterised. Dynamic fragments use constants and
  `$n`.
- Errors: RFC 9457 problems with `request_id`, `WWW-Authenticate` on 401. 500s
  carry no detail.
- Cursors are signed, bound to filter and caller, and compared with
  `hmac.Equal`. ETag and `If-Match` give 428 and 412 as specified.
- `public_base`, `repo_ssh_url` and staff-only members follow the spec for
  `GET /runs/{run}`.
- The pending-core migration does not clash with the core schema.

### Status and suggested order

Nothing decided yet. A suggested order:

1. Decisions needed: A3 (may a removed learner re-enrol), A5 (fail closed on
   `APP_ENV`), A7 (who owns CORS and headers), A6 (certified, lower priority).
2. Before any shared database: A4, A13, A14.
3. Next code pass: A1, A2, A9, A10, then tests for A3 and capacity.
4. Docs first, per the docs-before-src rule: A16 (`api.json`, README).

## Part 4. Re-audit of the API with pgdb and Core

Added 2026-12-21. A second pass over `../api` together with `../pgdb`, run
against a real schema. The migrations audit of `pgdb` is in
`archive/docs/migrations-audit-log.md` (M1 to M22).

### Scope and method

- Run on a throwaway cluster in the scratchpad, stopped afterwards. No shared
  database was touched and no tracked file in `api`, `pgdb` or `commons` changed.
- Ran: the API's `migrate up` (all 11 migrations: 10 Core and the pending-core
  one; `migrate status` showed all applied), then
  `TEST_DATABASE_URL=<throwaway> go test ./internal/server/`. The 4 integration
  tests, which skipped in Part 3, **all pass**, and `go test ./...` passes.
- Ran with psql on a clone of that database: the checks for A3, A6, A11, A15
  and A28, a capacity race, and a comparison of `access_check` with
  `search_has_permission`.
- Applied from pgdb: migration `20261221015000` and the text of
  `search_has_permission` only. Migrations `015100` and `015200` as a whole
  need pgvector, which this host lacks, so they are read, not run.
- IDs B1 to B11. Counts: 1 high, 4 medium, 6 low.

### Changes to Part 3 findings

- **A3 confirmed (medium).** No constraint stops it. A `removed` row took the
  API's reactivation `UPDATE` (`enrolments.go:166-171`) and became
  `source='self'`. Only the Go check at `:133` decides.
- **A6 revised.** `certified` is not in `enrolment_status_check`, which allows
  enrolled, completed, withdrawn and removed. `activeStatuses` matches the
  CHECK, so this is a docs mismatch (S:1386 names certified), not a runtime bug
  today. It becomes a bug only when Core adds the status. Medium for the spec.
- **A11 revised to low.** Core's trigger `app_user_25_apaar_lock`
  (`20261211000100_identity.sql:48-72`) sets `apaar_locks_at` and raises
  `identity-locked` (23514) after the lock. `internal/db/db.go:61-65` maps it to
  409. The missing pre-check only costs a worse error path.
- **A15 confirmed (low).** `enrolment_user_id_run_id_key` raised 23505. The
  `FOR UPDATE` select makes it reachable only in a race.
- **A28 low.** Indexes: `enrolment_run_id_idx`, `enrolment_pkey` and the unique
  `(user_id, run_id)`. Fine at this scale.
- **Capacity.** One seat, two concurrent sessions, one second between count and
  insert. With the run row locked, as `VisibleRun(..., true)` does
  (`catalogue/model.go:124-127`), 1 enrolment resulted. Without it, 2. The lock
  is correct and load-bearing. Any second enrolment write path (an admin
  action, a HEI import) must take it too.
- Tests (Part 3 "Test coverage"): the four integration tests pass. The gaps
  there (concurrency, `removed`, pagination) are still untested.

### High

#### B1. pgdb's flow and the API's flow build different schemas

`pgdb/src/migrations/tests/run.sh:25-26` builds only Core, pinned at
`COMMONS_REF=8ee6ee8`. It does not include `api/db/migrations`. A database made
that way has no `display_name`, `guardian_email` or `access_check`, so the API
cannot run on it. Both tools share the `schema_migrations` table
(`api/cmd/migrate/main.go:5-9`) and apply any unapplied version in order, so
mixed use works. Nothing documents which flow is authoritative. I did not run
`dbmate` itself.

### Medium

#### B2. `access_check` cannot yet replace `search_has_permission`

- **Status.** `access_check` does not check `app_user.status`.
  `search_has_permission` requires `active` (`search_access.sql:20`). Run: for
  an `erasure_pending` user, search returned false and `access_check` returned
  true. The API gates status in middleware (`auth/middleware.go:41`), the stored
  function does not. If search switches to it, an erasure-pending or suspended
  user can read content through the database layer. Moving the status check
  into `access_check` also settles M3.
- **Scope chain.** `access_check` takes a chain built by the caller
  (`internal/authz/authz.go:53`). `search_has_permission` derives run, course,
  org and platform from `run` in SQL (`search_access.sql:24-28`). A caller that
  leaves out the org misses org-scoped grants.
- **Same:** `valid_from <= now()` and `valid_to IS NULL OR now() < valid_to`.
- **Names.** No conflict: `access_check(uuid,text,text[],uuid[])` and
  `search_has_permission(uuid,text,uuid)` coexist.
- **Grant.** `access_check` is granted to `commons_app`
  (`20261220000000_api_pending_core.sql:50`). `search_has_permission` has no
  GRANT, so it is PUBLIC.

#### B3. Two stop-gaps with no shared tracking

The API's pending-core file says it is to be deleted once Core carries the same
change. pgdb's `search_access.sql:10` is a stop-gap too. When Core ships its
own `access_check`, the API file, pgdb and the pins all change together. Nothing
links them.

#### B4. The pending-core backfill may collide with Core

`display_name` is `NOT NULL` and every existing row is backfilled with
`'Curious Koel'`. If Core later adds the column another way, the two conflict.
Ties to A30.

#### B5. `commons_app` can read search data directly (confirms M2)

`commons_app` has SELECT, INSERT, UPDATE and DELETE on `search_item` through
Core's default privileges. pgdb's only REVOKE is UPDATE on `search_chunk`
(`015100:80`, not applied here). The functions are not `SECURITY DEFINER`, so
the API's own role can read chunk text and skip the filter.

### Low

- **B6.** Re-enrol inserts a new learner grant each time and `role_grant` has no
  unique index (A3 and the Part 3 note). Search does not care. Grants
  accumulate.
- **B7.** No search endpoint calls pgdb. `api.md:285-287` `POST .../search`
  endpoints are list filters. Nothing in `api/` references a `search_*`
  function. Content search is not wired.
- **B8.** The pgdb README and HANDOVER say `access_check()` is not built. The
  API repo already carries one. Say so in pgdb's docs.
- **B9.** The roles and permission strings used by the API (`learner`,
  `run_auditor`, `content.read_enrolled`, `content.read`) match Core's seed and
  pgdb.
- **B10.** Grant lifecycle lines up with search. Enrol writes a learner grant
  with scope `run` (`enrolments.go:171`). Login writes `run_auditor` at
  `platform` (`identity.go:123`). Withdraw sets
  `valid_to = greatest(now(), valid_from)` (`enrolments.go:264-270`). Run
  against `search_has_permission`: the learner got `content.read_enrolled`, the
  auditor got `content.read`, and after `valid_to` the permission was false.
- **B11.** pgvector is the only blocker for running pgdb's own checks here.

### Status and suggested order

Nothing decided yet. A suggested order:

1. Decide the owner of the schema flow (B1) together with the shared or own
   database question (M1).
2. Put the `app_user.status` check into `access_check` (B2), then plan the
   retirement of both stop-gaps together (B3, B4).
3. From Part 3, still open before any shared database: A3 (decision), A4, A13,
   A14, A5.
4. Docs: B8, plus the `api.json` and README drift in A16.
