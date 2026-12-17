# Forum UI

**Design draft, 2026-12-16.** Companion to [README.md](README.md) and
[api.md](api.md). It follows [conduct-ui.md](../conduct-ui.md): build the
screens in SvelteKit and Tailwind on stub data, and sketch no wireframes unless
asked. So this page describes screens and flows. It has no pictures. Items
marked _(assumed)_ need confirmation.

## Place and shape

The platform UI has no forum screens. It has three links out (data model,
forum_post). So the forum has its own app, built and deployed on its own
_(assumed)_.

- Location: `src/forum/ui/`, like `src/ui/` (decided 2026-12-16).
- Stack, stub data and component rules are those of `src/ui/` (see its
  README): SvelteKit, Tailwind, grey boxes, system fonts, stub data beside the
  component, types generated from the forum's OpenAPI file once it exists.
- Shared pieces (input, button, header, persona switcher) are copied from
  `src/ui/` at first. Whether they become a shared package is open.
- The prototype is for aligning teams, as `src/ui/` is. Nothing here ships.

## Links from the platform UI

The platform UI opens the forum in three places. This is the contract between
the two apps:

| From | Link | Opens |
|------|------|-------|
| A Run page, "Discussion" | `/runs/{run}/discussions` | The Run's discussions |
| An item page, "Report a problem" | `/report-problem?run={run}&item={item}` | The content problem form, with the Run and item filled in |
| The footer and the account menu, "Complain to the Grievance Officer" | `/grievances/new` | The private complaint form |

`{run}` is the short form `ccc-rrr`. The forum asks Core for the rest. A signed
out visitor is sent to sign in and returned to the same link.

## Screens

**For everyone signed in**

| Route | Screen | Notes |
|-------|--------|-------|
| `/runs/{run}/discussions` | Discussions of a Run | List with title, author, reply count, last activity. Search. "New discussion" shows only if `me/capabilities` allows it. Learners of the Run see it. Nobody else does |
| `/threads/{ref}` | A thread | The opening post, then replies, oldest first, and a reply box. Used for every type. What shows depends on `can` and the thread's type |
| `/report-problem` | Report a content problem | Run and item fixed from the link. A description. Optional file. Says who will see it: the authors of the Run |
| `/grievances/new` | Complain | A title, a description, an optional file. Says plainly that only the Grievance Officer sees it, and when to expect an answer (24 hours, 15 days, assumed) |
| `/me` | My threads | The caller's reports, grievances and discussions, with status and due date |

**Inside a thread**

- "Report this post" on any post opens a small form: a reason and a note. It
  creates a `post_report` and says who sees it (the moderators only).
- The author sees "Edit" on an open discussion, and "Withdraw" on a report or
  grievance.
- Status, due dates and the resolution are shown at the top, in words. Colour
  is never the only sign.
- A hidden or removed post shows "Removed by a moderator" to its author.

**For handlers**

| Route | Screen | Notes |
|-------|--------|-------|
| `/queue` | Work queue | Tabs: post reports, content reports, grievances. Filters: assigned to me, unassigned, overdue. Overdue and near-due rows show first, with the due date. For a Run's authors, only content reports show. The tabs the caller cannot handle are not shown |
| `/threads/{ref}` | The same thread screen, plus a handler panel | Assign, change status, add a resolution, invite a participant, reply in public or as an internal note. The internal reply box is visually distinct and says "Only staff see this". History is under a "History" heading |
| `/notes` | Internal notes | A list of notes the caller may read, by audience, with a filter by subject. "New note" asks for a subject (a Run, a User, an Enrolment), an audience the author defines, and text. Says who will read it. The author may edit within 5 minutes; after that, a correction is a new reply _(audience form not designed)_ |

**Not built.** Moderation tools for whole users, bulk actions, email digests,
and any statistics page.

## Flows

```mermaid
flowchart LR
    L[Learner reads a post] --> R[Report this post]
    R --> T[post_report thread]
    T --> Q[Moderator queue]
    Q --> D{Decide}
    D -->|resolve| A[Hide or remove the post, write resolution]
    D -->|dismiss| B[Write resolution]
    A --> N[Notice to the reporter and the poster]
    B --> N
```

```mermaid
flowchart LR
    G[Learner opens Complain] --> F[Fill the form]
    F --> O[Grievance thread, due dates set]
    O --> K[Officer acknowledges within 24 hours]
    K --> W[Back and forth, public and internal replies]
    W --> S[Officer resolves with a resolution]
    S --> V[Learner sees the resolution and the Notice]
```

## Stub data and personas

The stub follows the API objects. It holds a few Runs, five users with
display names, and enough threads of every type to fill each screen, including
an overdue grievance, a hidden post, an internal reply and a closed report.

The persona switcher offers the same people as the test in
[migrations.md](migrations.md): two learners of one Run, a learner of another,
a forum moderator, an author, a course moderator, a grievance officer and a
platform admin. Switching shows what each may see. The stub applies the
visibility rules of [data-model.md](data-model.md) itself, so the prototype
shows real differences between people. The rules are the part to check, and the
stub is where they are easy to read.

## Accessibility

Scenario 10 applies. The forum is where a learner reports a barrier, so it
must have none:

- Keyboard only, with a visible focus ring and no keyboard trap in the reply
  box or dialogs.
- Each reply is a labelled region, so a screen reader can jump between them.
- Status, due dates and "internal" are text, not only colour or an icon.
- Forms say what each field is for, and errors are tied to their field.
- New replies and status changes are announced politely, without moving focus.
- WCAG 2.1 AA is the aim _(assumed, as scenario 10)_. Not yet checked, because
  nothing is built.

## For review

1. A separate app (`src/forum/ui/`), against a `/forum` section of
   `src/ui/` that would reuse its layout. A separate app matches the decision
   that the platform UI only links out.
2. The three links and their query parameters.
3. Whether a Run's authors get the content-report queue in the forum, or only a
   link from the platform's author screens.
4. What a poster sees when their post is reported. The design says a Notice
   with what was done and why, and nothing about the reporter.
