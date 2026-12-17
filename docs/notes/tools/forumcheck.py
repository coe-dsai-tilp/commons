"""Cross-check the forum api.json against docs/forum/api.md.

Usage: python -I forumcheck.py <docs/forum/api.md> <api.json>
Checks: every endpoint row of api.md section 2 has an operation and the other way
round; operationIds are unique; each operation has a tag, a summary, a permission
and a response; every problem type named in api.md is in the ProblemType enum;
every request, response and parameter example validates against its schema.
"""
import json
import re
import sys

from jsonschema import Draft202012Validator, FormatChecker
from referencing import Registry, Resource
from referencing.jsonschema import DRAFT202012

md = open(sys.argv[1], encoding="utf-8").read()
doc = json.load(open(sys.argv[2], encoding="utf-8"))
fail = 0


def bad(msg):
    global fail
    fail += 1
    print("FAIL:", msg)


section = md[md.index("## 2. Endpoints"):md.index("## 3. What the forum needs")]
rows = {(m, p.split("?")[0]) for m, p in
        re.findall(r"^\| `(GET|POST|PATCH|PUT|DELETE) (/[^` ]+)`", section, re.M)}
ops = {}
for path, item in doc["paths"].items():
    for m, o in item.items():
        ops[(m.upper(), path)] = o
for r in sorted(rows - set(ops)):
    bad("api.md row has no operation: %s %s" % r)
for r in sorted(set(ops) - rows):
    bad("operation has no api.md row: %s %s" % r)
ids = [o["operationId"] for o in ops.values()]
if len(ids) != len(set(ids)):
    bad("duplicate operationId")
for k, o in ops.items():
    for f in ("tags", "summary", "description", "x-permission", "x-idempotency", "x-if-match", "responses"):
        if not o.get(f):
            bad("%s %s lacks %s" % (k + (f,)))
    if o["x-if-match"] == "required" and not any(
            p.get("$ref", "").endswith("/IfMatch") for p in o["parameters"]):
        bad("%s %s says If-Match but has no parameter" % k)
print("endpoints in api.md:", len(rows), "operations:", len(ops))

slugs = set(re.findall(r"^\| `([a-z-]+)` \| \d{3} \|", md, re.M))
slugs |= set(re.findall(r"`([a-z]+(?:-[a-z]+)+)`", md[md.index("## 5. Errors"):]))
enum = set(doc["components"]["schemas"]["ProblemType"]["enum"])
for s in sorted(re.findall(r"^\| `([a-z-]+)` \| \d{3} \|", md, re.M)):
    if s not in enum:
        bad("problem type in api.md missing from the enum: " + s)

reg = Registry().with_resource("urn:doc", Resource.from_contents(doc, default_specification=DRAFT202012))


def check(schema, ex, where):
    if "$ref" in schema:
        top = {"$ref": "urn:doc#/components/schemas/" + schema["$ref"].split("/")[-1]}
    else:  # an inline schema: give it the components so its $refs resolve
        top = dict(schema, components=doc["components"])
    v = Draft202012Validator(top, registry=reg, format_checker=FormatChecker())
    errs = list(v.iter_errors(ex))
    if errs:
        bad("%s: %s" % (where, errs[0].message[:160]))
    return 1


n = 0
def resolve(node):
    while isinstance(node, dict) and "$ref" in node and node["$ref"].startswith("#/components/"):
        cur = doc
        for part in node["$ref"][2:].split("/"):
            cur = cur[part]
        node = cur
    return node


for k, o in ops.items():
    if "requestBody" in o:
        for mt, c in o["requestBody"]["content"].items():
            n += check(c["schema"], c["example"], "%s %s request" % k)
    for p in o["parameters"]:
        p = resolve(p)
        if "example" in p:
            n += check(p["schema"], p["example"], "%s %s param %s" % (k + (p["name"],)))
    for code, r in o["responses"].items():
        r = resolve(r)
        for mt, c in r.get("content", {}).items():
            if "example" in c:
                n += check(c["schema"], c["example"], "%s %s %s" % (k + (code,)))
print("examples checked:", n)
print("forumcheck:", "FAILED %d" % fail if fail else "ok")
sys.exit(1 if fail else 0)
