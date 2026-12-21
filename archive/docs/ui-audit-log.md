# UI audit: design conformity, security and privacy

Created 2026-12-21, regrouped the same day for a demo. Audit of
`/home/bvraghav/src/tilp/ui` (SvelteKit prototype in `src/ui`, stub data,
`develop` at `e49fad7`). Paths are relative to `src/ui/src/` unless they start
with another folder. IDs U1 to U46 are unchanged by the regrouping.

## Assumptions (flagged)

These were not confirmed by BVR beyond "likely a demo". Each one moves findings
if it is wrong.

1. **The UI is a demo.** It runs on stub data and is not a production build.
   _(assumed)_
2. **Auth is not implemented yet.** The persona switcher stands in for sign-in,
   and there are no real tokens, users or API calls. _(assumed)_
3. **No real personal data enters it.** The stub names and
   `@students.example.ac.in` addresses are fake. _(assumed)_
4. **It is shown privately**, to the team or to chosen reviewers, not published
   on an open URL. _(assumed)_
5. **The real UI will be built from this code, or checked against it.** If it
   is, the "contingent" items below become work items. _(assumed)_

What would raise the risk: a demo on a public URL, real people typing real data
into it, the persona switcher left in a build that is reused, or the prototype
promoted to production unchanged.

## Scope and method

- Three read-only passes: design conformity (46 source files read line by line),
  security, and privacy. Authority: `docs/conduct-ui.md`,
  `docs/notes/ui-build.md`, scenarios 01 to 03, 05, 08 to 12, `docs/api.md`,
  `docs/data-model.md`, `docs/forum/ui.md`, and the API audit
  (`archive/docs/api-audit-log.md`, Parts 3 and 4).
- **Nothing was run.** `node_modules` is absent, so `npm run check`, `build` and
  `smoke` were not run. No network, so no CVE check. Mobile widths, contrast and
  screen-reader behaviour were not checked.
- The privacy pass did not re-read every component or the staff run pages in
  full.

## How to leave remarks

Write under `> BVR:` or `> BVR decision:` below a finding. I answer with
`> CLAUDE:`. Find open remarks with
`grep -n '^> BVR' archive/docs/ui-audit-log.md`.

## Summary

| Group | What it holds | Count |
|---|---|---|
| A | Design decisions that stand even for a demo | 4 |
| B | The demo shows behaviour that contradicts the spec | 17 |
| C | Low risk for a demo, contingent on implementation | 24 |
| D | Housekeeping in docs and links | 1 |

Read A first, then B. C is a checklist for the day auth and the API are
wired in. There is no "high" left in security or privacy under these
assumptions.

## A. Design decisions that stand even for a demo

These come from the design, not from the code, so they do not depend on the
assumptions. A demo can still show the wrong thing to reviewers.

#### U8. The verify page returns the holder's legal name to anyone

`routes/verify/+page.svelte:86` answers a serial with "Valid. Asha Verma, Data
literacy, T3, 2026-12-11", with no sign-in. Scenario 05:32 asks for exactly this,
so the design over-exposes. Scenario 05:64 leaves rate limiting open. Serials such
as `CMN-2026-000042` can be enumerated to harvest legal names once real. Show
valid, course and date only, and let the holder or HEI supply the name.

#### U9. A minor has no guardian consent step

`routes/onboarding/+page.svelte:87-89` only collects the guardian's email, and the
minor can enrol at once. Scenario 03 steps 20 to 32 describe an invite, an expiry,
a consent record with `source: guardian` and "minor settings: no tracking". The
stub shows `source: 'web'` and `given_by: null` (`routes/me/privacy/stub.ts:3`).
The 2026-12-16 decision lets minors enrol, but verifiable parental consent is not
modelled in the UI. The minor test is a client-side compare (`onboarding:24`). The
server must enforce it later.

#### U20. Minors and marketing

Marketing opt-in is offered before the date of birth is entered
(`routes/onboarding:79`). `/me/privacy` lets a minor "Allow marketing" (`:44`),
though scenario 03 says no tracking, profiling or ads for minors. The docs leave
this unresolved, so it is a flag. The Aadhaar-lookalike guard covers only the
APAAR field (`onboarding:28`), where scenario 02 says "any field".

#### U27. Withdrawing core consent is harder than giving it

Core consent withdrawal needs two ticks, a 7-day grace period and
re-authentication (`routes/me/privacy:42-46`), while marketing withdraws in one
click. Scenario 08:61 requires withdrawal as easy as giving. The pending-erasure
page says only an admin can stop it (`:51`). This follows `sop-erasure-cancel.md`,
so it is a documented decision, but it is a DPDP tension to confirm.

## B. The demo shows behaviour that contradicts the spec

Harmless as security issues under the assumptions. They matter because a demo is
used to approve the design: a reviewer who sees these will approve the wrong
behaviour. Fix the stub, or label the screen as "not final".

