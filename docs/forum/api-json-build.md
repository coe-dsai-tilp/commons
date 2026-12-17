# How the forum api.json is built

`src/forum/api/api.json` is OpenAPI 3.2.0. It is generated, not written by hand.
`docs/forum/api.md` is the authority. If the two differ, fix the prose first.

## Build

```
PYTHONDONTWRITEBYTECODE=1 python -I docs/notes/tools/forumgen/gen.py src/forum/api/api.json
```

`forumgen/gen.py` has the info text, the operations and the components.
`forumgen/fschemas.py` has the schemas and their examples. Both use the helpers
in `docs/notes/tools/apigen/common.py`, shared with the platform file.

## Checks

Run with the Python of `~/.cache/commons-tools/oas/tools/venv`, as for the platform file.

| Check | Result on 2026-12-16 |
|-------|-----------------------|
| `validate.py` against the OAS 3.2 JSON Schemas | 0 errors |
| `refcheck.py`: refs and schema examples | 364 refs, none unresolved; 26 examples, none failing |
| `forumcheck.py docs/forum/api.md src/forum/api/api.json`: each endpoint row has an operation and the other way round, each request, response and parameter example fits its schema | 18 endpoints, 201 examples, ok |
| Redocly lint | valid, 1 warning |
| Spectral on the 3.1 copy from `to31.py` | 0 errors, 1 warning |

Both warnings are the same: `ProblemType` is a schema that no operation points
to. It lists the problem slugs for clients and for `forumcheck.py`, so it stays.

## Not checked

- No server exists, so the file was not tested against one.
- Problem types shared with the platform are copied, not linked.
- `api.md` is not checked field by field against the schemas. Only endpoints are.

## Known gap _(2026-12-17)_

`forumcheck.py` fails on one row: `POST /internal/notes` is in `api.md` and
not yet in `src/forum/api/api.json`. The row was added to the docs first. The
`api.json` change is `src/` work and is pending.
