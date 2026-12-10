"""Cross-check src/API/api.json against docs/api.md section 5.

Usage: python -I crosscheck.py <api.md> <api.json>
Checks: every section 5 table row maps to path+method; permission and header
columns match x-permission, x-idempotency, x-if-match and parameters; every
problem slug in api.md and in api.json descriptions is in ProblemType;
operationIds are unique; $refs resolve; components are reachable from paths;
every example validates against its schema.
"""
import json
import re
import sys

from jsonschema import Draft202012Validator, FormatChecker
from referencing import Registry, Resource
from referencing.jsonschema import DRAFT202012

md_path, doc_path = sys.argv[1], sys.argv[2]
md = open(md_path, encoding="utf-8").read()
doc = json.load(open(doc_path, encoding="utf-8"))
fails = []


def fail(msg):
    fails.append(msg)


# 1. Section 5 rows -----------------------------------------------------------
sec5 = md[md.index("\n## 5. Endpoints"):md.index("\n## 6. ")]
rows = []
for line in sec5.splitlines():
    if not line.startswith("| `"):
        continue
    cells = [c.strip() for c in line.strip().strip("|").split("|")]
    if len(cells) != 4:
        continue
    call, _purpose, perm, hdrs = cells
    method, prev = None, None
    for tok in re.findall(r"`([^`]+)`", call):
        m = re.match(r"^(GET|POST|PUT|PATCH|DELETE) (\S+)$", tok)
        if m:
            method, path = m.group(1), m.group(2)
        elif tok.startswith("/") and method and prev:
            path = prev.rsplit("/", 1)[0] + tok
        else:
            continue
        path = path.split("?")[0]
        prev = path
        rows.append((method, path, perm, hdrs))

ops = {}
for p, item in doc["paths"].items():
    for m, o in item.items():
        if m in ("get", "put", "post", "delete", "patch", "options", "head", "trace", "query"):
            ops[(m.upper(), p)] = o
print("api.md section 5 rows (call, method):", len(rows), " api.json operations:", len(ops), " paths:", len(doc["paths"]))
seen = set()
# api.md cells that point elsewhere; api.json spells them out.
ALLOWED_PERMISSION_TEXT = {"See below": {("GET", "/jobs/{id}"): "The Job's creator, run.write on the Job's Run, or qb.write on the Job's Course"}}
for method, path, perm, hdrs in rows:
    o = ops.get((method, path))
    if o is None:
        fail("missing operation for api.md row %s %s" % (method, path))
        continue
    seen.add((method, path))
    want = perm.replace("`", "")
    calls = [c for c in rows if c[2] == perm and c[3] == hdrs]
    parts = [x.strip() for x in want.split(",")]
    if len(parts) > 1 and len(parts) == len([c for c in calls if c[1].rsplit("/", 1)[0] == path.rsplit("/", 1)[0]]) and "(" not in want:
        siblings = [c[1] for c in calls if c[1].rsplit("/", 1)[0] == path.rsplit("/", 1)[0]]
        want = parts[siblings.index(path)]  # a row like `suspend`, `/restore` with `run.takedown`, `run.restore`
    if want in ALLOWED_PERMISSION_TEXT and o.get("x-permission") == ALLOWED_PERMISSION_TEXT[want].get((method, path)):
        want = o.get("x-permission")
    if o.get("x-permission") != want:
        fail("%s %s: x-permission %r != api.md %r" % (method, path, o.get("x-permission"), want))
    names = set()
    for prm in o.get("parameters", []) + doc["paths"][path].get("parameters", []):
        if "$ref" in prm:
            prm = doc["components"]["parameters"][prm["$ref"].rsplit("/", 1)[1]]
        names.add(prm["name"])
    if ("Idempotency-Key" in hdrs) != (o.get("x-idempotency") == "optional-key") or ("Idempotency-Key" in hdrs) != ("Idempotency-Key" in names):
        fail("%s %s: Idempotency-Key column %r vs x-idempotency %r" % (method, path, hdrs, o.get("x-idempotency")))
    if ("If-Match" in hdrs) != (o.get("x-if-match") == "required") or ("If-Match" in hdrs) != ("If-Match" in names):
        fail("%s %s: If-Match column %r vs x-if-match %r" % (method, path, hdrs, o.get("x-if-match")))
    for hn in ("Content-Digest", "Accept"):
        if (hn in hdrs) != (hn in names):
            fail("%s %s: %s column %r vs parameters" % (method, path, hn, hdrs))
for k in ops:
    if k not in seen:
        fail("operation not in an api.md section 5 row: %s %s" % k)

# 2. Permissions: every permission string of the Permission column appears in some x-permission
xperm = " ".join(o.get("x-permission", "") for o in ops.values())
perms = set()
for _m, _p, perm, _h in rows:
    perms |= set(re.findall(r"`([^`]+)`", perm))
for p in sorted(perms):
    if p not in xperm:
        fail("permission %s from section 5 not in any x-permission" % p)
print("permission strings in section 5 Permission column:", len(perms))

