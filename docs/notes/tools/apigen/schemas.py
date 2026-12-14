"""components.schemas for the API description."""
from common import PROBLEMS, S, nullable

UUID_RE = "^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$"
SLUG_RE = "^[a-z0-9]+(-[a-z0-9]+)*$"
DATE_RE = r"^\d{4}-\d{2}-\d{2}$"
TS_OUT_RE = r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?\+05:30$"
TS_IN_RE = r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?([Zz]|[+-]\d{2}:\d{2})$"
DURATION_RE = r"^P(\d+Y)?(\d+M)?(\d+W)?(\d+D)?(T(\d+H)?(\d+M)?(\d+(\.\d+)?S)?)?$"
SHA256_RE = "^[0-9a-f]{64}$"
REQUEST_ID_RE = "^[A-Za-z0-9_-]{8,64}$"
NAME_RE = "^[a-z][a-z0-9_]*$"

# Problem types: suffix, status, when (api.md section 1, Errors), in table order.
PROBLEM_TYPES = [
    ("malformed-request", 400, "The body is not valid JSON, or a header is malformed."),
    ("validation", 422, "The body or query fails validation. `errors` lists `{pointer, message}`."),
    ("unauthenticated", 401, "No token, or the token is invalid or expired."),
    ("forbidden", 403, "Signed in, the resource is visible, but the permission is missing."),
    ("not-found", 404, "The resource does not exist, or the caller may not see it."),
    ("unsupported-media-type", 415, "The request `Content-Type` is not one the endpoint takes."),
    ("onboarding-required", 403, "On-boarding is not finished, and the call needs it."),
    ("email-not-allowed", 403, "The OIDC email does not match `email_pattern`, or is not verified."),
    ("user-suspended", 403, "The caller's User is suspended. An `erasure_pending` User gets it too, except on their privacy calls: `GET /users/me`, notices, consents, erasure and its cancel, and their erasure Job."),
    ("user-erased", 410, "The User was erased. Returned to the erased User's own calls and to any `org_admin` who addresses them. Others get `404`."),
    ("identity-locked", 409, "An identity field was changed after the lock."),
    ("invalid-transition", 409, "The resource is not in a state that allows this action. For Runs, `approve` with unmet preconditions also gives `missing`."),
    ("item-ids-in-use", 409, "A revision would drop item ids already used. Lists `item_ids`. Arrives as the `problem` of a failed `revision.build` Job."),
    ("enrolment-closed", 409, "Outside the enrolment window."),
    ("run-full", 409, "The Run has reached `capacity`."),
    ("already-enrolled", 409, "An active Enrolment exists."),
    ("minor-enrolment-blocked", 403, "The User is a minor (`is_minor`). Minors cannot enrol until the guardian model exists."),
    ("enrolment-required", 403, "The item needs `content.read_enrolled` (an enrolment). The permission rests on section 7 point 18, not yet confirmed (assumed)."),
    ("sign-in-required", 401, "The item is readable once signed in."),
    ("not-yet-available", 403, "The item's `starts_at` has not passed. Carries `available_from`."),
    ("upload-too-large", 413, "The declared `size_bytes` exceeds `upload_max_bytes`, or a part body exceeds `part_size`."),
    ("digest-mismatch", 422, "A part's bytes do not match its `Content-Digest`."),
    ("upload-closed", 409, "The upload is `expired` or `aborted`."),
    ("upload-incomplete", 409, "`complete` was called with parts missing (lists `missing_parts`), or a revision names an upload that is still `open`."),
    ("upload-unusable", 409, "The upload is already used by a Job, belongs to another Run or Course, or is a bank upload named in a revision (or the reverse)."),
    ("precondition-required", 428, "`If-Match` is missing on a call that needs it."),
    ("precondition-failed", 412, "`If-Match` does not match the current `ETag`."),
    ("idempotency-key-reuse", 422, "The same `Idempotency-Key` came with a different body."),
    ("idempotency-in-progress", 409, "A request with the same `Idempotency-Key` is still being processed."),
    ("reauthentication-required", 401, "The token's `auth_time` is older than the call allows. Carries `WWW-Authenticate: Bearer error=\"insufficient_user_authentication\", max_age=300` (RFC 9470). For an unbounded query, `max_age` is the `unbounded_max_age` setting."),
    ("rate-limited", 429, "Carries `Retry-After`."),
    ("internal", 500, "Unexpected. Only the `request_id` is useful."),
]

AUDIT_ACTIONS = [
    "user.create", "user.login", "user.onboard", "user.update", "user.identity_lock",
    "user.identity_correct", "user.suspend", "user.unsuspend", "user.read",
    "user.erasure_request", "user.erasure_cancel", "user.erase", "query.unbounded",
    "consent.grant", "consent.withdraw",
    "role.grant", "role.revoke", "role.create", "role.update",
    "org.update", "course.create", "course.update",
    "run.create", "run.update", "run.submit", "run.approve", "run.reject", "run.archive",
    "run.suspend", "run.restore", "run.move", "run.purge",
    "upload.create", "upload.complete", "upload.abort",
    "revision.append", "qb.append",
    "enrolment.create", "enrolment.reactivate", "enrolment.withdraw", "enrolment.remove",
    "certificate.issue", "setting.update", "audit.search",
]

JOB_KINDS = [
    "revision.build", "qb.build", "run.purge", "run.rebuild_public", "run.status_move",
    "repo.create", "repo.sync_access",
    "certificate.issue", "user.erasure", "system.identity_lock",
]

RUN_STATUSES = ["draft", "submitted", "scheduled", "enrolling", "running", "closed", "archived", "suspended"]


def enum(values, description):
    return {"type": "string", "enum": values, "description": description}


def obj(required, properties, description=None, **extra):
    s = {"type": "object"}
    if description:
        s["description"] = description
    if required:
        s["required"] = required
    s["properties"] = properties
    s.update(extra)
    return s


def paged(item, description):
    return obj(["items", "next_cursor"], {
        "items": {"type": "array", "items": S(item)},
        "next_cursor": S("CursorOrNull"),
        "truncated": {"type": "boolean", "description": "True when the depth cap for the caller ended the list. `next_cursor` is then null. Absent otherwise."},
    }, description)


def unpaged(item, description):
    return obj(["items"], {"items": {"type": "array", "items": S(item)}}, description)


def match(item, description):
    """Equality, or {"in": [...]} (api.md section 1, Search)."""
    return {
        "description": description,
        "anyOf": [
            S(item),
            {"type": "object", "required": ["in"], "properties": {
                "in": {"type": "array", "minItems": 1, "items": S(item)}},
             "additionalProperties": False},
        ],
    }


def sort_items(fields):
    values = []
    for f in fields:
        bare = f.lstrip("-")
        values += [bare, "-" + bare]
    return {"type": "array", "uniqueItems": True, "items": {"type": "string", "enum": values}}


def kind_is(field, value):
    return {"properties": {field: {"const": value}}, "required": [field]}


