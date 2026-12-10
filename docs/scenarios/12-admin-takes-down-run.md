# 12. An admin takes a Run down (kill-switch)

## Actors

- Org admin (`org_admin`, holds `run.takedown` in the Org), or platform admin
  (`platform_admin`, holds it everywhere)
- Learners and `run_auditor`s of the Run
- Worker and CDN

## Preconditions

- The Run exists in the admin's scope (its Org, or the platform).
- The admin has a reason, for example a licence dispute, a legal notice, or a
  serious content error.

## Main flow

1. The admin opens the Run and chooses to take it down. A reason is required.
2. The platform checks the permission `run.takedown` for this Run. A grant
   at the Run's Org, or at platform level, passes.
3. The Run's `status` becomes `suspended`. It is no longer current, and drops
   from the catalogue and the Course page.
4. New attempts, forum posts and content-host requests are blocked.
5. If a public copy exists, a worker deletes
   `public/runs/<run_id>/<rev_no>/` and purges the CDN cache.
6. Learners are told by email, minimally, that the Run is paused.
7. An AuditEvent `run.suspend` records the admin, the reason and the time (IST).

## Alternative and failure flows

- **Reinstated.** An admin with `run.restore` sets the status back. The worker
  republishes the public copy if the access mode needs one. Audited.
- **Author or course moderator tries.** Refused. They do not hold
  `run.takedown`.
- **An admin in another Org tries.** Refused. Their grant's scope does not
  contain this Run.
- **CDN purge is slow or fails.** The deletion at the origin still holds, and
  cached copies expire. The AuditEvent `run.purge` records the purge result. Purge latency
  targets are future.
- **Certificates.** Existing certificates stay valid. Revoking one is a
  separate action.

## Data touched

- Role grant (read, for the check)
- Run (`status` update)
- AuditEvent (append: `run.suspend`, `run.purge`, `run.restore`)
- Enrolment (read, to notify learners)

## Compliance notes

- The reason is stored, and may be personal data of a complainant. Keep it
  only in the AuditEvent `detail`, with no unneeded personal data.
- Records stay for the log retention period (CERT-In, 180 days in India).

## Open questions

- None at present. See [data-model.md](../data-model.md) and
  [future.md](../future.md).
