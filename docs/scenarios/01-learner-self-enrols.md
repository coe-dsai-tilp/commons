# 01. Learner self-enrols in an open course

## Actors

- Learner (a User with no role grants yet)
- Platform (API server behind Cloudflare)

## Preconditions

- The learner has finished on-boarding (see [02](02-onboarding-identity-consent.md)).
- A Course has a published Run with enrolment open.
- The Run is open to all. No Org restriction.

## Main flow

1. The learner browses the catalogue and opens the Course page.
2. The page shows the Run dates, effort, language and certificate rules.
3. The learner clicks "Enrol".
4. The platform checks the Run is open and has seats.
5. The platform shows a short notice: what data the Run uses (progress,
   quiz scores, forum posts) and who sees it (course staff).
6. The learner accepts. The platform appends a Consent ledger entry.
7. The platform creates an Enrolment (User, Run, status "active").
8. The learner lands on the first Module of the Run.

## Alternative and failure flows

- **Not logged in.** The platform sends the learner to OIDC login, then back
  to step 3.
- **On-boarding not done.** The platform sends the learner to on-boarding
  first.
- **Run full or closed.** The platform offers the next Run, or a waitlist.
- **Already enrolled.** The platform opens the Run. No new Enrolment.
- **Learner is a minor.** The platform stops until guardian consent exists
  (see [03](03-minor-learner.md)).
- **Learner declines the notice.** No Enrolment. Nothing is stored beyond
  the decline in the Consent ledger.

## Data touched

- User (read)
- Course, Run (read)
- Consent ledger (append)
- Enrolment (create)
- AuditEvent (append: "enrolment.created")

## Compliance notes

- DPDP: notice before collection, in plain language. Offer it in English and
  at least one Indian language (Eighth Schedule languages on request).
- Collect only what the Run needs.
- The enrol page must meet WCAG 2.1 AA.

## Open questions

- Do we need a per-Run consent, or does a platform-level consent cover it?
- Is there a seat limit for open Runs at all?
- Can a learner enrol after the Run has started? Up to when?
