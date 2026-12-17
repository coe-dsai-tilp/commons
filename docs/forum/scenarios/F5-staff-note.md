# F5. Staff leave an internal note

A `staff_note` is an internal note about a record, seen by staff of one
audience. **This is my proposal. The user has not decided that it belongs in the
forum.** The scenario tests it.

## Actors

- The author (creates the note and defines its audience)
- A member of the audience (reads and replies while the note is open)
- The subject: a learner, who never sees the note

## Preconditions

- Creating a note needs `note.create` _(assumed)_. Reading, replying and
  editing are per-note rules, decided 2026-12-15 and 16 (Core data-model.md,
  Notes).

## Main flow

1. The author opens "Notes" and clicks "New note".
2. The author picks a subject (a Run, a User, an Enrolment or a Course), defines
   the audience and writes the text. The form says who will read it. Whether
   the audience is people, roles or both is open.
3. The forum checks `note.create` and creates `NOT-2027-000001`.
4. The audience is told that a note exists _(assumed)_.
5. A member of the audience opens "Notes", filters by subject and reads it.
6. The member replies in the note thread, while the note is open.
7. The author closes the note when the matter is done.
8. The learner who is the subject never sees the note, and never learns that it
   exists.

## Alternative and failure flows

- **A Run is rejected** _(decided 2026-12-17)_. A Core Job calls
  `POST /internal/notes`. The forum creates a note from the rejecting User to
  the Run's authors. Each author gets a Notice with the reason and a link, and
  answers by replying. If the forum is down, the Job retries _(assumed)_.

- **The author wants to reach people above them.** The author defines the
  audience, so this is allowed. The first draft refused it (gap G4).
- **The note is about a Course, with no Run.** The note has no Run, so a grant
  at Course scope may not match it.
- **The author loses the role.** The author no longer reads their own note.
- **The note has a typo.** The author may edit within 5 minutes of creating it. After that, a correction is a new reply. Each person edits only their own writing.
- **The subject asks for their data** (DPDP access request). The note is about
  them.
- **The subject is erased.** The note keeps the User id as its subject.

## Data touched

- `thread` (insert `staff_note`, status `open` or `closed`), `reply`
- `thread_event`, `outbox`

## Compliance notes

- A note about a person is personal data of that person.
- Retention is not set.

## Open questions

- Is `staff_note` part of the forum at all, or a separate notes service?
  (README, Decisions, item 3)
