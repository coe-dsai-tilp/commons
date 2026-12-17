"""Schemas of the forum API (docs/forum/api.md). JSON Schema 2020-12 as in OAS 3.2."""
import copy

from common import S, uid, PROBLEMS

TYPES = ["discussion", "post_report", "content_report", "grievance", "staff_note"]
STATUSES = ["open", "in_progress", "resolved", "dismissed", "withdrawn",
            "locked", "hidden", "removed", "closed"]

# Problem types of docs/forum/api.md section 1 and 5 (the suffix after the base).
PROBLEM_SLUGS = [
    "malformed-request", "validation", "unauthenticated", "forbidden", "not-found",
    "user-erased", "user-suspended", "unsupported-media-type", "precondition-required",
    "precondition-failed", "idempotency-key-reuse", "idempotency-in-progress",
    "rate-limited", "internal", "thread-closed", "invalid-transition",
    "target-not-found", "attachment-blocked", "upload-too-large",
]

TS = "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\\.[0-9]+)?\\+05:30$"


def null(schema):
    return {"anyOf": [schema, {"type": "null"}]}


def obj(props, required=None, desc=None, example=None, extra=None):
    s = {"type": "object", "properties": props,
         "required": list(props) if required is None else required,
         "additionalProperties": False}
    if desc:
        s["description"] = desc
    if extra:
        s.update(extra)
    if example is not None:
        s["examples"] = [example]
    return s


def ts(desc):
    return {"$ref": "#/components/schemas/Timestamp", "description": desc}


# Ids of the example objects.
RUN = uid("forum-run")
OTTER = uid("forum-otter")
OFFICER = uid("forum-officer")
THREAD = uid("forum-thread")
REPLY = uid("forum-reply")
ATT = uid("forum-attachment")

USER_EX = {"id": OTTER, "display_name": "Quiet Otter"}
RUN_EX = {"id": RUN, "short": "a3f-0b2", "name": "Spring 2027"}

THREAD_EX = {
    "id": THREAD, "ref": "GRV-2026-000012", "type": "grievance", "run": RUN_EX,
    "subject": {"type": "item", "ref": "a3f-0b2-07"}, "target": None, "audience": None,
    "author": USER_EX, "participants": [],
    "title": "Wrong name on my certificate", "body": "My certificate shows a spelling mistake.",
    "status": "in_progress", "assignee": {"id": OFFICER, "display_name": "Grievance Officer"},
    "ack_due_at": "2027-02-01T10:00:00+05:30", "due_at": "2027-02-16T10:00:00+05:30",
    "acknowledged_at": "2027-02-01T11:30:00+05:30", "resolution": None, "resolved_by": None,
    "resolved_at": None, "closed_at": None, "edited_at": None, "reply_count": 2,
    "last_activity_at": "2027-02-02T09:00:00+05:30", "created_at": "2027-02-01T10:00:00+05:30",
    "can": {"reply": True, "edit": False, "withdraw": True, "handle": False},
}
REPLY_EX = {
    "id": REPLY, "thread": THREAD, "author": USER_EX, "body": "I have attached the scan.",
    "internal": False, "status": "visible", "edited_at": None,
    "created_at": "2027-02-01T12:00:00+05:30", "can": {"edit": False, "moderate": False},
}
ATT_EX = {
    "id": ATT, "thread": THREAD, "reply": None, "name": "scan.pdf",
    "content_type": "application/pdf", "size_bytes": 482113, "scan_status": "pending",
    "created_at": "2027-02-01T10:05:00+05:30",
}
EVENT_EX = {
    "id": uid("forum-event"), "actor": {"id": OFFICER, "display_name": "Grievance Officer"},
    "action": "status", "detail": {"from": "open", "to": "in_progress"},
    "at": "2027-02-01T11:30:00+05:30",
}


def page(name, item):
    return obj({"items": {"type": "array", "items": S(item)},
                "next_cursor": null({"$ref": "#/components/schemas/Cursor"}),
                "truncated": {"type": "boolean",
                              "description": "True on the last page when the depth cap cut the list."}},
               required=["items", "next_cursor"],
               desc="One page of %s. `next_cursor` is null on the last page. There are no totals." % name)


