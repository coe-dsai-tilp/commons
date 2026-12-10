# 04a. Alternate: author uploads a bundle and publishes a run

An alternative to [04](04-author-publishes-run.md), from the author's own
sketch. The **Run is the operative unit**. A "course" is only a name that
groups Runs, for later access. Content is a ZIP unpacked into S3, so the tree
is S3 key prefixes and each Item is an S3 object. Items marked _(assumed)_ are
proposed defaults, not decisions.

## Actors

- Author (User with the author role in the Org)
- Course moderator (holds `run.approve`. The author has this role by default)
- Org admin (kill-switch: may suspend a running Run)
- Platform (receiver only: it makes the approved Run live)

## Preconditions

- The author has a Role grant: role "author", scope Org.
- The Org exists and is verified.

## Main flow

1. The author creates a Run (a draft) under a course name. The name only
   groups Runs.
2. The author uploads a course-content ZIP through the API, in parts, into a
   private `uploads` bucket in S3 (ap-south-1).
3. A worker validates and extracts the ZIP into `runs/<run_id>/<rev_no>/`.
   Folder paths become keys. Each file is an Item. _(assumed: validation
   rules below)_
4. The schedule maps each Item id to `{starts_at, ends_at}`. It comes from the UI, from a
   metadata file in the ZIP (`schedule.yaml`), from file frontmatter, or from
   a mix. _(assumed: on conflict, UI wins over the metadata file, which wins
   over frontmatter. An item with no entry is available from the Run's start.)_
5. The platform runs the accessibility check on the content. The author flags
   teaser and preview items, and sets the access mode (`open`, `preview` or
   `closed`) and its audience (`all` or `run_auditor`).
6. The author sets the start date and submits the Run. All dates are IST.
7. Approval is the `run.approve` permission. The author holds it by default,
   so by default the author takes the Run live. If the Org does not grant
   `course_moderator` to authors, a course moderator of the Org approves or
   rejects, with a comment.
8. The Run is scheduled and appears in the catalogue. It is current while its status is
   scheduled, enrolling or running. A Course can have several current Runs.

## Run states _(assumed)_

`draft → submitted → approved → published → archived`. A rejection returns the
Run to `draft` with a reason. Only `draft` is editable.

Superseded by the Run states in [api.md](../api.md), section 5.4: `draft`,
`submitted`, `scheduled`, `enrolling`, `running`, `closed`, `archived`, and
`suspended`. Revisions need no re-approval after go-live.

## Alternative and failure flows

- **ZIP fails validation.** The Run stays `draft`. The author gets an error
  report. Checks _(assumed)_: path traversal (`..`, absolute paths), symlinks,
  size and file-count caps, expansion ratio (zip bomb), malware scan, file-type
  whitelist.
- **Schedule invalid.** An id that matches no item, or an `ends_at` before
  `starts_at`, blocks submission.
- **Accessibility check fails.** The Run cannot be submitted until fixed, or
  an admin records a time-bound exception.
- **Rejected (only when authors lack `course_moderator`).** Back to `draft`, with the reason. The
  author edits or re-uploads and submits again.
- **Admin takes the Run down.** The Org or platform admin sets `suspended`
  (kill-switch). It is reversible, needs a reason, and is audited.
- **Schedule change on a started item, or a deadline extension.** Allowed.
  Discipline is the Org's.
- **Another author tries to edit.** Refused unless they hold an `author` grant
  whose scope contains this Run (its Run, Course or Org).
- **Hot-fix during the Run.** A patch is appended to `run.revisions` and
  learners are served it. No re-approval. Keeping it a patch, not a chapter
  rewrite, is the Org's discipline.
- **Revision would orphan data.** If it drops an `item_id` already used by an
  attempt or progress row, the platform refuses it. To retire a used item,
  mark it `hidden` in the manifest.

## Data touched

- Role grant (read)
- Course (read)
- Run and its `revisions` (create, append): bundle SHA-256, S3 prefix, state,
  schedule, who submitted, who reviewed, reason
- Org (read)
- AuditEvent (append: `run.create`, `upload.create`, `upload.complete`,
  `revision.append`, `run.submit`, `run.approve`, `run.reject`, and the
  system's `run.move` when the Run goes live by its dates)

## Compliance notes

- WCAG 2.1 AA for all content.
- Store content only in India. No public URLs. Learners get short-lived
  gated content through the content host (api.md flow 3), with no S3 URL, and
  only for items whose `starts_at` has passed _(assumed)_.
- Timestamps are `timestamptz` in IST.

## Where this departs from the data model

Compared with [data-model-v1.md](../data-model-v1.md) (superseded), these changed:

| Topic | Scenario 04a | data-model-v1.md as written | If the data model wins |
|-------|--------------|--------------------------|------------------------|
| Unit | Run owns content | Course owns Module and Item; Run is one offering | Content is authored once on the Course and shared by many Runs. The ZIP upload targets a Course, and a Run only schedules it |
| Structure | Key prefixes in S3, no tables | `module` and `item` tables with `position` | Extraction creates Module and Item rows, one per folder and file. Position comes from sort order or the schedule |
| Item identity | The S3 key | `item_id`, plus an optional `storage_key` | Both exist. The key is a column, not the identity. Renames then keep the Item |
| Schedule | Item key to week, per Run | Not modelled | A new `schedule_entry` (run, item, week offset) is still needed, or JSON on the Run |
| Versions | `run.revisions`, append-only patches; learners get the current one | Open question: does a Run pin a Course version? | Superseded by [data-model.md](../data-model.md): the Run carries its own revisions |
| Approval | Gate on the Run | Only `Run.status`: scheduled, open, running, closed | Add review states and a reviewer. Either on Run, or on a separate `approval` record |
| Paths | Folders are filesystem paths | Not present | Nothing to add. Branching "paths" in the sketch turn out to be folders, not a graph |
| Group name | A label on Run | `Course` is a full entity | Keep `Course`, but if it only groups, it shrinks to name plus Org |
| Role scope | Org | course, run, org, platform | Unchanged. Author grants scoped to Course still work |

The deciding question is whether two Runs can share content. If yes, keep the
data model's Course as the content owner and add `schedule_entry`. If each
Run has its own content, the model collapses to Run → Item and `Module` is
only a schedule grouping.

## Open questions

- None at present. See [data-model.md](../data-model.md).
