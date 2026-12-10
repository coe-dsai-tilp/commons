# api.json: assumptions and doc defects

Notes on `docs/api.json`, the OpenAPI 3.2 description of the API.
`docs/api.md` is the authority for the API and `docs/data-model.md` for
entity fields. Each item is marked _(assumed)_ or _(doc defect)_.
The file covers all of section 5. How to rebuild and check it is in
[api-json-build.md](api-json-build.md). This note holds the findings: the
choices made, the doc defects, and the validation results.

## Open points for review

- The error rules per operation: which 401, 403 and 409 problem types each call lists.
- The anonymous `security` lists, and the `x-permission` text for `GET /jobs/{id}`, which api.md gives only as "See below".
- The example values filled into the section 3 objects (`tools/apigen/objects.json`).
- Invented example details: `meta.locale`, and an `externalValue` placeholder for the upload-part body.
- The placeholders listed under Scope, and `info.version` `1.0.0-draft`.
- The items under Doc defects need decisions in the design docs. After that, change the generator and rebuild.

## Scope

- The internal `GET /internal/gated-auth` endpoint is left out of the public file. It is called only by the content host. _(assumed)_
- Forum, quizzes and webhooks are left out, as api.md section 6 puts them out of scope. _(assumed)_
- The server URL, the problem base `https://commons.example/problems/`, the OIDC discovery URL, the contact and the licence are placeholders. _(assumed)_
- The licence placeholder names MIT because the repository is MIT. The API licence is not decided. _(assumed)_
- A contact placeholder is given so that linters stop warning. _(assumed)_

## Types and formats

- Every instant in a response matches a `+05:30` pattern. Input instants need an explicit offset, `Z` or `+hh:mm`. _(assumed)_
- Slugs are 3 to 64 characters. api.md gives the pattern but no length. _(assumed)_
- Role names and setting keys follow `^[a-z][a-z0-9_]*$`. _(assumed)_
- `source_commit` is a full 40 or 64 hex SHA. _(assumed)_
- `limit` defaults to 20 with a maximum of 100. _(assumed)_
- Nullable scalars use type arrays, such as `["string", "null"]`. Nullable objects use `anyOf` with `{"type": "null"}`. _(assumed)_
- Enums are closed in the schemas. Clients are told to treat unknown values as other, per the versioning rule. _(assumed)_
- Response objects allow extra members, for additive change. Request bodies are open too, except search filters, which are closed because unknown fields get 422. _(assumed)_
- `capacity` has a minimum of 0. _(assumed)_
- `ScheduleEntryInput` needs both `starts_at` and `ends_at`. _(assumed)_
- `QuestionInfo` needs `id`, `tags` and `difficulty`. _(assumed)_
- `note` is required in every kind of revision create. _(assumed)_
- Job `warnings` are open objects, as their shape is not fixed. _(assumed)_
- Setting values are typed per known key: `item_id_format`, `email_pattern`, `onboarding_window`, `upload_max_bytes`, `upload_part_size`, `upload_expiry` and `consent_notices`. _(assumed)_
- `ReadInfo.reason` holds a full problem type URI, not the bare slug. _(assumed)_
- `public_base` is always present in a Run and null when the public copy holds nothing. _(assumed)_

## Objects

- `id`, `created_at` and `updated_at` are added where api.md examples trim them, per section 3. _(assumed)_
- Job and Progress have `updated_at`, by the data model rule for mutable tables. _(assumed)_
- A Revision has no `id`; it is addressed by `rev_no`. _(assumed)_
- `User.legal_name`, `date_of_birth` and `is_minor` are null before on-boarding. _(assumed)_
- `User.grants` holds full RoleGrant objects. _(assumed)_
- `AuditEvent.client_ip` and `request_id` may be null for system events. _(assumed)_
- `apaar_abc_id` is allowed in an identity correction, as a locked field. _(assumed)_
- `ScopeInput.id` may be null or absent for platform scope. _(assumed)_
- A RunList holds full Run objects. _(assumed)_
- The Course search Run filters match a Course when one of its Runs meets all of them together. _(assumed)_

## Paths

