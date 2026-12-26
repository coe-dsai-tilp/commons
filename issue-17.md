# Issue 17: Content-Search Demonstration and Course Completion

## Overview

Issue 17 (coe-dsai-tilp/pgdb #17) proposes replacing an existing nine-step,
terminal-only lifecycle demonstration with a content-search demonstration
across three teams (`pgdb`, the API, and `rbac`), and reports one defect that
blocks showing a completed course: finishing the last lesson of a course run
fails when rbac is on, because a learner may not set their enrolment to
`completed`.

This document suggests how the issue should be understood and rectified in
the four checkouts in this folder: `api/`, `pgdb/`, `rbac/` and `ui/`.

## What works today

The current lifecycle demonstration works end to end with rbac on:

1. A visitor searches the courses.
2. A teacher creates a course run and submits it.
3. The moderator cannot approve it, because it has no lessons.
4. Two sample lessons are added by SQL.
5. The moderator approves it, and it opens.
6. A student enrols and can open a lesson locked for a visitor.
7. The student finishes a lesson, and progress is saved.
8. The organisation admin pauses the run, and the student gets a notice.
9. The privacy officer sees who did what in the audit log.

Login in that demonstration is simulated and everything is shown in a
terminal. It also shows only a small part of what the three repositories can
do: pgdb's content search does not appear at all, while the API's search
covers only course titles and summaries.

## The issue

### 1. Content search is not demonstrated, and its service does not exist

pgdb can already search inside lessons — by keyword and by meaning — down to
the page, slide or second of a video. Two parts do not exist yet: a program
that indexes the lessons, and a small search service. `commons` describes
content search as a separate service, so it should run beside the API, not
inside it, with its own database.

Two conditions from the discussion shape any such service:

- It needs **its own short-lived service credential**, not the forum's token
  and not a user role. A shared token turns the permission filter into a
  convention.
- It should **fail closed** when Core is unreachable, rather than falling
  back to apparently public results, because a run suspended a minute ago is
  exactly the case that fallback gets wrong.
- Matching results for 12 sample lessons is evidence the filter works. It is
  not evidence about a revoked permission or an outage, and a demonstration
  alone will not show those cases; they need explicit checks.

The headline value of the demo is that one query gives a visitor, a learner
and staff different results, and every hit returned is one that caller can
really open — so a single demonstration shows the work of all three teams.

### 2. Two things are needed from the API

- **A service token for search**, like the one the forum has.
- **An internal call that returns a run's settings**: status, access mode and
  audience, start, current revision, course and organisation. Today
  `GET /internal/runs/{run}/scope` returns only ids and names, which is not
  enough for search to copy a run's settings or to recheck its hits.

### 3. Finishing a course fails with rbac on

When a learner finishes the last lesson, their enrolment cannot move to
`completed`. The discussion on the issue is explicit that this refusal is
the policy doing its job: self-update of an enrolment is limited to
`enrolled` and `withdrawn`, so setting `completed` directly should be
refused. The suggested fix is a **narrow checked transition** in the style
of the already-merged enrolment functions, with the API owning the intent.
`completed` and `certified` are not the same event and should remain
separate.

## Suggested rectification

### Search credential and run scope (`api/`)

- Add a `search` service credential alongside `forum` and `content` in
  `SERVICE_TOKENS`, with a per-call allow-list in both directions: the
  search token may read run scope but must not post notices, and the forum
  token must not use search-only calls.
- Extend `GET /internal/runs/{run}/scope` to also return `status`,
  `access_mode`, `access_audience`, `starts_at` and `current_rev`, keeping
  the existing `run`/`course`/`org` references for the forum.
- Add a batch form, `GET /internal/runs/scope?ids=...`, returning the same
  settings for several runs in one call (with a sensible cap, and unknown
  ids omitted rather than failing the whole call). The indexer needs this to
  refresh its copy of run settings, and the search service needs it to
  recheck hits before answering.
- No new permissions endpoint is needed: the search service can forward the
  caller's own token to the existing `GET /users/me/permissions` on every
  request and keep nothing.

### Checked completion transition (`pgdb/`, `api/`, `rbac/`)

- In pgdb (which owns Core's migrations), add a `complete_self`-style
  function next to `enrol_self`/`withdraw_self`: security-definer, caller
  taken from `commons.user_id`, own enrolment only, enrolment must be
  `enrolled`, and — when completion is claimed on the basis of finished
  lessons — every non-hidden item of the current revision must have `done`
  progress. It should move the enrolment and write the audit event inside
  the function, and be executable only by `commons_app`.
- In the API, route both completion paths (finishing the last lesson, and
  the explicit complete endpoint) through that function instead of updating
  the enrolment row directly. Explicit completion with
  `mark_items_done=false` should keep its current meaning: the learner's
  stated intent to complete with items left as they are.
- In rbac, keep the policy as it is. A regression check should assert both
  halves: a direct learner update to `completed` is refused, and the checked
  function succeeds for the learner's own enrolment.
- Certification stays separate: queuing `certificate.issue` remains a
  distinct step after completion, judged by the worker.

### Search service and indexer (`pgdb/`)

Suggested home: a small Go module under `pgdb/src/search/service/`, beside
the search schema it serves, with two commands:

- **Indexer** — for one run revision: ask Core for the run's settings and
  store them with `search_run_put()`; write items, units and chunks from the
  revision manifest and item texts; mark the index succeeded. For the
  demonstration, reading a local manifest and text files is acceptable,
  provided it is presented honestly, with the S3-bundle path as the hosted
  form.
- **Search service** — `POST /search`:
  1. Ask Core for the caller's permissions on every request (forwarding the
     caller's token) and refuse a suspended caller. Signed-out callers hold
     no permissions. Never cache the answer.
  2. Search keyword and vector indexes through the two search functions
     only, so the database-side access filter applies.
  3. Before answering, recheck the hit runs against Core's fresh settings
     (batch scope call, search's own token) and drop anything whose status,
     access or revision changed since search's copy. The copy narrows the
     search; Core has the last word.
  4. If Core cannot be asked or rechecked, **fail closed**: return 503 with
     no results. There should be no fallback to public-only searching.
  5. Return hits grouped by item, with the anchor (page, slide, video time)
     and a snippet capped at 200 characters.

To support step 3, the search functions should also return each item's
`teaser`, `preview`, `hidden` flags and start time, so the service can redo
the decision table against fresh scope instead of trusting its copy.

Embedding should be swappable: a deterministic local embedder is enough for
a labelled offline prototype, while a real model should be configurable by
endpoint and model id/version — with indexer and service always agreeing.

### Search page (`ui/`)

- Add a `/search` page that posts the query to the search service
  (`VITE_SEARCH_URL`), forwarding the signed-in token, and renders hits by
  item with their anchors.
- The page must distinguish three outcomes: results, an honest empty list
  ("nothing you may open matches"), and the fail-closed error (shown as an
  error, with no results presented as if they were a match).
- Without the search service configured, the page should say so plainly
  while course search continues to work.

## Suggested demonstration

1. Same query as visitor, learner and staff: the visitor sees public/teaser
   items only, the learner also sees enrolled items, staff see the rest.
2. Finish the last lesson as the learner: the enrolment completes (under
   rbac), the audit log shows it, and certification remains a separate,
   visible follow-up.
3. Suspend the run in Core and repeat the search: hits disappear for
   visitor and learner even though search's copy is stale, while staff may
   still see them.
4. Stop Core and repeat: search refuses with no results, rather than
   showing public items.
5. Open the search page in the UI and repeat step 1 signed in and out.

## Decisions to confirm (not part of this suggestion)

- The production embedding model (the vector column is fixed at 1024
  dimensions), and whether old revisions stay searchable during reindexing.
- How search receives content changes in hosting, its network paths, and
  its place in the infrastructure plan.
- `commons` confirmation of the run-settings copy in `search_run` and of
  search as a Core caller with its own credential.
