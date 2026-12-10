# 02. On-boarding with legal identity and consent

## Actors

- New user (becomes a User)
- OIDC identity provider
- Platform

## Preconditions

- The user has an account with a supported OIDC provider.
- The current privacy notice is published in a git forge. Its commit-SHA
  permalink and SHA-256 are known.

## Main flow

1. The user clicks "Sign up" and logs in through OIDC.
2. The platform creates a User linked to the OIDC subject. `legal_name` is the
   name the OIDC provider returns. `email` comes from OIDC. The User is in the
   "hot" on-boarding window (`onboarding_ends_at`).
3. The platform checks the OIDC email against the platform-wide
   `email_pattern` setting. This is the verification for now.
4. The platform shows the privacy notice. The user picks a language.
5. The user gives consent for core processing. The platform appends a
   Consent ledger entry with `notice_version` (the permalink),
   `notice_sha256` and the time (IST).
6. The user enters date of birth.
7. The platform computes `is_minor`. If under 18, see
   [03](03-minor-learner.md) (future).
8. The user may add an APAAR/ABC ID. This is optional.
9. The user may opt in to extra uses (for example, marketing). Each is a
   separate ledger entry.
10. The platform creates the default grant `run_auditor` (platform scope).
11. The user confirms. The platform shows the legal name and DOB once more
    and warns that they will lock.
12. The hot window closes. `legal_name` and `date_of_birth` are locked, and a
    database guard enforces it.

## Alternative and failure flows

- **Email does not match the pattern.** The User is created, but is not
  verified. What that blocks is a policy to set.
- **User enters a UIDAI (Aadhaar) number in any field.** The platform rejects
  it and does not store it.
- **User leaves mid-way.** The User stays in the hot window. A partial User
  with no consent is deleted after a set time.
- **Typo found after lock.** The user files a correction request. A
  `platform_admin` with `user.correct_identity` checks evidence and changes
  the field. An AuditEvent records old and new values and a reason.
- **Two OIDC logins for one human.** Out of scope; needs an account merge
  process.
- **Stronger identity checks** (DigiLocker, APAAR, NAD, through an HEI):
  future. See [future.md](../future.md).

## Data touched

- User (create, update, lock; `meta` for unforeseen fields)
- Role grant (create `run_auditor`)
- platform_setting (read `email_pattern`)
- Consent ledger (append)
- AuditEvent (append: `user.create`, `role.grant`, `user.onboard`,
  `consent.grant`, `user.identity_lock`)

## Compliance notes

- DPDP: notice before consent; consent is specific and can be withdrawn.
- Never store a UIDAI number.
- The ledger is append-only. Withdrawal is a new entry, not an edit.
- `user.meta` is personal data for consent and erasure. No secrets in it.
- The form must meet WCAG 2.1 AA, including error messages.

## Open questions

- How long is the hot window? Until confirm, or a fixed number of days?
- Which OIDC providers do we accept?
- What does an unverified email block?