### Wrong behaviour on screen (fix first)

- **U1.** A suspended Run stays readable and writable for enrolled learners.
  `lib/stub/db.svelte.ts:86` lets enrolled users through before the `hidden(run)`
  check at `:90`. A direct item URL opens and "Mark done" works
  (`routes/runs/[id]/items/[item]/+page.svelte:54-57`). Spec: flow 5 step 2.
  Report finding F05.
- **U2.** Enrolling in a draft or submitted Run succeeds. `enrol()`
  (`db.svelte.ts:99-114`) never checks `hidden(run)`, and the enrol page
  (`routes/runs/[id]/enrol/+page.svelte:12`) has no visibility check.
  `/runs/run-t4` shows "404 not found", yet `/runs/run-t4/enrol` enrols. Spec: flow
  4 step 2. F04.
- **U3.** Enrol and withdraw write no learner grant and no `enrolment.create` or
  `role.grant` audit (`db.svelte.ts:107-112`). Withdraw
  (`routes/me/+page.svelte:23-26`) says "The learner grant has ended" while only
  flipping a status. Spec: flow 4 steps 6 and 7. F06 to F08.
- **U4.** The Run page leaks draft and suspended Runs. `routes/runs/[id]/+page.svelte:14`
  puts the Run name in the title and h1, and `:16` says "This run is paused." for
  a suspended Run. Flow 3 makes it 404 for anyone without `run.write`,
  `run.approve` or `run.takedown`. The 404 is only text, with no real status.
- **U5.** Identity correction is gated by `can('user.suspend')`
  (`routes/admin/users/+page.svelte:44-50`), where the spec needs
  `user.correct_identity` (`api.md` section 5.1). `correct()` writes no audit.
- **U10.** The privacy page claims effects that do not exist. Consent
  withdrawal and erasure change only local state
  (`routes/me/privacy/+page.svelte:19-31`), yet the screen says "Withdrawn. That
  processing stops." (`:21`), "202 erasure queued" (`:30`) and "You will be asked
  to sign in again" (`:59`). API finding A2 says the endpoints are not built.
- **U12.** The incidents screen is gated by persona id (`privacy_officer`,
  `platform_admin`) at `routes/admin/incidents/+page.svelte:12`, where the nav
  uses `can('incident.manage')||can('user.suspend')` (`routes/+layout.svelte:41`).
  The checklist calls it "in sync".

### Other deviations

- **U14.** Consent withdrawal is lost on navigation (ledger is local state,
  `routes/me/privacy:11`). Onboarding records no consent or marketing entry
  (`routes/onboarding:48-58`), though scenario 02 step 5 and
  `POST /users/me/onboarding` expect `consents[]`. F02.
- **U15.** Progress breaks the "forward only" rule: `mark()`
  (`routes/runs/[id]/items/[item]:17-20`) allows done to in_progress. Progress is
  one global `db.progress` (`db.svelte.ts:21`) shared across users. The list
  (`routes/me/+page.svelte:45`) and the detail page disagree (F01). The text at
  `routes/me/enrolments/[id]:40` promises auto-completion that no code performs.
- **U16.** The forum moderation link is `/moderation` (`db.svelte.ts:42`), where
  `docs/forum/ui.md:63` defines `/queue`. `lib/stub/data.ts:159` links rejection
  notices to `/notes/new-thread`, which `forum/ui.md` does not define.
- **U18.** Run dates and capacity are free text (`routes/staff/runs/[id]:76`,
  `Number('abc')` gives NaN at `:39`). Item schedules use `datetime-local`, which
  carries no offset (`routes/staff/runs/[id]/revisions:71`), where the API gives
  422 without one. `implied()` compares strings.
- **U19.** The roles screen (`routes/staff/roles/+page.svelte`): `end()` also
  allows `course.create` holders (`:37`) where the spec needs `role.grant:<role>`;
  `learner` at org or course scope is allowed where the spec gives 422; a
  `learner` grant creates no Enrolment; the dropdown lists roles the caller cannot
  grant. The email search (`:23-24`) reads `db.users` and skips the `user.read`
  check applied at `db.svelte.ts:77`.
- **U22.** Accessibility. Errors are only `say()` text in a polite region
  (`lib/components/Msg.svelte`), with no `aria-invalid` or `aria-describedby`,
  though scenario 02 and `forum/ui.md` tie errors to fields. Video buttons show
  "Play / pause" with the name "Play or pause video"
  (`routes/runs/[id]/items/[item]:33`), failing WCAG 2.5.3. Staff cannot preview
  `hidden` items (flow 3 row 2 says they can).
- **U38.** A suspended or erasure-pending user still sees My learning and
  progress buttons. Suspend and unsuspend write no audit and no Notice.