- `GET /enrolments/{id}/progress` is paged, by the rule that every collection GET is paged. _(assumed)_
- `GET /orgs/{id}/courses` follows the `GET /courses` rules, limited to the Org. _(assumed)_
- `GET /courses/{course}/question-banks` is sorted by name. _(assumed)_
- `GET /role-grants` returns only grants the caller may read. _(assumed)_
- `files?path=` on a public item answers as for a gated item; clients should prefer `public_base`. _(assumed)_
- `/healthz` returns 200 with no body, or 500. _(assumed)_
- `Location` holds an absolute path that includes `/api/v1`. _(assumed)_
- `Retry-After` is in seconds on 202 and 429. _(assumed)_
- `If-Match` is a required header on the PATCH and PUT calls that need it. _(assumed)_
- `X-Request-Id` as a request header has no pattern, since a bad value is replaced, not refused. _(assumed)_
- The `Accept` header parameter is documented, though OpenAPI ignores header parameters named `Accept`. _(assumed)_
- A body-less POST with a reused `Idempotency-Key` gets `422 idempotency-key-reuse` when the key was used for a different request. _(assumed)_
- `POST /uploads/{id}/complete` on an aborted or expired upload gets `409 upload-closed`. _(assumed)_
- Withdrawing an Enrolment that is not `enrolled` gets `409 invalid-transition`. _(assumed)_
- `GET /courses/{course}/runs?archive=true` lists `closed` and `archived` Runs. _(assumed)_
- `GET /courses/{course}/runs/{rrr}` and `GET /runs/{run}/items/{item_id}/files` allow anonymous callers, like the other public reads. Section 2 does not name them. _(assumed)_
- The on-boarding gate exempts every `/users/me...` call, including `GET /users/me/enrolments`, plus `GET /jobs/{id}` and anonymous reads. `POST /runs/{run}/enrolments` needs on-boarding. _(assumed)_
- `GET /courses?org=&q=` and `GET /courses` are one operation, `listCourses`, with optional `org` and `q`. _(assumed)_
- `POST /users/{id}/suspend` and `/unsuspend` share the permission `user.suspend`, as the one table row gives. _(assumed)_
- Ending a grant that is already ended gets `409 invalid-transition`, as `end` is a state action in section 1. _(assumed)_
- `POST /courses/{course}/question-banks/{name}/versions` lists `upload-incomplete` and `upload-closed` as well as `upload-unusable`, like the revision rules. _(assumed)_
- The `run.write`, `revision.append` and similar permission text is copied as is into `x-permission`, backticks removed. For `GET /jobs/{id}` api.md says "See below"; the file spells out the rule. _(assumed)_
- `302` responses have no body. Their `Location` is the content host start URL. _(assumed)_
- `PUT /uploads/{id}/parts/{n}` is marked `idempotent`. Search `POST`s are marked `safe`. _(assumed)_
- The part body is `application/octet-stream`, described as a string with `contentMediaType`. Its example is an `externalValue` placeholder URL. _(assumed)_

## Error responses

- Every operation lists 429 `rate-limited` and 500 `internal`, `/healthz` included. _(assumed)_
- Every operation but `/healthz` lists 401 `unauthenticated` (with `WWW-Authenticate`), 403 `user-suspended`, and 404 `not-found`. 403 also lists `onboarding-required` unless the call is exempt, and `forbidden` where a permission is checked on a visible resource. _(assumed)_
- A call with a body lists 400 `malformed-request`, 415 and 422 `validation`. A call with query parameters lists 422 `validation`. _(assumed)_
- A call that takes `Idempotency-Key` lists 400, 409 `idempotency-in-progress` and 422 `idempotency-key-reuse`. A call that takes `If-Match` lists 400, 412 and 428. _(assumed)_
- Each status has one shared response component; the per-operation `description` override lists the problem types that apply. 409 picks a component by its main type (InvalidTransition, UploadConflict, EnrolmentConflict, IdentityConflict, or Conflict). _(assumed)_
- `POST /users/me/erasure` and `POST /users/{id}/identity-correction` use the ReauthenticationRequired 401. The two item reads use the SignInRequired 401. _(assumed)_

## Examples

