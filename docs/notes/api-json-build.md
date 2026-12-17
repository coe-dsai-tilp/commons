# api.json: how to rebuild and check

`src/API/api.json` (OpenAPI 3.2.0) is generated from the scripts in
`docs/notes/tools/`, not edited by hand. Change the generator, rebuild, and run
the checks. Assumptions and the defects found in the design docs are in
[api-audit-log.md](../../archive/docs/api-audit-log.md), Part 2.

The last validation results and the cross-check results are in the
same part, under "Tools and results" and "Cross-check results". Rebuild
and recheck after every change to the generator or to `docs/api.md`.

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
cp $S/out/api.json src/API/api.json
```

Running `gen.py` from inside `docs/notes/tools` leaves a `__pycache__`; delete it, or set `PYTHONDONTWRITEBYTECODE=1`. `python -I` ignores that variable, so delete it after an isolated run.

## How to change an operation

- Edit its `op(...)` call in `paths.py`. `auth` is `user`, `anon` or `none`; `onb=False` exempts it from the on-boarding gate; `forb=False` drops 403 `forbidden`; `idem="optional-key"` adds `Idempotency-Key`; `ifmatch=True` adds `If-Match`; `extra` adds problem types as `(status, slug)`.
- The error rules are in `op()` itself. A new problem type goes into `schemas.py` (ProblemType) and, if it needs a new component, `components.py` and `problem_response()` in `paths.py`.
- Regenerate, then run the four checks. `crosscheck.py` fails if a section 5 row has no operation, so a new api.md row shows up at once.
