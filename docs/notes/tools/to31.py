"""Make an OpenAPI 3.1.1 copy of the 3.2 file, for tools without 3.2 support (Spectral).

Usage: python -I to31.py <in 3.2 json> <out 3.1 json>
Changes: openapi 3.1.1; Example dataValue -> value; tag summary, kind and parent dropped;
server name dropped; components.mediaTypes inlined (none are used now).
"""
import json, sys
doc = json.load(open(sys.argv[1], encoding="utf-8"))
doc["openapi"] = "3.1.1"
for t in doc.get("tags", []):
    for k in ("summary", "kind", "parent"):
        t.pop(k, None)
for s in doc.get("servers", []):
    s.pop("name", None)
mts = doc.get("components", {}).pop("mediaTypes", {})
def walk(n):
    if isinstance(n, dict):
        r = n.get("$ref")
        if isinstance(r, str) and r.startswith("#/components/mediaTypes/"):
            return walk(json.loads(json.dumps(mts[r.rsplit("/", 1)[1]])))
        out = {}
        for k, v in n.items():
            out["value" if k == "dataValue" else k] = walk(v)
        return out
    if isinstance(n, list):
        return [walk(v) for v in n]
    return n
doc = walk(doc)
json.dump(doc, open(sys.argv[2], "w", encoding="utf-8"), indent=2, ensure_ascii=False)
print("wrote", sys.argv[2])
