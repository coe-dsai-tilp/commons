# 08. Learner withdraws consent or requests erasure

## Actors

- Learner
- Platform
- Admin (for edge cases)

## Preconditions

- The learner has a User with consents in the ledger.
- The learner may hold Enrolments and Certificates.

## Main flow: withdraw one consent

1. The learner opens "Privacy settings" and sees each consent and its date.
2. The learner withdraws one (for example, marketing).
3. The platform appends a withdrawal entry to the Consent ledger.
4. The platform stops that processing and tells any processor that uses it.

## Main flow: erasure

1. The learner clicks "Delete my account".
2. The platform explains what goes and what stays (for example,
   certificates the learner wants kept, records the law requires).
3. The learner confirms after re-login.
4. The platform suspends the User at once.
5. After a short grace period, the platform deletes or anonymises personal
   data: profile, forum post authorship, progress.
6. The platform keeps the minimum needed by law, and the ledger entry
   showing erasure was done.
7. The platform confirms to the learner by email.

## Alternative and failure flows

- **Learner withdraws core consent.** Same as erasure, since the service
  cannot run without it.
- **Learner has a credit in progress with an HEI.** The platform warns that
  the HEI keeps its own copy.
- **Learner changes their mind in the grace period.** Restore the User.
- **Backups.** Erased data ages out of backups on the normal cycle; it is not
  restored.

## Data touched

- User (suspend, anonymise)
- Consent ledger (append only; never deleted)
- Enrolment, Attempt/Progress, Certificate
- AuditEvent (append, with no personal data)

## Compliance notes

- DPDP: withdrawal as easy as giving consent; erasure on request unless
  retention is legally required.
- The append-only ledger must not keep more personal data than needed to
  prove consent.
- CERT-In log retention (180 days) may override erasure for logs.

## Open questions

- How long is the grace period?
- Do certificates survive erasure as an anonymous "issued" record?
- How do we erase from logs pushed by Cloudflare?
