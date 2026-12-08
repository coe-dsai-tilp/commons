# 07. Moderator handles a forum report and a grievance

## Actors

- Reporter (a learner)
- Poster (the learner whose post is reported)
- Moderator (User with role "moderator", scope Run or Course)
- Grievance Officer (named user, published on the site)

## Preconditions

- The Run has a forum.
- Moderators are assigned for the Run.
- The Grievance Officer's name and contact are published.

## Main flow: forum report

1. The reporter flags a post and picks a reason (abuse, spam, unlawful,
   other).
2. The platform logs the report and notifies the moderator.
3. The moderator reviews the post and context.
4. The moderator hides the post, keeps it, or warns the poster.
5. The platform tells the poster what was done and why.
6. The reporter is told the outcome.

## Main flow: grievance

1. A user files a grievance (about content, a moderation decision, or their
   data).
2. The platform acknowledges within 24 hours and gives a ticket number.
3. The Grievance Officer reviews and decides.
4. The platform tells the user the decision within 15 days.

## Alternative and failure flows

- **Unlawful content (for example, sexual content involving a minor).**
  Remove fast (within the legal deadline), keep evidence, report as the law
  requires.
- **Poster appeals.** A different moderator reviews.
- **Moderator is the subject of the report.** Route to another moderator or
  admin.
- **Deadline about to be missed.** Escalate to admin.

## Data touched

- User, Role grant (moderator)
- Forum post (an Item-linked record; not yet in the data model)
- AuditEvent (append: "post.reported", "post.hidden", "grievance.closed")

## Compliance notes

- IT Rules 2021: Grievance Officer, 24-hour acknowledgement, 15-day
  resolution, faster removal for some content.
- DPDP grievances about personal data follow the same route.
- Keep moderation logs; they may be needed as evidence.

## Open questions

- Add Forum thread, Post and Report to the data model?
- Who is the Grievance Officer: a staff member or a contract role?
- Do we use automated filters? If so, how do we explain decisions?
