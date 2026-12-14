# Commons UI prototype

Grey-box screens on stub data, following [docs/conduct-ui.md](../../docs/conduct-ui.md).
SvelteKit and Tailwind, client-side only, no PWA, no call to a real API.

```sh
npm install
npm run dev          # http://localhost:5173
npm run check        # type check
npm run build        # static output in build/
npm run smoke        # after a build: renders every route in headless Chromium
npm run types        # regenerate src/lib/api/schema.ts from ../API/api.json
```

Pick a persona in the header, or add `?as=<persona>` to a URL: `visitor`,
`learner`, `newuser`, `minor`, `author`, `moderator`, `org_admin`,
`platform_admin`, `privacy_officer`, `log_auditor`, `forum_moderator`.
State lives in memory and resets on reload.

## Scenarios to screens

| Scenario | Screens |
|---|---|
| 01 Self-enrol | `/`, `/courses/[slug]`, `/runs/[id]`, `/runs/[id]/enrol` |
| 02 On-boarding | `/signin`, `/onboarding`, `/me/profile`, `/admin/users` |
| 03 Minor (future) | `/onboarding`, `/runs/[id]/enrol` as `minor` (refused) |
| 04, 04a Publish a run | `/staff/courses`, `/staff/runs`, `/staff/runs/[id]`, `/staff/runs/[id]/revisions` |
| 05 Certificate | `/runs/[id]/items/[item]`, `/me/enrolments/[id]`, `/verify` (future) |
| 06 HEI verification (future) | `/me/profile` |
| 07 Forum report and grievance | `/runs/[id]/forum`, `/staff/reports` |
| 08 Withdraw and erase | `/me/privacy` |
| 09 Breach | `/admin/incidents`, `/admin/audit`, `/me/notices` |
| 10 Screen reader | `/runs/[id]`, `/runs/[id]/items/[item]`, `/me/profile` |
| 11 Anonymous reader | `/`, `/courses/[slug]`, `/runs/run-t1` |
| 12 Take down | `/staff/runs/[id]`, `/me/notices`, `/admin/audit` |
| 13 Auditor to learner | `/runs/[id]/enrol`, `/me`, `/staff/roles` |
| 14 Three timelines | `/courses/data-literacy`, `/staff/runs`, `/staff/roles`, `/staff/question-banks` |

## Layout

- `src/routes/`: one folder per screen. Screen-only stub data is in its `stub.ts`.
- `src/lib/components/`: shared pieces, one per file.
- `src/lib/stub/`: shared entities and the in-memory stand-in for the API.
- `src/lib/api/schema.ts`: types generated from `api.json`.

The stub copies a few server rules (read access, enrolment, run states) so the
screens behave. The API is the authority for all of them.
