# 04. Author creates a course and publishes a run

> **Superseded** by [04a-alternate-run-publish.md](04a-alternate-run-publish.md). Kept for history.

## Actors

- Author (User with an author Role grant on the Course or Org)
- Org admin (approves publication, if the Org requires it)
- Platform

## Preconditions

- The author has a Role grant: role "author", scope Org or Course.
- The Org exists and is verified.

## Main flow

1. The author creates a Course: title, summary, language, licence, Org.
2. The author adds Modules and Items: videos, readings, quizzes, assignments.
3. Videos upload to private storage (S3, ap-south-1). Each video needs
   captions and a transcript.
4. The platform runs an accessibility check: captions, alt text, heading
   order, colour contrast in custom content.
5. The author creates a Run: start and end dates, enrolment window,
   certificate rules (for example, pass mark 60 percent).
6. The author submits the Run for review.
7. The Org admin reviews and approves.
8. The platform publishes the Run. It appears in the catalogue.

## Alternative and failure flows

- **Accessibility check fails.** The Run cannot be published until fixed,
  or an admin records a time-bound exception.
- **Licence or IP unclear.** The Org admin rejects with a reason.
- **Author edits content after the Run starts.** Edits create a new Item
  version. Learners' Attempts keep a link to the version they took.
- **Co-author added.** A new Role grant scoped to the Course.

## Data touched

- Role grant (read, create for co-authors)
- Course, Run, Module, Item (create, update)
- Org (read)
- AuditEvent (append: `run.submit`, `run.approve`)

## Compliance notes

- WCAG 2.1 AA for all content, not only the platform UI.
- SWAYAM-style courses need the four quadrants (video, e-text, assessment,
  forum) and a set credit-to-hours mapping. See future-swayam.md.
- Store content only in India.

## Open questions

- Is Org-admin approval always needed, or only for credit-bearing Runs?
- Do uploads go through the API, or use signed URLs? Decided: through the
  API, in parts split by the client. Clients never write to S3 (api.md,
  section 7 item 8).
- Which content licences do we allow by default?
