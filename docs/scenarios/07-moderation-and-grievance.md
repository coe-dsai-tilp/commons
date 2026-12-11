# 07. Moderator handles a forum report

Grievances under the IT Rules are private threads in the same forum service
(see [future.md](../future.md)). This scenario covers the report on a post
only.

## Actors

- Reporter (a learner)
- Poster (the learner whose post is reported)
- Forum moderator (User with the `forum_moderator` role, scope Run, Course or
  Org)

## Preconditions

- The Run has a forum (`forum_post` rows scoped to the Run).
- A `forum_moderator` grant exists whose scope contains the Run.

## Main flow

1. The reporter flags a post and picks a reason (abuse, copyright, privacy,
   other). The platform creates a `report`, status `open`.
2. The platform notifies the moderators.
3. A moderator reviews the post and context.
4. The moderator sets the post `hidden` or `removed`, or keeps it `visible`,
   and may warn the poster. The report gets `handled_by`, `resolution` and
   status `actioned` or `dismissed`.
5. The platform tells the poster what was done and why.
6. The reporter is told the outcome.

## Alternative and failure flows

- **Unlawful content** (for example, sexual content involving a minor). Remove
  fast, keep evidence, report as the law requires.
- **Poster appeals.** A different moderator reviews. The appeal route is not
  modelled yet.
- **Moderator is the subject of the report.** Route to another moderator or an
  `org_admin`.
- **Grievance about content, a decision or personal data.** Handled outside
  this flow, as a private grievance thread in the forum service.

## Data touched

- User, Role grant (`forum_moderator`)
- `forum_post` (update `status`, `moderated_by`)
- `report` (create, update)
- AuditEvent of the forum service (append: `post.report`, `post.hide`,
  `report.close`). The forum is a separate service, so these names are not in
  this API's `action` enum (api.md, section 3); they follow its `noun.verb`
  style.

## Compliance notes

- IT Rules 2021: Grievance Officer and removal timelines apply. Deadlines are
  unverified here, and `report.due_at` is to confirm.
- Keep moderation logs. They may be needed as evidence.

## Open questions

- Is the Grievance Officer a staff member or a contract role?
- Do we use automated filters? If so, how do we explain decisions?
- Do forum posts of an erased user get anonymised (assumed) or deleted?
