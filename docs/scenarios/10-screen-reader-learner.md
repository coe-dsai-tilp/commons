# 10. Screen-reader learner takes a course

## Actors

- Learner who is blind and uses a screen reader (for example, NVDA or
  TalkBack)
- Platform
- Author (for content fixes)

## Preconditions

- The learner is on-boarded and enrolled in a Run.
- The Run passed the accessibility check (see [04](04-author-publishes-run.md)).

## Main flow

1. The learner logs in using only the keyboard. Focus order is clear.
2. The Run page has headings and landmarks. The learner jumps to "Module 1".
3. The learner plays a video. Controls are buttons with labels. A
   transcript is shown below.
4. The learner reads a reading Item. Images have alt text. Maths is in
   MathML, not images.
5. The learner opens a quiz. Each question and option is labelled. The timer
   is announced but not every second.
6. The learner asks for extra time in settings. The platform applies it to
   timed Attempts.
7. The learner submits. Errors and results are announced.

## Alternative and failure flows

- **An Item lacks alt text or captions.** The learner reports it with one
  click. The author is notified and must fix it within a set time.
- **A third-party embed is not accessible.** The platform offers an
  accessible alternative or removes the embed.
- **Learner uses a low-bandwidth phone.** Text-only mode and audio-only
  downloads help.
- **CAPTCHA at the Cloudflare edge.** Must offer an accessible option, or
  not be shown to logged-in users.

## Data touched

- User (accessibility preferences)
- Item (read; accessibility report)
- Attempt (extra time)
- AuditEvent

## Compliance notes

- WCAG 2.1 AA; also GIGW and the Rights of Users with Disabilities Act.
- Accessibility preferences may reveal a disability. Treat them as
  sensitive, and use them only to deliver the service.
- Test with real screen readers in Indian languages.

## Open questions

- Do we need an accessibility statement and a named contact?
- Who audits: in-house or an outside firm?
- Do extra-time settings need proof for credit-bearing exams?
