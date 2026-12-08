# 03. A minor learner

## Actors

- Minor learner (User under 18)
- Parent or lawful guardian (also a User)
- Platform

## Preconditions

- The minor is in on-boarding and has entered a DOB under 18.

## Main flow

1. The platform detects that the user is a minor.
2. The platform pauses on-boarding. No processing beyond what is needed to
   get guardian consent.
3. The minor enters the guardian's email or phone.
4. The platform invites the guardian. The guardian logs in through OIDC and
   on-boards as a User.
5. The platform verifies the guardian is an adult (method to be decided).
6. The guardian reads the notice and gives verifiable consent for the minor.
   The ledger entry links guardian, minor and notice version.
7. The minor's User is activated with minor settings: no tracking-based
   ads, no behavioural profiling, forum visibility limited.
8. The minor can now enrol in Runs.

## Alternative and failure flows

- **Guardian does not respond.** The invite expires. The minor's partial
  data is deleted after a set time.
- **Guardian withdraws consent.** Enrolments are suspended. See
  [08](08-consent-withdrawal-erasure.md).
- **Minor turns 18.** The platform asks the now-adult learner to give
  consent in their own name. The guardian link ends.
- **School enrols minors in bulk.** The Org may act as the consent channel
  only if the law allows; to be confirmed.

## Data touched

- User (minor and guardian)
- Consent ledger (append, guardian-linked)
- Role grant (none for the guardian by default)
- Enrolment (blocked until consent)
- AuditEvent

## Compliance notes

- DPDP section 9: verifiable parental consent; no tracking, behavioural
  monitoring or targeted ads for children.
- DOB is locked after the hot window, so age cannot be changed to skip this.
- Forum rules for minors should be stricter.

## Open questions

- How do we verify the guardian is an adult? DigiLocker age token?
- Can the guardian see the minor's progress? Should they?
- What is the exact exemption for educational institutions under the DPDP
  Rules?
