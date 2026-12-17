# UI prototype: build notes

What was built on `feature/ui`, merged into `develop` on 2026-12-11 (`772f73a`).
The rules are in [conduct-ui.md](../conduct-ui.md). One agent did the work.

## What was built

A grey-box prototype in `src/ui/`, with SvelteKit and Tailwind. It runs in the
browser on in-memory stub data and calls no real API. It covers scenarios 01 to
14: catalogue, course, run, item and enrol screens, sign-in, on-boarding, the
learner's own pages, and the staff and admin screens.

[src/ui/README.md](../../src/ui/README.md) has the run commands, the personas
and the map from scenarios to screens.

Screens for things that are future, out of scope or not in the API are labelled
as such: forum, HEI verification, certificate verification, quizzes and the
breach checklist.

## Checks

- Type check: 0 errors. The build passes.
- 29 route and persona checks render in headless Chromium (`npm run smoke`).
- 22 click-through checks passed with no console errors. That script is not in
  the repository.

Not checked: WCAG, screen readers and mobile widths.

## Limits

- State resets on reload.
- The stub copies a few server rules: read access, enrolment and run states.
  The API is the authority.
- Stub objects are not checked against every `api.json` field.
- `openapi-typescript` cannot read OpenAPI 3.2, so `src/ui/scripts/types.js`
  makes the types.

## Gaps found

1. `conduct-ui.md` says the app lives in a separate repository. It is in
   `src/ui/`, following the later plan. Either the doc or the location needs to
   change.
2. `UserRef`, `RunRef` and `CourseRef` carry no names or titles. The audit log,
   grant lists and "my learning" need extra lookups, and a user's name needs
   `user.read`.
3. There is no API for the forum, incidents or content problem reports, which
   scenarios 07, 09 and 10 need.

## Decisions (2026-12-11)

The UI is a concept proof for aligning all teams.

- **Gap 1:** the app stays in `src/ui/`, and `conduct-ui.md` now says so
  _(decided 2026-12-15)_.
- **Gap 2:** `RunRef` gains `name` and `CourseRef` gains `title`. `UserRef`
  stays id only, with names from `POST /users/lookup`
  ([api.md](../api.md)). The types, stub and screens
  follow `api.json`.
- **Gap 3:** one forum service holds posts, post reports, content problem
  reports and grievances. Breach incidents stay out
  ([data-model.md](../data-model.md), forum_post). The prototype adds private
  threads for grievances and content problem reports. The authors' and
  Grievance Officer's screens are not built.

**Revised 2026-12-15:** the forum is separate, so the UI holds only three links
to it: discussion, content problem report and grievance. The mocked forum and
private thread screens are to be removed. This replaces the Gap 3 note on the
prototype adding private threads.
