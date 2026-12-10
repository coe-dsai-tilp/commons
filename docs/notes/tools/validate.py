"""Validate an OpenAPI 3.2 document against the official OAS 3.2 JSON Schemas.

Usage: python -I validate.py <schema dir> <document>
"""
import json
import os
import sys

from jsonschema import Draft202012Validator
from referencing import Registry, Resource
from referencing.jsonschema import DRAFT202012

schema_dir, doc_path = sys.argv[1], sys.argv[2]
names = ["schema_2026-11-12.json", "schema-base_2026-11-12.json",
         "dialect_2026-02-26.json", "meta_2026-02-26.json"]
loaded = {}
for n in names:
    with open(os.path.join(schema_dir, n), encoding="utf-8") as f:
        loaded[n] = json.load(f)

registry = Registry()
for n, s in loaded.items():
    registry = registry.with_resource(s["$id"], Resource.from_contents(s, default_specification=DRAFT202012))

with open(doc_path, encoding="utf-8") as f:
    doc = json.load(f)

status = 0
for n in ["schema_2026-11-12.json", "schema-base_2026-11-12.json"]:
    v = Draft202012Validator(loaded[n], registry=registry)
    errors = sorted(v.iter_errors(doc), key=lambda e: list(e.absolute_path))
    print("%s: %d error(s)" % (n, len(errors)))
    for e in errors[:30]:
        print("  at /%s: %s" % ("/".join(str(p) for p in e.absolute_path), e.message[:300]))
    if errors:
        status = 1
sys.exit(status)
