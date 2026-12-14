#!/bin/sh
# Rebuild src/API/api.json from the generator and run every check on it.
# Run from the repository root:  sh docs/notes/tools/check.sh
# Tools live in $COMMONS_TOOLS (default ~/.cache/commons-tools). See
# docs/notes/api-json-build.md for how to set them up again.
set -e
D=${COMMONS_TOOLS:-$HOME/.cache/commons-tools}
S=$D/oas; T=$PWD/docs/notes/tools; export PYTHONDONTWRITEBYTECODE=1
py() { $S/tools/venv/bin/python -I "$@"; }
py $T/apigen/gen.py $S/out/api.json | tail -3
py $T/validate.py $S/dl/schema $S/out/api.json | tail -2
py $T/refcheck.py $S/out/api.json | tail -2
py $T/crosscheck.py docs/api.md $S/out/api.json | tail -8
cp $T/redocly.yaml $S/tools/redocly-run/
(cd $S/tools/redocly-run && DENO_DIR=$S/tools/deno-dir deno run -A --no-config npm:@redocly/cli@2.88.0 lint $S/out/api.json 2>&1 | tail -6)
py $T/to31.py $S/out/api.json $S/out/api31.json
(cd $S/tools/spectral-run && DENO_DIR=$S/tools/deno-dir deno run -A --no-config npm:@stoplight/spectral-cli@6.17.1 lint -r $T/spectral.yaml $S/out/api31.json 2>&1 | tail -8)
cp $S/out/api.json src/API/api.json
find docs -name __pycache__ -exec rm -r {} + 2>/dev/null || true
echo COPIED
