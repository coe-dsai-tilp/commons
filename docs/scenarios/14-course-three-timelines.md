# 14. An Org floats one Course over three timelines

An Org floats Course C as three Runs, T1, T2 and T3, over different periods
(for example three years, or three semesters). Each Run is operative, which
keeps it auditable. The Course is only an identity.

## Actors

- Author A, author B (Users)
- Org admin (grants roles)
- Course moderator
- Learners and visitors

## Preconditions

- The Org exists. Course C exists, with its `code` (3 hex), slug, title and
  summary.
- The Org admin has granted `author` to A and B at Course scope on C, so they
  can create Runs of C (`run.create`). Each then holds Run-scope grants on the
  Runs they create.

## Main flow

1. **T1.** Author A creates Run T1 (Run `code`, for example `0b2`). T1 is
   built from repo G1 at commit V1. A has the `author` and `course_moderator`
   grants on T1 by default, so A takes it live. Item ids look like
   `a3f-0b2-7c`.
2. **T2.** Author B creates Run T2, from repo G2, which is a fork of G1. The
   fork is a forge action. The platform does not manage it. B holds grants on
   T2, and is not an author of T1.
3. **T3.** Author A creates Run T3 from G1 at commit V2. A has the same Course
   grant, and again gets grants on T3.
4. Each Run has its own revisions, schedule, question bank (QB) reference,
   enrolments, progress and certificates. `source_repo` and `source_commit` are
   recorded per revision.
5. **Course page.** The page lists the current Runs of C: those with status
   `scheduled`, `enrolling` or `running`. Several can be current at once. There
   is no pointer to maintain.
6. **Archive.** Runs of C that are `closed` or `archived` form the archive. It
   is a query on `course_id`, not a stored list.
7. **Hot-fix.** Mid-way through T3, A appends a revision (a patch). Learners are
   served the new `current_rev`. Old attempts keep their `rev_no`. The platform
   refuses the revision only if it drops an item id already used.
8. **Certificates.** A certificate for T1 carries the Course title as it was at
   issue time, plus the Run and the legal name. Renaming C later does not alter
   it.

## Alternative and failure flows

- **Author with a grant on T1 only tries to edit T2.** Refused. A write check
  passes only if a grant's scope contains the resource, and a Run-scope grant
  on T1 does not contain T2, C or another Org's Run. An author who holds the
  `author` grant at Course scope can write to every Run of C, so grant at Run
  scope to restrict. Creating T2 needs `run.create` at Course or Org scope.
- **Author in another Org tries to edit T1.** Refused. No grant contains it.
- **Two Runs share a commit.** Allowed. It is the moderator's call, and the
  platform does not interfere.
- **T2 is taken down.** Scenario 12. T1 and T3 are not affected.
- **Quizzes.** Future. Only the question bank is in scope.
- **Certificate verification by third parties.** Future (SWAYAM milestone).

## Data touched

- Course (read), Run (create, three times), `run.revisions` (append)
- Role grant (create, per Run)
- Enrolment, Certificate (per Run)
- AuditEvent (append: "run.created", "role.grant", "revision.append")

## Compliance notes

- Each Run's record stays complete: who authored, which commit, which
  revisions, and who learned from which content.
- Store content only in India.

## Open questions

- None at present. See [data-model.md](../data-model.md).
