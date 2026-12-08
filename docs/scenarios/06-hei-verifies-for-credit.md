# 06. HEI verifies a student for credit (SWAYAM-style)

## Actors

- Student (User, learner)
- HEI (Org) and its verifier (User with role "verifier", scope Org)
- DigiLocker, APAAR/ABC, NAD (external)
- Platform

## Preconditions

- The HEI is an Org on the platform and has signed an agreement.
- The Run is marked credit-bearing, with a credit value.
- The student has a locked legal name and DOB.

## Main flow

1. The student links to the HEI and enters their roll number.
2. The platform creates a User-Org link in state "pending".
3. The HEI verifier sees the request and checks it against HEI records.
4. The verifier approves. The link becomes "verified".
5. Optional: the student adds an APAAR/ABC ID. The HEI or DigiLocker
   confirms it matches the student.
6. The student completes the Run and passes a proctored final exam.
7. The platform issues the Certificate and marks it credit-eligible.
8. The HEI accepts the credit and posts it to the student's ABC account.

## Alternative and failure flows

- **Name mismatch with HEI records.** The verifier rejects with a reason.
  The student may file a correction (see [02](02-onboarding-identity-consent.md)).
- **Student leaves the HEI.** The HEI ends the link. Past certificates stay.
- **APAAR ID does not match.** The platform stores nothing new and asks the
  student to check with the HEI.
- **HEI does not respond in time.** The request expires and the student is
  told.

## Data touched

- User, Org, user_org_verification (create, update)
- Role grant (verifier, scope Org)
- Run, Enrolment, Attempt, Certificate
- Consent ledger (consent to share results with the HEI and ABC)
- AuditEvent

## Compliance notes

- The platform never stores a UIDAI number. ID checks go through HEIs,
  DigiLocker or APAAR.
- Sharing results with an HEI or ABC needs its own consent entry.
- UGC credit rules (for example, the share of credits from online courses)
  are the HEI's job, but our records must support them.

## Open questions

- Do we integrate with DigiLocker directly, or only through HEIs?
- Who runs the proctored exam: us, the HEI or a partner?
- What format does ABC need for credit posting?
