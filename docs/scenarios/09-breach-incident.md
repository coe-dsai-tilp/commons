# 09. Breach incident

## Actors

- On-call engineer
- Incident lead
- `privacy_officer` (Data Protection lead)
- CERT-In, Data Protection Board (external)
- Affected Users

## Preconditions

- Alert contacts for CERT-In are registered.
- Logs are kept in India (Cloudflare Logpush to S3 in ap-south-1, server
  logs). Clocks are synced and all times are IST.
- The incident runbook exists.
- A `log_auditor` or the `privacy_officer` can read AuditEvents.

## Main flow

1. An alert fires (WAF, unusual DB reads, a report from outside).
2. The on-call engineer confirms it is a real incident and opens a ticket.
3. The incident lead contains it: block IPs, rotate keys, isolate hosts. A
   `platform_admin` can suspend affected Users or Runs.
4. Within 6 hours of noticing: report to CERT-In (unverified deadline).
5. The team finds which data and Users are affected, using AuditEvents and
   logs.
6. Without delay: tell the Data Protection Board and affected Users, in
   plain words, what happened and what they should do.
7. Within 72 hours: send the Board a detailed report (unverified deadline).
8. Fix the cause. Write a post-incident review.

## Alternative and failure flows

- **False alarm.** Close the ticket with a note. No report.
- **Breach at a processor (Cloudflare, AWS).** The processor must tell us; we
  still report.
- **Minors affected.** Tell their guardians (future guardian model).
- **Public CDN copy involved.** Open-Run content holds no personal data, but
  purge the CDN if it was tampered with.
- **Logs missing or clocks out of sync.** The timeline is unclear.

## Data touched

- AuditEvent (read, append: `incident.open`, `incident.close`, reserved in
  the `action` enum until the Incident entity exists)
- User (read contact details for notices)
- Consent ledger (read)
- An Incident entity is not modelled yet.
- The incident record lives in a private ticket tracker, not in the forum
  service, which may itself be what was breached.

## Compliance notes

- CERT-In: 6-hour report, logs kept 180 days in India, synced clocks.
- DPDP Rules: notify the Board and each affected User; detailed report in 72
  hours.
- Keep evidence; do not wipe hosts before imaging.

## Open questions

- Who is the incident lead and the deputy?
- Do we need a full SOC, or is on-call enough at our size?
- How do we send notices at scale (email, SMS, in-app)?
