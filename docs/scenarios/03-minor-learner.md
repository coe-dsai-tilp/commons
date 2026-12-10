# 03. A minor learner (future)

**Deferred.** The guardian model is a SWAYAM compliance milestone and is
listed in [future.md](../future.md). This scenario keeps the intended flow so
the data model does not block it. Today the platform records `is_minor`
(derived from DOB) and nothing more.

## Actors

- Minor learner (User under 18)
- Parent or lawful guardian (also a User)
- Platform

## Preconditions

- The minor is in on-boarding and has entered a DOB under 18.

## Main flow

1. The platform detects `is_minor`.
2. The platform pauses on-boarding. No processing beyond what is needed to
   get guardian consent.
3. The minor enters the guardian's email.
4. The platform invites the guardian. The guardian logs in through OIDC and
   on-boards as a User.
5. The platform verifies the guardian is an adult (method to be decided).
6. The guardian reads the notice and gives verifiable consent. The ledger
   entry has `given_by` set to the guardian, with the notice permalink and
   `notice_sha256`.
7. The minor's User is activated with minor settings: no tracking-based
   ads, no behavioural profiling, forum visibility limited.
8. The minor receives the default `run_auditor` grant. Once the guardian
   model exists, the minor can enrol in Runs. Until then (decision 14), a
   minor finishes on-boarding with `run_auditor` only, and enrolment is
   refused with `403 minor-enrolment-blocked`, by self-enrolment or by a
   moderator's `learner` grant (api.md, flow 4).

## Alternative and failure flows

- **Guardian does not respond.** The invite expires. The minor's partial
  data is deleted after a set time.
- **Guardian withdraws consent.** Enrolments are suspended. See
  [08](08-consent-withdrawal-erasure.md).
- **Minor turns 18.** `is_minor` changes. The platform asks the now-adult
  learner for consent in their own name. The guardian link ends.
- **School enrols minors in bulk.** The Org may act as the consent channel
  only if the law allows; to be confirmed.

## Data touched

- User (minor and guardian)
- Consent ledger (append, with `given_by`)
- Role grant (`run_auditor`; none extra for the guardian)
- Enrolment (blocked until consent)
- AuditEvent

## Compliance notes

- DPDP section 9: verifiable parental consent; no tracking, behavioural
  monitoring or targeted ads for children. Unverified here.
- DOB is locked after the hot window, so age cannot be changed to skip this.
- Forum rules for minors should be stricter.

## Open questions

- How do we verify the guardian is an adult?
- Can the guardian see the minor's progress? Should they?
- What is the exact exemption for educational institutions under the DPDP
  Rules?
