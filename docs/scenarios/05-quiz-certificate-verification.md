# 05. Reading, a certificate, and third-party verification

Quizzes are out of scope for now: only the question bank (QB) and its
samplers are in scope (see [future.md](../future.md)). Steps marked _(future)_
show the intended shape.

## Actors

- Learner
- Platform
- Third party (for example, an employer)

## Preconditions

- The learner has an active Enrolment and a `learner` grant on the Run.
- The Run has certificate rules (`run.certificate_rules`).

## Main flow

1. The learner opens items whose `starts_at` has passed. Progress is
   recorded per `item_id` (for example `a3f-0b2-7c`).
2. _(future)_ The learner opens a quiz item. The platform draws questions from
   the question bank with a sampler. The Attempt records `rev_no` and
   `generated` = `{seed, sampler_name, sampler_version}`.
3. _(future)_ The learner submits. The platform grades and stores the score.
4. Progress updates for the Run.
5. When the learner meets the certificate rules, the platform issues a
   Certificate: legal name from the locked User record, course title
   (snapshot), Run, date (IST) and a unique `serial`.
6. The learner downloads the PDF or shares the link.
7. _(future)_ The third party opens a verify page and enters the serial.
8. _(future)_ The page shows: valid or not, legal name, course, Run, date.
   Nothing more.

## Alternative and failure flows

- **Item removed in a later revision.** Not possible for a used item. The
  platform refuses a revision that drops a used `item_id`.
- **Time limit passes** _(future)_. Auto-submit.
- **Certificate revoked.** Status `revoked`. The verify page will say so
  _(future)_.
- **Learner's account is erased.** Public verification is future. See
  [08](08-consent-withdrawal-erasure.md).

## Data touched

- Enrolment (read)
- Progress (create, update), Attempt (future)
- Certificate (create)
- User (read legal name)
- AuditEvent (append: "certificate.issued")

## Compliance notes

- Public certificate verification is a SWAYAM compliance milestone and is
  future. Signing key custody is open.
- Clock sync matters for deadlines and disputes. All times are IST.
- Content must meet WCAG 2.1 AA.

## Open questions

- Do we sign certificates (a signed PDF or a verifiable credential)?
- Is proctoring in scope? It raises large privacy issues.
- Should the verify page be rate-limited to stop scraping?
