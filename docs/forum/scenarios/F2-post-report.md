# F2. A learner reports a post and a moderator decides

This extends [scenario 07](../../scenarios/07-moderation-and-grievance.md) to
the forum service. A `post_report` is a private thread about a post.

## Actors

- Reporter (a learner of the Run)
- Poster (the learner whose post is reported)
- Forum moderator (holds `report.handle` and `post.moderate`)

## Preconditions

- The poster's post is visible in a discussion of the Run.
- The reporter holds `post.read` on the Run.

## Main flow

1. The reporter clicks "Report this post" on a post or a reply, picks a reason
   (abuse, copyright, privacy, other) and may add a note.
2. The forum creates `RPT-2027-000001`, status `open`, pointing at the post.
   It checks that the post is in the same Run and that the reporter can see it.
3. The platform notifies the moderators of the Run.
4. A moderator opens the queue and takes the report (`in_progress`).
5. The moderator reads the post in context.
6. The moderator hides or removes the post, or keeps it, and may warn the
   poster.
7. The moderator resolves or dismisses the report with a resolution text.
8. The platform tells the poster what was done and why. The poster does not
   learn who reported.
9. The platform tells the reporter the outcome.

## Alternative and failure flows

- **The moderator is the poster.** Route the report to another moderator or an
  `org_admin` (scenario 07).
- **Unlawful content** (for example, sexual content involving a minor). Remove
  fast, keep evidence, report as the law requires.
- **The poster edits the post after the report.** The author may edit an open
  discussion.
- **Two learners report the same post.** Two threads exist.
- **The poster appeals.** A different moderator reviews. Not modelled yet
  (scenario 07).
- **The reporter withdraws.** Allowed while the report is open or in progress.
- **The post is already hidden.** Only its author and handlers see it, so
  others cannot report it.
- **The reported post is in another Run.** The forum refuses
  (`target-not-found`).

## Data touched

- `thread` (insert `post_report`, status changes, resolution)
- `thread` or `reply` (status of the reported post)
- `thread_event`, `outbox`, `forum_user`

## Compliance notes

- IT Rules 2021: removal timelines apply to some content. The deadlines are not
  set for this type _(legal to confirm)_.
- Keep moderation logs. They may be needed as evidence.

## Open questions

- Is the poster told only what was done, or also why? (README, open question 5)
- Who warns the poster, and is a warning recorded?
