# 04a. Alternate: author uploads a bundle and publishes a run

An alternative to [04](04-author-publishes-run.md), from the author's own
sketch. The **Run is the operative unit**. A "course" is only a name that
groups Runs, for later access. Content is a ZIP unpacked into S3, so the tree
is S3 key prefixes and each Item is an S3 object. Items marked _(assumed)_ are
proposed defaults, not decisions.

## Actors

- Author (User with the author role in the Org)
- Org admin (the only approver)
- Platform (receiver only: it makes the approved Run live)

## Preconditions

- The author has a Role grant: role "author", scope Org.
- The Org exists and is verified.

## Main flow

1. The author creates a Run (a draft) under a course name. The name only
   groups Runs.
2. The author uploads a course-content ZIP, by signed URL, into a private
   quarantine prefix in S3 (ap-south-1).
3. A worker validates and extracts the ZIP into `runs/<run_id>/<version>/`.
   Folder paths become keys. Each file is an Item. _(assumed: validation
   rules below)_
4. The schedule maps each Item key to a week. It comes from the UI, from a
   metadata file in the ZIP (`schedule.yaml`), from file frontmatter, or from
   a mix. _(assumed: on conflict, UI wins over the metadata file, which wins
   over frontmatter. Items with no entry fall in week 1.)_
5. The platform runs the accessibility check on the content.
6. The author sets the start date and submits the Run. All dates are IST.
7. The Org admin approves or rejects, with a comment.
8. On approval the Platform publishes the Run. It appears in the catalogue.

## Run states _(assumed)_

`draft → submitted → approved → published → archived`. A rejection returns the
Run to `draft` with a reason. Only `draft` is editable.

## Alternative and failure flows

- **ZIP fails validation.** The Run stays `draft`. The author gets an error
  report. Checks _(assumed)_: path traversal (`..`, absolute paths), symlinks,
  size and file-count caps, expansion ratio (zip bomb), malware scan, file-type
  whitelist.
- **Schedule invalid.** A key that matches no object, or a negative week,
  blocks submission.
- **Accessibility check fails.** The Run cannot be submitted until fixed, or
  an admin records a time-bound exception.
- **Rejected.** Back to `draft`, with the reason. The author edits or
  re-uploads and submits again.
- **Author is also the Org admin.** They cannot approve their own Run
  _(assumed)_.
- **Edit after approval.** A new upload creates version n+1, which needs
  approval again. A live Run never changes silently. Enrolments stay on the
  version they joined _(assumed)_.

## Data touched

- Role grant (read)
- Run, run version (create, update): bundle SHA-256, S3 prefix, state,
  schedule, who submitted, who reviewed, reason
- Org (read)
- AuditEvent (append: "run.uploaded", "run.submitted", "run.approved",
  "run.rejected", "run.published")

## Compliance notes

- WCAG 2.1 AA for all content.
- Store content only in India. No public URLs. Learners get short-lived
  signed URLs, and only for items whose week has opened _(assumed)_.
- Timestamps are `timestamptz` in IST.

## Where this departs from the data model

If [data-model.md](../data-model.md) wins over this scenario, these change:

| Topic | Scenario 04a | data-model.md as written | If the data model wins |
|-------|--------------|--------------------------|------------------------|
| Unit | Run owns content | Course owns Module and Item; Run is one offering | Content is authored once on the Course and shared by many Runs. The ZIP upload targets a Course, and a Run only schedules it |
| Structure | Key prefixes in S3, no tables | `module` and `item` tables with `position` | Extraction creates Module and Item rows, one per folder and file. Position comes from sort order or the schedule |
| Item identity | The S3 key | `item_id`, plus an optional `storage_key` | Both exist. The key is a column, not the identity. Renames then keep the Item |
| Schedule | Item key to week, per Run | Not modelled | A new `schedule_entry` (run, item, week offset) is still needed, or JSON on the Run |
| Versions | `run_version` pins a bundle | Open question: does a Run pin a Course version? | Needs the same answer, and a `course_version` instead of `run_version` |
| Approval | Gate on the Run | Only `Run.status`: scheduled, open, running, closed | Add review states and a reviewer. Either on Run, or on a separate `approval` record |
| Paths | Folders are filesystem paths | Not present | Nothing to add. Branching "paths" in the sketch turn out to be folders, not a graph |
| Group name | A label on Run | `Course` is a full entity | Keep `Course`, but if it only groups, it shrinks to name plus Org |
| Role scope | Org | course, run, org, platform | Unchanged. Author grants scoped to Course still work |

The deciding question is whether two Runs can share content. If yes, keep the
data model's Course as the content owner and add `schedule_entry`. If each
Run has its own content, the model collapses to Run → Item and `Module` is
only a schedule grouping.

## Open questions

- Do Runs share content, or does each Run carry its own copy?
- Can the Org admin edit the schedule, or only approve or reject?
- Does the Author choose a week per module (a schedule group) or per item?
