"""Generate src/API/api.json (partial: info, servers, security, tags, schemas, security schemes).

Run: $S/tools/venv/bin/python -I $S/scripts/apigen/gen.py <output path>
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from schemas import build_schemas  # noqa: E402
from components import parameters, headers, responses, examples  # noqa: E402
from paths import build_paths  # noqa: E402

INFO_DESCRIPTION = """\
HTTP API of the Commons MOOC platform, served at `/api/v1`.

**Status: draft.** Every endpoint of `docs/api.md` section 5 is described,
except the internal gated-auth endpoint of flow 3, which is not public. Open
points are in `docs/notes/api-json-assumptions.md`.

**Operation extensions.** `x-permission` gives the permission the call checks,
as in api.md section 5. `x-idempotency` is `optional-key` (takes an optional
`Idempotency-Key`), `safe` (read-only) or `idempotent` (safe to retry as is).
`x-if-match` is `required` when the call needs `If-Match`, else `none`.

**Sources.** `docs/api.md` is the authority for paths, bodies, headers, status
codes, permissions, problem types, enums and flows. `docs/data-model.md` is the
authority for entity fields, types and enums. Choices the documents leave open
are listed in `docs/notes/api-json-assumptions.md`.

**Format.** JSON (`application/json`) in and out. `PATCH` takes JSON Merge Patch
(`application/merge-patch+json`, RFC 7396). Errors are RFC 9457 problem details
(`application/problem+json`). Field names are `snake_case`.

**Time.** Output instants are ISO 8601 with the IST offset `+05:30`. Input must
carry an explicit offset (`Z` and others are accepted and converted); input
without one gets `422 validation`. Dates are `YYYY-MM-DD`. Durations are ISO
8601 (`PT15M`).

**Ids.** UUIDs in lowercase. A Course is addressed by UUID or `slug`, a Run by
UUID or `ccc-rrr`, an item by `ccc-rrr-ii`, a role by `name`, a setting by
`key`. A reference to another object is an object (`{"id": ...}`) in
responses and a scalar id in request bodies.

**Pagination.** Collections are paged with an opaque `cursor` and `limit`
(default 20, assumed). The maximum is the `page_size_max` setting, which can
never exceed the fixed ceiling of 100. A larger `limit` gets `422 validation`,
and the problem carries the current maximum. Pages are
`{"items": [...], "next_cursor": ...}`; `next_cursor` is null on the last page.
There are no totals. Lists sort by `-created_at` unless the call says
otherwise. Cursors are signed, expire, and are bound to their filter and sort;
for lists that are not public they are also bound to the caller. One query
returns at most `anonymous_result_cap` rows (anonymous) or
`signed_in_result_cap` rows over all its pages; then `truncated` is true.

**Unbounded queries.** A caller whose grants give `query.unbounded` at the
scope of the list (the `unbounded_reader` role) skips the result caps and may
send a larger `limit` or `limit=all`. A page then holds at most 10,000 rows
(assumed), and `limit=all` gives pages of that size. Each such query is
audited (`query.unbounded`). It needs a sign-in within `unbounded_max_age`
(3600 seconds, assumed), else `401 reauthentication-required` with
`max_age` set to that value.

**Search.** `POST .../search` takes `{"filter", "sort", "limit", "cursor"}`.
Filters support equality, `{"in": [...]}`, ranges (`gte`, `lte`, `gt`, `lt`)
and `q`. A leading `-` in `sort` means descending. An unknown field or
operator gets `422 validation`.

**Concurrency.** Users (own), Orgs, Courses, Runs, Roles and Settings carry a
strong `ETag`. `PATCH` and `PUT` on them need `If-Match`: `428` when missing,
`412` when stale. State actions take no `If-Match`.

**Jobs.** Slow work runs in a worker and is tracked by a Job. Calls that only
start work return `202` with the Job and a `Location`. Run creation returns
`201` with the Run and a `job` member (`repo.create`). Run `suspend`, `restore`
and a `PATCH` that changes access return `200` with the Run and a `job`
member; this rests on section 7 point 17, not yet confirmed (assumed).

**Retries.** Create, Job-starting and action `POST`s take an optional
`Idempotency-Key` (a client UUID, caller-scoped, kept 24 hours). Reuse with a
different body gets `422 idempotency-key-reuse`; a retry while the first is in
flight gets `409 idempotency-in-progress`.

**Request ids.** Every response carries `X-Request-Id`. A client value of 8 to
64 characters of `[A-Za-z0-9_-]` is kept; any other is replaced.

**Authentication and permissions.** Tokens come from the platform's OIDC
issuer (authorization code flow with PKCE) and are sent as `Authorization:
Bearer <JWT>`. OAuth scopes are not used: every security requirement lists no
scopes. Access is decided per call by the caller's role grants, which give
permissions at a scope (run, course, org, platform; a grant at a containing
scope applies). The permission each operation checks is given in its
description and in `x-permission`. Calls that allow anonymous callers list an
empty requirement `{}`. A resource the caller may not see gets `404`, never
`403`.

