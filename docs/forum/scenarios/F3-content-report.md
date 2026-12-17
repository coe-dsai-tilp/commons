# F3. A learner reports a content problem

This follows [scenario 10](../../scenarios/10-screen-reader-learner.md). A
`content_report` goes to the authors of the Run, not to the moderators.

## Actors

- Learner (uses a screen reader)
- Author of the Run (holds `run.write` for it)

## Preconditions

- The learner is enrolled and holds `content.read` on the Run.
- The Run has an author with `run.write` at Run, Course or Org scope.

## Main flow

1. On an item page the learner clicks "Report a problem". The platform UI opens
   `/report-problem?run=…&item=…` in the forum.
2. The learner describes the barrier (for example, a video with no captions)
   and may attach a screenshot.
3. The forum creates `CPR-2027-000001`, status `open`, with the item as the
   subject.
4. The platform notifies the authors of the Run.
5. An author opens the queue, assigns the report to themselves and sets it
   `in_progress`.
6. The author fixes the item in Core, which the forum does not see, and
   resolves the report with a note.
7. The platform tells the learner the outcome.

## Alternative and failure flows

- **The authors do nothing.** There is no deadline and no escalation
  _(assumed: none for this type)_. The learner may file a grievance (F4).
- **The item belongs to a Course with three timelines** (scenario 14). The
  report carries the Course id, so Course-level authors see it.
- **The learner is not signed in** (an anonymous visitor of an open Run). The
  visitor is sent to sign in first _(assumed)_.
- **The author disagrees** that it is a problem. The author dismisses it with a
  reason. The learner cannot reopen it.
- **The attachment fails the scan.** It is never served.

## Data touched

- `thread` (insert `content_report`), `attachment`, `reply`
- `thread_event`, `outbox`

## Compliance notes

- WCAG 2.1 AA is the aim (scenario 10). This is the channel for barrier
  reports, so a late answer is itself a barrier.

## Open questions

- Should a content report have a response time?
- Do the Run's authors get the queue in the forum, or a link from the author
  screens? (ui.md, review point 3)
