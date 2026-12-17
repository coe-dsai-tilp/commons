# F6. A User is erased

This is the forum's part of [scenario 08](../../scenarios/08-consent-withdrawal-erasure.md).
Core owns the erasure. It calls the forum when the grace period ends.

## Actors

- The erased User (a learner, or a staff member)
- Core (the `user.erasure` Job)
- The forum worker

## Preconditions

- The User has threads, replies and files in the forum.
- Core has set the User `erasure_pending` and suspended them.

## Main flow

1. During the grace period every forum call by the User returns
   `user-suspended`. Whether the grievance exception for suspended Users
   (decided 2026-12-17) also covers an erasure-pending User is open.
2. The grace period ends. Core calls `POST /internal/erasures` with the User id
   on the forum, using a service token.
3. The forum renames the User to "Deleted user" and records `erased_at`.
4. The User's discussions and replies stay and show that name _(assumed)_.
5. The User's reports and grievances stay until their retention ends. No
   retention is set, so they stay _(assumed)_.
6. Core marks the User `erased`.

## Alternative and failure flows

- **The erasure is stopped in the grace period.** There is no self-service
  cancel _(decided 2026-12-17)_. Only a `platform_admin` with server access can
  stop it, within `erasure_grace_period` (default `P7D`), as in
  [sop-erasure-cancel.md](../../sop-erasure-cancel.md). The forum has not been
  called yet.
- **The forum is down.** Core must retry. The `202` only says "accepted".
- **The User has an open grievance.** The thread stays open with no one to
  answer.
- **The erased User was a handler or assignee.** The thread stays assigned to
  "Deleted user".
- **The User wrote free text with personal data** (a phone number in a post).
  The text stays.
- **The User uploaded files** (an ID scan in a grievance). The files stay.
- **The User is the subject of staff notes.** The notes keep the User id.
- **Core sends a Notice to the erased User.** Core refuses (`user-erased`).

## Data touched

- `forum_user` (display name, `erased_at`)
- `thread`, `reply`, `attachment`, `thread_event` (kept)
- `outbox` (pending messages for the User)

## Compliance notes

- DPDP: erase on request unless retention is legally required. Whether a
  grievance record is required to be kept is for legal advice.
- The opaque-key rule of scenario 08 is accepted provisionally.

## Open questions

- Must the body of a grievance be redacted at erasure? (README, open question 2)
