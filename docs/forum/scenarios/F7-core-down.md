# F7. Core is down or slow

The forum depends on Core for grants, Run scope, display names, Notices and
erasure calls (api.md, section 3). This scenario asks what still works.

## Actors

- Learner, Grievance Officer, moderator
- The forum worker

## Preconditions

- The forum and its database are up. Core is down or answers with errors.
- The forum does not cache grants across requests _(assumed, data-model.md)_.

## Main flow

1. A learner opens the Run's discussions. The forum cannot ask Core what the
   learner may do.
2. The learner tries to start a discussion. The forum also needs the Run's
   Course and Org from Core.
3. A different learner files a grievance. This needs only the caller's identity
   and no grant.
4. The Grievance Officer opens the queue. The forum needs the Officer's grants.
5. The outbox grows. The worker cannot send Notices.
6. Core returns. The worker sends the backlog.

## Alternative and failure flows

- **A new User has no display name yet.** The forum cannot look it up.
- **A role was revoked in Core a minute ago.** The next request fetches fresh
  grants, so access ends then _(assumed)_.
- **The forum is down and Core is up.** Core's erasure call fails and is
  retried. Links from the platform UI fail.
- **The deadline clock.** `ack_due_at` and `due_at` run on the forum's own
  clock, so they run through the outage _(assumed)_.
- **Slow, not down.** Every forum request waits on one Core call.

## Data touched

- `outbox` (pending rows), `forum_user`
- no thread rows change while the caller cannot be checked

## Compliance notes

- A grievance clock cannot stop because a dependency is down. Whether the
  Officer can work during an outage matters for the 24-hour and 15-day rules
  _(legal to confirm)_.

## Open questions

- Which actions may run without Core: read own threads, file a grievance?