# 3. Problem slugs ----------------------------------------------------------------
enum = {u.rsplit("/", 1)[1] for u in doc["components"]["schemas"]["ProblemType"]["enum"]}
table = set(re.findall(r"^\| `([a-z-]+)` \| \d{3} \|", md, re.M))
used = set(re.findall(r"`?\b[1-5]\d\d `?([a-z][a-z-]+[a-z])`", md))
used = {u for u in used if "-" in u or u in ("validation", "forbidden", "internal")}
for s in sorted(table - enum):
    fail("problem slug %s in the api.md table, not in ProblemType" % s)
for s in sorted(enum - table):
    fail("ProblemType %s not in the api.md table" % s)
for s in sorted(used - enum):
    fail("problem slug %s used in api.md text, not in ProblemType" % s)
jtext = json.dumps(doc["paths"]) + json.dumps(doc["components"].get("responses", {}))
for s in sorted(set(re.findall(r"Problem types: ([^.]*)\.", jtext))):
    for slug in re.findall(r"`([a-z-]+)`", s):
        if slug not in enum:
            fail("problem slug %s in api.json responses, not in ProblemType" % slug)
print("problem slugs: enum %d, api.md table %d, used in api.md text %d" % (len(enum), len(table), len(used)))

# 4. operationIds ------------------------------------------------------------------
oids = [o.get("operationId") for o in ops.values()]
dups = {x for x in oids if oids.count(x) > 1}
if dups or None in oids:
    fail("operationId duplicates or missing: %s" % dups)
for x in oids:
    if x and not re.match(r"^[a-z][A-Za-z0-9]*$", x):
        fail("operationId not lowerCamelCase: %s" % x)

# 5. $refs and reachability ----------------------------------------------------------


def resolve(ref):
    cur = doc
    for part in ref.lstrip("#/").split("/"):
        cur = cur[part.replace("~1", "/").replace("~0", "~")]
    return cur


def refs_in(n, acc):
    if isinstance(n, dict):
        if isinstance(n.get("$ref"), str):
            acc.append(n["$ref"])
        for v in n.values():
            refs_in(v, acc)
    elif isinstance(n, list):
        for v in n:
            refs_in(v, acc)
    return acc


allrefs = refs_in(doc, [])
for r in allrefs:
    try:
        resolve(r)
    except (KeyError, TypeError):
        fail("unresolved $ref " + r)
reached, todo = set(), refs_in(doc["paths"], [])
while todo:
    r = todo.pop()
    if r in reached:
        continue
    reached.add(r)
    try:
        todo += refs_in(resolve(r), [])
    except (KeyError, TypeError):
        pass
DELIBERATE = set()  # components kept on purpose although unused
unused = []
for kind, comps in doc["components"].items():
    if kind == "securitySchemes":
        continue
    for name in comps:
        ref = "#/components/%s/%s" % (kind, name)
        if ref not in reached and ref not in DELIBERATE:
            unused.append(ref)
for u in unused:
    fail("component not reachable from paths: " + u)
print("refs: %d, unresolved: %d, components reachable: %d, unused: %d" % (
    len(allrefs), sum(1 for f in fails if f.startswith("unresolved")), len(reached), len(unused)))

# 6. Examples -------------------------------------------------------------------------
reg = Registry().with_resource("urn:doc", Resource.from_contents(doc, default_specification=DRAFT202012))


def check(schema, value, where):
    v = Draft202012Validator({"$ref": "urn:doc#/__tmp"}, registry=reg.with_resource(
        "urn:doc", Resource.from_contents(dict(doc, __tmp=schema), default_specification=DRAFT202012)),
        format_checker=FormatChecker())
    errs = list(v.iter_errors(value))
    if errs:
        e = errs[0]
        fail("example %s fails at /%s: %s" % (where, "/".join(map(str, e.absolute_path)), e.message[:160]))


def deref(n):
    while isinstance(n, dict) and "$ref" in n:
        n = resolve(n["$ref"])
    return n


nex = 0
bodies_without_example = []


def media_examples(content, where):
    global nex
    for mt, m in content.items():
        m = deref(m)
        exs = m.get("examples", {})
        if "example" in m:
            exs = dict(exs, _example={"dataValue": m["example"]})
        if not exs:
            bodies_without_example.append(where + " " + mt)
        for k, ex in exs.items():
            ex = deref(ex)
            if "dataValue" in ex and "schema" in m:
                nex += 1
                check(m["schema"], ex["dataValue"], "%s %s %s" % (where, mt, k))


for (m, p), o in ops.items():
    if "requestBody" in o:
        media_examples(deref(o["requestBody"])["content"], "%s %s request" % (m, p))
    for st, r in o["responses"].items():
        r = deref(r)
        if "content" in r and st.startswith("2"):
            media_examples(r["content"], "%s %s %s" % (m, p, st))
        elif "content" in r:
            for mt, mo in r["content"].items():
                for k, ex in mo.get("examples", {}).items():
                    nex += 1
                    check(mo["schema"], deref(ex)["dataValue"], "%s %s %s" % (m, p, st))
    for prm in o.get("parameters", []) + doc["paths"][p].get("parameters", []):
        prm = deref(prm)
        if "example" in prm:
            nex += 1
            check(prm["schema"], prm["example"], "parameter %s" % prm["name"])
for b in bodies_without_example:
    fail("no example: " + b)
print("examples checked:", nex)

print("operationIds: %d unique" % len(set(oids)))
print("FAILURES: %d" % len(fails))
for f in fails:
    print("  " + f)
sys.exit(1 if fails else 0)
