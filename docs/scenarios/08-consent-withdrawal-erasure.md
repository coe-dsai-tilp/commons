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
   wants kept, records the law requires, and the archived identity record).
3. The learner confirms after re-login, giving consent twice. The platform
   says that erasure cannot be undone.
4. The platform sets `status` `erasure_pending` and suspends the User, who
   keeps the privacy calls (api.md section 2).
5. After a short grace period (setting `erasure_grace_period`, default 7 days), the platform erases or anonymises personal
   data: profile fields, `user.meta`, forum post authorship, progress. Grants
   are end-dated, not deleted.
6. The platform keeps AuditEvent rows for the retention period with
   `actor_user_id` as an opaque key, and sets `status` `erased`. The identity
   record that maps the key to the person stays in the archive (data model,
   `pii_archive`).
7. The platform confirms to the learner by email.

## Alternative and failure flows

- **Learner withdraws core consent.** Same as erasure.
- **Learner has an HEI link.** The platform warns that the HEI keeps its own
  copy.
- **Learner changes their mind in the grace period.** There is no self-service
  cancel. A `platform_admin` with server access may stop it
  ([SOP](../sop-erasure-cancel.md)).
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
- Personal data is kept in `pii_archive` after erasure (decided 2026-12-15).
  The consent notice must say so _(assumed)_. Legal advice is pending.

## Open questions

- Do certificates survive erasure as an anonymous "issued" record?
- How do we erase from logs pushed by Cloudflare?
