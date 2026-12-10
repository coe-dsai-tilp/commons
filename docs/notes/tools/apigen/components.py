"""Reusable parameters, headers, problem responses, media types and examples."""
import copy
import json
import os

from common import API, PROBLEMS, S, P, MT, EX, H, rid

HERE = os.path.dirname(os.path.abspath(__file__))
with open(os.path.join(HERE, "objects.json"), encoding="utf-8") as f:
    OBJ = json.load(f)  # api.md section 3 examples, repaired to validate (see notes)


def obj(name):
    return copy.deepcopy(OBJ[name])


def _p(name, where, schema, description, required=False, example=None):
    p = {"name": name, "in": where, "description": description, "schema": schema}
    if required or where == "path":
        p["required"] = True
    if example is not None:
        p["example"] = example
    return p


def _path(name, schema, description, example):
    return _p(name, "path", schema, description, True, example)


def _q(name, schema, description, example=None, required=False):
    return _p(name, "query", schema, description, required, example)


def parameters():
    uuid = S("Uuid")
    return {
        # Headers
        "IdempotencyKey": _p("Idempotency-Key", "header", uuid,
                             "A client-made UUID. Optional. The server keeps the key, scoped to the caller, and the response for 24 hours. "
                             "A retry with the same key and body gets the stored response; a different body gets `422 idempotency-key-reuse`; "
                             "a retry while the first is running gets `409 idempotency-in-progress`.",
                             example="3f2b8c1d-6e4a-4b7f-9c0d-1a2b3c4d5e6f"),
        "IfMatch": _p("If-Match", "header", {"type": "string", "minLength": 1},
                      "The strong `ETag` of the resource as last read. Missing gets `428 precondition-required`; stale gets `412 precondition-failed`.",
                      True, '"r-7"'),
        "Accept": _p("Accept", "header", {"type": "string"},
                     "Send `application/json` to get `200` with JSON instead of the `302` redirect. "
                     "Documented for clients; OpenAPI tools ignore a header parameter named `Accept`.",
                     example="application/json"),
        "XRequestId": _p("X-Request-Id", "header", {"type": "string"},
                         "Optional request id. Kept if it is 8 to 64 characters of `[A-Za-z0-9_-]`, else replaced by the server's own. "
                         "Echoed in the response header and in problems.",
                         example="01JF7X2Q9N3V8R6T4K5M0P1C2D"),
        "ContentDigest": _p("Content-Digest", "header",
                            {"type": "string", "pattern": "^sha-256=:[A-Za-z0-9+/]{43}=:$"},
                            "RFC 9530 digest of the part bytes: `sha-256=:<base64 of the SHA-256>:`. Missing gets `422 validation`; "
                            "bytes that do not match get `422 digest-mismatch`.",
                            True, "sha-256=:X48E9qOokqqrvdts8nOJRJN3OWDUoyWxBf7kbu9DBPE=:"),
        # Paging
        "Cursor": _q("cursor", S("Cursor"), "The `next_cursor` of the previous page. Absent for the first page."),
        "Limit": _q("limit", S("Limit"), "Page size, 1 to `page_size_max` (at most 100). Default 20 (assumed). Above the maximum gets `422 validation`, and the problem carries the current maximum. "
                    "Holders of `query.unbounded` may send a larger value or `all`, which this schema does not express; see the API description.", 20),
        # Path
        "UserId": _path("id", uuid, "The User id.", "6f1c2b7e-4a9d-4c51-8e3f-1b2a3c4d5e6f"),
        "NoticeId": _path("id", uuid, "The Notice id.", "65659145-569b-494b-967d-06e685509c2d"),
        "OrgId": _path("id", uuid, "The Org id.", "5b0e8f3a-2c1d-4e5f-8a9b-0c1d2e3f4a5b"),
        "GrantId": _path("id", uuid, "The Role grant id.", "38d88986-b717-4a6b-bfaf-fb84349922d0"),
        "UploadId": _path("id", uuid, "The Upload id.", "7a3c1e5f-9b2d-4f6a-8c0e-2d4f6a8c0e1b"),
        "JobId": _path("id", uuid, "The Job id.", "4c8e2a6f-0b3d-4e7a-9c1f-5b9d3e7a1c2f"),
        "EnrolmentId": _path("id", uuid, "The Enrolment id.", "8b4d0f2a-6c8e-4a1b-9d3f-7e5c3a1b9d0f"),
        "CourseKey": _path("course", S("CourseKey"), "The Course UUID or `slug`. The 3-hex `code` is not accepted.", "intro-signals"),
        "RunKey": _path("run", S("RunKey"), "The Run UUID or short form `ccc-rrr`.", "a3f-0b2"),
        "RunCode": _path("rrr", S("HexCode"), "The Run `code` inside the Course.", "0b2"),
        "ItemIdPath": _path("item_id", S("ItemId"), "The item id `ccc-rrr-ii`.", "a3f-0b2-07"),
        "RevNo": _path("rev_no", {"type": "integer", "format": "int32", "minimum": 1}, "The revision number.", 3),
        "RoleNamePath": _path("name", S("RoleName"), "The role name.", "course_moderator"),
        "BankName": _path("name", S("Slug"), "The question bank name. Follows the slug pattern.", "week-quizzes"),
        "VersionNo": _path("version_no", {"type": "integer", "format": "int32", "minimum": 1}, "The bank version number.", 2),
        "SettingKey": _path("key", S("SettingKey"), "The setting key.", "upload_part_size"),
        "PartNumber": _path("n", {"type": "integer", "format": "int32", "minimum": 1},
                            "The part number, 1 to `parts_total`. Outside that range gets `422 validation`.", 1),
        # Query
        "Archive": _q("archive", {"type": "boolean", "default": False},
                      "With `true`, the Course archive: every visible Run, current and past (`scheduled`, `enrolling`, `running`, `closed`, `archived`), newest first. "
                      "Without it, current Runs only. `draft`, `submitted` and `suspended` Runs never appear.", True),
        "Include": _q("include", {"type": "string", "enum": ["manifest"]}, "With `manifest`, the revision includes its `manifest`.", "manifest"),
        "FilePath": _q("path", {"type": "string", "minLength": 1},
                       "The file path inside the item. A path that leaves the item gets `404`.", "fig1.png", True),
        "QOrg": _q("org", S("Uuid"), "Only results of this Org.", "5b0e8f3a-2c1d-4e5f-8a9b-0c1d2e3f4a5b"),
        "QRunStatus": _q("status", S("RunStatus"), "Only Runs in this status.", "submitted"),
        "QCourse": _q("course", S("CourseKey"), "Only Runs of this Course.", "intro-signals"),
        "QText": _q("q", {"type": "string", "minLength": 1}, "Case-insensitive text match on title and summary.", "signals"),
        "QUser": _q("user", S("Uuid"), "Only grants of this User.", "6f1c2b7e-4a9d-4c51-8e3f-1b2a3c4d5e6f"),
        "QRole": _q("role", S("RoleName"), "Only grants of this role.", "author"),
        "QScopeType": _q("scope_type", S("ScopeType"), "Only grants at this scope type.", "run"),
        "QScopeId": _q("scope_id", {"type": "string", "minLength": 1}, "Only grants at this scope: a UUID or the short form of a Course or Run.", "a3f-0b2"),
        "QActive": _q("active", {"type": "boolean"}, "Only grants that are active now (`true`) or not (`false`).", True),
        "QActor": _q("actor", S("Uuid"), "Only events by this User.", "0c9d4e1f-7a2b-4c3d-9e8f-5a6b7c8d9e01"),
        "QAction": _q("action", S("AuditAction"), "Only events with this action.", "revision.append"),
        "QObjectId": _q("object_id", S("Uuid"), "Only events about this object.", "2e7b9c4d-5f6a-4b8c-9d0e-1f2a3b4c5d6e"),
        "QFrom": _q("from", S("TimestampInput"), "Lower bound on `occurred_at`, inclusive (`gte`).", "2027-01-01T00:00:00+05:30"),
        "QTo": _q("to", S("TimestampInput"), "Upper bound on `occurred_at`, exclusive (`lt`).", "2027-02-01T00:00:00+05:30"),
    }