def build_schemas():
    s = {}

    # Primitives -----------------------------------------------------------
    s["Uuid"] = {"type": "string", "format": "uuid", "pattern": UUID_RE,
                 "description": "A UUID in lowercase 8-4-4-4-12 form.",
                 "examples": ["6f1c2b7e-4a9d-4c51-8e3f-1b2a3c4d5e6f"]}
    s["UuidOrNull"] = {"type": ["string", "null"], "format": "uuid", "pattern": UUID_RE,
                       "description": "A UUID in lowercase 8-4-4-4-12 form, or null."}
    s["Slug"] = {"type": "string", "minLength": 3, "maxLength": 64, "pattern": SLUG_RE,
                 "description": "Lowercase letters and digits in words joined by single hyphens, 3 to 64 characters (length assumed). The short form of a Course.",
                 "examples": ["intro-signals"]}
    s["HexCode"] = {"type": "string", "pattern": "^[0-9a-f]{3}$",
                    "description": "Three lowercase hex digits: a Course `code` or a Run `code`.",
                    "examples": ["a3f"]}
    s["RunShort"] = {"type": "string", "pattern": "^[0-9a-f]{3}-[0-9a-f]{3}$",
                     "description": "The short form of a Run, `ccc-rrr`: the Course code, a hyphen and the Run code.",
                     "examples": ["a3f-0b2"]}
    s["ItemId"] = {"type": "string", "pattern": "^[0-9a-f]{3}-[0-9a-f]{3}-[0-9a-f]{2}$",
                   "description": "An item id, `ccc-rrr-ii`. The pattern is the default of the `item_id_format` platform setting; a change of the setting changes the pattern.",
                   "examples": ["a3f-0b2-07"]}
    s["RoleName"] = {"type": "string", "pattern": NAME_RE,
                     "description": "A role name (pattern assumed). Roles in the data model: `run_auditor`, `learner`, `author`, `course_moderator`, `forum_moderator`, `org_admin`, `platform_admin`, `log_auditor`, `privacy_officer`, `repo_reader`, `unbounded_reader`.",
                     "examples": ["course_moderator"]}
    s["Permission"] = {"type": "string", "pattern": r"^[a-z]+(\.[a-z_]+)+(:([a-z][a-z0-9_]*|\*))?$",
                       "description": "A permission string, `noun.verb`. `role.grant` is qualified by the role handed out, as `role.grant:<role>`, or `role.grant:*` for any Org role. Unknown permission strings get `422 validation`.",
                       "examples": ["run.approve", "role.grant:author"]}
    s["Sha256Hex"] = {"type": "string", "pattern": SHA256_RE,
                      "description": "A SHA-256 digest in lowercase hex."}
    s["Sha256HexOrNull"] = {"type": ["string", "null"], "pattern": SHA256_RE,
                            "description": "A SHA-256 digest in lowercase hex, or null."}
    s["Date"] = {"type": "string", "format": "date", "pattern": DATE_RE,
                 "description": "A date without a time, `YYYY-MM-DD`.", "examples": ["2004-05-17"]}
    s["DateOrNull"] = {"type": ["string", "null"], "format": "date", "pattern": DATE_RE,
                       "description": "A date without a time, `YYYY-MM-DD`, or null."}
    s["Duration"] = {"type": "string", "format": "duration", "pattern": DURATION_RE,
                     "description": "An ISO 8601 duration.", "examples": ["P7D", "PT15M"]}
    s["Timestamp"] = {"type": "string", "format": "date-time", "pattern": TS_OUT_RE,
                      "description": "An instant as returned by the API: ISO 8601 with the IST offset, always `+05:30`, never `Z`.",
                      "examples": ["2026-12-09T15:15:00+05:30"]}
    s["TimestampOrNull"] = {"type": ["string", "null"], "format": "date-time", "pattern": TS_OUT_RE,
                            "description": "An instant as returned by the API (always `+05:30`), or null."}
    s["TimestampInput"] = {"type": "string", "format": "date-time", "pattern": TS_IN_RE,
                           "description": "An instant sent to the API: ISO 8601 with an explicit offset. Input without an offset gets `422 validation`. Any explicit offset, including `Z`, names one instant, so it is accepted and converted. In a query string, encode `+` as `%2B`.",
                           "examples": ["2027-01-10T09:00:00+05:30", "2027-01-10T03:30:00Z"]}
    s["TimestampInputOrNull"] = {"type": ["string", "null"], "format": "date-time", "pattern": TS_IN_RE,
                                 "description": "An instant sent to the API with an explicit offset, or null."}
    s["Cursor"] = {"type": "string", "minLength": 1,
                   "description": "An opaque, signed page cursor. It expires after 24 hours (assumed) and is bound to its filter and sort: using it with others gets `422 validation`. For lists that are not public it is also bound to the caller; another caller's cursor gets `422 validation`.",
                   "examples": ["eyJrIjoiLi4uIn0"]}
    s["CursorOrNull"] = {"type": ["string", "null"], "minLength": 1,
                         "description": "An opaque page cursor, or null. `next_cursor` is null on the last page."}
    s["Limit"] = {"type": "integer", "format": "int32", "minimum": 1, "maximum": 100, "default": 20,
                  "description": "Page size. Default 20 (assumed). The maximum is the `page_size_max` setting (default 100, assumed), which can never exceed the fixed ceiling of 100. Above the maximum gets `422 validation`, and the problem carries the current maximum. Holders of `query.unbounded` may ask for more, or `limit=all`; this schema does not express that."}
    s["Meta"] = {"type": "object",
                 "description": "Unforeseen metadata as a JSON object. No secrets and no UIDAI-derived values.",
                 "examples": [{}]}
    s["RequestId"] = {"type": "string", "pattern": REQUEST_ID_RE,
                      "description": "The request id: 8 to 64 characters of `[A-Za-z0-9_-]`. Ties API, proxy and edge logs together.",
                      "examples": ["01JF7X2Q9N3V8R6T4K5M0P1C2D"]}
    s["NoticeVersion"] = {"type": "string", "format": "uri",
                          "description": "A commit-SHA permalink to the git-versioned text of a privacy notice."}
    s["NoticeVersionOrNull"] = {"type": ["string", "null"], "format": "uri",
                                "description": "A commit-SHA permalink to a privacy notice, or null."}
    s["CourseKey"] = {"description": "A Course UUID or `slug`. The 3-hex Course `code` is not accepted.",
                      "anyOf": [S("Uuid"), S("Slug")]}
    s["RunKey"] = {"description": "A Run UUID or short form `ccc-rrr`.",
                   "anyOf": [S("Uuid"), S("RunShort")]}
    s["SettingKey"] = {"type": "string", "pattern": NAME_RE,
                       "description": "A platform setting key. Known keys: `item_id_format`, `email_pattern`, `onboarding_window`, `upload_max_bytes`, `upload_part_size`, `upload_expiry`, `page_size_max`, `reserved_slugs`, `anonymous_result_cap`, `signed_in_result_cap`, `unbounded_max_age`, `repo_ssh_url_base`, `consent_notices`.",
                       "examples": ["upload_part_size"]}

    # Enums -----------------------------------------------------------------
    s["UserStatus"] = enum(["active", "suspended", "erasure_pending", "erased"],
                           "Status of a User (values assumed in the data model).")
    s["ConsentPurpose"] = enum(["platform_use", "marketing"],
                               "Consent purpose. `platform_use` is required to finish on-boarding (assumed). New purposes are added as values.")
    s["ConsentAction"] = enum(["grant", "withdraw"], "What a consent row records.")
    s["ConsentSource"] = enum(["web", "app", "api", "guardian", "import"],
                              "Where a consent row came from (values assumed). The server sets it from the client the token was issued to.")
    s["NoticeKind"] = enum(["consent", "run", "account", "incident"],
                           "`consent`: a notice changed and needs consent again. `run`: a Run the User is enrolled in changed. `account`: the User's account changed. `incident`: a breach notice (values assumed).")
    s["OrgKind"] = enum(["hei", "partner", "platform"], "Kind of Org (values assumed). Set at creation, not changed through the API.")
    s["ScopeType"] = enum(["course", "run", "org", "platform"], "Scope of a role grant (`platform` assumed).")
    s["RunStatus"] = enum(RUN_STATUSES,
                          "Run status. Current Runs are `scheduled`, `enrolling` and `running`. `draft`, `submitted` and `suspended` Runs are visible only to holders of `run.write`, `run.approve` or `run.takedown` on them.")
    s["AccessMode"] = enum(["open", "preview", "closed"],
                           "Who may read the Run's content beyond the teaser: `open` all items, `preview` items flagged `preview`, `closed` learners only.")
    s["AccessAudience"] = {"type": ["string", "null"], "enum": ["all", "run_auditor", None],
                           "description": "`all` (anyone, signed in or not) or `run_auditor` (holders of the read permissions). Null exactly when `access_mode` is `closed`."}
    s["UploadStatus"] = enum(["open", "complete", "aborted", "expired"], "Status of an upload.")
    s["JobKind"] = enum(JOB_KINDS, "Kind of Job (api.md section 3).\n\n"
                        "| Kind | Started by | `result` on success |\n|---|---|---|\n"
                        "| `revision.build` | `POST /runs/{run}/revisions` (`bundle`, `forge`) | `{\"rev_no\": 4}` |\n"
                        "| `repo.create` | `POST /courses/{course}/runs` (the `201` carries `job`) | None (assumed) |\n"
                        "| `repo.sync_access` | Grant, Run status or User status changes (the forge revocation cascade). Name assumed | None (assumed) |\n"
                        "| `qb.build` | `POST /courses/{course}/question-bank/versions` | `{\"question_bank_id\": \"...\", \"version_no\": 2}` |\n"
                        "| `run.purge` | `POST /runs/{run}/suspend` | `{\"purged\": true}` |\n"
                        "| `run.rebuild_public` | `POST /runs/{run}/restore`, any change of access, a new revision of a public Run | `{\"rev_no\": 4}` |\n"
                        "| `run.status_move` | System, at the Run's dates | `{\"from\": \"scheduled\", \"to\": \"enrolling\"}` |\n"
                        "| `certificate.issue` | System, when `certificate_rules` are met | `{\"serial\": \"...\"}` |\n"
                        "| `user.erasure` | `POST /users/me/erasure` | `{\"erased\": true}` |\n"
                        "| `system.identity_lock` | System, at `onboarding_ends_at` | `{\"user\": {\"id\": \"...\"}}` |")
    s["JobStatus"] = enum(["queued", "processing", "succeeded", "failed"], "Status of a Job.")
    s["ReadVia"] = enum(["public", "gated", "none"], "How an item is read: from the CDN, through the content host, or not at all now.")
    s["EnrolmentStatus"] = enum(["enrolled", "completed", "withdrawn", "removed"], "Status of an Enrolment.")
    s["EnrolmentSource"] = enum(["self", "hei", "admin"],
                                "How the Enrolment was made (values assumed). `admin` when a `learner` grant is made through the API by someone else. That path rests on section 7 point 21, not yet confirmed (assumed).")
    s["ProgressState"] = enum(["not_started", "in_progress", "done"],
                              "Progress on one item. Moves only forward (assumed).")
    s["CertificateStatus"] = enum(["valid", "revoked"], "Status of a Certificate.")
    s["AuditAction"] = enum(AUDIT_ACTIONS,
                            "Audit `action`, dotted lowercase `noun.verb` (api.md section 3). Reserved for future scope and not in the enum yet: `certificate.revoke`, `consent.read`, `incident.open`, `incident.close`.")
    rows = "\n".join("| `%s` | %d | %s |" % (t, st, w.replace("|", "\\|")) for t, st, w in PROBLEM_TYPES)
    s["ProblemType"] = {
        "type": "string", "format": "uri",
        "enum": [PROBLEMS + t for t, _, _ in PROBLEM_TYPES],
        "description": "The stable problem `type`: the fixed base `https://commons.example/problems/` (a placeholder, fixed before release) plus a suffix. Clients branch on it, never on `title` or `detail`. New types may be added inside a version; clients treat an unknown type as other.\n\n| Suffix | Status | When |\n|---|---|---|\n" + rows,
    }

    # References --------------------------------------------------------------
    s["UserRef"] = obj(["id"], {"id": S("Uuid")},
                       "A reference to a User. Carries only the id, never a display name, because `legal_name` is personal data.")
    s["OrgRef"] = obj(["id", "name"], {"id": S("Uuid"), "name": {"type": "string"}}, "A reference to an Org.")
    s["CourseRef"] = obj(["id", "short", "code", "title"], {"id": S("Uuid"), "short": S("Slug"), "code": S("HexCode"), "title": {"type": "string"}},
                         "A reference to a Course. `short` is its `slug`.")
    s["RunRef"] = obj(["id", "short", "name"], {"id": S("Uuid"), "short": S("RunShort"), "name": {"type": "string"}}, "A reference to a Run.")
    s["JobRef"] = obj(["id", "href"], {
        "id": S("Uuid"),
        "href": {"type": "string", "format": "uri-reference", "pattern": "^/api/v1/jobs/",
                 "description": "Where to poll the Job.", "examples": ["/api/v1/jobs/4c8e2a6f-0b3d-4e7a-9c1f-5b9d3e7a1c2f"]},
    }, "A reference to a Job.")
    s["Scope"] = obj(["type", "id", "short"], {
        "type": S("ScopeType"),
        "id": S("UuidOrNull"),
        "short": {"type": ["string", "null"], "description": "The short form: a Course `slug` or a Run `ccc-rrr`. Null for platform and Org scope."},
    }, "The scope of a grant. For platform scope `id` and `short` are null. For an Org, `short` is null.",
        allOf=[
            {"if": kind_is("type", "platform"), "then": {"properties": {"id": {"type": "null"}, "short": {"type": "null"}}}},
            {"if": kind_is("type", "org"), "then": {"properties": {"id": S("Uuid"), "short": {"type": "null"}}}},
            {"if": kind_is("type", "course"), "then": {"properties": {"id": S("Uuid"), "short": S("Slug")}}},
            {"if": kind_is("type", "run"), "then": {"properties": {"id": S("Uuid"), "short": S("RunShort")}}},
        ])
    s["ScopeInput"] = obj(["type"], {
        "type": S("ScopeType"),
        "id": {"description": "A UUID, or the short form of a Course or Run. Null (or absent, assumed) for platform scope.",
               "type": ["string", "null"]},
    }, "The scope of new grants.",
        allOf=[
            {"if": kind_is("type", "platform"), "then": {"properties": {"id": {"type": "null"}}}},
            {"if": kind_is("type", "org"), "then": {"required": ["id"], "properties": {"id": S("Uuid")}}},
            {"if": kind_is("type", "course"), "then": {"required": ["id"], "properties": {"id": S("CourseKey")}}},
            {"if": kind_is("type", "run"), "then": {"required": ["id"], "properties": {"id": S("RunKey")}}},
        ])

    # Problem details -------------------------------------------------------------
    s["ValidationError"] = obj(["pointer", "message"], {
        "pointer": {"type": "string", "description": "A JSON Pointer to the failing member of the body, or the name of the failing query parameter or header (assumed)."},
        "message": {"type": "string"},
    }, "One validation failure.")
    s["Problem"] = obj(["type", "title", "status", "request_id"], {
        "type": S("ProblemType"),
        "title": {"type": "string", "description": "Short, human-readable. Do not branch on it."},
        "status": {"type": "integer", "format": "int32", "minimum": 400, "maximum": 599},
        "detail": {"type": "string", "description": "Human-readable detail. Do not branch on it."},
        "instance": {"type": "string", "format": "uri-reference", "description": "The request path the problem is about."},
        "request_id": S("RequestId"),
        "errors": {"type": "array", "items": S("ValidationError"), "description": "With `validation`: the failures."},
        "missing": {"type": "array", "uniqueItems": True,
                    "items": {"type": "string", "enum": ["current_rev", "starts_at", "enrol_opens_at", "enrol_closes_at"]},
                    "description": "With `invalid-transition` on `approve`: the preconditions not met."},
        "item_ids": {"type": "array", "items": S("ItemId"), "description": "With `item-ids-in-use`: the item ids a revision would drop."},
        "missing_parts": {"type": "array", "uniqueItems": True, "items": {"type": "integer", "format": "int32", "minimum": 1},
                          "description": "With `upload-incomplete`: the part numbers not received."},
        "available_from": {"allOf": [S("Timestamp")], "description": "With `not-yet-available`: when the item opens."},
    }, "RFC 9457 problem details, media type `application/problem+json`. Extra members depend on the type; other members may be added. Every problem carries the `request_id`.",
        examples=[{
            "type": PROBLEMS + "item-ids-in-use",
            "title": "Revision drops item ids that are in use",
            "status": 409,
            "detail": "3 item ids are referenced by attempts or progress.",
            "instance": "/api/v1/runs/a3f-0b2/revisions",
            "request_id": "01JF7X2Q9N3V8R6T4K5M0P1C2D",
            "item_ids": ["a3f-0b2-04", "a3f-0b2-05", "a3f-0b2-11"],
        }])

    # Users, notices and consents ------------------------------------------------------
    s["UserLookup"] = obj(["email"], {"email": {"type": "string", "format": "email"}}, "Exact email to find.")
    s["UserFound"] = obj(["id", "name"], {"id": S("Uuid"), "name": {"type": ["string", "null"], "description": "Legal name. Null before on-boarding."}}, "The User found.")
    s["UserNamesQuery"] = obj(["ids"], {"ids": {"type": "array", "items": S("Uuid"), "minItems": 1, "maxItems": 100, "uniqueItems": True,
                                               "description": "The Users to name. At most 100 (assumed)."}}, "Users to name.")
    s["UserNames"] = obj(["items"], {"items": {"type": "array", "items": S("UserFound")}},
                         "Names for the Users the caller may see. Other and unknown ids are left out.")
    s["ConsentNotice"] = obj(["purpose", "required", "language", "notice_version", "notice_sha256"], {
        "language": {"type": "string", "description": "BCP 47 tag. Each notice is offered in English and at least one Indian language."},
        "purpose": S("ConsentPurpose"),
        "required": {"type": "boolean", "description": "Whether a grant is needed to finish on-boarding."},
        "notice_version": S("NoticeVersion"),
        "notice_sha256": S("Sha256Hex"),
    }, "The privacy notice now offered for one purpose, from the platform setting `consent_notices` (assumed).")
    s["CurrentNotice"] = obj(["notice_version", "notice_sha256"], {
        "notice_version": S("NoticeVersion"), "notice_sha256": S("Sha256Hex"),
    }, "The notice now offered for a purpose.")
    s["Onboarding"] = obj(["finished", "finished_at", "ends_at", "identity_locked_at"], {
        "finished": {"type": "boolean", "description": "True once `finished_at` is set."},
        "finished_at": S("TimestampOrNull"),
        "ends_at": {"allOf": [S("Timestamp")], "description": "End of the on-boarding window (`onboarding_ends_at`)."},
        "identity_locked_at": S("TimestampOrNull"),
        "consent_notices": {"type": "array", "items": S("ConsentNotice"),
                            "description": "The notice the User must see before consenting, per purpose. Only on the caller's own profile."},
    }, "On-boarding state.")
    s["Notice"] = obj(["id", "kind", "text", "created_at", "read_at"], {
        "id": S("Uuid"),
        "kind": S("NoticeKind"),
        "text": {"type": "string", "description": "Plain text."},
        "created_at": S("Timestamp"),
        "read_at": S("TimestampOrNull"),
    }, "One message from the platform to one User. Made by the system; there is no API to create one.")
    s["User"] = obj(["id", "legal_name", "date_of_birth", "is_minor", "email", "apaar_abc_id", "apaar_locks_at", "status",
                     "onboarding", "grants", "meta", "created_at", "updated_at"], {
        "id": S("Uuid"),
        "legal_name": {"type": ["string", "null"], "description": "The name from the OIDC token, taken at on-boarding. Null until then. Locked after the window."},
        "date_of_birth": {"allOf": [S("DateOrNull")], "description": "Null until on-boarding finishes. Locked after the window."},
        "is_minor": {"type": ["boolean", "null"], "description": "Derived from `date_of_birth`. Null until on-boarding finishes."},
        "email": {"type": "string", "format": "email", "description": "From OIDC."},
        "apaar_abc_id": {"type": ["string", "null"], "description": "Optional APAAR/ABC id. Format to confirm."},
        "apaar_locks_at": {"type": ["string", "null"], "format": "date-time", "description": "When `apaar_abc_id` locks: the time it was first set plus `onboarding_window`. Null while never set."},
        "status": {"allOf": [S("UserStatus")], "description": "A `suspended` or `erasure_pending` User gets `403 user-suspended` (assumed); an `erased` User gets `410 user-erased`."},
        "onboarding": S("Onboarding"),
        "grants": {"type": "array", "items": S("RoleGrant"), "description": "The User's active grants. A User can always read their own grants here."},
        "notices": {"type": "array", "maxItems": 20, "items": S("Notice"),
                    "description": "Unread Notices, newest first, at most 20 (assumed). Only on the caller's own profile."},
        "meta": S("Meta"),
        "created_at": S("Timestamp"),
        "updated_at": S("Timestamp"),
    }, "A User. `GET /users/me` returns it with an `ETag`. `GET /users/{id}` returns the same object for another User, without `notices` and `onboarding.consent_notices`.")
    s["Consent"] = obj(["id", "purpose", "action", "notice_version", "notice_sha256", "recorded_at",
                        "source", "given_by", "created_at"], {
        "id": S("Uuid"),
        "purpose": S("ConsentPurpose"),
        "action": S("ConsentAction"),
        "notice_version": S("NoticeVersion"),
        "notice_sha256": S("Sha256Hex"),
        "recorded_at": {"allOf": [S("Timestamp")], "description": "Server time."},
        "source": S("ConsentSource"),
        "given_by": {"anyOf": [S("UserRef"), {"type": "null"}], "description": "For a minor, the guardian (assumed). Null otherwise."},
        "created_at": S("Timestamp"),
    }, "One row of the append-only consent ledger.")
    s["ConsentState"] = obj(["purpose", "required", "granted", "recorded_at", "notice_version",
                             "notice_sha256", "current_notice", "needs_consent"], {
        "purpose": S("ConsentPurpose"),
        "required": {"type": "boolean"},
        "granted": {"type": "boolean", "description": "From the latest row for the purpose; false if there is none."},
        "recorded_at": {"allOf": [S("TimestampOrNull")], "description": "Of the latest row; null if there is none."},
        "notice_version": {"allOf": [S("NoticeVersionOrNull")], "description": "Of the latest row; null if there is none."},
        "notice_sha256": {"allOf": [S("Sha256HexOrNull")], "description": "Of the latest row; null if there is none."},
        "current_notice": S("CurrentNotice"),
        "needs_consent": {"type": "boolean", "description": "True when the latest grant was for an older notice."},
    }, "The current consent state for one purpose.")

    # Orgs, grants, roles, settings ---------------------------------------------------------
    s["Org"] = obj(["id", "name", "kind", "created_at", "updated_at"], {
        "id": S("Uuid"),
        "name": {"type": "string"},
        "kind": S("OrgKind"),
        "external_ref": {"type": ["string", "null"], "description": "Identifier in an external registry. Shown only to holders of `org.update` (assumed)."},
        "created_at": S("Timestamp"),
        "updated_at": S("Timestamp"),
    }, "An Org (an HEI or a partner). Returned with an `ETag`.")
    s["RoleGrant"] = obj(["id", "user", "role", "scope", "granted_by", "valid_from", "valid_to", "created_at", "updated_at"], {
        "id": S("Uuid"),
        "user": S("UserRef"),
        "role": S("RoleName"),
        "scope": S("Scope"),
        "granted_by": {"anyOf": [S("UserRef"), {"type": "null"}], "description": "Null for a system grant, such as the platform run_auditor grant at first login."},
        "valid_from": S("Timestamp"),
        "valid_to": {"allOf": [S("TimestampOrNull")], "description": "Null means open-ended. Set when the grant is ended."},
        "created_at": S("Timestamp"),
        "updated_at": {"allOf": [S("Timestamp")], "description": "Assumed, by the rule that mutable objects carry it: `valid_to` changes when the grant ends."},
    }, "A grant of one role to one User at one scope. Never deleted; ended by setting `valid_to` through `POST /role-grants/{id}/end`. No `ETag`.")
    s["RoleGrantArray"] = {"type": "array", "minItems": 1, "items": S("RoleGrant"),
                           "description": "The grants made, in the order of `roles`."}
    s["Role"] = obj(["id", "name", "permissions", "created_at", "updated_at"], {
        "id": S("Uuid"),
        "name": S("RoleName"),
        "permissions": {"type": "array", "uniqueItems": True, "items": S("Permission")},
        "created_at": S("Timestamp"),
        "updated_at": S("Timestamp"),
    }, "A named collector of permissions. Addressed by `name`. Returned with an `ETag`.")
    s["ItemIdFormat"] = obj(["widths", "radix"], {
        "widths": {"type": "array", "minItems": 3, "maxItems": 3,
                   "items": {"type": "integer", "format": "int32", "minimum": 1},
                   "description": "Digits of the Course code, the Run code and the item number."},
        "radix": {"type": "integer", "format": "int32", "minimum": 2, "maximum": 36},
    }, "Value of the `item_id_format` setting.")
    s["Setting"] = obj(["id", "key", "value", "updated_by", "created_at", "updated_at"], {
        "id": S("Uuid"),
        "key": S("SettingKey"),
        "value": {"description": "Any JSON value, validated per key. The known keys are typed below (shapes assumed). Defaults: `onboarding_window` `P7D`; `upload_max_bytes` 2 GiB, `upload_part_size` 8 MiB (at least 5 MiB), `upload_expiry` `P1D` (assumed); `page_size_max` 100, can only lower the fixed ceiling of 100 (assumed); `anonymous_result_cap` 500, `signed_in_result_cap` 5000 (assumed); `unbounded_max_age` 3600 seconds (assumed). `reserved_slugs` can only add to the fixed minimum list. `email_pattern` is one platform-wide pattern; several Orgs are joined with `|`."},
        "updated_by": S("UserRef"),
        "created_at": S("Timestamp"),
        "updated_at": S("Timestamp"),
    }, "A platform setting. Addressed by `key`. Returned with an `ETag`.",
        allOf=[
            {"if": kind_is("key", "item_id_format"), "then": {"properties": {"value": S("ItemIdFormat")}}},
            {"if": kind_is("key", "email_pattern"), "then": {"properties": {"value": {"type": "string", "format": "regex", "minLength": 1}}}},
            {"if": kind_is("key", "onboarding_window"), "then": {"properties": {"value": S("Duration")}}},
            {"if": kind_is("key", "upload_max_bytes"), "then": {"properties": {"value": {"type": "integer", "format": "int64", "minimum": 1}}}},
            {"if": kind_is("key", "upload_part_size"), "then": {"properties": {"value": {"type": "integer", "format": "int32", "minimum": 5242880}}}},
            {"if": kind_is("key", "upload_expiry"), "then": {"properties": {"value": S("Duration")}}},
            {"if": kind_is("key", "page_size_max"), "then": {"properties": {"value": {"type": "integer", "format": "int32", "minimum": 1, "maximum": 100}}}},
            {"if": kind_is("key", "reserved_slugs"), "then": {"properties": {"value": {"type": "array", "uniqueItems": True, "items": S("Slug")}}}},
            {"if": kind_is("key", "anonymous_result_cap"), "then": {"properties": {"value": {"type": "integer", "format": "int32", "minimum": 1}}}},
            {"if": kind_is("key", "signed_in_result_cap"), "then": {"properties": {"value": {"type": "integer", "format": "int32", "minimum": 1}}}},
            {"if": kind_is("key", "unbounded_max_age"), "then": {"properties": {"value": {"type": "integer", "format": "int32", "minimum": 0}}}},
            {"if": kind_is("key", "repo_ssh_url_base"), "then": {"properties": {"value": {"type": "string", "format": "uri", "pattern": "^ssh://.*[^/]$"}}}},
            {"if": kind_is("key", "consent_notices"), "then": {"properties": {"value": {"type": "array", "items": S("ConsentNotice")}}}},
        ])

    # Courses and runs ------------------------------------------------------------------
    run_props = {
        "id": S("Uuid"),
        "code": S("HexCode"),
        "short": S("RunShort"),
        "course": S("CourseRef"),
        "org": S("OrgRef"),
        "name": {"type": "string", "examples": ["Jan 2027 batch"]},
        "status": S("RunStatus"),
        "starts_at": {"allOf": [S("TimestampOrNull")], "description": "May be null while `draft`."},
        "ends_at": {"allOf": [S("TimestampOrNull")], "description": "Null for a self-paced Run (assumed)."},
        "enrol_opens_at": {"allOf": [S("TimestampOrNull")], "description": "Self-enrolment window start. May be null while `draft`."},
        "enrol_closes_at": {"allOf": [S("TimestampOrNull")], "description": "Self-enrolment window end. May be null while `draft`."},
        "capacity": {"type": ["integer", "null"], "format": "int32", "minimum": 0, "description": "Maximum active Enrolments, or null for no limit."},
        "access_mode": S("AccessMode"),
        "access_audience": S("AccessAudience"),
        "current_rev": {"type": ["integer", "null"], "format": "int32", "minimum": 1,
                        "description": "The revision learners are served. Null for a `draft` with no revision yet."},
        "public_base": {"type": ["string", "null"], "format": "uri",
                        "description": "Base URL of the public copy on the CDN. The public copy holds all items but `hidden` for `open` with audience `all`, `teaser` and `preview` items for `preview` with audience `all`, and `teaser` items otherwise. Null when the public copy holds nothing (assumed: always present)."},
        "repo_ssh_url": {"type": "string", "format": "uri", "readOnly": True,
                         "description": "The Run's forge repository for `git` over SSH. Read-only and shown only to callers with `run.write` (assumed). Not stored: the setting `repo_ssh_url_base`, then `/<org_id>-<ccc>/<rrr>.git`. The repository exists once the `repo.create` Job succeeds."},
        "created_at": S("Timestamp"),
        "updated_at": S("Timestamp"),
    }
    access_rule = {
        "if": {"properties": {"access_mode": {"const": "closed"}}, "required": ["access_mode"]},
        "then": {"properties": {"access_audience": {"type": "null"}}},
        "else": {"properties": {"access_audience": {"type": "string"}}},
    }
    s["RunSummary"] = obj([k for k in run_props if k != "repo_ssh_url"], run_props,
                          "A Run without `certificate_rules`, `meta`, `approved_by` and `approved_at`. Used in `current_runs`.",
                          allOf=[access_rule])
    s["Run"] = {
        "description": "A Run, the operative unit. `certificate_rules`, `meta`, `approved_by` and `approved_at` are shown only to callers with `run.write` or `run.approve` (assumed). Returned with an `ETag`. When an action also started a Job, the response adds `job`.",
        "allOf": [S("RunSummary"), {"type": "object", "properties": {
            "certificate_rules": {"type": ["object", "null"], "description": "For example a pass mark. Validated against its JSON schema."},
            "meta": {"allOf": [S("Meta")], "description": "`meta.suspended_from` keeps the status to restore."},
            "approved_by": {"anyOf": [S("UserRef"), {"type": "null"}]},
            "approved_at": S("TimestampOrNull"),
            "job": {"allOf": [S("JobRef")], "description": "Only on the `201` of Run creation (the `repo.create` Job), and on the `200` of `suspend`, `restore` and a `PATCH` that changes access. The `200` cases rest on section 7 point 17, not yet confirmed (assumed)."},
        }}],
    }
    s["RunWithJob"] = {"description": "A Run with the Job the call started: `repo.create` on Run creation; `run.purge` or `run.rebuild_public` on `suspend` and `restore` (assumed, section 7 point 17).",
                       "allOf": [S("Run"), {"type": "object", "required": ["job"], "properties": {"job": S("JobRef")}}]}
    s["Course"] = obj(["id", "code", "slug", "org", "title", "summary", "meta", "current_runs", "created_at", "updated_at"], {
        "id": S("Uuid"),
        "code": {"allOf": [S("HexCode")], "description": "Allocated at creation. Never changes."},
        "slug": {"allOf": [S("Slug")], "description": "The short form. Never changes."},
        "org": S("OrgRef"),
        "title": {"type": "string"},
        "summary": {"type": "string"},
        "meta": S("Meta"),
        "current_runs": {"type": "array", "items": S("RunSummary"),
                         "description": "Runs that are `scheduled`, `enrolling` or `running`."},
        "created_at": S("Timestamp"),
        "updated_at": S("Timestamp"),
    }, "A Course: a thin identity that owns no content. Returned with an `ETag`.")

    # Revisions -----------------------------------------------------------------
    s["ScheduleEntry"] = obj(["starts_at", "ends_at"], {
        "starts_at": S("TimestampOrNull"), "ends_at": S("TimestampOrNull"),
    }, "When one item opens and ends. `ends_at` does not stop reading.")
    s["Schedule"] = {"type": "object", "propertyNames": S("ItemId"), "additionalProperties": S("ScheduleEntry"),
                     "description": "Map of `item_id` to `{starts_at, ends_at}`. An item with no entry is available from the Run's `starts_at` (assumed)."}
    s["QuestionBankVersionRef"] = obj(["id", "version_no"], {
        "id": S("Uuid"), "version_no": {"type": "integer", "format": "int32", "minimum": 1},
    }, "The question bank version a revision names.")
    s["Revision"] = obj(["rev_no", "at", "by", "note", "bundle_sha256", "s3_prefix", "item_ids", "schedule",
                         "question_bank", "source_repo", "source_commit"], {
        "rev_no": {"type": "integer", "format": "int32", "minimum": 1},
        "at": S("Timestamp"),
        "by": S("UserRef"),
        "note": {"type": "string", "description": "What changed and why."},
        "bundle_sha256": S("Sha256Hex"),
        "s3_prefix": {"type": "string", "description": "`runs/<run_id>/<rev_no>/`."},
        "item_ids": {"type": "array", "uniqueItems": True, "items": S("ItemId")},
        "schedule": S("Schedule"),
        "question_bank": {"anyOf": [S("QuestionBankVersionRef"), {"type": "null"}], "description": "Null when the revision names none."},
        "source_repo": {"type": ["string", "null"], "format": "uri", "description": "The Run's forge repository the revision was built from. Set for `bundle` revisions too, because an upload is committed to the repository first. Null only when no source is recorded (assumed)."},
        "source_commit": {"type": ["string", "null"], "pattern": "^([0-9a-f]{40}|[0-9a-f]{64})$",
                          "description": "The full commit SHA the revision was built from (format assumed). For a `bundle`, the commit the worker made. Null only when no source is recorded (assumed)."},
        "manifest": {"type": "object", "description": "Parsed from the bundle. Only with `?include=manifest`."},
    }, "One entry of the Run's append-only revision list. Addressed by `rev_no`; it has no `id` of its own.")
    s["ScheduleEntryInput"] = obj(["starts_at", "ends_at"], {
        "starts_at": S("TimestampInputOrNull"), "ends_at": S("TimestampInputOrNull"),
    }, "A schedule entry to set. Both members are required (assumed); `ends_at` must be after `starts_at`.")
    s["ScheduleInput"] = {"type": "object", "minProperties": 1, "propertyNames": S("ItemId"),
                          "additionalProperties": S("ScheduleEntryInput"),
                          "description": "The schedule entries to replace. Every key must be in the current `item_ids`."}
    s["RevisionCreateBundle"] = obj(["kind", "upload_id", "note"], {
        "kind": {"const": "bundle"},
        "upload_id": {"allOf": [S("Uuid")], "description": "A `complete`, unused upload made for this Run."},
        "note": {"type": "string", "minLength": 1},
        "question_bank_id": {"allOf": [S("UuidOrNull")], "description": "A version of the bank of the Run's Course, or `422 validation`."},
    }, "A revision from an uploaded ZIP. Built by a worker: `202` with a Job. The worker commits the upload to the Run's repository on top of the latest head and builds from that commit. It checks the whole-file `sha256`, and fails the Job with `validation` on a mismatch.")
    s["RevisionCreateForge"] = obj(["kind", "source_commit", "note"], {
        "kind": {"const": "forge"},
        "source_commit": {"type": "string", "pattern": "^([0-9a-f]{40}|[0-9a-f]{64})$", "description": "A full commit SHA (length assumed) on a protected branch of the Run's own repository. Otherwise the Job fails with `validation`."},
        "note": {"type": "string", "minLength": 1},
        "question_bank_id": {"allOf": [S("UuidOrNull")], "description": "A version of the bank of the Run's Course, or `422 validation`."},
    }, "A revision built from a forge commit. Built by a worker: `202` with a Job.")
    s["RevisionCreateSchedule"] = obj(["kind", "schedule", "note"], {
        "kind": {"const": "schedule"},
        "schedule": S("ScheduleInput"),
        "note": {"type": "string", "minLength": 1},
    }, "A schedule-only revision. Synchronous: `201` with the Revision.")
    s["RevisionCreate"] = {
        "description": "Body of `POST /runs/{run}/revisions`. `note` is required in every kind (assumed).",
        "oneOf": [S("RevisionCreateBundle"), S("RevisionCreateForge"), S("RevisionCreateSchedule")],
        "discriminator": {"propertyName": "kind", "mapping": {
            "bundle": "#/components/schemas/RevisionCreateBundle",
            "forge": "#/components/schemas/RevisionCreateForge",
            "schedule": "#/components/schemas/RevisionCreateSchedule",
        }},
    }

    # Uploads, question banks, jobs ------------------------------------------------------------
    s["Upload"] = obj(["id", "run", "course", "size_bytes", "sha256", "part_size", "parts_total", "parts_received",
                       "status", "expires_at", "job", "created_by", "created_at", "updated_at"], {
        "id": S("Uuid"),
        "run": {"anyOf": [S("RunRef"), {"type": "null"}], "description": "Set for a bundle upload; null for a question-bank upload."},
        "course": {"anyOf": [S("CourseRef"), {"type": "null"}], "description": "Set for a question-bank upload; null for a bundle upload."},
        "size_bytes": {"type": "integer", "format": "int64", "minimum": 1},
        "sha256": {"allOf": [S("Sha256Hex")], "description": "The whole file's SHA-256. The worker verifies it."},
        "part_size": {"type": "integer", "format": "int32", "minimum": 1, "description": "From the `upload_part_size` setting at creation."},
        "parts_total": {"type": "integer", "format": "int32", "minimum": 1, "description": "`size_bytes / part_size`, rounded up."},
        "parts_received": {"type": "array", "uniqueItems": True, "items": {"type": "integer", "format": "int32", "minimum": 1},
                           "description": "Read from S3. Empty once the upload is `complete`."},
        "status": S("UploadStatus"),
        "expires_at": {"allOf": [S("Timestamp")], "description": "`created_at` plus `upload_expiry`."},
        "job": {"anyOf": [S("JobRef"), {"type": "null"}], "description": "The Job that used the upload, or null. An upload is used once."},
        "created_by": S("UserRef"),
        "created_at": S("Timestamp"),
        "updated_at": S("Timestamp"),
    }, "A multipart upload through the API.")
    s["QuestionBankVersionSummary"] = obj(["id", "course", "version_no", "note", "sha256", "created_by", "created_at"], {
        "id": {"allOf": [S("Uuid")], "description": "The `question_bank_id` a revision names. Got from the `qb.build` Job result or the version list."},
        "course": S("CourseRef"),
        "version_no": {"type": "integer", "format": "int32", "minimum": 1},
        "note": {"type": ["string", "null"], "description": "The note given when the version was created, or null."},
        "sha256": S("Sha256Hex"),
        "created_by": S("UserRef"),
        "created_at": S("Timestamp"),
    }, "A question bank version without `question_ids`.")
    s["QuestionInfo"] = obj(["id", "tags"], {
        "id": {"type": "string"},
        "tags": {"type": "array", "items": {"type": "string", "pattern": "^[a-z0-9_-]+:[a-z0-9_.-]+$"},
                 "description": "`key:value` strings, for example `type:hard` (pattern assumed)."},
    }, "A question id with its tags. Never the question.")
    s["QuestionBankVersion"] = {
        "description": "An immutable question bank version. The questions, answer keys and `s3_key` are never returned.",
        "allOf": [S("QuestionBankVersionSummary"), {"type": "object", "required": ["question_ids"], "properties": {
            "question_ids": {"type": "array", "items": S("QuestionInfo")}}}],
    }
    s["QuestionBank"] = obj(["course", "latest"], {
        "course": S("CourseRef"), "latest": S("QuestionBankVersionSummary"),
    }, "The one question bank of a Course, with its latest version.")
    s["RevNoResult"] = obj(["rev_no"], {"rev_no": {"type": "integer", "format": "int32", "minimum": 1}},
                           "Result of `revision.build` and `run.rebuild_public`.")
    s["QbBuildResult"] = obj(["question_bank_id", "version_no"], {
        "question_bank_id": S("Uuid"), "version_no": {"type": "integer", "format": "int32", "minimum": 1},
    }, "Result of `qb.build`.")
    s["PurgeResult"] = obj(["purged"], {"purged": {"type": "boolean"}}, "Result of `run.purge`.")
    s["StatusMoveResult"] = obj(["from", "to"], {"from": S("RunStatus"), "to": S("RunStatus")},
                                "Result of `run.status_move`.")
    s["CertificateIssueResult"] = obj(["serial"], {"serial": {"type": "string"}}, "Result of `certificate.issue`.")
    s["ErasureResult"] = obj(["erased"], {"erased": {"type": "boolean"}}, "Result of `user.erasure`.")
    s["IdentityLockResult"] = obj(["user"], {"user": S("UserRef")}, "Result of `system.identity_lock`.")
    s["JobResult"] = {"description": "What a succeeded Job made. The shape depends on `kind`.",
                      "anyOf": [S("RevNoResult"), S("QbBuildResult"), S("PurgeResult"), S("StatusMoveResult"),
                                S("CertificateIssueResult"), S("ErasureResult"), S("IdentityLockResult")]}
    s["Job"] = obj(["id", "kind", "status", "run", "course", "created_by", "created_at", "updated_at",
                    "started_at", "finished_at", "result", "problem", "warnings"], {
        "id": S("Uuid"),
        "kind": S("JobKind"),
        "status": S("JobStatus"),
        "run": {"anyOf": [S("RunRef"), {"type": "null"}], "description": "Null for question-bank and system jobs."},
        "course": {"anyOf": [S("CourseRef"), {"type": "null"}], "description": "Set for question-bank jobs."},
        "created_by": {"anyOf": [S("UserRef"), {"type": "null"}], "description": "Null for system jobs."},
        "created_at": S("Timestamp"),
        "updated_at": {"allOf": [S("Timestamp")], "description": "Assumed, by the data model's rule for mutable tables."},
        "started_at": S("TimestampOrNull"),
        "finished_at": S("TimestampOrNull"),
        "result": {"anyOf": [S("JobResult"), {"type": "null"}], "description": "Set on success, by `kind` (see JobKind). Null for `repo.create` and `repo.sync_access`, which have no result (assumed)."},
        "problem": {"anyOf": [S("Problem"), {"type": "null"}], "description": "Set on failure: the problem a synchronous error would have been."},
        "warnings": {"type": "array", "items": {"type": "object"},
                     "description": "Non-blocking findings, such as WCAG failures. Shape not fixed yet (assumed: open objects)."},
    }, "Status of asynchronous work. Poll it at its `Location`; webhooks are future. Job rows are deleted after 30 days (assumed).")

    # Content ----------------------------------------------------------------------
    s["ReadInfo"] = obj(["allowed", "via", "href", "expires_at"], {
        "allowed": {"type": "boolean", "description": "Whether the caller may read the item now."},
        "via": S("ReadVia"),
        "href": {"type": ["string", "null"], "format": "uri-reference",
                 "description": "`public`: the stable CDN URL under `public_base`. `gated` in the outline: the API item URL. `gated` in an item read: the one-time start URL on the content host. `none`: null."},
        "expires_at": {"allOf": [S("TimestampOrNull")], "description": "Set only for a gated item read: when the start URL stops working (about 30 seconds)."},
        "reason": {"$ref": "#/components/schemas/ProblemType",
                   "enum": [PROBLEMS + "sign-in-required", PROBLEMS + "enrolment-required", PROBLEMS + "not-yet-available"],
                   "description": "Only for `none`: the problem type a read would return."},
        "available_from": {"allOf": [S("Timestamp")], "description": "Only with reason `not-yet-available`."},
    }, "How the caller can read one item (flow 3).",
        allOf=[
            {"if": kind_is("via", "none"),
             "then": {"required": ["reason"], "properties": {"allowed": {"const": False}, "href": {"type": "null"}, "expires_at": {"type": "null"}, "reason": S("ProblemType")}},
             "else": {"properties": {"allowed": {"const": True}, "href": {"type": "string"}}}},
        ])
    s["OutlineItemFlags"] = obj(["teaser", "preview"], {
        "teaser": {"type": "boolean"},
        "preview": {"type": "boolean"},
        "hidden": {"type": "boolean", "description": "Only for authors and moderators, who also see hidden items (assumed)."},
    }, "Manifest flags of an item.")
    s["OutlineItem"] = obj(["item_id", "title", "kind", "path", "flags", "starts_at", "ends_at", "read"], {
        "item_id": S("ItemId"),
        "title": {"type": "string"},
        "kind": {"type": "string", "description": "Item kind from the manifest, for example `video`."},
        "path": {"type": "string", "description": "Path of the item inside the revision."},
        "flags": S("OutlineItemFlags"),
        "starts_at": S("TimestampOrNull"),
        "ends_at": S("TimestampOrNull"),
        "read": S("ReadInfo"),
    }, "One item of the outline. Items marked `hidden` are left out, except for authors and moderators.")
    s["ItemRead"] = obj(["item_id", "read"], {"item_id": S("ItemId"), "read": S("ReadInfo")},
                        "Result of an item read as JSON.")
    s["SignedUrl"] = obj(["url", "expires_at"], {
        "url": {"type": "string", "format": "uri"},
        "expires_at": S("Timestamp"),
    }, "A single short-lived file URL.")

    # Enrolments ---------------------------------------------------------------
    s["Enrolment"] = obj(["id", "user", "run", "status", "enrolled_at", "joined_rev", "source", "progress_summary", "created_at", "updated_at"], {
        "id": S("Uuid"),
        "user": S("UserRef"),
        "run": S("RunRef"),
        "status": S("EnrolmentStatus"),
        "enrolled_at": S("Timestamp"),
        "joined_rev": {"type": "integer", "format": "int32", "minimum": 1, "description": "The revision current when the learner joined. Informational."},
        "source": S("EnrolmentSource"),
        "progress_summary": obj(["done", "in_progress", "total"], {
            "done": {"type": "integer", "format": "int32", "minimum": 0},
            "in_progress": {"type": "integer", "format": "int32", "minimum": 0},
            "total": {"type": "integer", "format": "int32", "minimum": 0, "description": "Items of the Run."},
        }, "Counts computed from the Progress rows, for a progress bar."),
        "created_at": S("Timestamp"),
        "updated_at": S("Timestamp"),
    }, "An Enrolment. One per User and Run.")
    s["Progress"] = obj(["id", "item_id", "state", "last_position", "created_at", "updated_at"], {
        "id": {"allOf": [S("Uuid")], "description": "Assumed, by the data model's rule for tables."},
        "item_id": S("ItemId"),
        "state": S("ProgressState"),
        "last_position": {"type": ["integer", "null"], "format": "int32", "minimum": 0, "description": "For example video seconds."},
        "created_at": S("Timestamp"),
        "updated_at": S("Timestamp"),
    }, "Progress on one item of an Enrolment.")
    s["Certificate"] = obj(["id", "serial", "issued_at", "status", "download", "created_at", "updated_at"], {
        "id": S("Uuid"),
        "serial": {"type": "string", "description": "Public verification number."},
        "issued_at": S("Timestamp"),
        "status": S("CertificateStatus"),
        "download": {"allOf": [S("SignedUrl")], "description": "A short-lived URL to the PDF."},
        "created_at": S("Timestamp"),
        "updated_at": S("Timestamp"),
    }, "A Certificate of an Enrolment.")

    # Audit --------------------------------------------------------------------
    s["AuditObject"] = obj(["type", "id"], {
        "type": {"type": "string", "enum": ["user", "consent", "role_grant", "role", "org", "course", "run", "upload", "question_bank", "enrolment", "certificate", "setting"], "description": "The entity type the action changes or reads. Closed enum."},
        "id": S("Uuid"),
    }, "The object of an audit event: the thing the action changes or reads. For example, `revision.append` has the Run, with `rev_no` in `detail`, and `qb.append` has the question bank. For settings and roles, which the API addresses by key or name, `id` is the row's UUID and `detail` holds the key or name.")
    s["AuditEvent"] = obj(["id", "occurred_at", "actor", "action", "object", "org", "run", "client_ip", "request_id", "detail"], {
        "id": S("Uuid"),
        "occurred_at": S("Timestamp"),
        "actor": {"anyOf": [S("UserRef"), {"type": "null"}], "description": "Null for system events."},
        "action": S("AuditAction"),
        "object": {"anyOf": [S("AuditObject"), {"type": "null"}], "description": "The object of the action. Null for `audit.search` and `query.unbounded`, whose `detail` holds the endpoint and the filter, and for the `user.read` of `POST /users/lookup`, whose `detail` holds the ids returned."},
        "org": {"anyOf": [S("OrgRef"), {"type": "null"}], "description": "Set at write time from the target, never updated. Null for platform-level events. For `audit.search` and `query.unbounded`, set when the search is limited to one Org."},
        "run": {"anyOf": [S("RunRef"), {"type": "null"}], "description": "Set at write time from the target, never updated. Null when there is no Run. For `audit.search` and `query.unbounded`, set when the search is limited to one Run."},
        "client_ip": {"type": ["string", "null"], "description": "Real client IP (IPv4 or IPv6) from the trusted edge header. Null for system events (assumed)."},
        "request_id": {"anyOf": [S("RequestId"), {"type": "null"}], "description": "Null for system events (assumed)."},
        "detail": {"type": "object", "description": "Action-specific detail. No secrets and no unnecessary personal data."},
    }, "One append-only audit event.")

    # Request bodies -------------------------------------------------------------
    s["ConsentInput"] = obj(["purpose", "action", "notice_version", "notice_sha256"], {
        "purpose": S("ConsentPurpose"),
        "action": S("ConsentAction"),
        "notice_version": {"allOf": [S("NoticeVersion")], "description": "Must be the notice the server offers now, or `422 validation`."},
        "notice_sha256": S("Sha256Hex"),
    }, "One consent row to append. The server sets `recorded_at` and `source`.")
    s["OnboardingInput"] = obj(["date_of_birth", "consents"], {
        "date_of_birth": S("Date"),
        "apaar_abc_id": {"type": ["string", "null"]},
        "consents": {"type": "array", "minItems": 1, "items": S("ConsentInput"),
                     "description": "A grant of every `required` purpose is needed, or `422 validation`."},
    }, "Body of `POST /users/me/onboarding`. `legal_name` is taken from the token.")
    s["UserPatch"] = obj([], {
        "date_of_birth": {"allOf": [S("Date")], "description": "Only inside the on-boarding window, else `409 identity-locked`."},
        "apaar_abc_id": {"type": ["string", "null"], "description": "Only until `apaar_locks_at`, else `409 identity-locked`."},
        "meta": S("Meta"),
    }, "JSON Merge Patch of the caller's User.")
    s["Reason"] = obj(["reason"], {"reason": {"type": "string", "minLength": 1}}, "A reason, recorded in the AuditEvent.")
    s["IdentityCorrection"] = obj(["reason"], {
        "legal_name": {"type": "string", "minLength": 1},
        "date_of_birth": S("Date"),
        "apaar_abc_id": {"type": ["string", "null"], "description": "A locked field once `apaar_locks_at` has passed."},
        "reason": {"type": "string", "minLength": 1},
    }, "Body of an identity correction. At least one field besides `reason`.",
        anyOf=[{"required": ["legal_name"]}, {"required": ["date_of_birth"]}, {"required": ["apaar_abc_id"]}])
    s["RoleGrantCreate"] = obj(["user", "roles", "scope"], {
        "user": {"allOf": [S("Uuid")], "description": "The User to grant to."},
        "roles": {"type": "array", "minItems": 1, "uniqueItems": True, "items": S("RoleName"),
                  "description": "One grant is made per role."},
        "scope": S("ScopeInput"),
        "valid_from": {"allOf": [S("TimestampInputOrNull")], "description": "Null means now."},
        "valid_to": {"allOf": [S("TimestampInputOrNull")], "description": "Null means open-ended."},
    }, "Body of `POST /role-grants`. All or nothing. `learner` is granted at Run scope only.")
    s["RoleCreate"] = obj(["name", "permissions"], {
        "name": S("RoleName"),
        "permissions": {"type": "array", "uniqueItems": True, "items": S("Permission")},
    }, "Body of `POST /roles`. A name that exists gets `422 validation`.")
    s["RoleReplace"] = obj(["permissions"], {
        "permissions": {"type": "array", "uniqueItems": True, "items": S("Permission")},
    }, "Body of `PUT /roles/{name}`: the whole permission list.")
    s["OrgPatch"] = obj([], {
        "name": {"type": "string", "minLength": 1},
        "external_ref": {"type": ["string", "null"]},
    }, "JSON Merge Patch of an Org. `kind` is not changed through the API (assumed).")
    s["CourseCreate"] = obj(["slug", "title"], {
        "slug": {"allOf": [S("Slug")], "maxLength": 40, "pattern": "^[a-z]", "description": "Pattern `^[a-z][a-z0-9]*(-[a-z0-9]+)*$`, 3 to 40 characters (length assumed). A slug that breaks the rule, or is reserved, gets `422 validation`. Reserved: the fixed minimum list (`search`, `new`, `me`, `admin`, `api`, `runs`, `items`, `settings`, `courses`, `orgs`) plus the `reserved_slugs` setting."},
        "title": {"type": "string", "minLength": 1},
        "summary": {"type": "string", "description": "Defaults to an empty string (assumed)."},
        "meta": {"allOf": [S("Meta")], "description": "Defaults to `{}` (assumed)."},
    }, "Body of `POST /orgs/{id}/courses`. The server allocates `code`.")
    s["CoursePatch"] = obj([], {
        "title": {"type": "string", "minLength": 1},
        "summary": {"type": "string"},
        "meta": S("Meta"),
    }, "JSON Merge Patch of a Course. `slug` and `code` never change.")
    s["RunPatch"] = obj([], {
        "name": {"type": "string", "minLength": 1},
        "starts_at": S("TimestampInputOrNull"),
        "ends_at": S("TimestampInputOrNull"),
        "enrol_opens_at": S("TimestampInputOrNull"),
        "enrol_closes_at": S("TimestampInputOrNull"),
        "capacity": {"type": ["integer", "null"], "format": "int32", "minimum": 0},
        "certificate_rules": {"type": ["object", "null"], "description": "Validated against its JSON schema."},
        "meta": S("Meta"),
        "access_mode": S("AccessMode"),
        "access_audience": S("AccessAudience"),
    }, "JSON Merge Patch of a Run. After the patch, `access_audience` must be null exactly when `access_mode` is `closed` (`422`).")
    s["RunCreate"] = {
        "description": "Body of `POST /courses/{course}/runs`. Only `name` is required. Absent fields default to null, and `access_mode` to `closed` (assumed).",
        "allOf": [S("RunPatch"), {"type": "object", "required": ["name"], "properties": {"name": {"type": "string", "minLength": 1},
            "fork_of": {"anyOf": [S("RunKey"), {"type": "null"}], "description": "A Run id or `ccc-rrr` whose repository is copied into the new one. The caller needs `repo.read` on it, else `403 forbidden` (assumed). Null for an empty repository."}}}],
        "if": {"properties": {"access_mode": {"enum": ["open", "preview"]}}, "required": ["access_mode"]},
        "then": {"required": ["access_audience"], "properties": {"access_audience": {"type": "string"}}},
        "else": {"properties": {"access_audience": {"type": "null"}}},
    }
    s["UploadCreate"] = obj(["size_bytes", "sha256"], {
        "size_bytes": {"type": "integer", "format": "int64", "minimum": 1, "description": "Above `upload_max_bytes` gets `413 upload-too-large`."},
        "sha256": {"allOf": [S("Sha256Hex")], "description": "The whole file's SHA-256."},
    }, "Body of an upload create.")
    s["QuestionBankVersionCreate"] = obj(["upload_id"], {
        "upload_id": {"allOf": [S("Uuid")], "description": "A `complete`, unused bank upload of this Course."},
        "note": {"type": ["string", "null"], "description": "Kept on the version. Null or absent gives a null `note` (assumed)."},
    }, "Body of `POST /courses/{course}/question-bank/versions`.")
    s["ProgressUpdate"] = obj(["state"], {
        "state": S("ProgressState"),
        "last_position": {"type": ["integer", "null"], "format": "int32", "minimum": 0},
    }, "Body of `PUT /enrolments/{id}/progress/{item_id}`.")
    s["SettingUpdate"] = obj(["value"], {
        "value": {"description": "Any JSON value, validated per key (see Setting)."},
    }, "Body of `PUT /settings/{key}`.")

    # Search ----------------------------------------------------------------------
    s["TimestampRange"] = {"type": "object", "minProperties": 1, "additionalProperties": False,
                           "properties": {k: S("TimestampInput") for k in ("gte", "lte", "gt", "lt")},
                           "description": "A range. Any subset of the four bounds."}
    s["UuidMatch"] = match("Uuid", "Equality on a UUID, or `{\"in\": [...]}`.")
    s["RoleNameMatch"] = match("RoleName", "Equality on a role name, or `{\"in\": [...]}`.")
    s["RunStatusMatch"] = match("RunStatus", "Equality on a Run status, or `{\"in\": [...]}`.")
    s["AuditActionMatch"] = match("AuditAction", "Equality on an audit action, or `{\"in\": [...]}`.")
    s["CourseSearchFilter"] = {"type": "object", "additionalProperties": False, "properties": {
        "org": S("UuidMatch"),
        "q": {"type": "string", "minLength": 1, "description": "Case-insensitive text match on `title` and `summary`."},
        "run_status": {"allOf": [S("RunStatusMatch")], "description": "Defaults to the current statuses. `closed` and `archived` find the archive. `draft`, `submitted` and `suspended` never match."},
        "starts_at": S("TimestampRange"),
        "ends_at": S("TimestampRange"),
        "enrol_opens_at": S("TimestampRange"),
        "enrol_closes_at": S("TimestampRange"),
    }, "description": "Conditions, all of which must hold. The Run filters match a Course when one of its Runs meets all of them together (assumed). An unknown field or operator gets `422 validation`."}
    s["RoleGrantSearchFilter"] = {"type": "object", "additionalProperties": False, "properties": {
        "user": S("UuidMatch"),
        "role": S("RoleNameMatch"),
        "scope_type": S("ScopeType"),
        "scope_id": {"type": "string", "minLength": 1, "description": "A UUID, or the short form of a Course or Run, as in the `GET` subset (assumed)."},
        "active": {"type": "boolean", "description": "Whether `valid_from <= now() < valid_to`."},
        "valid_from": S("TimestampRange"),
        "valid_to": S("TimestampRange"),
    }, "description": "Conditions, all of which must hold. An unknown field or operator gets `422 validation`."}
    s["AuditEventSearchFilter"] = {"type": "object", "additionalProperties": False, "properties": {
        "actor": S("UuidMatch"),
        "action": S("AuditActionMatch"),
        "object_type": {"type": "string", "enum": ["user", "consent", "role_grant", "role", "org", "course", "run", "upload", "question_bank", "enrolment", "certificate", "setting"]},
        "object_id": S("Uuid"),
        "org": S("Uuid"),
        "run": S("RunKey"),
        "occurred_at": S("TimestampRange"),
    }, "description": "Conditions, all of which must hold. An unknown field or operator gets `422 validation`."}

    def search(filt, fields, default, description):
        return obj([], {
            "filter": S(filt),
            "sort": dict(sort_items(fields), default=default,
                         description="Sortable fields. A leading `-` means descending. Ties are broken by `id`."),
            "limit": S("Limit"),
            "cursor": S("CursorOrNull"),
        }, description)

    s["CourseSearch"] = search("CourseSearchFilter", ["title", "created_at", "starts_at"], ["title"],
                               "Body of `POST /courses/search`.")
    s["RoleGrantSearch"] = search("RoleGrantSearchFilter", ["-valid_from", "created_at"], ["-valid_from"],
                                  "Body of `POST /role-grants/search`.")
    s["AuditEventSearch"] = search("AuditEventSearchFilter", ["-occurred_at"], ["-occurred_at"],
                                   "Body of `POST /audit-events/search`.")

    # Lists -----------------------------------------------------------------------
    s["ConsentsPage"] = obj(["state", "items", "next_cursor"], {
        "state": {"type": "array", "items": S("ConsentState"), "description": "Every purpose. Always whole."},
        "items": {"type": "array", "items": S("Consent"), "description": "One page of the history, newest first."},
        "next_cursor": S("CursorOrNull"),
    }, "Consent state and history. The cursor pages `items` only.")
    s["NoticeList"] = paged("Notice", "A page of Notices, newest first.")
    s["RoleGrantList"] = paged("RoleGrant", "A page of role grants.")
    s["RoleList"] = unpaged("Role", "All roles. Not paged.")
    s["SettingList"] = unpaged("Setting", "All settings. Not paged.")
    s["OrgList"] = paged("Org", "A page of Orgs, by `name`.")
    s["CourseList"] = paged("Course", "A page of Courses, each with its current Runs.")
    s["RunList"] = paged("Run", "A page of Runs.")
    s["RevisionList"] = paged("Revision", "A page of revisions, newest first, without `manifest`.")
    s["QuestionBankVersionList"] = paged("QuestionBankVersion", "A page of bank versions, newest first.")
    s["OutlineItemList"] = unpaged("OutlineItem", "The outline for the caller. Not paged.")
    s["EnrolmentList"] = paged("Enrolment", "A page of Enrolments.")
    s["ProgressList"] = paged("Progress", "A page of Progress rows.")
    s["AuditEventList"] = paged("AuditEvent", "A page of audit events, newest first.")
    return s