def build_schemas():
    sc = {}
    sc["Uuid"] = {"type": "string", "format": "uuid",
                  "pattern": "^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$",
                  "description": "A lowercase UUID."}
    sc["Timestamp"] = {"type": "string", "format": "date-time", "pattern": TS,
                       "description": "ISO 8601 with the IST offset `+05:30`, never `Z`."}
    sc["Cursor"] = {"type": "string", "minLength": 1,
                    "description": "Opaque, signed. Expires after 24 hours and is bound to its filter, sort and caller."}
    sc["ThreadRef"] = {"type": "string", "pattern": "^[A-Z]{2,5}-[0-9]{4}-[0-9]{6}$",
                       "description": "The readable reference of a thread: type prefix, year, number.",
                       "examples": ["GRV-2026-000012"]}
    sc["ThreadType"] = {"type": "string", "enum": TYPES,
                        "description": "`discussion`, `post_report`, `content_report`, `grievance`, or `staff_note` (an internal note, proposed)."}
    sc["ThreadStatus"] = {"type": "string", "enum": STATUSES,
                          "description": "Each type allows a few of these. See `GET /thread-types`."}
    sc["ReplyStatus"] = {"type": "string", "enum": ["visible", "hidden", "removed"]}
    sc["Audience"] = {"type": "string", "enum": ["authors", "moderators", "admins"],
                      "description": "Who may read an internal note: anyone with `note.read` in scope (`authors`), also `run.approve` (`moderators`), or also `user.suspend` (`admins`)."}
    sc["UserRef"] = obj({"id": S("Uuid"), "display_name": {"type": "string", "minLength": 1, "maxLength": 64}},
                        desc="A User as the forum shows them: the display name, never the legal name. `Deleted user` after erasure.",
                        example=USER_EX)
    sc["RunRef"] = obj({"id": S("Uuid"), "short": {"type": "string", "pattern": "^[0-9a-f]{3}-[0-9a-f]{3}$"},
                        "name": {"type": "string"}}, example=RUN_EX)
    sc["Subject"] = obj({"type": {"type": "string", "enum": ["run", "item", "course", "user", "enrolment"]},
                         "ref": {"type": "string", "minLength": 1, "maxLength": 100}},
                        desc="What a thread is about, in Core: a Run or Course (`ccc-rrr`, slug), an item (`ccc-rrr-ii`), a User or an Enrolment (ids).",
                        example={"type": "item", "ref": "a3f-0b2-07"})
    sc["TargetIn"] = obj({"kind": {"type": "string", "enum": ["thread", "reply"]}, "id": S("Uuid")},
                         desc="The post a report is about.", example={"kind": "reply", "id": REPLY})
    sc["Target"] = obj({"kind": {"type": "string", "enum": ["thread", "reply"]}, "id": S("Uuid"),
                        "excerpt": null({"type": "string"})},
                       desc="The post a report is about. The excerpt is null unless the caller may see the post.",
                       example={"kind": "reply", "id": REPLY, "excerpt": "You are all idiots"})
    sc["Can"] = obj({"reply": {"type": "boolean"}, "edit": {"type": "boolean"},
                     "withdraw": {"type": "boolean"}, "handle": {"type": "boolean"}},
                    desc="What the caller may do with this thread now. For the UI. Not a security check.")
    sc["Thread"] = obj({
        "id": S("Uuid"), "ref": S("ThreadRef"), "type": S("ThreadType"),
        "run": null(S("RunRef")), "subject": null(S("Subject")), "target": null(S("Target")),
        "audience": null(S("Audience")), "author": S("UserRef"),
        "participants": {"type": "array", "items": S("UserRef"), "maxItems": 10},
        "title": {"type": "string", "minLength": 1, "maxLength": 200},
        "body": {"type": "string", "minLength": 1, "maxLength": 10000},
        "status": S("ThreadStatus"), "assignee": null(S("UserRef")),
        "ack_due_at": null(S("Timestamp")), "due_at": null(S("Timestamp")),
        "acknowledged_at": null(S("Timestamp")),
        "resolution": null({"type": "string", "minLength": 1, "maxLength": 10000}),
        "resolved_by": null(S("UserRef")), "resolved_at": null(S("Timestamp")),
        "closed_at": null(S("Timestamp")), "edited_at": null(S("Timestamp")),
        "reply_count": {"type": "integer", "minimum": 0,
                        "description": "Replies the caller can see."},
        "last_activity_at": S("Timestamp"), "created_at": S("Timestamp"), "can": S("Can"),
    }, desc="A thread: the opening post of any type. Carries a strong `ETag`.", example=THREAD_EX)
    sc["ThreadPage"] = page("threads", "Thread")
    sc["CreateThread"] = obj({
        "type": S("ThreadType"),
        "run": {"type": "string", "description": "Run id or `ccc-rrr`. Required for `discussion`, `post_report` and `content_report`."},
        "title": {"type": "string", "minLength": 1, "maxLength": 200},
        "body": {"type": "string", "minLength": 1, "maxLength": 10000},
        "target": null(S("TargetIn")), "subject": null(S("Subject")), "audience": null(S("Audience")),
    }, required=["type", "title", "body"],
        desc="`target` is required for `post_report` and forbidden for the others. `audience` is required for `staff_note` and forbidden for the others.",
        example={"type": "post_report", "run": "a3f-0b2", "title": "Abusive reply",
                 "body": "The reply insults other learners.", "target": {"kind": "reply", "id": REPLY}})
    sc["UpdateThread"] = obj({"title": {"type": "string", "minLength": 1, "maxLength": 200},
                              "body": {"type": "string", "minLength": 1, "maxLength": 10000}},
                             required=[], desc="JSON Merge Patch. Only the author of an open discussion.",
                             example={"body": "A better question"})
    sc["StatusChange"] = obj({"status": S("ThreadStatus"),
                              "resolution": {"type": "string", "minLength": 1, "maxLength": 10000}},
                             required=["status"],
                             desc="`resolution` is required for `resolved` and `dismissed`.",
                             example={"status": "resolved", "resolution": "The certificate was reissued."})
    sc["AssignBody"] = obj({"assignee": null(S("Uuid"))}, example={"assignee": OFFICER})
    sc["ParticipantsBody"] = obj({"users": {"type": "array", "items": S("Uuid"), "maxItems": 10,
                                            "uniqueItems": True}},
                                 desc="Replaces the list of invited participants.", example={"users": [OTTER]})
    sc["Reply"] = obj({
        "id": S("Uuid"), "thread": S("Uuid"), "author": S("UserRef"),
        "body": null({"type": "string", "minLength": 1, "maxLength": 10000}),
        "internal": {"type": "boolean"}, "status": S("ReplyStatus"),
        "edited_at": null(S("Timestamp")), "created_at": S("Timestamp"),
        "can": obj({"edit": {"type": "boolean"}, "moderate": {"type": "boolean"}}),
    }, desc="A reply. `body` is null for a removed reply, except to handlers.", example=REPLY_EX)
    sc["ReplyPage"] = page("replies", "Reply")
    sc["CreateReply"] = obj({"body": {"type": "string", "minLength": 1, "maxLength": 10000},
                             "internal": {"type": "boolean", "default": False}},
                            required=["body"], desc="`internal` is for handlers only.",
                            example={"body": "I have attached the scan.", "internal": False})
    sc["UpdateReply"] = obj({"body": {"type": "string", "minLength": 1, "maxLength": 10000}},
                            required=[], desc="JSON Merge Patch.", example={"body": "Corrected text"})
    sc["ReplyStatusBody"] = obj({"status": S("ReplyStatus")}, example={"status": "hidden"})
    sc["Attachment"] = obj({
        "id": S("Uuid"), "thread": S("Uuid"), "reply": null(S("Uuid")),
        "name": {"type": "string", "minLength": 1, "maxLength": 255},
        "content_type": {"type": "string", "enum": ["application/pdf", "image/png", "image/jpeg", "text/plain"]},
        "size_bytes": {"type": "integer", "minimum": 1, "maximum": 10485760},
        "scan_status": {"type": "string", "enum": ["pending", "clean", "blocked"]},
        "created_at": S("Timestamp"),
    }, desc="A file on a thread or reply. Types and sizes are assumed.", example=ATT_EX)
    sc["SignedUrl"] = obj({"url": {"type": "string", "format": "uri"},
                           "method": {"type": "string", "enum": ["GET", "PUT"]},
                           "expires_at": S("Timestamp")},
                          desc="A short-lived URL for one request to the file store.",
                          example={"url": "https://files.commons.example/forum/k1?sig=abc", "method": "PUT",
                                   "expires_at": "2027-02-01T10:15:00+05:30"})
    sc["CreateAttachment"] = obj({
        "name": {"type": "string", "minLength": 1, "maxLength": 255},
        "content_type": {"type": "string", "enum": ["application/pdf", "image/png", "image/jpeg", "text/plain"]},
        "size_bytes": {"type": "integer", "minimum": 1},
        "sha256": {"type": "string", "pattern": "^[0-9a-f]{64}$"},
        "reply": null(S("Uuid")),
    }, required=["name", "content_type", "size_bytes", "sha256"],
        example={"name": "scan.pdf", "content_type": "application/pdf", "size_bytes": 482113,
                 "sha256": "a" * 64})
    sc["AttachmentCreated"] = obj({"attachment": S("Attachment"), "upload": S("SignedUrl")},
                                  example={"attachment": ATT_EX, "upload": {
                                      "url": "https://files.commons.example/forum/k1?sig=abc", "method": "PUT",
                                      "expires_at": "2027-02-01T10:15:00+05:30"}})
    det = copy.deepcopy(sc["Attachment"])
    det["properties"]["download"] = null(S("SignedUrl"))
    det["required"] = det["required"] + ["download"]
    det["description"] = "An Attachment with its `download` URL. `download` is set only when `scan_status` is `clean`."
    det["examples"] = [dict(ATT_EX, scan_status="clean", download={
        "url": "https://files.commons.example/forum/k1?sig=def", "method": "GET",
        "expires_at": "2027-02-01T10:20:00+05:30"})]
    sc["AttachmentDetail"] = det
    sc["Event"] = obj({"id": S("Uuid"), "actor": null(S("UserRef")),
                       "action": {"type": "string", "enum": ["create", "status", "assign", "participants"]},
                       "detail": {"type": "object"}, "at": S("Timestamp")},
                      desc="One line of a thread's history. Shown to handlers.", example=EVENT_EX)
    sc["EventPage"] = page("events", "Event")
    rng = obj({"gte": S("Timestamp"), "lte": S("Timestamp"), "gt": S("Timestamp"), "lt": S("Timestamp")},
              required=[])
    inn = lambda item: obj({"in": {"type": "array", "items": item, "minItems": 1}})
    sc["ThreadFilter"] = obj({
        "type": {"oneOf": [S("ThreadType"), inn(S("ThreadType"))]},
        "status": {"oneOf": [S("ThreadStatus"), inn(S("ThreadStatus"))]},
        "run": {"type": "string"}, "org": S("Uuid"), "course": S("Uuid"), "author": S("Uuid"),
        "assignee": {"type": "string", "description": "A User id, or `me`."},
        "created_at": rng, "due_at": rng, "last_activity_at": rng,
        "overdue": {"type": "boolean"}, "q": {"type": "string", "minLength": 1},
    }, required=[], desc="Conditions that must all hold. They apply inside what the caller may see.")
    sc["ThreadSearch"] = obj({
        "filter": S("ThreadFilter"),
        "sort": {"type": "array", "items": {"type": "string", "enum": [
            "last_activity_at", "-last_activity_at", "due_at", "-due_at", "created_at", "-created_at"]}},
        "limit": {"type": "integer", "minimum": 1, "maximum": 100, "default": 20},
        "cursor": null(S("Cursor")),
    }, required=[], example={"filter": {"type": "grievance", "status": {"in": ["open", "in_progress"]},
                                        "overdue": True}, "sort": ["due_at"], "limit": 20})
    sc["ThreadTypeInfo"] = obj({
        "type": S("ThreadType"), "title": {"type": "string"},
        "ref_prefix": {"type": "string", "pattern": "^[A-Z]{2,5}$"},
        "run_required": {"type": "boolean"},
        "visibility": {"type": "string", "enum": ["private", "run_members"]},
        "statuses": {"type": "array", "items": S("ThreadStatus"), "minItems": 1},
        "ack_hours": null({"type": "integer", "minimum": 1}),
        "due_days": null({"type": "integer", "minimum": 1}),
    }, example={"type": "grievance", "title": "Grievance", "ref_prefix": "GRV", "run_required": False,
                "visibility": "private",
                "statuses": ["open", "in_progress", "resolved", "dismissed", "withdrawn"],
                "ack_hours": 24, "due_days": 15})
    sc["ThreadTypeList"] = obj({"items": {"type": "array", "items": S("ThreadTypeInfo")}},
                               desc="Not paged: five types.")
    sc["Capabilities"] = obj({"create": {"type": "array", "items": S("ThreadType")},
                              "handle": {"type": "array", "items": S("ThreadType")}},
                             desc="What the caller may create and handle in the Run asked about, or on the platform. For the UI. Not a security check.",
                             example={"create": ["discussion", "post_report", "content_report", "grievance"],
                                      "handle": []})
    sc["ErasureBody"] = obj({"user": S("Uuid")}, example={"user": OTTER})
    sc["ProblemType"] = {"type": "string", "enum": PROBLEM_SLUGS,
                         "description": "The suffix of the problem `type`, after `%s`." % PROBLEMS}
    sc["Problem"] = obj({
        "type": {"type": "string", "format": "uri", "pattern": "^" + PROBLEMS.replace(".", "\\.") },
        "title": {"type": "string"}, "status": {"type": "integer", "minimum": 400, "maximum": 599},
        "detail": {"type": "string"}, "instance": {"type": "string"},
        "request_id": {"type": "string"},
        "errors": {"type": "array", "items": obj({"pointer": {"type": "string"}, "message": {"type": "string"}})},
    }, required=["type", "title", "status", "request_id"],
        desc="RFC 9457 problem details. Branch on `type`, never on `title`.",
        extra={"additionalProperties": True})
    return sc