- **U39.** A visitor on the enrol page sees Accept (`routes/runs/[id]/enrol:31`)
  where it should send them to sign in and return. The "Not available" box offers
  "Enrol" to someone already enrolled.
- **U40.** `run_auditor`-audience items ignore `starts_at` for the not-enrolled
  (rows 9 and 11). Reactivation keeps the old `enrolled_at` and `joined_rev`
  (`db.svelte.ts:108`). The item schedule has no date history.
- **U41.** `routes/staff/runs/[id]/revisions/+page.svelte:17` shares revision
  state across Runs. A first build on a draft duplicates `rev_no` 1 in the keyed
  each (`:90`), a likely 500 (S03, S04).

### The repo's own claims

- The 41 smoke checks exist (`scripts/smoke.js:12-52`) and each only asserts that
  a string appears, so none of U1 to U5 is caught. `ui-build.md` says 29 checks.
  The verification report says the native smoke command timed out and was replayed
  separately, which contradicts the checklist's plain "41/41".
- F01 to F08 and S01 to S04 of the verification report all reproduce in code. It
  misses U4, U5, U12, U16, U17, U18, U20, U21 and the roles deviations in U19.
- The checklist overclaims: it calls `/admin/incidents` "in sync" and the "Done
  now" sync complete.

## C. Low risk for a demo, contingent on implementation

Each item is only a risk once the stated thing exists. The "when" column says
what turns it on. Treat the list as the integration checklist.

### Turns on when real auth lands

- **U6.** Authorisation lives only in client state. `lib/components/Guard.svelte:5-12`
  and `db.svelte.ts:25,59-60` decide from `ui.persona`, and
  `routes/+layout.svelte:11-13` takes it from `?as=` or `sessionStorage`. Anyone
  can open `/admin/users?as=org_admin`, and the stub data is already in the
  bundle. With `ssr=false` (`routes/+layout.ts:1`) and adapter-static
  (`vite.config.js:7`) this is a pure single-page app, with no hook for a guard.
  Before real auth: remove `?as=` and the stored persona, derive roles from the
  server, and use the client only to hide menu items.
- **U7.** The persona switcher has no `import.meta.env.DEV` gate
  (`routes/+layout.svelte:11-13`, `routes/signin/+page.svelte:19-21`). It is the
  UI form of API finding A5. Gate it with a build flag before any shared build.
- **U13.** Erasure and identity correction simulate no `401
  reauthentication-required` and no `max_age=300` bounce (`api.md` section 5.1).
  F03.
- **U25.** Token storage and re-authentication are undesigned. Keep tokens in
  httpOnly SameSite cookies with CSRF protection, never in localStorage.
  `reauthentication-required`, `rate-limited` and `idempotency-key-reuse` exist in
  `lib/api/schema.ts:48` and nothing handles them. No idempotency key is
  generated.
- **U36.** Route ids (`[id]`, `[slug]`, `[item]`) are looked up in stubs only.
  IDOR becomes a server concern. The UI must treat 403 and 404 for foreign ids
  as normal and not prefetch others' objects.

### Turns on when the real API replaces the stubs

- **U17.** No pagination, ETag or problem-type handling. No `cursor`, `limit` or
  `ETag` anywhere, and `If-Match` only in comments
  (`routes/staff/runs/[id]/+page.svelte:33`, `routes/admin/settings:12`). 412, 428,
  401 and 429 are never shown. Errors read "409 run full", not `run-full`. An
  anonymous user on a staff page gets "403 forbidden" (`Guard.svelte:11`) where the
  API gives `401 unauthenticated`, and the Guard names the missing permission.
- **U24.** `href={n.link}` has no scheme check (`routes/me/notices/+page.svelte:17`,
  `db.svelte.ts:29-31`), so a `javascript:` link could run once links come from
  the server or forum. Forum URLs use unencoded `r.short` and `item`
  (`db.svelte.ts:39-40`). Allowlist `https:` and the forum origin, and use
  `URLSearchParams`.
- **U32.** `accept=".zip"` is the only upload check
  (`routes/staff/question-banks:17`, `routes/staff/runs/[id]/revisions:54`). Add
  early size and type errors and a SHA-256 digest. The server stays the authority.
- **U33.** `routes/+error.svelte:6` prints `page.error?.message`. It is escaped.
  Show a generic message, not problem `detail`.
- **U37.** Gated content needs short-lived signed URLs with `Cache-Control:
  private, no-store`, kept out of any service worker and `200.html`.
- **U42.** `lib/stub/data.ts:10` hard-codes `https://forum.example`.

### Turns on when the UI is hosted

- **U23.** No CSP or security headers, and nowhere to set them. `app.html` has no
  CSP, and there is no `hooks.server` or `svelte.config.js`. The host must send
  `default-src 'self'`, `frame-ancestors 'none'`, `X-Content-Type-Options`,
  Referrer-Policy and HSTS. Settle CORS with API A7.
