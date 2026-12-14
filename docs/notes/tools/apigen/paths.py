"""The 72 operations of api.md section 5, built from a compact table.

Each call to `op` adds one operation. Error responses are derived from the
rules in `op()` below plus the extra problem types given per operation.
"""
import copy

from common import API, PROBLEMS, S, P, EX, H, R, h, uid
from components import obj

ASHA = "6f1c2b7e-4a9d-4c51-8e3f-1b2a3c4d5e6f"
ADMIN = "0c9d4e1f-7a2b-4c3d-9e8f-5a6b7c8d9e01"
ORG = "5b0e8f3a-2c1d-4e5f-8a9b-0c1d2e3f4a5b"
COURSE = "9d2f6a1c-3b4e-4f5a-8b6c-7d8e9f0a1b2c"
RUN = "2e7b9c4d-5f6a-4b8c-9d0e-1f2a3b4c5d6e"
UPLOAD = "7a3c1e5f-9b2d-4f6a-8c0e-2d4f6a8c0e1b"
JOB = "4c8e2a6f-0b3d-4e7a-9c1f-5b9d3e7a1c2f"
ENROL = "8b4d0f2a-6c8e-4a1b-9d3f-7e5c3a1b9d0f"
NOTICE_URL = "https://github.com/commons-org/commons/blob/e3b0c44298fc1c149afbf4c8996fb92427ae41e4/notices/%s.md"

ANON = [{}, {"oidc": []}, {"bearer": []}]

PATH_PARAMS = {
    "course": "CourseKey", "run": "RunKey", "rrr": "RunCode", "item_id": "ItemIdPath", "rev_no": "RevNo",
    "version_no": "VersionNo", "key": "SettingKey", "n": "PartNumber",
}
ID_PARAMS = [("/users/me/notices/", "NoticeId"), ("/users/", "UserId"), ("/role-grants/", "GrantId"),
             ("/orgs/", "OrgId"), ("/uploads/", "UploadId"), ("/jobs/", "JobId"), ("/enrolments/", "EnrolmentId")]

STATUS_RESPONSE = {400: "BadRequest", 403: "Forbidden", 404: "NotFound", 412: "PreconditionFailed", 410: "Gone",
                   413: "ContentTooLarge", 415: "UnsupportedMediaType", 422: "UnprocessableContent",
                   428: "PreconditionRequired", 429: "TooManyRequests", 500: "InternalError"}
STATUS_TEXT = {400: "Bad request", 401: "Not signed in, or a sign-in is needed", 403: "Forbidden", 404: "Not found",
               409: "Conflict", 410: "Gone", 412: "Precondition failed", 413: "Content too large", 415: "Unsupported media type",
               422: "Unprocessable content", 428: "Precondition required", 429: "Too many requests", 500: "Internal error"}

PATHS = {}
OPS = []  # (method, path, operationId) in api.md order


def path_params(path):
    out = []
    for seg in path.split("/"):
        if seg.startswith("{"):
            name = seg[1:-1]
            if name == "id":
                comp = next(c for prefix, c in ID_PARAMS if path.startswith(prefix))
            elif name == "name":
                comp = "RoleNamePath"
            else:
                comp = PATH_PARAMS[name]
            out.append(P(comp))
    return out


P16 = " Rests on section 7 point 16, not yet confirmed (assumed)."


def problem_response(status, slugs, reauth_main=False):
    note = ""
    if status == 401:
        name = ("ReauthenticationRequired" if reauth_main
                else "SignInRequired" if "sign-in-required" in slugs else "Unauthenticated")
        if "reauthentication-required" in slugs and not reauth_main:
            note = (" `reauthentication-required` only for a `query.unbounded` caller who asks for more than a normal page "
                    "and whose `auth_time` is older than `unbounded_max_age`.")
    elif status == 403:
        name = "ContentForbidden" if ({"enrolment-required", "not-yet-available"} & set(slugs)) else "Forbidden"
    elif status == 409:
        s = set(slugs)
        if "invalid-transition" in s:
            name = "InvalidTransition"
        elif any(x.startswith("upload-") for x in s):
            name = "UploadConflict"
        elif s & {"enrolment-closed", "run-full", "already-enrolled"}:
            name = "EnrolmentConflict"
        elif "identity-locked" in s:
            name = "IdentityConflict"
        else:
            name = "Conflict"
    else:
        name = STATUS_RESPONSE[status]
    text = "%s. Problem types: %s.%s" % (STATUS_TEXT[status], ", ".join("`%s`" % x for x in slugs), note)
    return R(name, text)


def json_body(schema, examples, media="application/json", description=None, required=True):
    b = {"required": required, "content": {media: {"schema": schema, "examples": {
        k: {"summary": v[0], "dataValue": v[1]} for k, v in examples.items()}}}}
    if description:
        b["description"] = description
    return b


def ok(status, description, schema=None, example=None, headers=(), media="application/json", example_ref=None):
    """A success response. headers: names of components.headers."""
    r = {"description": description, "headers": {"X-Request-Id": H("XRequestId")}}
    for name in headers:
        hname = {"ETag": "ETag", "Location": "Location", "RetryAfter": "Retry-After",
                 "ContentHostLocation": "Location", "PartETag": "ETag"}[name]
        r["headers"][hname] = H(name)
    if schema is not None:
        mt = {"schema": schema}
        if example_ref:
            mt["examples"] = {example_ref: EX(example_ref)}
        elif example is not None:
            mt["examples"] = {"example": {"summary": description, "dataValue": example}}
        r["content"] = {media: mt}
    return r


def op(method, path, oid, tag, summary, perm, description, *, auth="user", onb=True, forb=True,
       params=(), body=None, idem=None, ifmatch=False, responses=None, extra=()):
    """Add one operation.

    auth: "user" (signed in), "anon" (anonymous allowed), "none" (no auth at all).
    onb: the call needs on-boarding finished. forb: a permission is checked on a visible resource.
    params: names of components.parameters (headers and query). extra: (status, slug) problems.
    """
    method = method.lower()
    if idem is None:
        idem = "safe" if method == "get" else "idempotent"
    plist = [P(x) for x in params]
    if idem == "optional-key":
        plist.insert(0, P("IdempotencyKey"))
    if ifmatch:
        plist.insert(0, P("IfMatch"))
    problems = {}
    paged_call = "Cursor" in params or (method == "post" and idem == "safe")
    reauth_main = (401, "reauthentication-required") in extra

    def add(status, slug):
        lst = problems.setdefault(status, [])
        if slug not in lst:
            lst.append(slug)

    if auth != "none":
        add(401, "unauthenticated")
        if paged_call:
            add(401, "reauthentication-required")
        add(403, "user-suspended")
        add(410, "user-erased")
        if onb:
            add(403, "onboarding-required")
        if forb:
            add(403, "forbidden")
        add(404, "not-found")
    if body is not None:
        add(400, "malformed-request")
        add(415, "unsupported-media-type")
        add(422, "validation")
    if any(x in ("Cursor", "Limit") or x.startswith("Q") or x in ("Archive", "Include", "FilePath") for x in params):
        add(422, "validation")
    if idem == "optional-key":
        add(400, "malformed-request")
        add(409, "idempotency-in-progress")
        add(422, "idempotency-key-reuse")
    if ifmatch:
        add(400, "malformed-request")
        add(412, "precondition-failed")
        add(428, "precondition-required")
    for status, slug in extra:
        add(status, slug)
    add(429, "rate-limited")
    add(500, "internal")

    resp = dict(responses)
    for status in sorted(problems):
        resp[str(status)] = problem_response(status, problems[status], reauth_main)

    perm_text = perm.replace("`", "")
    o = {
        "operationId": oid,
        "summary": summary,
        "description": description.strip() + "\n\n**Permission:** " + perm + ".",
        "tags": [tag],
    }
    if plist:
        o["parameters"] = plist
    if body is not None:
        o["requestBody"] = body
    o["responses"] = resp
    if auth == "anon":
        o["security"] = copy.deepcopy(ANON)
    elif auth == "none":
        o["security"] = []
    o["x-permission"] = perm_text
    o["x-idempotency"] = idem
    o["x-if-match"] = "required" if ifmatch else "none"

    item = PATHS.setdefault(path, {})
    if "parameters" not in item:
        item["parameters"] = path_params(path) + [P("XRequestId")]
    item[method] = o
    OPS.append((method.upper(), path, oid))


