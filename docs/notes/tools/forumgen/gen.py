"""Generate src/forum/api/api.json (OpenAPI 3.2.0) from docs/forum/api.md.

Run: PYTHONDONTWRITEBYTECODE=1 python -I docs/notes/tools/forumgen/gen.py <output path>
Uses common.py of ../apigen. See docs/notes/forum-api-json-build.md.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "apigen"))

from common import S, P, R, H, rid, PROBLEMS  # noqa: E402
from fschemas import (build_schemas, THREAD_EX, REPLY_EX, ATT_EX, EVENT_EX, USER_EX,  # noqa: E402
                     THREAD, REPLY, ATT, OTTER, RUN_EX)

INFO = """\
HTTP API of the forum service, served at `/forum/api/v1` (assumed).

**Status: draft.** Described from `docs/forum/api.md`, which is the authority
for paths, bodies, statuses, permissions and rules. The data model is
`docs/forum/data-model.md`. Items marked assumed there are assumed here.

**One service, five thread types.** Discussions, reports on posts, content
problem reports, grievances and internal notes (a proposed type) share one
thread shape. Visibility, who handles a thread, deadlines and retention are set
per type, and a thread is private by default. A thread the caller may not see is
a `404`, never a `403`.

**Same conventions as the platform API** (`src/API/api.json`): JSON in and out,
`snake_case`, RFC 9457 problems with the same `type` base, IST (`+05:30`)
timestamps, cursor paging without totals, `POST .../search`, `Idempotency-Key`
on creates, `If-Match` on `PATCH`.

**Users.** A User appears as `{id, display_name}`. The forum never returns a
legal name.

**Authentication.** The same OIDC bearer token as the platform. The forum asks
the platform what the caller may do (`GET /users/me/permissions`) and enforces it
in its database with row-level security. `x-permission` gives the permission an
operation needs, as in the platform API. Calls from the platform use a
client-credentials token (`service`).

**Operation extensions.** `x-permission`, `x-idempotency` (`optional-key`,
`safe` or `idempotent`) and `x-if-match` (`required` or `none`), as in the
platform API.

