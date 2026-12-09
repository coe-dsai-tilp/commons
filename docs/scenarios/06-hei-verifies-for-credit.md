# 06. HEI verifies a student for credit (SWAYAM-style, future)

**Deferred.** An HEI is an Org that verifies people, but HEI verification
through DigiLocker, APAAR and NAD is future (see [future.md](../future.md)).
For now, verification is the OIDC email pattern. The HEI as a tenant is also
future.

## Actors

- Student (User with a `learner` grant)
- HEI (Org) and its verifier (future role `hei_verifier`, scope Org)
- DigiLocker, APAAR/ABC, NAD (external)
- Platform

## Preconditions

- The HEI is an Org on the platform and has signed an agreement.
- The Run is marked credit-bearing in its certificate rules or `meta`.
- The student has a locked legal name and DOB.

## Main flow

1. The student links to the HEI and enters their roll number. A User may link
   to several Orgs.
2. The platform creates a `user_org_verification` row, status `pending`.
3. The HEI verifier checks it against HEI records and may add `notes_json`.
4. The verifier approves. Status becomes `verified`.
5. Optional: the student adds an APAAR/ABC ID. The HEI or DigiLocker confirms
   it matches.
6. The student completes the Run and any final exam (who runs it is open).
7. The platform issues the Certificate and marks it credit-eligible.
8. The HEI accepts the credit and posts it to the student's ABC account.

## Alternative and failure flows

- **Name mismatch with HEI records.** The verifier rejects with a reason. The
  student files a correction (see [02](02-onboarding-identity-consent.md)).
- **Student leaves the HEI.** The HEI ends the link (`revoked`). Past
  certificates stay.
- **APAAR ID does not match.** The platform stores nothing new.
- **HEI does not respond in time.** The request expires and the student is
  told.

## Data touched

- User, Org, `user_org_verification` (create, update)
- Role grant (`hei_verifier`, future)
- Run, Enrolment, Certificate
- Consent ledger (consent to share results with the HEI and ABC)
- AuditEvent

## Compliance notes

- The platform never stores a UIDAI number.
- Sharing results with an HEI or ABC needs its own consent entry.
- UGC credit rules are the HEI's job, but our records must support them.

## Open questions

- Do we integrate with DigiLocker directly, or only through HEIs?
- Who runs a proctored exam: us, the HEI or a partner?
- What format does ABC need for credit posting?