- **U34.** Forum links have no `rel="noreferrer"` and `app.html` sets no
  Referrer-Policy (`routes/+layout.svelte:61,71,96`, `routes/runs/[id]:36`).
- **U35.** No `autocomplete` control on date of birth, APAAR and guardian email
  (`routes/onboarding:86-91`).

### Turns on when real personal data enters

- **U11.** The guardian email is repeated on the enrol screen
  (`routes/runs/[id]/enrol:201`), the enrol toast (`db.svelte.ts:112`), the profile
  (`routes/me/profile:43`) and admin users (`routes/admin/users:127`). It is a
  third party's data. Mask it, and audit the admin read.
- **U29.** Staff views over-expose. `routes/admin/users/+page.svelte:123-127`
  prints legal name, email and, for minors, date of birth and guardian email for
  every user, with no Org scoping or reason prompt. The audit page prints the whole
  `detail` JSON and client IP (`routes/admin/audit:27,92`) to every `audit.read`
  holder. A takedown reason may hold a complainant's data (scenario 12).
- **U31.** `lib/stub/data.ts:66,76` keeps date of birth, legal name and guardian
  email in client state. Use `no-store` and server-side redaction.
- **U43.** The retention text "audit records for the legal period"
  (`routes/me/privacy:55`) names no number.
- **U46.** The placeholders `ssh://git@forge.example:2222`, the stub names and
  `@students.example.ac.in` are fake. No real personal data was found.

### Turns on when real notices and consent are written

- **U21.** DPDP asks for English and one Indian language. The Hindi text is the
  placeholder "[Hindi text...]" (`routes/onboarding:76`,
  `routes/runs/[id]/enrol/stub.ts:6`), with no `lang` attribute, and
  `<html lang="en">` is fixed. The notice hash is `'a'.repeat(64)` and the
  permalink is a short SHA.
- **U26.** Consents are bundled under one notice (`routes/onboarding:76-79`). The
  wording names no purpose, retained data or retention. The marketing box is
  unticked, which is good.
- **U28.** The consent history shows the raw notice URL and no hash
  (`routes/me/privacy:38`), so a learner cannot verify which text they accepted.
- **U30.** The breach notice (`lib/stub/data.ts:102`) says "emails exposed 2 Dec"
  and nothing else: no data, cause, action or contact. The incident page is a
  checklist (`routes/admin/incidents:108-113`).
- **U44.** The `Check` component's live announcement of the second erasure box
  to screen readers was not verified.

## D. Housekeeping in docs and links

- **U45.** `README.md` links `../../docs/conduct-ui.md` and `docs/forum/ui.md`,
  which are not in the ui repo. `scripts/types.js:4` expects `../../API/api.json`,
  which resolves to the `api` repo and works only in the original commons layout.

## Checked and clean

- No `{@html}`, `innerHTML`, `postMessage`, cookies, `localStorage`,
  `target=_blank`, `import.meta.env`, PUBLIC_ variables, secrets or `.env`.
- `routes/signin/+page.svelte:11-13` allows only local `?next=` paths
  (`/^\/(?![/\\])/`), so there is no open redirect. Keep it when real OIDC lands.
- No analytics, third-party requests, CDN fonts or console logging.
- Erasure uses two ticks and none is pre-ticked (`routes/me/privacy:60-61`).
- `package.json` has devDependencies only, all caret ranges, and the lockfile
  carries integrity hashes on all 100 entries. The only install script is the
  optional darwin `fsevents`. CVEs were not checked.
- `runs/[id]` does not list enrolled learners.

## What changed in the regrouping

- The former "high" security items (U6, U7, U23 to U25) moved to C. Under
  assumptions 2 and 4 they are unreachable by an attacker today and are
  integration tasks.
- The former "high" privacy items U10 and U11 moved: U10 to B (the screen says
  something false), U11 to C (nothing real to leak).
- U8 and U9 stay in A because the design, not the code, causes them.
- U1 to U5 stay at the top of B. They are not a security risk in a demo, but a
  reviewer can approve the wrong rules from them.
- No finding was dropped.

## Status and suggested order

Nothing decided yet. A suggested order:

1. Confirm or correct the five assumptions at the top. Items in C turn into
   work items the moment one of them is false.
2. Decide A: the verify page (U8), the minor consent model (U9, U20) and the
   consent withdrawal asymmetry (U27).
3. Fix or label B, U1 to U5 and U10 first, then make the smoke checks assert
   behaviour, not text.
4. Before any shared or hosted build, do the three guards in C:
   remove or gate the persona switcher (U6, U7), set headers (U23), and settle
   the token design (U25).
5. Docs first, per the docs-before-src rule: the README links and the checklist
   claims (D and the claims in B).
