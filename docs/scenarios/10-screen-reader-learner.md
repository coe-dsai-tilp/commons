# 10. Screen-reader learner takes a course

## Actors

- Learner who is blind and uses a screen reader (for example, NVDA or
  TalkBack)
- Platform
- Author (for content fixes)

## Preconditions

- The learner is on-boarded, with a `learner` grant on the Run.
- Each revision of the Run passed the accessibility check (see
  [04a](04a-alternate-run-publish.md)). A failure warns the Org and logs an
  event, and does not block.

## Main flow

1. The learner logs in using only the keyboard. Focus order is clear.
2. The Run page has headings and landmarks. The learner jumps to the first
   item.
3. The learner plays a video. Controls are buttons with labels. A transcript
   is shown below.
4. The learner reads a reading item. Images have alt text. Maths is in
   MathML, not images.
5. _(future, quizzes)_ The learner opens a quiz. Each question and option is
   labelled. The timer is announced, not every second.
6. The learner asks for extra time in settings. It is stored in the User's
   preferences (`meta`). It applies to timed items in future.
7. Errors and results are announced.

## Alternative and failure flows

- **An item lacks alt text or captions.** The learner reports it with one
  click. The authors (users with an `author` grant) are notified and
  append a revision. The report is a thread in the forum service, seen by the
  reporter and the authors.
- **A third-party embed is not accessible.** The platform offers an
  accessible alternative or removes the embed.
- **Low-bandwidth phone.** Text-only mode and audio-only downloads help.
- **CAPTCHA at the Cloudflare edge.** Must offer an accessible option, or not
  be shown to logged-in users.
- **Learner reads an open Run as a `run_auditor`.** Same accessibility
  rules, served through the CDN.

## Data touched

- User (accessibility preferences in `meta`)
- Run revision manifest (read accessibility data)
- AuditEvent

## Compliance notes

- WCAG 2.1 AA; also GIGW and the Rights of Persons with Disabilities Act.
- Accessibility preferences may reveal a disability. Treat them as
  sensitive, use them only to deliver the service, and cover them in
  erasure and consent.
- Test with real screen readers in Indian languages.

## Open questions

- Do we need an accessibility statement and a named contact?
- Who audits: in-house or an outside firm?
- Do extra-time settings need proof for credit-bearing exams?
