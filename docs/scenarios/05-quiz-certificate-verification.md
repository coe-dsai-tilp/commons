# 05. Learner takes a quiz, gets a certificate, and a third party verifies it

## Actors

- Learner
- Platform
- Third party (for example, an employer)

## Preconditions

- The learner has an active Enrolment in a Run.
- The Run has graded quizzes and certificate rules.

## Main flow

1. The learner opens a quiz Item. The platform creates an Attempt.
2. The platform records the start time from a synced server clock.
3. The learner submits. The platform grades and stores the score.
4. Progress updates for the Module and the Run.
5. When the learner meets the certificate rules, the platform issues a
   Certificate. It holds the legal name, Run, grade, date and a unique ID.
6. The learner downloads the certificate (PDF) or shares a link.
7. The third party opens the verify page and enters the ID, or follows the
   link.
8. The platform shows: valid or not, legal name, course, Run, date. Nothing
   more.

## Alternative and failure flows

- **Time limit passes.** The platform auto-submits the Attempt.
- **Network drops mid-quiz.** Answers saved so far are kept. The learner can
  resume within the time limit.
- **Too many attempts.** The platform blocks new Attempts.
- **Certificate revoked** (for example, for misconduct). The verify page says
  "revoked" and the date.
- **Learner's account is erased.** The verify page still says whether the ID
  was issued, if the learner chose to keep it. See [08](08-consent-withdrawal-erasure.md).

## Data touched

- Enrolment (read)
- Item, Attempt/Progress (create, update)
- Certificate (create, read)
- User (read legal name)
- AuditEvent (append: "attempt.submitted", "certificate.issued")

## Compliance notes

- The verify page shows the minimum. The learner chose to share the ID.
- Clock sync matters for deadlines and disputes.
- Quiz UI must meet WCAG 2.1 AA, including timers (allow extra time).
- Later: push the certificate to DigiLocker or ABC.

## Open questions

- Do we sign certificates (for example, a signed PDF or a verifiable
  credential)?
- Is proctoring in scope? It raises large privacy issues.
- Should the verify page be rate-limited to stop scraping?