def page(*items):
    return {"items": list(items), "next_cursor": None}


def job(kind, status="queued", **kw):
    j = obj("Job")
    j.update({"id": uid("job-" + kind), "kind": kind, "status": status, "started_at": None,
              "finished_at": None, "result": None, "problem": None, "warnings": []})
    j.update(kw)
    return j


def jobref(name):
    i = uid("job-" + name)
    return {"id": i, "href": API + "/jobs/" + i}


ACCEPTED = "Accepted. The body is the Job; `Location` points to it and `Retry-After` says when to poll."


def build_paths():
    PATHS.clear()
    OPS.clear()
    user = obj("User")
    run = obj("Run")
    course = obj("Course")
    reason = {"reason": "Repeated abuse reported by the Org"}

    # 5.1 Identity and consent -------------------------------------------------
    op("GET", "/users/me", "getMe", "Users", "Read the caller's User",
       "Signed in",
       "The caller's profile, grants, on-boarding state and the notices to show. The first authenticated call creates "
       "the User and its platform `run_auditor` grant, with `granted_by` null (flow 1). Exempt from the on-boarding gate. An `erasure_pending` "
       "User may still call it (assumed); an `erased` User gets `410 user-erased`. Returned with an `ETag`.",
       onb=False, forb=False,
       responses={"200": ok(200, "The caller's User.", S("User"), headers=["ETag"], example_ref="User")})
    op("POST", "/users/me/onboarding", "finishOnboarding", "Users", "Finish on-boarding",
       "Signed in",
       "Finish, or redo inside the window, on-boarding (flow 1). Checks `email_verified` and `email_pattern` "
       "(`403 email-not-allowed`, nothing saved). Sets `legal_name` from the token, saves `date_of_birth` and the consent rows, and sets "
       "`onboarding_finished_at`, in one transaction. A grant of every `required` purpose is needed, and the notice sent must be "
       "the one offered, or `422 validation`. Inside the window it may be sent again: `legal_name` is re-read from the token, and "
       "`date_of_birth` can change (assumed). After the window, `409 identity-locked`. `apaar_abc_id` changes until `apaar_locks_at`. A minor finishes on-boarding "
       "but cannot enrol.",
       onb=False, forb=False, idem="optional-key",
       body=json_body(S("OnboardingInput"), {"onboarding": ("On-boarding with the platform_use consent", {
           "date_of_birth": "2004-05-17", "apaar_abc_id": None, "apaar_locks_at": None,
           "consents": [{"purpose": "platform_use", "action": "grant", "notice_version": NOTICE_URL % "platform",
                         "notice_sha256": h("5d1f")}]})}),
       responses={"200": ok(200, "The User, with `onboarding.finished` true.", S("User"), headers=["ETag"], example_ref="User")},
       extra=[(403, "email-not-allowed"), (409, "identity-locked")])
    op("PATCH", "/users/me", "updateMe", "Users", "Edit the caller's User",
       "Signed in",
       "JSON Merge Patch of `meta`. `date_of_birth` only inside the on-boarding window, and `apaar_abc_id` until `apaar_locks_at`, else `409 identity-locked`.",
       onb=False, forb=False, ifmatch=True,
       body=json_body(S("UserPatch"), {"meta": ("Change a display preference (assumed meta key)", {"meta": {"locale": "en-IN"}})},
                      media="application/merge-patch+json"),
       responses={"200": ok(200, "The updated User.", S("User"), headers=["ETag"], example_ref="User")},
       extra=[(409, "identity-locked")])
    op("GET", "/users/me/consents", "listMyConsents", "Consents", "Read the caller's consents",
       "Signed in",
       "The current state of every purpose (always whole), and one page of the Consent history, newest first. The cursor pages `items` only.",
       onb=False, forb=False, params=["Cursor", "Limit"],
       responses={"200": ok(200, "Consent state and history.", S("ConsentsPage"),
                            {"state": [obj("ConsentState")], "items": [obj("Consent")], "next_cursor": None})})
    op("POST", "/users/me/consents", "recordMyConsent", "Consents", "Grant or withdraw a consent",
       "Signed in",
       "Append one grant or withdrawal. The notice must be the current one for the purpose, or `422 validation`. Withdrawing "
       "`platform_use` is not done here (`422 validation`); it is erasure. Returns `201` with the Consent row and no `Location`: rows are read through the list.",
       onb=False, forb=False, idem="optional-key",
       body=json_body(S("ConsentInput"), {"withdraw": ("Withdraw marketing consent", {
           "purpose": "marketing", "action": "withdraw", "notice_version": NOTICE_URL % "marketing",
           "notice_sha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"})}),
       responses={"201": ok(201, "The Consent row. No `Location`.", S("Consent"),
                            dict(obj("Consent"), action="withdraw", recorded_at="2027-02-02T09:30:00+05:30"))})
    op("GET", "/users/me/notices", "listMyNotices", "Users", "List the caller's notices",
       "Signed in", "All Notices of the caller, newest first.",
       onb=False, forb=False, params=["Cursor", "Limit"],
       responses={"200": ok(200, "A page of Notices.", S("NoticeList"), page(obj("Notice")))})
    op("POST", "/users/me/notices/{id}/read", "markNoticeRead", "Users", "Mark a notice read",
       "Owner", "Set `read_at` on one of the caller's Notices. Not audited (assumed). Another User's Notice is `404`.",
       onb=False, forb=False, idem="optional-key",
       responses={"204": ok(204, "Marked read.")})
    op("POST", "/users/me/erasure", "requestErasure", "Users", "Ask for erasure",
       "Signed in",
       "Ask for erasure; sets `erasure_pending` and starts a Job `user.erasure`. No body. Needs a recent sign-in: the token's "
       "`auth_time` must be within 300 seconds (assumed), else `401 reauthentication-required` with `max_age=300` in `WWW-Authenticate`.",
       onb=False, forb=False, idem="optional-key",
       responses={"202": ok(202, ACCEPTED, S("Job"), job("user.erasure", run=None, course=None), headers=["Location", "RetryAfter"])},
       extra=[(401, "reauthentication-required")])
    op("POST", "/users/me/erasure/cancel", "cancelErasure", "Users", "Cancel an erasure",
       "Signed in",
       "Cancel an erasure in the grace period. The User goes back to the status held before, and the erasure Job ends with "
       "`erased: false`. Needs a recent sign-in, like the request. Any other status gets `409 invalid-transition`.",
       onb=False, forb=False, idem="optional-key",
       responses={"200": ok(200, "The User.", S("User"), example_ref="User")},
       extra=[(401, "reauthentication-required"), (409, "invalid-transition")])
    op("POST", "/users/search", "findUser", "Users", "Find a User by email",
       "`user.read` or a `role.grant:<role>`",
       "Find one User by the whole email, ignoring case. Audited (`user.read`) and rate-limited. No match is `404`.",
       body=json_body(S("UserLookup"), {"email": ("By email", {"email": "asha@example.org"})}),
       responses={"200": ok(200, "The User found.", S("UserFound"), {"id": uid("user-found"), "name": "Asha Rao"})})
    op("POST", "/users/lookup", "lookupUsers", "Users", "Names for several Users",
       "`user.read`, or the caller can already see a grant naming the User",
       "Names for the Users in `ids`, for lists such as grants and audit events. Returns only the Users the caller may see "
       "and leaves the others out, so there is no `403` or `404` for one id. `name` is null before on-boarding and after erasure. "
       "One AuditEvent `user.read` per call, with `object: null` and the ids returned in `detail`. Rate-limited.",
       forb=False,
       body=json_body(S("UserNamesQuery"), {"ids": ("Two Users", {"ids": [uid("user-found"), uid("user-other")]})}),
       responses={"200": ok(200, "The names.", S("UserNames"), {"items": [{"id": uid("user-found"), "name": "Asha Rao"}]})})
    op("GET", "/users/{id}", "getUser", "Users", "Read another User",
       "`user.read`",
       "Read another User. Audited (`user.read`). `user.read` is held by `platform_admin`, `privacy_officer`, and `org_admin` for members of the Org. "
       "An erased User is `410 user-erased` for a caller who holds `org_admin`, and `404` for anyone else.",
       responses={"200": ok(200, "The User.", S("User"), example_ref="User")})
    for action, oid, summ, txt in [
            ("suspend", "suspendUser", "Suspend a User",
             "Suspend the User, with a reason. Audited (`user.suspend`). Allowed only from `active`. The worker removes the User's "
             "forge access, keys, tokens and sessions (`repo.sync_access`)."),
            ("unsuspend", "unsuspendUser", "Unsuspend a User",
             "Lift a suspension, with a reason. Audited (`user.unsuspend`). Allowed only from `suspended`. The worker restores the "
             "User's forge collaborator entries from their grants (`repo.sync_access`).")]:
        txt += (" Other states, including `erasure_pending`, get `409 invalid-transition`. An erased User is `410 user-erased` "
                "for a caller who holds `org_admin`, and `404` for anyone else.")
        op("POST", "/users/{id}/" + action, oid, "Users", summ, "`user.suspend`", txt, idem="optional-key",
           body=json_body(S("Reason"), {"reason": ("A reason", reason)}),
           responses={"200": ok(200, "The User.", S("User"),
                                dict(obj("User"), status="suspended" if action == "suspend" else "active"))},
           extra=[(409, "invalid-transition"), (410, "user-erased")])
    op("POST", "/users/{id}/identity-correction", "correctUserIdentity", "Users", "Correct locked identity fields",
       "`user.correct_identity`",
       "Change locked fields, with a reason; at least one field besides `reason`. Audited (`user.identity_correct`, old and new values). "
       "The User gets a Notice of kind `account`. Needs a recent sign-in of the admin (`auth_time` within 300 seconds, assumed), "
       "else `401 reauthentication-required`.",
       idem="optional-key",
       body=json_body(S("IdentityCorrection"), {"correction": ("Fix a spelling error", {
           "legal_name": "Asha R. Rao", "date_of_birth": "2004-05-17",
           "reason": "Spelling error; checked against the degree certificate"})}),
       responses={"200": ok(200, "The corrected User.", S("User"), dict(obj("User"), legal_name="Asha R. Rao"))},
       extra=[(401, "reauthentication-required")])

    # 5.2 Roles and grants -------------------------------------------------------
    grant = obj("RoleGrant")
    op("POST", "/role-grants", "createRoleGrants", "Role grants", "Grant roles",
       "`role.grant:<role>` at a containing scope",
       "Create one grant per role in `roles`, all or nothing: if any role is not grantable by the caller, none is made (`403`). "
       "`scope.id` takes a UUID or the short form of a Course or Run, and is null for platform scope. `valid_from` null means now. "
       "Returns `201` with the grants in the order of `roles`, and no `Location`. A `learner` grant is made at Run scope only, else "
       "`422 validation`, and an active Enrolment gives `409 already-enrolled`. A `learner` grant also creates or reactivates the Enrolment "
       "with `source` `admin`, bypassing the window and `capacity`, audited as `role.grant` and `enrolment.create` or "
       "`enrolment.reactivate` (flow 4). This rests on section 7 point 21, not yet confirmed (assumed). A minor gets "
       "`403 minor-enrolment-blocked`; this rests on section 7 point 20, not yet confirmed (assumed).",
       idem="optional-key",
       body=json_body(S("RoleGrantCreate"), {"grant": ("Two roles at Course scope", {
           "user": ASHA, "roles": ["author", "course_moderator"], "scope": {"type": "course", "id": "intro-signals"},
           "valid_from": None, "valid_to": None})}),
       responses={"201": ok(201, "The grants made, in the order of `roles`. No `Location`.", S("RoleGrantArray"), [
           dict(grant, id=uid("grant-author"), scope={"type": "course", "id": COURSE, "short": "intro-signals"}),
           dict(grant, id=uid("grant-moderator"), role="course_moderator",
                scope={"type": "course", "id": COURSE, "short": "intro-signals"})])},
       extra=[(403, "minor-enrolment-blocked"), (409, "already-enrolled")])
    op("GET", "/role-grants/{id}", "getRoleGrant", "Role grants", "Read a grant",
       "`role.read` at a scope containing the grant's scope, or the grant's own User",
       "One grant. A User can always read their own grants, also through `GET /users/me`. This call is new in section 7 point 22, "
       "not yet confirmed (assumed).",
       responses={"200": ok(200, "The grant.", S("RoleGrant"), example_ref="RoleGrant")})
    op("POST", "/role-grants/search", "searchRoleGrants", "Role grants", "Search grants",
       "`role.read` at the scope",
       "Filter by `user`, `role` (equality, `in`), `scope_type`, `scope_id`, `active` (equality), `valid_from`, `valid_to` (ranges). "
       "Sort by `-valid_from` (default) or `created_at`. Read-only; returns only grants the caller may read (assumed).",
       idem="safe",
       body=json_body(S("RoleGrantSearch"), {"active": ("Active grants of one User", {
           "filter": {"user": ASHA, "active": True}, "sort": ["-valid_from"], "limit": 20, "cursor": None})}),
       responses={"200": ok(200, "A page of grants.", S("RoleGrantList"), page(grant))})
    op("GET", "/role-grants", "listRoleGrants", "Role grants", "List grants (bot subset)",
       "`role.read` at the scope",
       "The `GET` subset of `POST /role-grants/search`, for bots and `curl`. Returns only grants the caller may read (assumed).",
       params=["QUser", "QRole", "QScopeType", "QScopeId", "QActive", "Cursor", "Limit"],
       responses={"200": ok(200, "A page of grants.", S("RoleGrantList"), page(grant))})
    op("POST", "/role-grants/{id}/end", "endRoleGrant", "Role grants", "End a grant",
       "`role.grant:<role>`",
       "Set `valid_to`, with a reason. Audited (`role.revoke`). Grants are never deleted. Ending a `learner` grant sets the Enrolment to "
       "`removed` (flow 4, assumed). Ending an `author` or `repo_reader` grant changes the forge collaborators (`repo.sync_access`). "
       "A grant already ended gets `409 invalid-transition`.",
       idem="optional-key",
       body=json_body(S("Reason"), {"reason": ("A reason", {"reason": "Left the course team"})}),
       responses={"200": ok(200, "The ended grant.", S("RoleGrant"), dict(grant, valid_to="2027-02-01T10:00:00+05:30"))},
       extra=[(409, "invalid-transition")])
    role = obj("Role")
    op("GET", "/roles", "listRoles", "Roles", "List roles",
       "Signed in", "All roles and their permissions. Not paged.", forb=False,
       responses={"200": ok(200, "All roles.", S("RoleList"), {"items": [role]})})
    op("POST", "/roles", "createRole", "Roles", "Create a role",
       "`role.update` (platform) _(assumed)_",
       "Create a role. Audited (`role.create`). A name that exists, or an unknown permission string, gets `422 validation`. This call is "
       "new in section 7 point 22, not yet confirmed (assumed).",
       idem="optional-key",
       body=json_body(S("RoleCreate"), {"role": ("A new role", {"name": "teaching_assistant", "permissions": ["content.read", "role.read"]})}),
       responses={"201": ok(201, "The Role. `Location` is `/api/v1/roles/{name}`.", S("Role"),
                            dict(role, id=uid("role-ta"), name="teaching_assistant", permissions=["content.read", "role.read"]),
                            headers=["Location", "ETag"])})
    op("GET", "/roles/{name}", "getRole", "Roles", "Read a role",
       "Signed in", "One role and its permissions. Returned with an `ETag`.", forb=False,
       responses={"200": ok(200, "The Role.", S("Role"), headers=["ETag"], example_ref="Role")})
    op("PUT", "/roles/{name}", "replaceRole", "Roles", "Replace a role's permissions",
       "`role.update` (platform)",
       "Replace the permission list. Audited (`role.update`) with old and new. Unknown permission strings get `422 validation`.",
       ifmatch=True,
       body=json_body(S("RoleReplace"), {"permissions": ("New permission list", {
           "permissions": ["run.approve", "run.reject", "role.grant:author", "role.grant:learner", "role.read"]})}),
       responses={"200": ok(200, "The Role.", S("Role"), headers=["ETag"], example_ref="Role")})

    # 5.3 Orgs and courses --------------------------------------------------------
    org = obj("Org")
    op("GET", "/orgs", "listOrgs", "Orgs", "List Orgs",
       "Public", "All Orgs, sorted by `name`. Cached at the edge. Orgs are created by seeding for now (assumed)." + P16,
       auth="anon", onb=False, forb=False,
       params=["Cursor", "Limit"],
       responses={"200": ok(200, "A page of Orgs.", S("OrgList"), page(org))})
    op("GET", "/orgs/{id}", "getOrg", "Orgs", "Read an Org",
       "Public", "One Org. Returned with an `ETag`.", auth="anon", onb=False, forb=False,
       responses={"200": ok(200, "The Org.", S("Org"), headers=["ETag"], example_ref="Org")})
    op("PATCH", "/orgs/{id}", "updateOrg", "Orgs", "Edit an Org",
       "`org.update`", "JSON Merge Patch of `name` and `external_ref`. `kind` is not changed through the API (assumed).",
       ifmatch=True,
       body=json_body(S("OrgPatch"), {"org": ("New name and AISHE code", {
           "name": "Indian Institute of Example, Kanpur", "external_ref": "AISHE-U-0123"})},
           media="application/merge-patch+json"),
       responses={"200": ok(200, "The Org.", S("Org"), dict(org, name="Indian Institute of Example, Kanpur",
                                                            external_ref="AISHE-U-0123"), headers=["ETag"])})
    op("GET", "/orgs/{id}/courses", "listOrgCourses", "Catalogue", "List an Org's catalogue",
       "Public", "The Org's catalogue, by the `GET /courses` rules, limited to the Org (assumed).",
       auth="anon", onb=False, forb=False, params=["Cursor", "Limit"],
       responses={"200": ok(200, "A page of Courses with their current Runs.", S("CourseList"), page(course))})
    op("POST", "/orgs/{id}/courses", "createCourse", "Courses", "Create a Course",
       "`course.create`", "Create a Course in the Org and allocate its `code`. `Location` is `/api/v1/courses/{slug}`.",
       idem="optional-key",
       body=json_body(S("CourseCreate"), {"course": ("A new Course", {
           "slug": "intro-signals", "title": "Introduction to Signals", "summary": course["summary"], "meta": {}})}),
       responses={"201": ok(201, "The Course.", S("Course"), dict(course, current_runs=[]), headers=["Location", "ETag"])})
    op("GET", "/courses", "listCourses", "Catalogue", "List the catalogue",
       "Public",
       "Visible Courses that have a current Run (`scheduled`, `enrolling` or `running`), each with its current Runs, sorted by `title`. "
       "`org` and `q` are the bot subset of `POST /courses/search`. Cached at the edge." + P16,
       auth="anon", onb=False, forb=False, params=["QOrg", "QText", "Cursor", "Limit"],
       responses={"200": ok(200, "A page of Courses.", S("CourseList"), page(course))})
    op("POST", "/courses/search", "searchCourses", "Catalogue", "Search the catalogue",
       "Public",
       "Filter by `org` (equality, `in`), `q` (title and summary), `run_status` (equality, `in`; default the three current statuses; "
       "`closed` and `archived` may be asked for; `draft`, `submitted` and `suspended` never match) and the Run date ranges. The Run "
       "filters match a Course when one of its Runs meets all of them (assumed). Sort by `title` (default), `created_at`, `starts_at`. "
       "Each result is a Course with its `current_runs`." + P16,
       auth="anon", onb=False, forb=False, idem="safe",
       body=json_body(S("CourseSearch"), {"search": ("Courses starting in early 2027", {
           "filter": {"org": ORG, "run_status": {"in": ["enrolling", "running"]},
                      "starts_at": {"gte": "2027-01-01T00:00:00+05:30", "lt": "2027-04-01T00:00:00+05:30"}, "q": "signals"},
           "sort": ["-starts_at", "title"], "limit": 20, "cursor": None})}),
       responses={"200": ok(200, "A page of Courses.", S("CourseList"), page(course))})
    op("GET", "/courses/{course}", "getCourse", "Courses", "Read a Course",
       "Public", "The teaser page: summary and current Runs. Returned with an `ETag`.", auth="anon", onb=False, forb=False,
       responses={"200": ok(200, "The Course.", S("Course"), headers=["ETag"], example_ref="Course")})
    op("PATCH", "/courses/{course}", "updateCourse", "Courses", "Edit a Course",
       "`course.update`", "JSON Merge Patch of `title`, `summary` and `meta`. `slug` and `code` never change.",
       ifmatch=True,
       body=json_body(S("CoursePatch"), {"title": ("New title", {"title": "Introduction to Signals and Systems"})},
                      media="application/merge-patch+json"),
       responses={"200": ok(200, "The Course.", S("Course"), dict(course, title="Introduction to Signals and Systems"),
                            headers=["ETag"])})
    op("GET", "/courses/{course}/runs", "listCourseRuns", "Runs", "List a Course's Runs",
       "Public, visible Runs only",
       "Runs of the Course. Without `archive`, current Runs only. With `archive=true`, every visible Run, current and past "
       "(`scheduled`, `enrolling`, `running`, `closed`, `archived`), newest first. `draft`, `submitted` and `suspended` Runs never appear.",
       auth="anon", onb=False, forb=False, params=["Archive", "Cursor", "Limit"],
       responses={"200": ok(200, "A page of Runs.", S("RunList"), page(run))})
    op("GET", "/courses/{course}/runs/{rrr}", "getCourseRun", "Runs", "Read a Run by its code",
       "As for `GET /runs/{run}`", "One Run by its `code` inside the Course. The same object as `GET /runs/{run}`.",
       auth="anon", onb=False, forb=False,
       responses={"200": ok(200, "The Run.", S("Run"), headers=["ETag"], example_ref="Run")})

    # 5.4 Runs -------------------------------------------------------------------------
    draft = dict(run, status="draft", current_rev=None, public_base=None, approved_by=None, approved_at=None,
                 access_mode="closed", access_audience=None, certificate_rules=None)
    op("POST", "/courses/{course}/runs", "createRun", "Runs", "Create a Run",
       "`run.create`",
       "Create a `draft` Run and allocate its `code`. The creator gets `author` and `course_moderator` on it. Only `name` is required; "
       "absent fields are null and `access_mode` defaults to `closed` (assumed). `Location` is `/api/v1/runs/{short}`. The `201` carries "
       "a `job` member: a Job `repo.create` makes the Run's forge repository, empty or copied from `fork_of`. Copying needs `repo.read` on "
       "the `fork_of` Run, else `403 forbidden` (assumed). The repository exists once the Job succeeds.",
       idem="optional-key",
       body=json_body(S("RunCreate"), {"run": ("A Jan 2027 Run", {
           "name": "Jan 2027 batch", "starts_at": "2027-01-10T09:00:00+05:30", "ends_at": "2027-04-10T23:59:00+05:30",
           "enrol_opens_at": "2026-12-15T09:00:00+05:30", "enrol_closes_at": "2027-01-20T23:59:00+05:30",
           "capacity": None, "access_mode": "closed", "access_audience": None, "certificate_rules": None, "meta": {}, "fork_of": None})}),
       responses={"201": ok(201, "The `draft` Run, with the Job `repo.create`.", S("RunWithJob"),
                            dict(draft, job=jobref("repo.create")), headers=["Location", "ETag"])})
    op("GET", "/runs", "listRuns", "Runs", "List the Runs the caller works on",
       "`run.write`, `run.approve` or `run.takedown`",
       "Runs in any status on which the caller holds one of these permissions, newest first. Paged. Filters `status`, `org` and `course`.",
       params=("QRunStatus", "QOrg", "QCourse", "Cursor", "Limit"),
       responses={"200": ok(200, "A page of Runs.", S("RunList"), page(obj("Run")))},
       extra=[(401, "reauthentication-required")])
    op("GET", "/runs/{run}", "getRun", "Runs", "Read a Run",
       "Visible Runs",
       "The Run. A `draft`, `submitted` or `suspended` Run is `404` to everyone without `run.write`, `run.approve` or `run.takedown` on it. "
       "Returned with an `ETag`.",
       auth="anon", onb=False, forb=False,
       responses={"200": ok(200, "The Run.", S("Run"), headers=["ETag"], example_ref="Run")})
    op("PATCH", "/runs/{run}", "updateRun", "Runs", "Edit a Run",
       "`run.write`",
       "JSON Merge Patch of `name`, the dates, `capacity`, `certificate_rules`, `meta`, `access_mode` and `access_audience`. "
       "`access_audience` must be null when `access_mode` is `closed` and set otherwise (`422`). Changing access starts a Job "
       "`run.rebuild_public` that rebuilds or removes the public copy; narrowing access also purges the CDN. The `200` then carries `job`; "
       "this rests on section 7 point 17, not yet confirmed (assumed). `certificate_rules` is validated against its JSON schema; every "
       "change is audited with old and new values. Dates can change at any time.",
       ifmatch=True,
       body=json_body(S("RunPatch"), {"access": ("Open a preview to all", {"access_mode": "preview", "access_audience": "all", "capacity": 500})},
                      media="application/merge-patch+json"),
       responses={"200": ok(200, "The Run, with `job` when access changed (assumed).", S("Run"),
                            dict(run, capacity=500, job=jobref("run.rebuild_public")), headers=["ETag"])})
    state_actions = [
        ("submit", "submitRun", "Submit a Run", "`run.submit`", "`draft` to `submitted`. No body.", None, "submitted"),
        ("approve", "approveRun", "Approve a Run", "`run.approve`",
         "`draft` or `submitted` to `scheduled`, or the status the dates imply. Needs `current_rev` of 1 or more and `starts_at`, "
         "`enrol_opens_at` and `enrol_closes_at` set (a null `ends_at` means self-paced, assumed), else `409 invalid-transition` with "
         "`missing`. The status the dates imply: `closed` if `ends_at` is set and passed, else `running` after `starts_at`, else "
         "`enrolling` after `enrol_opens_at`, else `scheduled`. So a late approval goes straight to `enrolling` or `running` (assumed). No body.",
         None, "scheduled"),
        ("reject", "rejectRun", "Reject a Run", "`run.reject`", "`submitted` to `draft`, with a reason.",
         {"reason": "Licence of week 3 videos not cleared"}, "draft"),
        ("archive", "archiveRun", "Archive a Run", "`run.write` _(assumed)_",
         "`closed` to `archived`. Does not change access. No body.", None, "archived"),
    ]
    for action, oid, summ, perm, txt, bex, status in state_actions:
        op("POST", "/runs/{run}/" + action, oid, "Runs", summ, perm,
           txt + " A state action: audited, no `If-Match`; a wrong state gets `409 invalid-transition`.",
           idem="optional-key",
           body=json_body(S("Reason"), {"reason": ("A reason", bex)}) if bex else None,
           responses={"200": ok(200, "The Run.", S("Run"), dict(run, status=status), headers=["ETag"])},
           extra=[(409, "invalid-transition")])
    for action, oid, summ, perm, txt, status, jk in [
            ("suspend", "suspendRun", "Suspend a Run (takedown)", "`run.takedown`",
             "Kill-switch (flow 5). Allowed from any status but `draft` and `suspended`. `status` becomes `suspended` and "
             "`meta.suspended_from` keeps the previous one. From then on the Run is `404` to everyone without `run.write`, `run.approve` "
             "or `run.takedown`, and takes no new enrolments or progress. A Job `run.purge` deletes the public copy and purges the CDN; "
             "until it finishes, the CDN may still serve cached files.", "suspended", "run.purge"),
            ("restore", "restoreRun", "Restore a suspended Run", "`run.restore`",
             "Return to `meta.suspended_from`. If that was `scheduled`, `enrolling` or `running` and the dates now imply a later status, "
             "the Run goes to that one instead (assumed). `submitted` and `archived` return as they were. A Job `run.rebuild_public` "
             "rebuilds the public copy if the access settings call for it. `run.restore` is held by `org_admin`, and by `platform_admin` "
             "as proposed in section 7 point 22, not yet confirmed (assumed).", "enrolling", "run.rebuild_public")]:
        ex = dict(run, status=status, job=jobref(jk))
        if action == "suspend":
            ex["meta"] = {"suspended_from": "enrolling"}
            ex["public_base"] = None
        op("POST", "/runs/{run}/" + action, oid, "Runs", summ, perm,
           txt + " With a reason. Audited, no `If-Match`; a wrong state gets `409 invalid-transition`. Returns `200` with the Run and its "
           "`job`; the `job` member rests on section 7 point 17, not yet confirmed (assumed).",
           idem="optional-key",
           body=json_body(S("Reason"), {"reason": ("A reason", {"reason": "Licence of week 3 videos not cleared"})}),
           responses={"200": ok(200, "The Run with its `job` (assumed).", S("RunWithJob"), ex, headers=["ETag"])},
           extra=[(409, "invalid-transition")])

    # 5.5 Uploads and revisions -------------------------------------------------------
    upload = obj("Upload")
    new_upload = dict(upload, parts_received=[])
    up_body = json_body(S("UploadCreate"), {"upload": ("A 1.875 GiB bundle", {"size_bytes": 2013265920, "sha256": upload["sha256"]})})
    op("POST", "/runs/{run}/uploads", "createRunUpload", "Uploads", "Open a bundle upload",
       "`revision.append`",
       "Open a multipart upload for a bundle (flow 2, step 1). `size_bytes` above the setting `upload_max_bytes` gets `413 upload-too-large`. "
       "Returns `201` with the Upload (`part_size`, `parts_total`, `expires_at`); `Location` is `/api/v1/uploads/{id}`.",
       idem="optional-key", body=up_body,
       responses={"201": ok(201, "The open Upload.", S("Upload"), new_upload, headers=["Location"])},
       extra=[(413, "upload-too-large")])
    op("PUT", "/uploads/{id}/parts/{n}", "uploadPart", "Uploads", "Send one part",
       "The upload's creator",
       "Send part `n` as raw bytes with `Content-Digest` (flow 2, step 2). Every part but the last is exactly `part_size` bytes. Parts may "
       "be sent in any order, in parallel, and again. Answers `204` with the part's `ETag`. Refusals: `422 digest-mismatch`; a part number "
       "out of range, a wrong length or no `Content-Digest`: `422 validation`; a body over `part_size`: `413 upload-too-large`; an "
       "`expired` or `aborted` upload: `409 upload-closed`. Not audited (assumed).",
       params=["ContentDigest"], idem="idempotent",
       body={"required": True, "description": "The raw bytes of the part.",
             "content": {"application/octet-stream": {
                 "schema": {"type": "string", "contentMediaType": "application/octet-stream"},
                 "examples": {"part": {"summary": "Part 1 of 240: 8 MiB of raw bytes",
                                       "externalValue": "https://commons.example/examples/bundle.zip.part-0001"}}}}},
       responses={"204": ok(204, "Part stored. `ETag` is the part's entity tag.", headers=["PartETag"])},
       extra=[(413, "upload-too-large"), (409, "upload-closed"), (422, "digest-mismatch")])
    op("GET", "/uploads/{id}", "getUpload", "Uploads", "Read an upload",
       "The upload's creator", "The Upload: status and the parts received, so an interrupted upload can resume.",
       responses={"200": ok(200, "The Upload.", S("Upload"), example_ref="Upload")})
    op("POST", "/uploads/{id}/complete", "completeUpload", "Uploads", "Complete an upload",
       "The upload's creator",
       "Complete the multipart upload. Parts missing give `409 upload-incomplete` with `missing_parts`; an `aborted` or `expired` upload "
       "gets `409 upload-closed` (assumed). Completing a `complete` upload returns `200` again (assumed).",
       idem="optional-key",
       responses={"200": ok(200, "The complete Upload.", S("Upload"),
                            dict(upload, status="complete", parts_received=list(range(1, 241))))},
       extra=[(409, "upload-incomplete"), (409, "upload-closed")])
    op("DELETE", "/uploads/{id}", "abortUpload", "Uploads", "Abort an upload",
       "The upload's creator",
       "Abort the upload and delete its parts. An upload already used by a Job gets `409 upload-unusable`. An `aborted` or `expired` "
       "upload returns `204` again.",
       responses={"204": ok(204, "Aborted.")},
       extra=[(409, "upload-unusable")])
    rev = obj("Revision")
    sched_rev = dict(rev, rev_no=4, note="Extend quiz 1 deadline",
                     schedule={"a3f-0b2-07": {"starts_at": "2027-01-17T09:00:00+05:30", "ends_at": "2027-01-31T23:59:00+05:30"}})
    op("POST", "/runs/{run}/revisions", "appendRevision", "Revisions", "Append a revision",
       "`revision.append`",
       "Append a revision (flow 2, step 3). `bundle` and `forge` return `202` with a Job `revision.build`; the worker builds and appends "
       "it. A `bundle` upload must be `complete` (`409 upload-incomplete` if `open`, `409 upload-closed` if `aborted` or `expired`), unused "
       "and created for this Run (`409 upload-unusable` otherwise, including a question-bank upload). The worker commits the upload to the "
       "Run's repository and builds from that commit, and fails the Job with `validation` if the whole-file `sha256` does not match. A "
       "`forge` commit must be a full SHA on a protected branch of the Run's own repository, else the Job fails with `validation`. If the "
       "revision would drop item ids used by attempts or progress, the Job fails with `item-ids-in-use` and nothing is appended. "
       "`question_bank_id` must name a version of the bank of the Run's Course, "
       "or `422 validation`. `schedule` is synchronous: it copies the current revision, replaces the entries given, and returns `201` "
       "with the new Revision; `Location` is `/api/v1/runs/{run}/revisions/{rev_no}`.",
       idem="optional-key",
       body=json_body(S("RevisionCreate"), {
           "bundle": ("A bundle revision", {"kind": "bundle", "upload_id": UPLOAD, "note": "Week 3 videos", "question_bank_id": None}),
           "forge": ("A forge revision", {"kind": "forge", "source_commit": rev["source_commit"], "note": "Week 3 notes", "question_bank_id": None}),
           "schedule": ("A schedule-only revision", {"kind": "schedule", "schedule": {"a3f-0b2-07": {
               "starts_at": "2027-01-17T09:00:00+05:30", "ends_at": "2027-01-31T23:59:00+05:30"}},
               "note": "Extend quiz 1 deadline"})}),
       responses={"201": ok(201, "A `schedule` revision, appended.", S("Revision"), sched_rev, headers=["Location"]),
                  "202": ok(202, "A `bundle` or `forge` revision. " + ACCEPTED, S("Job"), job("revision.build"),
                            headers=["Location", "RetryAfter"])},
       extra=[(409, "upload-incomplete"), (409, "upload-closed"), (409, "upload-unusable")])
    op("GET", "/runs/{run}/revisions", "listRevisions", "Revisions", "List revisions",
       "`run.write` or `run.approve`", "The revision history, newest first, without `manifest`.",
       params=["Cursor", "Limit"],
       responses={"200": ok(200, "A page of revisions.", S("RevisionList"), page(rev))})
    op("GET", "/runs/{run}/revisions/{rev_no}", "getRevision", "Revisions", "Read a revision",
       "`run.write` or `run.approve`", "One revision. With `include=manifest`, its `manifest` too.",
       params=["Include"],
       responses={"200": ok(200, "The revision.", S("Revision"), example_ref="Revision")})
    op("GET", "/runs/{run}/schedule", "getRunSchedule", "Revisions", "Read the schedule",
       "As for the outline",
       "`item_id` to `{starts_at, ends_at}` for the current revision. One object, not a list. Visible Runs, anonymous allowed.",
       auth="anon", onb=False, forb=False,
       responses={"200": ok(200, "The schedule.", S("Schedule"), sched_rev["schedule"])})
    op("GET", "/jobs/{id}", "getJob", "Jobs", "Read a Job",
       "The Job's creator, `run.write` on the Job's Run, or `qb.write` on the Job's Course",
       "Job status. Passes for the Job's creator, for `run.write` on the Job's Run (Run jobs), or for `qb.write` on the Job's Course "
       "(`qb.build`). The `qb.write` rule rests on section 7 point 22, not yet confirmed (assumed). System jobs with neither a Run nor a "
       "creator are `404` (assumed), as are Jobs deleted after 30 days (assumed). The creator's own Jobs are exempt from the on-boarding "
       "gate, and an `erasure_pending` User may still poll their erasure Job (assumed).",
       forb=False,
       responses={"200": ok(200, "The Job.", S("Job"), example_ref="Job")})
    qb_upload = dict(upload, id=uid("qb-upload"), run=None,
                     course={"id": COURSE, "short": "intro-signals", "code": "a3f", "title": "Introduction to Signals"},
                     size_bytes=1048576, parts_total=1, parts_received=[])
    op("POST", "/courses/{course}/question-bank/uploads", "createQuestionBankUpload", "Question banks",
       "Open a question bank upload", "`qb.write`",
       "Open a multipart upload for the bank. Parts go to `PUT /uploads/{id}/parts/{n}` and completion to `POST /uploads/{id}/complete`. "
       "`qb.write` passes for an `author` of any Run in the Course, or `author` at Course or Org scope. `Location` is `/api/v1/uploads/{id}`.",
       idem="optional-key",
       body=json_body(S("UploadCreate"), {"upload": ("A 1 MiB bank file", {"size_bytes": 1048576, "sha256": h("77ab")})}),
       responses={"201": ok(201, "The open Upload.", S("Upload"), qb_upload, headers=["Location"])},
       extra=[(413, "upload-too-large")])
    qbv = obj("QuestionBankVersion")
    op("POST", "/courses/{course}/question-bank/versions", "appendQuestionBankVersion", "Question banks",
       "Build a question bank version", "`qb.write`",
       "Start a Job `qb.build` that builds version n+1; the first is version 1. The upload must be a `complete`, unused bank "
       "upload of this Course. Parts missing give `409 upload-incomplete`; an expired or aborted upload gives `409 upload-closed`; "
       "`409 upload-unusable` only for an upload that is already used, belongs to another Run or Course, or is the wrong kind. The Job's "
       "result carries `question_bank_id` and `version_no`.",
       idem="optional-key",
       body=json_body(S("QuestionBankVersionCreate"), {"version": ("A new version", {"upload_id": qb_upload["id"], "note": "Add week 3 questions"})}),
       responses={"202": ok(202, ACCEPTED, S("Job"),
                            job("qb.build", run=None, course={"id": COURSE, "short": "intro-signals", "code": "a3f", "title": "Introduction to Signals"}),
                            headers=["Location", "RetryAfter"])},
       extra=[(409, "upload-unusable"), (409, "upload-incomplete"), (409, "upload-closed")])
    op("GET", "/courses/{course}/question-bank", "getQuestionBank", "Question banks", "Read the question bank",
       "`qb.write` or `run.write` in the Course", "The Course's one bank, with its latest version. `404` while there is none.",
       responses={"200": ok(200, "The bank.", S("QuestionBank"), obj("QuestionBank"))})
    op("GET", "/courses/{course}/question-bank/versions", "listQuestionBankVersions", "Question banks",
       "List question bank versions", "`qb.write` or `run.write` in the Course",
       "Versions, newest first, with hashes, question ids and tags. Never the questions.",
       params=["Cursor", "Limit"],
       responses={"200": ok(200, "A page of versions.", S("QuestionBankVersionList"), page(qbv))})
    op("GET", "/courses/{course}/question-bank/versions/{version_no}", "getQuestionBankVersion", "Question banks",
       "Read a question bank version", "`qb.write` or `run.write` in the Course", "One version, with its question ids.",
       responses={"200": ok(200, "The version.", S("QuestionBankVersion"), example_ref="QuestionBankVersion")})

    # 5.6 Reading content --------------------------------------------------------------
    item_read = obj("ItemRead")
    op("GET", "/runs/{run}/items", "listRunItems", "Content", "Read the outline",
       "Visible Run, anonymous allowed",
       "The outline for the caller, with `read` per item, decided by the flow 3 table (see `GET /runs/{run}/items/{item_id}`). Not paged. "
       "Items marked `hidden` are left out, except for authors and moderators.", auth="anon", onb=False, forb=False,
       responses={"200": ok(200, "All items of the current revision the caller may know of.", S("OutlineItemList"),
                            {"items": [obj("OutlineItem")]})})
    op("GET", "/runs/{run}/items/{item_id}", "readItem", "Content", "Read an item",
       "Flow 3 table",
       "Decided by the flow 3 table. A public item returns `200` with the Item read JSON (`read.via` `public`, `read.href` on the CDN), "
       "whatever `Accept` says. A gated item returns `302` to a start URL on the content host, or `200` with the Item read JSON when "
       "`Accept: application/json` is sent. Refusals say what would help: `401 sign-in-required`, `403 enrolment-required` (`401` if "
       "anonymous), `403 not-yet-available` with `available_from`. An item not in the current revision, or `hidden`, is `404`."
       "\n\nThe flow 3 table, for one item of a visible Run. Rows are tried top to bottom; the first match decides. The permission "
       "tests rest on section 7 point 18, not yet confirmed (assumed).\n\n"
       "| # | Caller | Run access | Item | Result |\n|---|---|---|---|---|\n"
       "| 1 | Any | Any | Not in current `item_ids` | `404` |\n"
       "| 2 | Holds `run.write` or `run.approve` | Any | Any, including `hidden` | Gated. No schedule gate |\n"
       "| 3 | Any | Any | `hidden` | `404` |\n"
       "| 4 | Any, including anonymous | Any | `teaser` | Public |\n"
       "| 5 | Holds `content.read_enrolled` | Any | `starts_at` passed | Gated |\n"
       "| 6 | Holds `content.read_enrolled` | Any | `starts_at` not passed | `403 not-yet-available` |\n"
       "| 7 | Any, including anonymous | `open`, audience `all` | Any | Public |\n"
       "| 8 | Any, including anonymous | `preview`, audience `all` | `preview` | Public |\n"
       "| 9 | Holds `content.read` | `open`, audience `run_auditor` | `starts_at` passed | Gated |\n"
       "| 10 | Holds `preview.read` | `preview`, audience `run_auditor` | `preview`, `starts_at` passed | Gated |\n"
       "| 11 | Holds the permission of row 9 or 10 | `open` or `preview`, audience `run_auditor` | Matches row 9 or 10 but not started | `403 not-yet-available` |\n"
       "| 12 | Anonymous | `open` or `preview`, audience `run_auditor` | Would match row 9 or 10 when signed in | `401 sign-in-required` |\n"
       "| 13 | Any | Any | Anything else | `403 enrolment-required` (`401` if anonymous) |",
       auth="anon", onb=False, forb=False, params=["Accept"],
       responses={"200": ok(200, "The Item read JSON.", S("ItemRead"), example_ref="ItemRead"),
                  "302": ok(302, "Gated item: redirect to the start URL on the content host.", headers=["ContentHostLocation"])},
       extra=[(401, "sign-in-required"), (403, "enrolment-required"), (403, "not-yet-available")])
    op("GET", "/runs/{run}/items/{item_id}/files", "readItemFile", "Content", "Read one file of an item",
       "Flow 3 table",
       "One file of a multi-file item, by the flow 3 table: `302` to its address on the content host, or a SignedUrl as JSON with "
       "`Accept: application/json`. A public item answers as a gated one; clients should prefer `public_base` (assumed). A `path` "
       "outside the item is `404`. The permission tests of the flow 3 table rest on section 7 point 18, not yet confirmed (assumed).",
       auth="anon", onb=False, forb=False, params=["FilePath", "Accept"],
       responses={"200": ok(200, "A SignedUrl to the file.", S("SignedUrl"), example_ref="SignedUrl"),
                  "302": ok(302, "Redirect to the file on the content host.", headers=["ContentHostLocation"])},
       extra=[(401, "sign-in-required"), (403, "enrolment-required"), (403, "not-yet-available")])

    # 5.7 Enrolment, progress, certificate ------------------------------------------------
    enrol = obj("Enrolment")
    op("POST", "/runs/{run}/enrolments", "enrolInRun", "Enrolments", "Enrol in a Run",
       "Signed in, on-boarded",
       "Self-enrol (flow 4), in one transaction. No body. The User must be active and on-boarded, and the Run visible (`404`). Refuses "
       "a minor with `403 minor-enrolment-blocked` (section 7 point 20, not yet confirmed, assumed). The window decides, not the status: "
       "the Run may be `scheduled`, `enrolling` or `running`, and outside `enrol_opens_at` to `enrol_closes_at` gets "
       "`409 enrolment-closed`. At `capacity` gets `409 run-full`, and an active Enrolment `409 already-enrolled`. Creates the "
       "Enrolment (`source` `self`, `joined_rev` the current revision) and a `learner` grant at Run scope, with `granted_by` the User "
       "(assumed). Returns `201` (`Location` `/api/v1/enrolments/{id}`). A `withdrawn` or `removed` Enrolment is reactivated instead: "
       "the same row keeps its progress, and gets `status` `enrolled`, `enrolled_at` now, `joined_rev` the current revision and "
       "`source` `self`, with `200`. Reactivation rests on section 7 point 21, not yet confirmed (assumed).",
       forb=False, idem="optional-key",
       responses={"200": ok(200, "A reactivated Enrolment (assumed).", S("Enrolment"), dict(enrol, joined_rev=3)),
                  "201": ok(201, "A new Enrolment.", S("Enrolment"), example_ref="Enrolment", headers=["Location"])},
       extra=[(403, "minor-enrolment-blocked"), (409, "enrolment-closed"), (409, "run-full"), (409, "already-enrolled")])
    op("GET", "/users/me/enrolments", "listMyEnrolments", "Enrolments", "List the caller's Enrolments",
       "Signed in", "The caller's Enrolments.", onb=False, forb=False, params=["Cursor", "Limit"],
       responses={"200": ok(200, "A page of Enrolments.", S("EnrolmentList"), page(enrol))})
    op("GET", "/enrolments/{id}", "getEnrolment", "Enrolments", "Read an Enrolment",
       "Owner", "One of the caller's Enrolments. Someone else's is `404`.", forb=False,
       responses={"200": ok(200, "The Enrolment.", S("Enrolment"), example_ref="Enrolment")})
    op("POST", "/enrolments/{id}/withdraw", "withdrawEnrolment", "Enrolments", "Withdraw",
       "Owner",
       "Withdraw (flow 4), in one transaction: `status` becomes `withdrawn` and the `learner` grant gets `valid_to` now. Progress and "
       "attempts stay, and the User keeps reading what `run_auditor` allows. An Enrolment that is not `enrolled` gets "
       "`409 invalid-transition` (assumed).",
       forb=False, idem="optional-key",
       responses={"200": ok(200, "The withdrawn Enrolment.", S("Enrolment"), dict(enrol, status="withdrawn"))},
       extra=[(409, "invalid-transition")])
    prog = obj("Progress")
    op("GET", "/enrolments/{id}/progress", "listProgress", "Enrolments", "List progress",
       "Owner", "The Progress rows of the Enrolment, at most one per item. Paged like the rest. Moderators and authors see progress in "
       "aggregate only, through a later reporting endpoint.",
       forb=False, params=["Cursor", "Limit"],
       responses={"200": ok(200, "A page of Progress rows.", S("ProgressList"), page(prog))})
    op("PUT", "/enrolments/{id}/progress/{item_id}", "recordProgress", "Enrolments", "Record progress on an item",
       "Owner, with `content.read_enrolled` on the Run",
       "Create or update the Progress row; `200` either way (assumed). The item must be in the current `item_ids`, not `hidden` (`404`), "
       "and readable by row 5 of the flow 3 table. The insert takes a shared lock on the Run row, so it cannot race a revision append. "
       "`state` moves only forward; a backward move is ignored and the current row returned, so the call takes no `If-Match` (assumed). "
       "`content.read_enrolled` rests on section 7 point 18, not yet confirmed (assumed).",
       body=json_body(S("ProgressUpdate"), {"progress": ("Half way through a video", {"state": "in_progress", "last_position": 312})}),
       responses={"200": ok(200, "The Progress row.", S("Progress"), example_ref="Progress")},
       extra=[(403, "enrolment-required"), (403, "not-yet-available")])
    op("GET", "/enrolments/{id}/certificate", "getCertificate", "Enrolments", "Read the certificate",
       "Owner",
       "The Certificate. `download` is a short-lived SignedUrl to the PDF. `404` while there is no certificate. A worker issues it "
       "(Job `certificate.issue`) when `certificate_rules` are met (assumed). The owner can read it whatever the Enrolment status.",
       responses={"200": ok(200, "The Certificate.", S("Certificate"), example_ref="Certificate")})

    # 5.9 Platform -------------------------------------------------------------------------
    setting = obj("Setting")
    op("GET", "/settings", "listSettings", "Settings", "List settings",
       "`setting.update`", "All platform settings. Not paged.",
       responses={"200": ok(200, "All settings.", S("SettingList"), {"items": [setting]})})
    op("GET", "/settings/{key}", "getSetting", "Settings", "Read a setting",
       "`setting.update`", "One setting. Returned with an `ETag`.",
       responses={"200": ok(200, "The Setting.", S("Setting"), headers=["ETag"], example_ref="Setting")})
    op("PUT", "/settings/{key}", "updateSetting", "Settings", "Change a setting",
       "`setting.update`", "Set `value`. Validated per key (`422 validation`). Audited with old and new values.",
       ifmatch=True,
       body=json_body(S("SettingUpdate"), {"value": ("16 MiB parts", {"value": 16777216})}),
       responses={"200": ok(200, "The Setting.", S("Setting"), dict(setting, value=16777216), headers=["ETag"])})
    ev = obj("AuditEvent")
    op("POST", "/audit-events/search", "searchAuditEvents", "Audit", "Search audit events",
       "`audit.read`",
       "Filter by `actor`, `action` (equality, `in`), `object_type`, `object_id`, `org`, `run` (equality), `occurred_at` (range); sort "
       "`-occurred_at`. A `log_auditor` at Org or Run scope sees only events whose `org_id` or `run_id` falls inside the grant's scope; "
       "platform events only for platform-scope `log_auditor`s. Audited (`audit.search`).",
       idem="safe",
       body=json_body(S("AuditEventSearch"), {"run": ("Revision and approval events of one Run in January", {
           "filter": {"run": RUN, "action": {"in": ["revision.append", "run.approve"]},
                      "occurred_at": {"gte": "2027-01-01T00:00:00+05:30", "lt": "2027-02-01T00:00:00+05:30"}},
           "sort": ["-occurred_at"], "limit": 50, "cursor": None})}),
       responses={"200": ok(200, "A page of audit events.", S("AuditEventList"), page(ev))})
    op("GET", "/audit-events", "listAuditEvents", "Audit", "List audit events (bot subset)",
       "`audit.read`",
       "The `GET` subset of the search. `from` and `to` bound `occurred_at` (`gte`, `lt`). The same scope rule applies. Audited (`audit.search`).",
       params=["QActor", "QAction", "QObjectId", "QFrom", "QTo", "Cursor", "Limit"],
       responses={"200": ok(200, "A page of audit events.", S("AuditEventList"), page(ev))})
    op("GET", "/healthz", "checkHealth", "Health", "Liveness",
       "None", "Liveness for load balancers. No data, no auth. `200` with no body, or `500` (assumed).",
       auth="none",
       responses={"200": ok(200, "Alive.")})
    return PATHS