def headers():
    return {
        "Location": {"description": "Where the new resource (or the Job) is. An absolute path that includes `/api/v1` (assumed).",
                     "schema": {"type": "string", "format": "uri-reference"}},
        "ContentHostLocation": {"description": "The start URL on the content host (flow 3): `https://<content-host>/g/start?t=<token>`. The token expires in about 30 seconds.",
                                "required": True, "schema": {"type": "string", "format": "uri"}},
        "ETag": {"description": "The strong entity tag of the resource. Send it back in `If-Match`.",
                 "schema": {"type": "string"}},
        "PartETag": {"description": "The part's entity tag, as returned by the object store.", "required": True,
                     "schema": {"type": "string"}},
        "RetryAfter": {"description": "Seconds to wait before polling the Job, or before retrying (assumed unit: seconds).",
                       "schema": {"type": "integer", "minimum": 0}},
        "WWWAuthenticate": {"description": "`Bearer`, with `error=\"invalid_token\"` when a token was sent and refused, or "
                                           "`error=\"insufficient_user_authentication\", max_age=<seconds>` (RFC 9470) when a recent sign-in is needed: 300 for erasure and identity correction (assumed), the `unbounded_max_age` setting for an unbounded query.",
                            "required": True, "schema": {"type": "string"}},
        "XRequestId": {"description": "The request id of this call. Also in every problem as `request_id`.",
                       "required": True, "schema": S("RequestId")},
    }


