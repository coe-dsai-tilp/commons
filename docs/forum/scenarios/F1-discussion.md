# F1. Learners discuss in a Run

A `discussion` thread is visible to the members of one Run. This scenario is
the everyday case. Items marked _(assumed)_ are my assumptions.

## Actors

- Learner A and Learner B (both enrolled in the Run)
- Forum moderator (scope Run, Course or Org)

## Preconditions

- The Run is open. Both learners hold `post.create` and `post.read` on it.
- The moderator holds `post.moderate` and `report.handle` for the Run.
- Core and the forum are both up.

## Main flow

1. Learner A opens "Discussion" on the Run page. The forum lists the Run's
   discussions, newest activity first.
2. Learner A clicks "New discussion". The button shows only if
   `GET /me/capabilities` allows it.
3. Learner A writes a title and a body and submits. The forum asks Core what
   A may do and where the Run sits, and creates thread `DIS-2027-000001`,
   status `open`.
4. Learner B opens the thread and replies.
5. The platform tells A that B replied _(assumed: a Notice of kind `forum`)_.
6. Learner A fixes a typo in the opening post. The thread shows "edited".
7. The moderator locks the thread when the topic is done. Nobody can reply
   after that. Everybody in the Run can still read it.

## Alternative and failure flows

- **A post breaks the rules.** The moderator sets the post `hidden` or
  `removed`. The author still sees it, marked "Removed by a moderator". Others
  do not. See F2.
- **A reply breaks the rules.** The moderator hides or removes the reply only.
- **Learner's enrolment ends.** The grant is end-dated, so the learner no
  longer reads the Run's discussions. The learner still sees their own posts.
- **The Run is taken down or ends.** The forum is not told by Core
  _(assumed: nothing happens)_.
- **A minor posts.** The minor posts under a display name, like anyone.
- **A learner wants to delete their own post.** There is no such action.
- **Core is down.** See F7.

## Data touched

- `thread` (insert, update of body and status), `reply` (insert, status)
- `thread_event` (create, status), `outbox` (`thread.created`, `thread.reply`)
- `forum_user` (display name)

## Compliance notes

- The forum shows `display_name`, never the legal name.
- Posts are personal data of the author. See F6 for erasure.

## Open questions

- Does a Run's forum close when the Run ends?
- May a learner delete their own post?
