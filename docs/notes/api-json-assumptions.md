# api.json: assumptions and doc defects

**Obsolete (2026-12-16).** Do not update this file. It is merged into
[api-audit-log.md](../../archive/docs/api-audit-log.md#part-2-apijson-assumptions-and-doc-defects).

Notes on `src/API/api.json`, the OpenAPI 3.2 description of the API.
`docs/api.md` is the authority for the API and `docs/data-model.md` for
entity fields. Choices that neither doc settles are marked _(assumed)_.
The file covers all of section 5. How to rebuild and check it is in
[api-json-build.md](api-json-build.md). This note holds the findings: the
choices made and the validation results.

## Open points for review

- The error rules per operation: which 401, 403 and 409 problem types each call lists.
- The anonymous `security` lists, and the `x-permission` text for `GET /jobs/{id}`, which api.md gives only as "See below".
- The example values filled into the section 3 objects (`tools/apigen/objects.json`).
- Invented example details: `meta.locale`, and an `externalValue` placeholder for the upload-part body.
- The placeholders listed under Scope, and `info.version` `1.0.0-draft`.

## Points not yet confirmed

api.md section 7 points 16, 17, 18, 20, 21 and 22 are proposed, not
confirmed. The file keeps them and marks each place that rests on one with
"(assumed)" and the point number.

- Point 16, catalogue: the Catalogue tag, `listOrgs`, `listCourses`, `searchCourses` and `listOrgCourses`.
- Point 17, a Job on a `200`: `info.description` (Jobs), the Run `job` member, RunWithJob, `updateRun`, `suspendRun` and `restoreRun`. The Job on the `201` of Run creation is confirmed and is not marked.
- Point 18, reads by permission: the flow 3 table in `readItem`, `readItemFile`, `recordProgress`, `getCertificate`, and the ProblemType text of `enrolment-required`.
- Point 20, minors: `enrolInRun` and `createRoleGrants` (`403 minor-enrolment-blocked`).
- Point 21, learner grants and reactivation: `createRoleGrants` (Enrolment with `source` `admin`), `enrolInRun` (the `200` reactivation) and the EnrolmentSource text.
- Point 22, permission gaps: `restoreRun` (`platform_admin`), `getJob` (the `qb.write` rule), `createRole` and `getRoleGrant`.

`x-permission` copies the api.md Permission column as is, so these marks are
in the descriptions, not in `x-permission`.

## Scope

- The internal `GET /internal/gated-auth` endpoint is left out of the public file. It is called only by the content host. _(assumed)_
- Forum, quizzes and webhooks are left out, as api.md section 6 puts them out of scope. _(assumed)_
- The server URL, the problem base `https://commons.example/problems/`, the OIDC discovery URL, the contact and the licence are placeholders. _(assumed)_
- The licence placeholder names MIT because the repository is MIT. The API licence is not decided. _(assumed)_
- A contact placeholder is given so that linters stop warning. _(assumed)_

## Types and formats

- Every instant in a response matches a `+05:30` pattern. Input instants need an explicit offset, `Z` or `+hh:mm`. _(assumed)_
- Slugs are 3 to 64 characters. _(assumed)_ A new Course slug follows the api.md rule: `^[a-z][a-z0-9]*(-[a-z0-9]+)*$`, 3 to 40 characters, not reserved. The fixed reserved list and `reserved_slugs` are in the description, not the schema. _(assumed)_
- Role names and setting keys follow `^[a-z][a-z0-9_]*$`. _(assumed)_
- `source_commit` is a full 40 or 64 hex SHA. _(assumed)_
- `limit` defaults to 20. _(assumed)_ The schema maximum is the fixed ceiling of 100; the `page_size_max` setting and the `query.unbounded` rules are in the descriptions. A page for `query.unbounded` holds at most 10,000 rows. _(assumed)_
- Nullable scalars use type arrays, such as `["string", "null"]`. Nullable objects use `anyOf` with `{"type": "null"}`. _(assumed)_
- Enums are closed in the schemas. Clients are told to treat unknown values as other, per the versioning rule. _(assumed)_
- Response objects allow extra members, for additive change. Request bodies are open too, except search filters, which are closed because unknown fields get 422. _(assumed)_
- `capacity` has a minimum of 0. _(assumed)_
- `ScheduleEntryInput` needs both `starts_at` and `ends_at`. _(assumed)_
- `QuestionInfo` needs `id`, `tags` and `difficulty`. _(assumed)_
- `note` is required in every kind of revision create. _(assumed)_
- `note` may be null or absent in a question bank version create, giving a null `note`. _(assumed)_
- Job `warnings` are open objects, as their shape is not fixed. _(assumed)_
- Setting values are typed per known key: `item_id_format`, `email_pattern`, `onboarding_window`, `upload_max_bytes`, `upload_part_size`, `upload_expiry`, `page_size_max` (1 to 100), `reserved_slugs` (an array of slugs), `anonymous_result_cap`, `signed_in_result_cap`, `unbounded_max_age` (integer seconds), `consent_notices` and `repo_ssh_url_base`. _(assumed)_
- `ReadInfo.reason` holds a full problem type URI, not the bare slug. _(assumed)_
- `public_base` is always present in a Run and null when the public copy holds nothing. _(assumed)_
- `RoleGrant.scope_id` in a search filter takes a UUID or a short form, like the `GET` parameter. _(assumed)_

## Objects

- `id`, `created_at` and `updated_at` are added where api.md examples trim them, per section 3. _(assumed)_
- Job and Progress have `updated_at`, by the data model rule for mutable tables. _(assumed)_
- A Revision has no `id`; it is addressed by `rev_no`. _(assumed)_
- `User.legal_name`, `date_of_birth` and `is_minor` are null before on-boarding, as the data model now says.
- `User.grants` holds full RoleGrant objects. _(assumed)_
- `AuditEvent.client_ip` and `request_id` may be null for system events. _(assumed)_
- `apaar_abc_id` is allowed in an identity correction, as a locked field. _(assumed)_
- `ScopeInput.id` may be null or absent for platform scope. _(assumed)_
- A RunList holds full Run objects. _(assumed)_
- `Run.repo_ssh_url` is shown only to callers with `run.write`, so it is optional in Run and RunSummary. _(assumed)_
- `RoleGrant.updated_at` is added, by the rule that mutable objects carry it: `valid_to` changes. _(assumed)_
- `Revision.source_repo` and `source_commit` are set for `bundle` revisions too, since the upload is committed first. They are null only when no source is recorded. _(assumed)_
- Job `result` is null for `repo.create` and `repo.sync_access`. _(assumed)_
- `Enrolment.progress_summary` is required (decision 23).
- The Course search Run filters match a Course when one of its Runs meets all of them together. _(assumed)_

## Paths

- `GET /enrolments/{id}/progress` is paged like the rest, as api.md now decides.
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
- `GET /courses/{course}/runs/{rrr}` and `GET /runs/{run}/items/{item_id}/files` allow anonymous callers, as section 2 now says.
- The on-boarding gate exempts every `/users/me...` call, including `GET /users/me/enrolments`, plus `GET /jobs/{id}` and anonymous reads. `POST /runs/{run}/enrolments` needs on-boarding. _(assumed)_
- `GET /courses?org=&q=` and `GET /courses` are one operation, `listCourses`, with optional `org` and `q`. _(assumed)_
- `POST /users/{id}/suspend` and `/unsuspend` share the permission `user.suspend`, as the one table row gives. _(assumed)_
- Ending a grant that is already ended gets `409 invalid-transition`, as `end` is a state action in section 1. _(assumed)_
- `POST /courses/{course}/question-banks/{name}/versions` lists `upload-incomplete` and `upload-closed` as well as `upload-unusable`, as the upload rules in section 5 now say.
- The `run.write`, `revision.append` and similar permission text is copied as is into `x-permission`, backticks removed. For `GET /jobs/{id}` api.md says "See below"; the file spells out the rule. _(assumed)_
- An `erasure_pending` User gets `403 user-suspended` but may still call `GET /users/me` and poll their erasure Job. _(assumed)_
- `fork_of` on Run creation without `repo.read` on the origin Run gets `403 forbidden`. _(assumed)_
- After a late approval or a restore, a Run goes to the status its dates imply, as `run.status_move` would. _(assumed)_
- `302` responses have no body. Their `Location` is the content host start URL. _(assumed)_
- `PUT /uploads/{id}/parts/{n}` is marked `idempotent`. Search `POST`s are marked `safe`. _(assumed)_
- The part body is `application/octet-stream`, described as a string with `contentMediaType`. Its example is an `externalValue` placeholder URL. _(assumed)_

## Error responses

- Every operation lists 429 `rate-limited` and 500 `internal`, `/healthz` included. _(assumed)_
- Every operation but `/healthz` lists 401 `unauthenticated` (with `WWW-Authenticate`), 403 `user-suspended`, 410 `user-erased`, and 404 `not-found`. 403 also lists `onboarding-required` unless the call is exempt, and `forbidden` where a permission is checked on a visible resource. _(assumed)_
- A call with a body lists 400 `malformed-request`, 415 and 422 `validation`. A call with query parameters lists 422 `validation`. _(assumed)_
- A call that takes `Idempotency-Key` lists 400, 409 `idempotency-in-progress` and 422 `idempotency-key-reuse`. A call that takes `If-Match` lists 400, 412 and 428. _(assumed)_
- Each status has one shared response component; the per-operation `description` override lists the problem types that apply. 409 picks a component by its main type (InvalidTransition, UploadConflict, EnrolmentConflict, IdentityConflict, or Conflict). _(assumed)_
- `POST /users/me/erasure` and `POST /users/{id}/identity-correction` use the ReauthenticationRequired 401. The two item reads use the SignInRequired 401. _(assumed)_
- Every paged signed-in call also lists `reauthentication-required` under its 401, for a `query.unbounded` caller whose sign-in is older than `unbounded_max_age`. _(assumed)_

## Examples

- Response examples come from the api.md section 3 objects. The `…` placeholders are filled with the fixed example ids, hashes from `h(prefix)` and IST times, and `id`, `created_at` and `updated_at` are added where the schemas need them. The result is frozen in `tools/apigen/objects.json`. _(assumed)_
- Host placeholders (`<cdn-host>`, `<content-host>`, `https://…`) become `cdn.commons.example` and `content.commons.example`. The certificate `download` URL is on the content host. _(assumed)_
- In the User example, the platform `run_auditor` grant has `granted_by` null, which means a system grant.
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

Earlier defects are fixed in the docs. These are open and need a decision.
The file follows the reading given here.

1. The api.md section 7 intro says "Items 1 to 14 are decided ... Item 15 is open. Items 16 and later are proposed". Item 15 and several later items (19, 23 to 27) are marked _Decided_.
2. Point 17 says Run creation and the other calls "return `200` with the Run plus a `job` member". Run creation returns `201`. The file uses `201`.
3. The Revision example in api.md section 3 has `source_repo` `https://github.com/org/intro-signals`. Each Run's repository is on the platform forge (`<org_id>-<ccc>/<rrr>`), and its URL form (https or ssh) is not given. The file keeps the example.
4. A question bank version `note` may be null, but the create body `{upload_id, note}` does not say whether `note` is optional. The file makes it optional.
5. A `limit` above the maximum gets a problem that "carries the current maximum", but no member is named. The file adds none.
6. `unbounded_max_age` defaults to "3600 s", while other durations are ISO 8601 strings (`P7D`). The file types it as integer seconds.
7. The Run summary is defined as the Run without four members, so it would include `repo_ssh_url`. The file allows it there, optional.
8. The Course archive is "newest first" but no sort key is given (`starts_at` or `created_at`).
9. data-model.md says the Role grant payload is for "POST and QUERY", but the API uses `POST .../search`, not `QUERY`.
10. The data-model prose on jobs does not name `repo.create` and `repo.sync_access`, though its table has them.

One limit of the file remains: `limit=all`, for holders of `query.unbounded`, is
not in `api.json`, which types `limit` as an integer. The description says so.

The OAS 3.2.0 text names a 3.1 dialect id; 3.2.1 fixes it. This is a spec
defect, noted for the record.

## Tools and results

- Official OAS 3.2 schemas: `schema/2026-11-12` and `schema-base/2026-11-12`, checked with Python jsonschema 4.26.0 (Draft 2020-12) and referencing 0.37.0. Result: 0 errors. _(assumed)_
- Redocly CLI 2.88.0, `recommended` rules, with `no-invalid-media-type-examples` set to `allowAdditionalProperties: true` (`tools/redocly.yaml`). Result: valid, 0 warnings. Without that option Redocly reports about 210 false example warnings, because it closes the open objects and their `if`/`then` branches. _(assumed)_
- Spectral 6.17.1 does not support 3.2, so it lints a 3.1.1 copy made by `tools/to31.py` (`dataValue` to `value`, tag `summary` and `kind` and server `name` dropped). Result with `spectral:oas`: 0 problems. A planted bad example was caught, so the run is real. _(assumed)_

## Cross-check results

- `tools/crosscheck.py`: 76 section 5 call entries (the `GET /courses?org=&q=` row repeats `GET /courses`) map to the 75 operations, and every operation maps back to a row. 0 failures. _(assumed)_
- Every Permission column string (23) appears in an `x-permission`. The Headers column matches `x-idempotency`, `x-if-match` and the parameters on every row. _(assumed)_
- The 32 problem types of the section 1 table equal the ProblemType enum. Every slug used in api.md text and in the file's response descriptions is in the enum. _(assumed)_
- 75 operationIds, all unique and lowerCamelCase. 1449 `$ref`s, 0 unresolved. 0 components unreachable from the paths. _(assumed)_
- 919 examples (request, response, problem and parameter) validate against their schemas with format checks. The 19 schema-level `examples` also validate. _(assumed)_
- Counts: 61 paths, 75 operations, 152 schemas, 17 tags, 20 responses, 41 parameters, 7 headers, 16 examples, 2 security schemes. _(assumed)_
