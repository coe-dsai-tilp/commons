# F4. A learner files a grievance

A `grievance` is a private complaint to the Grievance Officer. The deadlines
are the IT Rules 2021 figures: acknowledge in 24 hours, dispose in 15 days
_(assumed; legal to confirm)_. The Grievance Officer role is new
(`grievance_officer`, permission `grievance.handle`). It was decided for Core on
2026-12-15 as a scoped role, at Org or platform. Any signed-in User may file
(`grievance.create`, not a granted permission).

## Actors

- Complainant (any signed-in User)
- Grievance Officer (holds `grievance.handle` at the scope the grievance is against: that Org, or the platform)
- A staff member who gives facts (an invited participant)

## Preconditions

- The complainant is signed in.
- At least one User holds `grievance.handle`.

## Main flow

1. The complainant opens "Complain to the Grievance Officer" from the footer or
   the account menu.
2. The complainant writes a title and a description, may name a Run or an item,
   and may attach a file. The form says that only the Grievance Officer sees
   it, and when to expect an answer.
3. The forum creates `GRV-2027-000001`, status `open`. It sets the
   acknowledgement deadline (now plus 24 hours) and the disposal deadline (now
   plus 15 days).
4. The platform notifies the Grievance Officer, and gives the complainant a
   receipt with the reference.
5. The Officer opens the queue (overdue and near-due first) and takes the
   grievance within 24 hours (`in_progress`). The forum sets `acknowledged_at`.
6. The Officer asks a question in a public reply. The Officer keeps working
   notes as internal replies, which the complainant never sees.
7. The Officer invites a staff member as a participant to give facts.
8. The complainant answers, and attaches another file.
9. The Officer resolves the grievance with a resolution text before the due
   date.
10. The complainant sees the resolution and gets a Notice.

## Alternative and failure flows

- **The Officer misses a deadline.** The grievance shows as overdue in the
  queue. Nothing else happens _(assumed)_.
- **The complainant withdraws.** Allowed while open or in progress.
- **The complainant is unhappy with the resolution.** Only a handler can
  reopen. The appeal route is not modelled.
- **An infraction is recorded against a User.** A forum moderator or platform
  admin holds `infraction.record`. The User gets a Notice and may appeal. The
  appeal is a grievance, handled by someone other than the recorder. The forum
  has no infraction record yet _(open)_.
- **The complaint is about the Officer, or about a moderator who is also
  invited.** There is no recusal rule.
- **The complainant is suspended** (for example, complaining about the
  suspension). They may still file a grievance, and read and reply on their own
  grievances _(decided 2026-12-17)_. Every other forum call returns
  `user-suspended`.
- **No Run is named.** The grievance is against an Org or the platform. The form
  asks for the Org, and no Org means the platform _(assumed; the thread must
  store an Org id without a Run)_. An Org's officer gets complaints against that
  Org. A complaint against the platform, or the officer's own Org, goes to a
  platform-scope officer.
- **The complainant is a minor.** Whether a guardian is needed is open
  (README, open question 6).
- **The complainant is not a User** (for example, a person named in a post).
  The form needs sign-in.

## Data touched

- `thread` (insert `grievance`, status, deadlines, resolution), `reply`
  (public and internal), `attachment`
- `thread_event`, `outbox`, `forum_user`

## Compliance notes

- IT Rules 2021: the Grievance Officer's name and contact must be published,
  an acknowledgement is due in 24 hours, and disposal in 15 days _(legal to
  confirm all three)_.
- A grievance holds personal data. A handler's read is not audited today
  (api.md, section 4).
- Retention is not set, so nothing is deleted.

## Open questions

- ~~One Officer for the platform, or one per Org?~~ Decided 2026-12-15: scoped, Org or platform.
- What counts as acknowledging: a status change, or any reply?