# Problem responses: name -> (status, main slug, description, title, extra headers, extra members)
PROBLEM_RESPONSES = {
    "BadRequest": (400, "malformed-request", "Malformed request: the body is not valid JSON, or a header is malformed.", "Malformed request", [], {}),
    "Unauthenticated": (401, "unauthenticated", "No token, or the token is invalid or expired.", "Authentication required", ["WWWAuthenticate"], {}),
    "ReauthenticationRequired": (401, "reauthentication-required",
                                 "The token is refused, or its `auth_time` is older than the call allows: 300 seconds here (assumed). "
                                 "`WWW-Authenticate` carries `error=\"insufficient_user_authentication\", max_age=300`; send the user back to the issuer with `max_age=300` and retry.",
                                 "Recent sign-in required", ["WWWAuthenticate"], {}),
    "SignInRequired": (401, "sign-in-required", "The item is readable once signed in, or the token is refused.", "Sign in to read this item", ["WWWAuthenticate"], {}),
    "Forbidden": (403, "forbidden", "Signed in, but not allowed.", "Permission missing", [], {}),
    "ContentForbidden": (403, "enrolment-required", "The item is visible but not readable by the caller now.", "Enrolment required", [], {}),
    "NotFound": (404, "not-found", "The resource does not exist, or the caller may not see it.", "Not found", [], {}),
    "Conflict": (409, "idempotency-in-progress", "The request conflicts with the current state.", "Request in progress", [], {}),
    "IdentityConflict": (409, "identity-locked", "An identity field was changed after the lock, or a retry is in flight.", "Identity is locked", [], {}),
    "InvalidTransition": (409, "invalid-transition", "The resource is not in a state that allows this action.", "Not allowed in this state", [], {"missing": ["current_rev", "enrol_opens_at"]}),
    "UploadConflict": (409, "upload-incomplete", "The upload is not in a usable state.", "Upload is incomplete", [], {"missing_parts": [4, 5, 6]}),
    "EnrolmentConflict": (409, "enrolment-closed", "Enrolment is not possible now.", "Enrolment is closed", [], {}),
    "PreconditionFailed": (412, "precondition-failed", "`If-Match` does not match the current `ETag`.", "Precondition failed", [], {}),
    "ContentTooLarge": (413, "upload-too-large", "The declared `size_bytes` exceeds `upload_max_bytes`, or a part body exceeds `part_size`.", "Upload too large", [], {}),
    "UnsupportedMediaType": (415, "unsupported-media-type", "The request `Content-Type` is not one this call takes.", "Unsupported media type", [], {}),
    "UnprocessableContent": (422, "validation", "The body, the query or a header fails validation. `errors` lists `{pointer, message}`.", "Validation failed", [],
                             {"errors": [{"pointer": "/size_bytes", "message": "must be at least 1"}]}),
    "PreconditionRequired": (428, "precondition-required", "`If-Match` is missing.", "If-Match required", [], {}),
    "Gone": (410, "user-erased", "The User was erased. Seen by the erased User and by `org_admin`.", "User erased", [], {}),
    "TooManyRequests": (429, "rate-limited", "Rate limited. `Retry-After` says when to retry.", "Too many requests", ["RetryAfter"], {}),
    "InternalError": (500, "internal", "Unexpected error. Only the `request_id` is useful.", "Internal error", [], {}),
}


def problem_example(status, slug, title, extra, instance="/api/v1/runs/a3f-0b2"):
    e = {"type": PROBLEMS + slug, "title": title, "status": status, "instance": instance,
         "request_id": rid(slug)}
    e.update(extra)
    return e


def responses():
    out = {}
    for name, (status, slug, desc, title, hdrs, extra) in PROBLEM_RESPONSES.items():
        hs = {"X-Request-Id": H("XRequestId")}
        for x in hdrs:
            hs[{"WWWAuthenticate": "WWW-Authenticate", "RetryAfter": "Retry-After"}[x]] = H(x)
        out[name] = {
            "description": desc,
            "headers": hs,
            "content": {"application/problem+json": {
                "schema": S("Problem"),
                "examples": {slug: {"summary": title, "dataValue": problem_example(status, slug, title, extra)}},
            }},
        }
    return out


def media_types():
    return {}


def examples():
    """Shared object examples, from api.md section 3 (ids and hashes filled in)."""
    return {name: {"summary": "%s (api.md section 3)" % name, "dataValue": value} for name, value in OBJ.items()}