- Response examples come from the api.md section 3 objects. The `…` placeholders are filled with the fixed example ids, hashes from `h(prefix)` and IST times, and `id`, `created_at` and `updated_at` are added where the schemas need them. The result is frozen in `tools/apigen/objects.json`. _(assumed)_
- Host placeholders (`<cdn-host>`, `<content-host>`, `https://…`) become `cdn.commons.example` and `content.commons.example`. The certificate `download` URL is on the content host. _(assumed)_
- In the User example, the platform `run_auditor` grant has `granted_by` set to the User. `granted_by` is nullable, and null means a system grant (see the decision below). _(assumed)_
- The `PATCH /users/me` example sets `meta.locale`. api.md names no `meta` key. _(assumed)_
- Request examples are the section 5 bodies, with ids filled in. Search examples follow section 1. _(assumed)_

## OpenAPI 3.2 choices

- The file uses `openapi: 3.2.0`, tag `summary` and `kind`, a server `name`, Example `dataValue`, and Reference `description` overrides on responses. _(assumed)_
- `components.mediaTypes` is not used, so the 3.1 copy for Spectral needs no inlining. _(assumed)_
- Anonymous reads use `security: [{}, {"oidc": []}, {"bearer": []}]`. `/healthz` uses `security: []`. _(assumed)_
- Shared object examples are in `components.examples` only when an operation refers to them. List examples are inline. _(assumed)_
- `$self`, `jsonSchemaDialect`, `webhooks`, the `QUERY` method, `itemSchema`, `querystring` parameters, tag `parent` and `additionalOperations` are not used. _(assumed)_
- `security` is placed after `servers` and before `tags`. _(assumed)_
- OAuth scopes are not used. The permission model is described in `info.description` and the security scheme descriptions. _(assumed)_

## Doc defects

- data-model.md "Content access" (about lines 696 to 715) says gated items are read through signed URLs. Flow 3 and section 7 item 19 use the content host. Fix the data model text. _(doc defect)_
- architecture.md line 113, scenarios/04a line 94 and scenarios/12 line 23 also describe signed URLs for gated content. Align them with flow 3. _(doc defect)_
- api.md flow 2 (about line 1003) says files are "only read through signed URLs", but flow 3 says no S3 URL reaches the client. Reword line 1003. _(doc defect)_
- The Job kinds table says `run.purge` follows "narrowing access", but the Run PATCH rules start `run.rebuild_public`. Pick one. _(doc defect)_
- The section 1 status code table omits 413, which `upload-too-large` uses. Add a row. _(doc defect)_
- "404 for erased" applies even to the caller's own calls, which is odd for `GET /users/me`. State the intent. _(doc defect)_
- (resolved, see below) AuditEvent `object.type` values are not listed, and the object of `audit.search` is unclear. List them. _(doc defect)_
- The pagination example `/courses/a3f/runs` uses the Course code, which `{course}` does not accept. Use the slug. _(doc defect)_
- (resolved, see below) Slugs can collide with path words and ids: `search`, a UUID-like slug, or a slug that matches the Run short form. Reserve them. _(doc defect)_
- A question bank version create takes `note`, but the version object has no `note`. Add it or drop it. _(doc defect)_
- The question bank 409 rule "upload-unusable otherwise" merges states that the revision rules split into upload-incomplete and upload-closed. Align them. _(doc defect)_
- The `item-ids-in-use` example has an `instance`, which suggests a synchronous answer, but it only arrives as a Job's `problem`. Say so. _(doc defect)_
- data-model.md marks `legal_name`, `date_of_birth` and `is_minor` not null, but flow 1 creates the User before on-boarding. Mark them nullable. _(doc defect)_
- Section 1 calls grants append-only, though `valid_to` changes when a grant ends. Reword. _(doc defect)_
- data-model.md marks AuditEvent `client_ip` and `request_id` not null, but system events have no client. Mark them nullable. _(doc defect)_
- "Every collection GET is paged" conflicts with "all Progress rows" for the progress list. Pick one. _(doc defect)_
- The meaning of `archive=true` on the Run list is not defined. Define it. _(doc defect)_
- The OAS 3.2.0 text names a 3.1 dialect id; 3.2.1 fixes it. This is a spec defect, not a design doc defect, noted for the record. _(doc defect)_
- Section 2 lists the anonymous reads but leaves out `GET /courses/{course}/runs/{rrr}` and `GET /runs/{run}/items/{item_id}/files`. Name them. _(doc defect)_
- (resolved, see below) data-model.md makes `role_grant.granted_by` a plain FK, but the platform `run_auditor` grant of flow 1 is made by the system. Say whether it is null or the User. _(doc defect)_
- (resolved, see below) No problem type is given for suspending a User who is already suspended, or unsuspending one who is not. Pick one, for example `409 invalid-transition`. _(doc defect)_
- api.md section 5.4 gives `run.takedown, run.restore` in one Permission cell for two calls. The cross-check pairs them in order. Consider one row per call. _(doc defect)_
- The section 3 examples use `…` placeholders and trim `id`, `created_at` and `updated_at`, so none validates as is. That is fine for prose, but the file had to fill them in. _(doc defect)_

