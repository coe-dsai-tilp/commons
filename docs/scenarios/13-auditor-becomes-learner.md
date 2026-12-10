# 13. A run_auditor becomes a learner

## Actors

- User, newly on-boarded
- Platform

## Preconditions

- The User has finished on-boarding (identity, consent). The on-boarding default
  grant is `run_auditor`, at platform scope.
- The enrolment window of the Run is open. The status may be `scheduled`,
  `enrolling` or `running`: the window decides, not the status (api.md,
  section 7 item 11).

## Main flow

1. As a `run_auditor`, the User reads teasers and any `open` or `preview` Run
   whose audience allows it. Read-only. No attempts, posts or certificates.
2. The User finds a Run and chooses to enrol.
3. The platform checks the enrolment rules: window, capacity, and an unmet
   duplicate (unique `user_id` and `run_id`).
4. An Enrolment is created, with `joined_rev` set to the current revision and
   `source` `self`.
5. A `learner` Role grant is created for this Run, as a stored grant. The
   `run_auditor` grant is kept.
6. The User can now see the full content, take attempts, post in the forum and
   earn a certificate, according to the Run's rules.
7. An AuditEvent records `enrolment.create` and `role.grant`.

## Alternative and failure flows

- **Window closed or capacity full.** Enrolment is refused. The User stays a
  `run_auditor` and can still read what the access mode allows.
- **User withdraws.** Enrolment `status` becomes `withdrawn`. The `learner`
  grant ends (`valid_to` is set, never deleted). The User falls back to
  `run_auditor` access.
- **Removed by a moderator or admin.** Same as withdrawal, with status
  `removed` and an AuditEvent with the reason.
- **Run is `closed` mode.** Only `learner`s read content. The User enrols or
  sees only the teasers.
- **Minor.** Needs a guardian. Future (SWAYAM milestone). Until then the
  enrolment is refused with `403 minor-enrolment-blocked` (decision 14).
- **Enrols again after withdrawal or removal.** The same Enrolment row is
  reactivated (`enrolment.reactivate`).
- **Identity check for credit.** HEI verification through DigiLocker, APAAR or
  NAD is future. Today the check is OIDC and the email pattern.

## Data touched

- User (read), Run (read)
- Enrolment (create, update status)
- Role grant (create `learner`, end on withdrawal)
- AuditEvent (append)

## Compliance notes

- Collect only what enrolment needs. Consent rows already exist from
  on-boarding.
- A withdrawn learner's attempts and progress are kept for the Run's records,
  unless the User requests erasure (scenario 08).

## Open questions

- None at present. See [data-model.md](../data-model.md).
