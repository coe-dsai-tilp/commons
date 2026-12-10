# api.json: hand-off

State of `docs/api.json` (OpenAPI 3.2.0) and how to rebuild and check it.
Nothing is committed. Assumptions and doc defects are in
`api-json-assumptions.md`.

## Done

- `openapi`, `info` (title, `1.0.0-draft`, conventions and extension summary, contact and licence placeholders), `servers` (placeholder, with `name`), global `security`, and 17 `tags` with `summary` and `kind: nav`.
- `components`: 150 schemas, 19 problem responses, 39 parameters, 7 headers, 16 shared examples, 2 security schemes (`oidc`, `bearer`).
- `paths`: all of api.md section 5 (5.1 to 5.7 and 5.9). 58 paths, 72 operations, in section 5 order. The internal gated-auth endpoint is left out.
- Each operation has a unique lowerCamelCase `operationId`, `summary`, a `description` that names the flow and ends with the permission, `tags`, parameters, a request body where api.md gives one, success responses with headers (`Location`, `ETag`, `Retry-After`, `X-Request-Id`), problem responses, `security` where it differs from the global one, `x-permission`, `x-idempotency` and `x-if-match`.
- Every request body and every success response with a body has at least one example. Problem responses carry one example each.
- The Redocly `no-required-schema-properties-undefined` warnings (RunWithJob, RunCreate, ReadInfo) are fixed by adding the property to the `allOf` or `then` branch.

## Validation

- Official schemas `schema/2026-11-12` and `schema-base/2026-11-12`: 0 errors.
- Redocly 2.88.0 (`recommended`, config in `tools/redocly.yaml`): valid, 0 warnings.
- Spectral 6.17.1 (`spectral:oas`) on a 3.1.1 copy: 0 problems.
- `crosscheck.py`: 0 failures. See "Cross-check results" in the assumptions file.
- `refcheck.py`: 0 unresolved `$ref`s, 19 schema examples, 0 failing.

## Open

- The doc defects in `api-json-assumptions.md` need decisions in the design docs. Then regenerate.
- Items worth a human review: the error rules per operation (which 401, 403 and 409 types each call lists), the anonymous `security` list, the 409 component choice, the `x-permission` text for `GET /jobs/{id}`, and the example values filled into the section 3 objects.
- The server URL, problem base, OIDC discovery URL, contact and licence are still placeholders.
- `info.version` is `1.0.0-draft`.

## Tools and scripts

The generator and checks are kept in `docs/notes/tools/` (copied from the scratchpad, which a reboot clears):

- `apigen/gen.py` writes the whole file. It imports `schemas.py` (all schemas), `components.py` (parameters, headers, problem responses, shared examples), `paths.py` (the 72 operations as one `op(...)` call each, with the error rules) and `common.py` (ref helpers `S P EX H R`, `uid`, `h`, `rid`). `objects.json` holds the api.md section 3 examples with placeholders filled in.
- `validate.py <schema dir> <doc>`: official OAS 3.2 JSON Schemas.
- `refcheck.py <doc>`: `$ref`s and schema-level examples.
- `crosscheck.py <api.md> <doc>`: section 5 rows, permissions, headers, problem slugs, operationIds, `$ref`s, unused components, and every example.
- `to31.py <in> <out>`: 3.1.1 copy for Spectral.
- `redocly.yaml`, `spectral.yaml`: linter configs. Redocly reads `redocly.yaml` from the working folder.

Python needs `jsonschema` 4.26.0 and `referencing` 0.37.0. The official schemas come from `https://spec.openapis.org/oas/3.2/schema/2026-11-12` and `.../schema-base/2026-11-12` (with the dialect and meta files they name); `validate.py` expects them saved as `schema_2026-11-12.json`, `schema-base_2026-11-12.json`, `dialect_2026-02-26.json` and `meta_2026-02-26.json`. Redocly and Spectral run through Deno's npm support.

Commands, with the scratchpad set-up of this session (`S`) or any other place for the venv, schemas and Deno cache:

```sh
S=/tmp/claude-1000/s/589283520292/scratchpad/oas
T=docs/notes/tools
$S/tools/venv/bin/python -I $T/apigen/gen.py $S/out/api.json
$S/tools/venv/bin/python -I $T/validate.py $S/dl/schema $S/out/api.json
$S/tools/venv/bin/python -I $T/refcheck.py $S/out/api.json
$S/tools/venv/bin/python -I $T/crosscheck.py docs/api.md $S/out/api.json
cp $T/redocly.yaml $S/tools/redocly-run/
cd $S/tools/redocly-run && DENO_DIR=$S/tools/deno-dir deno run -A --no-config npm:@redocly/cli@2.88.0 lint $S/out/api.json
$S/tools/venv/bin/python -I $T/to31.py $S/out/api.json $S/out/api31.json
cd $S/tools/spectral-run && DENO_DIR=$S/tools/deno-dir deno run -A --no-config npm:@stoplight/spectral-cli@6.17.1 lint -r <path to $T/spectral.yaml> $S/out/api31.json
cp $S/out/api.json docs/api.json
```

Running `gen.py` from inside `docs/notes/tools` leaves a `__pycache__`; delete it, or set `PYTHONDONTWRITEBYTECODE=1`.

## How to change an operation

- Edit its `op(...)` call in `paths.py`. `auth` is `user`, `anon` or `none`; `onb=False` exempts it from the on-boarding gate; `forb=False` drops 403 `forbidden`; `idem="optional-key"` adds `Idempotency-Key`; `ifmatch=True` adds `If-Match`; `extra` adds problem types as `(status, slug)`.
- The error rules are in `op()` itself. A new problem type goes into `schemas.py` (ProblemType) and, if it needs a new component, `components.py` and `problem_response()` in `paths.py`.
- Regenerate, then run the four checks. `crosscheck.py` fails if a section 5 row has no operation, so a new api.md row shows up at once.
