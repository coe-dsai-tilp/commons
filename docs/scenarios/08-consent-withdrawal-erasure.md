# 08. Learner withdraws consent or requests erasure

## Actors

- Learner
- Platform
- `privacy_officer` (for edge cases)

## Preconditions

- The learner has a User with consents in the ledger.
- The learner may hold Enrolments and Certificates.

## Main flow: withdraw one consent

1. The learner opens "Privacy settings" and sees each consent and its date
   (IST).
2. The learner withdraws one (for example, marketing).
3. The platform appends a withdrawal entry to the Consent ledger, with the
   notice permalink and `notice_sha256`.
4. The platform stops that processing and tells any processor that uses it.

## Main flow: erasure

1. The learner clicks "Delete my account".
2. The platform explains what goes and what stays (certificates the learner
   wants kept, records the law requires).
3. The learner confirms after re-login.
4. The platform sets `status` `erasure_pending` and suspends the User.
5. After a short grace period, the platform erases or anonymises personal
   data: profile fields, `user.meta`, forum post authorship, progress. Grants
   are end-dated, not deleted.
6. The platform keeps AuditEvent rows for the retention period with
   `actor_user_id` as an opaque key, and sets `status` `erased`.
7. The platform confirms to the learner by email.

## Alternative and failure flows

- **Learner withdraws core consent.** Same as erasure.
- **Learner has an HEI link.** The platform warns that the HEI keeps its own
  copy.
- **Learner changes their mind in the grace period.** Restore the User.
- **Backups.** Erased data ages out of backups on the normal cycle.

## Data touched

- User (suspend, anonymise, including `meta`)
- Role grant (end-date)
- Consent ledger (append only; never deleted)
- Enrolment, Progress, Certificate (keeps `serial`, `signature`, `status`)
- AuditEvent (append, no personal data in `detail`)

## Compliance notes

- DPDP: withdrawal as easy as giving consent; erasure on request unless
  retention is legally required.
- CERT-In log retention (180 days) may override erasure for logs.
- The opaque-key rule is accepted provisionally. Legal review is still wise.

## Open questions

- How long is the grace period?
- Do certificates survive erasure as an anonymous "issued" record?
- How do we erase from logs pushed by Cloudflare?
