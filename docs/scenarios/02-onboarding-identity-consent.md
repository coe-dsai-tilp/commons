# 02. On-boarding with legal identity and consent

## Actors

- New user (becomes a User)
- OIDC identity provider
- Platform

## Preconditions

- The user has an account with a supported OIDC provider.
- The current privacy notice version is published.

## Main flow

1. The user clicks "Sign up" and logs in through OIDC.
2. The platform creates a User linked to the OIDC subject. The User is
   in the "hot" on-boarding window.
3. The platform shows the privacy notice. The user picks a language.
4. The user gives consent for core processing. The platform appends a
   Consent ledger entry with the notice version and time.
5. The user enters legal name and date of birth.
6. The platform computes age. If under 18, go to [03](03-minor-learner.md).
7. The user may add an APAAR/ABC ID. This is optional.
8. The user may opt in to extra uses (for example, marketing). Each is a
   separate ledger entry.
9. The user confirms. The platform shows the legal name and DOB once more
   and warns that they will lock.
10. The hot window closes (on confirm, or after a fixed time). Legal name and
    DOB are now locked.

## Alternative and failure flows

- **User enters a UIDAI (Aadhaar) number in any field.** The platform rejects
  it and does not store it.
- **User leaves mid-way.** The User stays in the hot window. A partial
  User with no consent is deleted after a set time.
- **Typo found after lock.** The user files a correction request. An admin
  checks evidence and changes the field. An AuditEvent records old and new
  values.
- **Two OIDC logins for one human.** Out of scope here; needs an account
  merge process.

## Data touched

- User (create, update, lock)
- Consent ledger (append)
- AuditEvent (append: "user.created", "user.identity_locked")

## Compliance notes

- DPDP: notice before consent; consent is specific and can be withdrawn.
- Never store a UIDAI number.
- The ledger is append-only. Withdrawal is a new entry, not an edit.
- The form must meet WCAG 2.1 AA, including error messages.

## Open questions

- How long is the hot window? Until confirm, or a fixed number of days?
- Which OIDC providers do we accept?
- Do we check the APAAR ID format at entry, or only at HEI verification?
- Who may approve a correction after lock?
