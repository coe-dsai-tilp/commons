# 01. Learner self-enrols in an open course

## Actors

- Learner (a User holding the default `run_auditor` grant)
- Platform (API server behind Cloudflare)

## Preconditions

- The learner has finished on-boarding (see [02](02-onboarding-identity-consent.md)).
- A Course has a Run whose enrolment window is open. Its status may be
  `scheduled`, `enrolling` or `running`: the window decides, not the status
  (api.md, section 7 item 11).
- The Run is not restricted to an Org.

## Main flow

1. The learner browses the catalogue and opens the Course page. It lists the
   Course's current Runs (status `scheduled`, `enrolling` or `running`) and
   the teasers. Anyone can see this, signed in or not.
2. The learner can read what the Run's access mode allows, as a `run_auditor`
   (see [11](11-anonymous-reads-open-run.md)).
3. The page shows Run dates (IST), language and certificate rules.
4. The learner clicks "Enrol".
5. The platform checks the enrolment window is open (whatever the status
   among `scheduled`, `enrolling` and `running`), that the learner is not a
   minor, and that there is capacity.
6. The platform shows a short notice: what data the Run uses (progress,
   forum posts) and who sees it (course staff). The notice is a
   commit-SHA permalink with its SHA-256.
7. The learner accepts. The platform appends a Consent ledger entry.
8. The platform creates an Enrolment (User, Run, `joined_rev`, status
   "enrolled") and a `learner` Role grant scoped to the Run.
9. The learner lands on the items of the Run whose `starts_at` has passed.

## Alternative and failure flows

- **Not logged in.** The platform sends the learner to OIDC login, then back
  to step 4.
- **On-boarding not done.** The platform sends the learner to on-boarding
  first.
- **Run full or enrolment closed.** The platform offers another current Run
  of the Course.
- **Already enrolled.** The platform opens the Run. No new Enrolment.
- **Learner is a minor.** Refused with `403 minor-enrolment-blocked` until
  the guardian model exists (decision 14, see [03](03-minor-learner.md)).
- **Learner withdrew or was removed earlier.** The same Enrolment is
  reactivated. No new row.
- **Learner declines the notice.** No Enrolment. Only the decline is in the
  Consent ledger.

## Data touched

- User (read)
- Course, Run (read: `status`, `access_mode`, `current_rev`)
- Consent ledger (append)
- Enrolment (create)
- Role grant (create `learner`, scope Run)
- AuditEvent (append: `enrolment.create`, `role.grant`)

## Compliance notes

- DPDP: notice before collection, in plain language. Offer it in English and
  at least one Indian language.
- Collect only what the Run needs.
- The enrol page must meet WCAG 2.1 AA.
- All times are `timestamptz` in IST, shown with the +05:30 offset.

## Open questions

- Does a platform-level consent cover every Run, or is there a per-Run
  consent?
- Can a learner enrol after the Run has started? Yes, while the enrolment
  window is open (api.md, section 7 item 11). Up to `enrol_closes_at`.
