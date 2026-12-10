"""Helpers shared by the generator modules."""
import base64
import hashlib

API = "/api/v1"
PROBLEMS = "https://commons.example/problems/"
CDN = "https://cdn.commons.example"
CONTENT = "https://content.commons.example"


def S(name):
    return {"$ref": "#/components/schemas/" + name}


def P(name):
    return {"$ref": "#/components/parameters/" + name}


def MT(name):
    return {"$ref": "#/components/mediaTypes/" + name}


def EX(name):
    return {"$ref": "#/components/examples/" + name}


def H(name, description=None):
    r = {"$ref": "#/components/headers/" + name}
    if description:
        r["description"] = description
    return r


def R(name, description=None):
    r = {"$ref": "#/components/responses/" + name}
    if description:
        r["description"] = description
    return r


def nullable(schema):
    """A $ref (or other schema) that may also be null."""
    return {"anyOf": [schema, {"type": "null"}]}


def h(prefix, n=64):
    """A deterministic lowercase hex string of length n starting with prefix."""
    return prefix + hashlib.sha256(prefix.encode()).hexdigest()[: n - len(prefix)]


def uid(name):
    """A deterministic version 4 style UUID for name."""
    d = hashlib.sha256(name.encode()).hexdigest()
    return "%s-%s-4%s-%s%s-%s" % (
        d[0:8], d[8:12], d[13:16], "89ab"[int(d[16], 16) % 4], d[17:20], d[20:32])


CROCKFORD = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"


def rid(name):
    """A deterministic ULID-like request id (26 characters)."""
    d = hashlib.sha256(name.encode()).digest()
    return "01JF" + "".join(CROCKFORD[b % 32] for b in d[:22])


def digest_header(data):
    """An RFC 9530 Content-Digest value for data."""
    return "sha-256=:" + base64.b64encode(hashlib.sha256(data).digest()).decode() + ":"