**Placeholders.** The server URL, the problem type base
`https://commons.example/problems/`, the OIDC and token URLs, the contact and the
licence are placeholders, fixed before release.
"""

TAGS = [
    ("Threads", "Threads of every type.", "Create, read, search and handle threads of every type."),
    ("Replies", "Replies in a thread.", "Replies, including internal replies that only handlers see."),
    ("Attachments", "Files on threads and replies.", "Files, scanned before they are served (assumed)."),
    ("Reference", "Types and the caller's abilities.", "Thread types and what the caller may create and handle."),
    ("Internal", "Calls from the platform.", "Service to service. Not for browsers."),
]

TITLES = {
    400: ("malformed-request", "Malformed request"), 401: ("unauthenticated", "Unauthenticated"),
    403: ("forbidden", "Forbidden"), 404: ("not-found", "Not found"),
    412: ("precondition-failed", "Precondition failed"), 413: ("upload-too-large", "Upload too large"),
    415: ("unsupported-media-type", "Unsupported media type"),
    422: ("validation", "Validation failed"), 428: ("precondition-required", "Precondition required"),
    429: ("rate-limited", "Rate limited"), 500: ("internal", "Internal error"),
}
DESC = {
    400: "The body is not valid JSON, or a header is malformed.",
    401: "No token, or the token is invalid or expired. Carries `WWW-Authenticate: Bearer`.",
    403: "Signed in and the resource is visible, but the permission is missing.",
    404: "The thread, reply or attachment does not exist, or the caller may not see it.",
    412: "`If-Match` does not match the current `ETag`.",
    413: "The declared size is over the limit.",
    415: "The `Content-Type` is not one the endpoint takes.",
    422: "The body or query fails validation. `errors` lists `{pointer, message}`.",
    428: "`If-Match` is missing.",
    429: "Carries `Retry-After`.",
    500: "Unexpected. Only the `request_id` is useful.",
}


def problem(status, slug=None, title=None, detail=None, extra=None):
    s, t = TITLES.get(status, (slug, title))
    slug = slug or s
    p = {"type": PROBLEMS + slug, "title": title or t, "status": status,
         "detail": detail or DESC.get(status, ""), "instance": "/forum/api/v1/threads",
         "request_id": rid(slug + str(status))}
    if status == 422:
        p["errors"] = [{"pointer": "/title", "message": "must not be empty"}]
    if extra:
        p.update(extra)
    return p


def problem_response(status):
    headers = {"X-Request-Id": H("XRequestId")}
    if status == 401:
        headers["WWW-Authenticate"] = {"schema": {"type": "string"}, "example": 'Bearer error="invalid_token"'}
    if status == 429:
        headers["Retry-After"] = {"schema": {"type": "integer", "minimum": 1}, "example": 30}
    return {"description": DESC[status], "headers": headers,
            "content": {"application/problem+json": {"schema": S("Problem"), "example": problem(status)}}}


def components():
    return {
        "schemas": build_schemas(),
        "responses": {"Problem%d" % c: problem_response(c) for c in DESC},
        "parameters": {
            "Thread": {"name": "thread", "in": "path", "required": True,
                       "description": "A thread: its UUID, or its reference such as `GRV-2026-000012`.",
                       "schema": {"oneOf": [S("Uuid"), S("ThreadRef")]}, "example": "GRV-2026-000012"},
            "Id": {"name": "id", "in": "path", "required": True, "schema": S("Uuid"),
                   "description": "A UUID.", "example": REPLY},
            "Cursor": {"name": "cursor", "in": "query", "schema": S("Cursor"),
                       "description": "The `next_cursor` of the previous page. Absent for the first page."},
            "Limit": {"name": "limit", "in": "query",
                      "schema": {"type": "integer", "minimum": 1, "maximum": 100, "default": 20},
                      "description": "Page size. Above the maximum gets `422 validation`."},
            "IdempotencyKey": {"name": "Idempotency-Key", "in": "header", "schema": S("Uuid"),
                               "description": "A client-made UUID. Optional. Kept 24 hours, scoped to the caller. Reuse with another body gets `422 idempotency-key-reuse`; a retry in flight gets `409 idempotency-in-progress`.",
                               "example": "3f2b8c1d-6e4a-4b7f-9c0d-1a2b3c4d5e6f"},
            "IfMatch": {"name": "If-Match", "in": "header", "required": True,
                        "schema": {"type": "string", "minLength": 1},
                        "description": "The strong `ETag` as last read. Missing gets `428`, stale gets `412`.",
                        "example": '"t-4"'},
            "XRequestId": {"name": "X-Request-Id", "in": "header", "schema": {"type": "string"},
                           "description": "Optional. Kept if 8 to 64 characters of `[A-Za-z0-9_-]`, else replaced.",
                           "example": "01JF7X2Q9N3V8R6T4K5M0P1C2D"},
            "QType": {"name": "type", "in": "query", "schema": S("ThreadType"), "description": "Only this type."},
            "QRun": {"name": "run", "in": "query", "schema": {"type": "string"},
                     "description": "A Run id or `ccc-rrr`.", "example": "a3f-0b2"},
            "QStatus": {"name": "status", "in": "query", "schema": S("ThreadStatus"), "description": "Only this status."},
            "QMine": {"name": "mine", "in": "query", "schema": {"type": "boolean"},
                      "description": "Only threads the caller started."},
            "QAssigned": {"name": "assigned_to_me", "in": "query", "schema": {"type": "boolean"},
                          "description": "Only threads assigned to the caller."},
            "QOverdue": {"name": "overdue", "in": "query", "schema": {"type": "boolean"},
                         "description": "Only open threads past `due_at`."},
            "QText": {"name": "q", "in": "query", "schema": {"type": "string", "minLength": 1},
                      "description": "Case-insensitive text match on title and body."},
            "QCapRun": {"name": "run", "in": "query", "schema": {"type": "string"},
                        "description": "A Run id or `ccc-rrr`. Absent means the platform.", "example": "a3f-0b2"},
        },
        "headers": {
            "XRequestId": {"description": "The request id, kept or replaced.", "schema": {"type": "string"},
                           "example": "01JF7X2Q9N3V8R6T4K5M0P1C2D"},
            "ETag": {"description": "A strong ETag. Send it as `If-Match` on `PATCH`.",
                     "schema": {"type": "string"}, "example": '"t-4"'},
            "Location": {"description": "The URL of the created resource.", "schema": {"type": "string"},
                         "example": "/forum/api/v1/threads/" + THREAD},
        },
        "securitySchemes": {
            "oidc": {"type": "openIdConnect",
                     "openIdConnectUrl": "https://id.commons.example/realms/commons/.well-known/openid-configuration",
                     "description": "The platform's OIDC issuer (placeholder URL). Scopes are not used."},
            "bearer": {"type": "http", "scheme": "bearer", "bearerFormat": "JWT",
                       "description": "The access token from the OIDC issuer."},
            "service": {"type": "oauth2", "description": "Client credentials, for the platform's calls to the forum.",
                        "flows": {"clientCredentials": {
                            "tokenUrl": "https://id.commons.example/realms/commons/protocol/openid-connect/token",
                            "scopes": {"forum.erase": "Report an erasure to the forum."}}}},
        },
    }


def content(schema, example, media="application/json"):
    return {media: {"schema": S(schema) if isinstance(schema, str) else schema, "example": example}}


def ok_response(desc, schema, example, headers=None, media="application/json"):
    h = {"X-Request-Id": H("XRequestId")}
    h.update(headers or {})
    return {"description": desc, "headers": h, "content": content(schema, example, media)}


def conflict(slug, desc, extra=None):
    return {"description": desc, "headers": {"X-Request-Id": H("XRequestId")},
            "content": {"application/problem+json": {"schema": S("Problem"),
                                                     "example": problem(409, slug, slug.replace("-", " ").capitalize(), desc, extra)}}}


def op(method, path, oid, tag, summary, desc, perm, *, params=(), body=None, body_example=None,
       body_media="application/json", ok=200, ok_resp=None, idem=False, ifmatch=False,
       safe=False, auth="user", errors=None, no404=False):
    """Build one operation. `errors` maps a status to an inline response, or lists extra statuses."""
    ps = [P(p) for p in params]
    if idem:
        ps.append(P("IdempotencyKey"))
    if ifmatch:
        ps.append(P("IfMatch"))
    ps.append(P("XRequestId"))
    o = {"operationId": oid, "tags": [tag], "summary": summary, "description": desc,
         "parameters": ps, "x-permission": perm,
         "x-idempotency": "optional-key" if idem else ("safe" if safe or method == "get" else "idempotent"),
         "x-if-match": "required" if ifmatch else "none"}
    if body:
        o["requestBody"] = {"required": True, "content": {body_media: {"schema": S(body), "example": body_example}}}
    r = {str(ok): ok_resp}
    codes = [401] if auth == "user" else [401, 403]
    if auth == "user":
        codes.append(403)
    if body:
        codes += [400, 415, 422]
    elif any(p.startswith("Q") or p in ("Limit", "Cursor") for p in params):
        codes.append(422)
    if not no404 and any(p in ("Thread", "Id") for p in params):
        codes.append(404)
    if ifmatch:
        codes += [412, 428]
    codes += [429, 500]
    for c in sorted(set(codes)):
        r[str(c)] = {"$ref": "#/components/responses/Problem%d" % c}
    for c, v in (errors or {}).items():
        r[str(c)] = v
    o["responses"] = dict(sorted(r.items()))
    if auth == "user":
        o["security"] = [{"oidc": []}, {"bearer": []}]
    elif auth == "service":
        o["security"] = [{"service": ["forum.erase"]}]
    return method, path, o


PAGE_EX = {"items": [THREAD_EX], "next_cursor": "eyJrIjoiLi4uIn0"}


def build_paths():
    TR = {"Thread": None}
    ops = [
        op("post", "/threads", "createThread", "Threads", "Create a thread",
           "Starts a thread of any type. What the caller needs depends on the type: `post.create` on the Run for a discussion, `post.read` for a report on a post, `content.read` for a content report, a sign-in for a grievance, `note.write` within the audience for a note. The forum asks the platform for the Run's Course and Org. `target` is required for `post_report` and forbidden for the others. `audience` is required for `staff_note` and forbidden for the others.",
           "by type (data-model.md, Who may do what)", body="CreateThread",
           body_example={"type": "grievance", "title": "Wrong name on my certificate",
                         "body": "My certificate shows a spelling mistake."},
           ok=201, idem=True,
           ok_resp=ok_response("The new Thread.", "Thread", THREAD_EX,
                               {"ETag": H("ETag"), "Location": H("Location")}),
           errors={409: conflict("idempotency-in-progress", "A request with the same `Idempotency-Key` is still being processed."),
                   422: {"$ref": "#/components/responses/Problem422"}}),
        op("get", "/threads", "listThreads", "Threads", "List threads the caller can see",
           "A limited subset of the search filters, for bots and `curl`. Sorted by `-last_activity_at`. Paged, no totals. Filters apply inside what the caller may see.",
           "any signed-in User; rows by type", params=["QType", "QRun", "QStatus", "QMine", "QAssigned", "QOverdue", "QText", "Limit", "Cursor"],
           ok_resp=ok_response("A page of Threads.", "ThreadPage", PAGE_EX)),
        op("post", "/threads/search", "searchThreads", "Threads", "Search threads the caller can see",
           "The search of api.md section 1, over threads. Filter fields: `type`, `status`, `run`, `org`, `course`, `author`, `assignee` (`me` is accepted), `created_at`, `due_at`, `last_activity_at`, `overdue` and `q`. Sort: `-last_activity_at` (default), `due_at`, `-created_at`. Read-only, so it takes no `Idempotency-Key`.",
           "any signed-in User; rows by type", body="ThreadSearch",
           body_example={"filter": {"type": "grievance", "overdue": True}, "sort": ["due_at"], "limit": 20},
           ok_resp=ok_response("A page of Threads.", "ThreadPage", PAGE_EX), safe=True),
        op("get", "/threads/{thread}", "getThread", "Threads", "Read a thread",
           "A `404` if the caller may not see it.", "by type (data-model.md)", params=["Thread"],
           ok_resp=ok_response("The Thread.", "Thread", THREAD_EX, {"ETag": H("ETag")})),
        op("patch", "/threads/{thread}", "updateThread", "Threads", "Edit an open discussion",
           "Only the author may edit, and only a discussion that is `open`. A report, a grievance and a note are records and cannot be edited. Body is JSON Merge Patch.",
           "the author", params=["Thread"], body="UpdateThread", body_example={"body": "A better question"},
           body_media="application/merge-patch+json", ifmatch=True,
           ok_resp=ok_response("The Thread.", "Thread", THREAD_EX, {"ETag": H("ETag")}),
           errors={409: conflict("thread-closed", "The thread is no longer an open discussion.")}),
        op("post", "/threads/{thread}/status", "changeThreadStatus", "Threads", "Change a thread's status",
           "Transitions of api.md section 2.1. A handler resolves, dismisses, reopens, hides, locks or removes; the author may withdraw a report or a grievance. `resolution` is required for `resolved` and `dismissed`. Setting `in_progress` records `acknowledged_at`. A removed thread cannot change.",
           "handler of the type, or the author for `withdrawn`", params=["Thread"], body="StatusChange",
           body_example={"status": "resolved", "resolution": "The certificate was reissued."}, idem=True,
           ok_resp=ok_response("The Thread.", "Thread", THREAD_EX, {"ETag": H("ETag")}),
           errors={409: conflict("invalid-transition", "The thread is not in a state that allows this change.")}),
        op("post", "/threads/{thread}/assign", "assignThread", "Threads", "Assign a thread",
           "Sets or clears the assignee. The service checks that the assignee holds the handler permission, because the grants are in the platform.",
           "handler of the type", params=["Thread"], body="AssignBody", body_example={"assignee": OTTER}, idem=True,
           ok_resp=ok_response("The Thread.", "Thread", THREAD_EX, {"ETag": H("ETag")})),
        op("put", "/threads/{thread}/participants", "setThreadParticipants", "Threads", "Invite participants",
           "Replaces the invited participants of a private thread, at most 10. For example a staff member who gives facts on a grievance. Whom a report or grievance is about cannot be invited.",
           "handler of the type", params=["Thread"], body="ParticipantsBody", body_example={"users": [OTTER]},
           ok_resp=ok_response("The Thread.", "Thread", THREAD_EX, {"ETag": H("ETag")})),
        op("get", "/threads/{thread}/events", "listThreadEvents", "Threads", "Read a thread's history",
           "Oldest first. Written by the service, never changed. Shown to handlers, not to the author.",
           "handler of the type", params=["Thread", "Limit", "Cursor"],
           ok_resp=ok_response("A page of Events.", "EventPage", {"items": [EVENT_EX], "next_cursor": None})),
        op("get", "/threads/{thread}/replies", "listReplies", "Replies", "List the replies of a thread",
           "Oldest first. Internal replies and removed bodies are shown to handlers only.",
           "whoever sees the thread", params=["Thread", "Limit", "Cursor"],
           ok_resp=ok_response("A page of Replies.", "ReplyPage", {"items": [REPLY_EX], "next_cursor": None})),
        op("post", "/threads/{thread}/replies", "createReply", "Replies", "Reply to a thread",
           "Needs `post.create` or `post.moderate` for a discussion, `note.write` for a note, and visibility of the thread for the other types. `internal: true` is for handlers only. The thread must be `open` or `in_progress`.",
           "per type (data-model.md)", params=["Thread"], body="CreateReply",
           body_example={"body": "I have attached the scan.", "internal": False}, ok=201, idem=True,
           ok_resp=ok_response("The new Reply.", "Reply", REPLY_EX, {"Location": H("Location")}),
           errors={409: conflict("thread-closed", "The thread is not `open` or `in_progress`.")}),
        op("patch", "/replies/{id}", "updateReply", "Replies", "Edit a reply",
           "The author, of a visible reply in an open discussion. Body is JSON Merge Patch.", "the author",
           params=["Id"], body="UpdateReply", body_example={"body": "Corrected text"},
           body_media="application/merge-patch+json", ifmatch=True,
           ok_resp=ok_response("The Reply.", "Reply", REPLY_EX, {"ETag": H("ETag")}),
           errors={409: conflict("thread-closed", "The discussion is no longer open.")}),
        op("post", "/replies/{id}/status", "changeReplyStatus", "Replies", "Hide or remove a reply",
           "A moderator of a discussion, or the handler of another type. A removed reply stays removed.",
           "post.moderate, or the handler of the type", params=["Id"], body="ReplyStatusBody",
           body_example={"status": "hidden"}, idem=True,
           ok_resp=ok_response("The Reply.", "Reply", REPLY_EX),
           errors={409: conflict("invalid-transition", "A removed reply cannot change.")}),
        op("post", "/threads/{thread}/attachments", "createAttachment", "Attachments", "Attach a file",
           "Creates the record and returns a short-lived URL for one `PUT` of the file. The worker scans it. Limits (assumed): 10 MiB, five per reply, PDF, PNG, JPEG and plain text.",
           "the author of the thread or reply", params=["Thread"], body="CreateAttachment",
           body_example={"name": "scan.pdf", "content_type": "application/pdf", "size_bytes": 482113, "sha256": "a" * 64},
           ok=201, idem=True,
           ok_resp=ok_response("The Attachment and where to upload.", "AttachmentCreated",
                               {"attachment": ATT_EX, "upload": {"url": "https://files.commons.example/forum/k1?sig=abc",
                                                                  "method": "PUT", "expires_at": "2027-02-01T10:15:00+05:30"}}),
           errors={413: {"$ref": "#/components/responses/Problem413"}}),
        op("get", "/attachments/{id}", "getAttachment", "Attachments", "Read an attachment",
           "`download` is a short-lived URL, set only when the scan is `clean`. A blocked file is never served.",
           "whoever sees the thread, or the internal reply", params=["Id"],
           ok_resp=ok_response("The Attachment.", "AttachmentDetail", dict(ATT_EX, scan_status="clean", download={
               "url": "https://files.commons.example/forum/k1?sig=def", "method": "GET",
               "expires_at": "2027-02-01T10:20:00+05:30"})),
           errors={409: conflict("attachment-blocked", "The file failed the scan.")}),
        op("get", "/thread-types", "listThreadTypes", "Reference", "List the thread types",
           "The five types with their allowed statuses and deadlines. Not paged.", "any signed-in User",
           ok_resp=ok_response("The types.", "ThreadTypeList", {"items": [{
               "type": "grievance", "title": "Grievance", "ref_prefix": "GRV", "run_required": False,
               "visibility": "private", "statuses": ["open", "in_progress", "resolved", "dismissed", "withdrawn"],
               "ack_hours": 24, "due_days": 15}]})),
        op("get", "/me/capabilities", "getCapabilities", "Reference", "What the caller may create and handle",
           "For the UI, so it shows the right buttons. Not a security check: the database decides.",
           "any signed-in User", params=["QCapRun"],
           ok_resp=ok_response("The abilities.", "Capabilities",
                               {"create": ["discussion", "post_report", "content_report", "grievance"], "handle": []})),
        op("post", "/internal/erasures", "eraseForumUser", "Internal", "Report an erasure",
           "Called by the platform when it erases a User. Renames the User to `Deleted user`. Posts stay and show that name. Reports and grievances stay until their retention ends. Idempotent.",
           "service token, scope `forum.erase`", body="ErasureBody", body_example={"user": OTTER}, ok=202, auth="service",
           ok_resp={"description": "Accepted.", "headers": {"X-Request-Id": H("XRequestId")}}),
    ]
    paths = {}
    for method, path, o in ops:
        paths.setdefault(path, {})[method] = o
    return paths


def build():
    prefix = {"/forum/api/v1": None}
    doc = {
        "openapi": "3.2.0",
        "info": {"title": "Commons forum service API", "version": "1.0.0-draft", "description": INFO,
                 "contact": {"name": "Placeholder: the API owners, to be named before release"},
                 "license": {"name": "Placeholder: to be decided (the repository is MIT)",
                             "url": "https://commons.example/licence"}},
        "servers": [{"url": "https://commons.example/forum/api/v1", "name": "placeholder",
                     "description": "Placeholder host. The path prefix `/forum/api/v1` is assumed."}],
        "security": [{"oidc": []}, {"bearer": []}],
        "tags": [{"name": n, "summary": su, "description": d, "kind": "nav"} for n, su, d in TAGS],
        "paths": build_paths(),
        "components": components(),
    }
    return doc


def main():
    out = sys.argv[1]
    text = json.dumps(build(), indent=2, ensure_ascii=False) + "\n"
    with open(out, "w", encoding="utf-8") as f:
        f.write(text)
    print("wrote", out, len(text), "bytes")


if __name__ == "__main__":
    main()