**Decided in review after this list was written** (api.md section 7 points 23 to 27 and the sections named):
- Access changes use one Job, `run.rebuild_public`. `run.purge` is for suspend only.
- `archive=true` on the Run list returns every visible Run, current and past, newest first.
- The progress list is paged. The Enrolment carries `progress_summary`. There are no counts and no `get_count`.
- Pagination limits: `page_size_max` (at most 100), depth caps `anonymous_result_cap` and `signed_in_result_cap`, signed cursors, and the exemption `query.unbounded` (scoped, audited, needs `auth_time` within `unbounded_max_age`).
- Reserved slugs: a Course `slug` follows the format rule in api.md section 1 and must not be on the reserved list. The list is the `reserved_slugs` platform setting, on top of a fixed minimum list. Refusals are `422 validation`.
- `granted_by` on a role grant is nullable. Null means the system granted it, as with the platform `run_auditor` grant at first login. This matches AuditEvent, where a null actor means a system action.
- Erased Users get `410 user-erased` on their own calls and from `org_admin`. Others get `404`. The User row is never deleted.
- Wrong state: `invalid-transition` (409) applies to any resource. `suspend` needs `active`, `unsuspend` needs `suspended`. A User in `erasure_pending` gets `409` on both. An `erased` User keeps the `410 user-erased` and `404` rule. (api.md section 7 point 26.)
- `limit=all` for `query.unbounded` holders is not in `api.json`, which types `limit` as an integer. The description says so.
- AuditEvent `object.type` is a closed enum (twelve values), and `object` is null for `audit.search` and `query.unbounded`. `granted_by` on a role grant is nullable, as in point 25. The enum is in `schemas.py`; the generator is not rerun. (api.md section 7 point 27.)

## Tools and results

- Official OAS 3.2 schemas: `schema/2026-11-12` and `schema-base/2026-11-12`, checked with Python jsonschema 4.26.0 (Draft 2020-12) and referencing 0.37.0. Result: 0 errors. _(assumed)_
- Redocly CLI 2.88.0, `recommended` rules, with `no-invalid-media-type-examples` set to `allowAdditionalProperties: true` (`tools/redocly.yaml`). Result: valid, 0 warnings. Without that option Redocly reports about 210 false example warnings, because it closes the open objects and their `if`/`then` branches. _(assumed)_
- Spectral 6.17.1 does not support 3.2, so it lints a 3.1.1 copy made by `tools/to31.py` (`dataValue` to `value`, tag `summary` and `kind` and server `name` dropped). Result with `spectral:oas`: 0 problems. A planted bad example was caught, so the run is real. _(assumed)_

## Cross-check results

- `tools/crosscheck.py`: 73 section 5 call entries (the `GET /courses?org=&q=` row repeats `GET /courses`) map to the 72 operations, and every operation maps back to a row. 0 failures. _(assumed)_
- Every Permission column string (23) appears in an `x-permission`. The Headers column matches `x-idempotency`, `x-if-match` and the parameters on every row. _(assumed)_
- The 31 problem types of the section 1 table equal the ProblemType enum. Every slug used in api.md text and in the file's response descriptions is in the enum. _(assumed)_
- 72 operationIds, all unique and lowerCamelCase. 1329 `$ref`s, 0 unresolved. 0 components unreachable from the paths. _(assumed)_
- 811 examples (request, response, problem and parameter) validate against their schemas with format checks. The 19 schema-level `examples` also validate. _(assumed)_
- Counts: 58 paths, 72 operations, 150 schemas, 17 tags, 19 responses, 39 parameters, 7 headers, 16 examples, 2 security schemes. _(assumed)_
