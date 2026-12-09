# 11. A visitor who is not signed in reads an open Run

## Actors

- Visitor (no account, not signed in)
- CDN (serves the public copy)
- Worker (publishes the public copy, earlier)

## Preconditions

- The Run has `access_mode` `open` and `access_audience` `all`, and its
  status is `scheduled`, `enrolling`, `running`, `closed` or `archived`.
  A `draft`, `submitted` or `suspended` Run is not public.
- A worker has published the Run to `public/runs/<run_id>/<rev_no>/` in the
  private bucket in ap-south-1. Only the CDN reads that bucket.

## Main flow

1. The visitor opens the catalogue. Every Run shows its teasers: Course summary,
   outline, and items flagged `teaser`.
2. The visitor opens the Course page. It lists the current Runs (status
   `scheduled`, `enrolling` or `running`), and the archive.
3. The visitor opens an open Run. The page and the items are served by the CDN
   from the public copy of `current_rev`. No signed URL, no schedule gating.
4. Content is read-only. The visitor can read every item, in any order.
5. Actions that need an identity (attempts, forum posts, certificates) show a
   prompt to sign in and enrol.

## Alternative and failure flows

- **Run is `preview`, audience `all`.** Only items flagged `preview`, plus the
  teasers, are served. Other items show the teaser and an enrol prompt.
- **Run is `closed`.** The visitor sees the teasers only. Items return "not
  available", never the content.
- **Audience is `run_auditor`.** The visitor is asked to sign in. Every signed-in
  User holds the default `run_auditor` grant, so they can then read it.
- **A hot-fix is published.** The new revision has a new path. The
  `current_rev` pointer and catalogue pages have a short cache lifetime, so the
  visitor sees the fix soon.
- **Run suspended after the visitor opened it.** New requests fail once the
  public copy is removed and the CDN cache is purged (scenario 12).
- **Abuse or heavy traffic.** Rate limits at the edge. Cost and limits are
  future (see [future.md](../future.md)).

## Data touched

- Course, Run (read), `run.revisions` (read `current_rev`, manifest flags
  `teaser` and `preview`)
- No User, Consent or Attempt rows are created. The visitor is anonymous.
- Edge logs only, kept in India (CERT-In). No personal data beyond the IP.

## Compliance notes

- Public content holds no personal data and no answer keys.
- WCAG 2.1 AA applies to the public copy too.
- IP addresses in edge logs are personal data. Keep them under the log
  retention rules, with no extra profiling and no tracking cookies.

## Open questions

- None at present. See [data-model.md](../data-model.md).