**Placeholders.** The server URL, the problem type base
`https://commons.example/problems/`, the OIDC discovery URL, the contact and
the licence are placeholders, fixed before release.
"""

TAGS = [
    ("Users", "The caller's profile, on-boarding, notices and erasure; other Users.",
     "The caller's own User (`/users/me`), on-boarding, notices and erasure, and reads and actions on other Users."),
    ("Consents", "The append-only consent ledger of the caller.",
     "Consent state per purpose and the consent history of the caller."),
    ("Roles", "Named sets of permissions.", "Roles, addressed by `name`."),
    ("Role grants", "Grants of roles to Users at a scope.",
     "Grants of a role to a User at a run, course, org or platform scope. Never deleted; ended by setting `valid_to`."),
    ("Orgs", "HEIs and partners.", "Orgs and their updates."),
    ("Catalogue", "Public listing and search of Courses.",
     "Public catalogue reads: Courses with their current Runs, by Org, list or search. "
     "These endpoints rest on section 7 point 16, not yet confirmed (assumed)."),
    ("Courses", "Course identity.", "Course create, read and update. A Course owns no content."),
    ("Runs", "Runs and their life cycle.",
     "Runs of a Course: create, read, update, and the state actions submit, approve, reject, archive, suspend and restore."),
    ("Uploads", "Multipart uploads through the API.",
     "Uploads of content bundles and question banks, in parts with `Content-Digest`."),
    ("Revisions", "The append-only revision list of a Run, and its schedule.",
     "Revisions from an upload, a forge commit or a schedule change, and the Run's current schedule."),
    ("Question banks", "Versioned question banks of a Course.",
     "Question bank uploads and versions. Questions and answer keys are never returned."),
    ("Content", "The outline and item reads of a Run.",
     "The outline of a Run and reads of items and their files, decided by the flow 3 table."),
    ("Enrolments", "Enrolment, progress and certificates.",
     "Self-enrolment, the caller's Enrolments, withdrawal, progress per item and the certificate."),
    ("Jobs", "Status of asynchronous work.", "Jobs started by uploads, revisions, takedowns and other actions."),
    ("Settings", "Platform settings.", "Platform settings, addressed by `key`."),
    ("Audit", "The append-only audit log.", "Search and list of audit events."),
    ("Health", "Liveness.", "Health check for load balancers."),
]


def build():
    doc = {
        "openapi": "3.2.0",
        "info": {
            "title": "Commons MOOC platform API",
            "version": "1.0.0-draft",
            "description": INFO_DESCRIPTION,
            "contact": {"name": "Placeholder: the API owners, to be named before release"},
            "license": {"name": "Placeholder: to be decided (the repository is MIT)",
                        "url": "https://commons.example/licence"},
        },
        "servers": [{
            "url": "https://commons.example/api/v1",
            "name": "placeholder",
            "description": "Placeholder host. The path prefix `/api/v1` is fixed.",
        }],
        "security": [{"oidc": []}, {"bearer": []}],
        "tags": [{"name": n, "summary": su, "description": d, "kind": "nav"} for n, su, d in TAGS],
        "paths": build_paths(),
        "components": {
            "schemas": build_schemas(),
            "responses": responses(),
            "parameters": parameters(),
            "examples": examples(),
            "headers": headers(),
            "securitySchemes": {
                "oidc": {
                    "type": "openIdConnect",
                    "openIdConnectUrl": "https://id.commons.example/realms/commons/.well-known/openid-configuration",
                    "description": "The platform's OIDC issuer (placeholder URL). Authorization code flow with PKCE. Scopes are not used; permissions come from role grants.",
                },
                "bearer": {
                    "type": "http",
                    "scheme": "bearer",
                    "bearerFormat": "JWT",
                    "description": "The access token from the OIDC issuer, as `Authorization: Bearer <JWT>`. Claims used: `sub`, `email`, `email_verified`, `name`, `auth_time`. Scopes are not used.",
                },
            },
        },
    }
    prune_examples(doc)
    return doc


def prune_examples(doc):
    """Keep only the shared examples that some operation references."""
    text = json.dumps(doc["paths"])
    ex = doc["components"]["examples"]
    for name in list(ex):
        if '"#/components/examples/%s"' % name not in text:
            del ex[name]


def main():
    out = sys.argv[1]
    text = json.dumps(build(), indent=2, ensure_ascii=False) + "\n"
    with open(out, "w", encoding="utf-8") as f:
        f.write(text)
    print("wrote", out, len(text), "bytes")


if __name__ == "__main__":
    main()
