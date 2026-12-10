"""Check that every local $ref resolves and that schema examples validate. Usage: python -I refcheck.py <doc>"""
import json, sys
from jsonschema import Draft202012Validator, FormatChecker
from referencing import Registry, Resource
from referencing.jsonschema import DRAFT202012
doc = json.load(open(sys.argv[1], encoding="utf-8"))
bad, refs = [], 0
def walk(n, path):
    global refs
    if isinstance(n, dict):
        r = n.get("$ref")
        if isinstance(r, str):
            refs += 1
            cur = doc
            try:
                for part in r.lstrip("#/").split("/"):
                    cur = cur[part.replace("~1", "/").replace("~0", "~")]
            except (KeyError, TypeError):
                bad.append((path, r))
        for k, v in n.items():
            walk(v, path + "/" + k)
    elif isinstance(n, list):
        for i, v in enumerate(n):
            walk(v, path + "/" + str(i))
walk(doc, "")
print("refs:", refs, "unresolved:", len(bad))
for b in bad: print("  ", b)
reg = Registry().with_resource("urn:doc", Resource.from_contents(doc, default_specification=DRAFT202012))
nex, nbad = 0, 0
for name, sch in doc["components"]["schemas"].items():
    for ex in sch.get("examples", []):
        nex += 1
        v = Draft202012Validator({"$ref": "urn:doc#/components/schemas/" + name}, registry=reg, format_checker=FormatChecker())
        errs = list(v.iter_errors(ex))
        if errs:
            nbad += 1
            print("  example of", name, "fails:", errs[0].message[:200])
print("schema examples:", nex, "failing:", nbad)
print("schemas:", len(doc["components"]["schemas"]), "tags:", len(doc["tags"]), "paths:", len(doc["paths"]))
