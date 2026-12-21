# Architecture

Network traffic and security model. Items marked _(proposed)_ are not yet
decided.

```mermaid
flowchart TB
    WWW["WWW"] -->|HTTPS 443| CF["Cloudflare (FRONT)<br/>DNS / WAF / Proxy / CDN"]
    ADMIN["Admin"] -.->|"SSM (proposed)"| EC2

    subgraph VPC["VPC"]
        subgraph EC2["EC2"]
            RP["Reverse Proxy<br/>nginx / Caddy"]
            subgraph PRIV["Private network"]
                API["API Server"]
                DB[("DB Server")]
            end
        end
    end

    CF -->|"HTTPS 443, Cloudflare only"| RP
    RP -->|HTTP| API
    API -->|DB port| DB
    CF -->|"CNAME, authenticated origin<br/>public prefix only"| STORAGE[("Private Storage")]
    API -->|"HTTPS, IAM"| STORAGE
    DB -.->|"backups (proposed)"| STORAGE
```

## Allowed connections

Anything not listed is denied.

| From          | To            | Protocol / port   | Control                                      |
|---------------|---------------|-------------------|----------------------------------------------|
| WWW           | Cloudflare    | HTTPS 443         | WAF, CDN cache                               |
| Cloudflare    | Reverse proxy | HTTPS 443         | Cloudflare only _(proposed enforcement)_     |
| Cloudflare    | Storage (public prefix) | HTTPS 443 | CNAME, authenticated origin. Reads only `public/runs/<run_id>/<rev_no>/` _(proposed)_ |
| API server    | Storage (uploads bucket) | HTTPS 443 | Receives a course ZIP in parts from the client and writes it to S3. Clients have no write access to S3 _(proposed)_ |
| Worker        | Storage       | HTTPS 443         | IAM role. Extracts ZIPs from the uploads bucket, builds the public copy _(proposed)_ |
| Reverse proxy | API server    | HTTP              | Private network                              |
| API server    | Identity broker (Keycloak) | HTTPS 443 | Fetches signing keys (cached). Users sign in at the broker, not at the API. Self-hosted, India region _(proposed)_ |
| Reverse proxy | API server (internal auth) | HTTP | Per-request check for gated files on the content host. The API returns the S3 key and never reads the bytes _(proposed)_ |
| Reverse proxy | Storage (gated prefix) | HTTPS 443 | Private VPC gateway endpoint. Bucket policy allows only that endpoint. Streams gated files to the client _(proposed)_ |
| API server    | DB server     | DB port           | Private network                              |
| Worker        | DB server     | DB port           | Private network. The `search.index` Job writes content search tables (pgdb) in the Core database _(proposed)_ |
| API server, Worker | Embedding model | Open | Turns queries and chunks into vectors. The model and where it runs are open (pgdb HANDOVER.md) |
| Cloudflare    | Storage (S3, ap-south-1) | HTTPS 443 | Logpush of edge logs _(proposed)_       |
| API server    | Storage       | HTTPS 443         | IAM role _(proposed)_                        |
| DB server     | Storage       | HTTPS 443         | Backups _(proposed)_                         |
| Admin         | EC2           | SSM               | No public SSH _(proposed)_                   |

## Frozen decisions

### Universal rule: time zone is IST (2026-12-08)

All databases use IST (`Asia/Kolkata`, +05:30) by design. Server and session
time zones are set to it. Timestamps are `timestamptz`, and APIs state the
offset explicitly. No naive local times are stored. This applies to every
component of the software. See [conduct.md](conduct.md) and
[data-model.md](data-model.md).

### Edge provider (2026-12-08)

**Decision.** Start with Cloudflare in front of AWS (ap-south-1). Build it so
the edge can later switch to Yotta (Yntraa cloud plus Suraksha security), if
compliance concerns require it.

**Rationale.** Details in [edge-providers.md](edge-providers.md).

- No law found that requires India-only TLS termination today. DPDP allows
  transfers abroad unless restricted. CERT-In wants logs kept in India, not
  the edge itself.
- Cloudflare India-only termination (Regional Services) needs Enterprise plus
  a paid add-on. The price is not public. Cloudflare's own analytics cannot be
  kept in India.
- Cloudflare is a DPDP data processor, because it sees decrypted traffic. Sign
  its data processing agreement.
- Cloudflare Pro or Business is cheap and quick to start.
- CloudFront has no setting to keep TLS termination in India, so it is no
  better on this point.
- A planned switch is the hedge if India-only termination becomes mandatory
  or Enterprise stays unaffordable.

**Switch-compatibility constraints.**

- Use a publicly trusted certificate at the origin (ACME), not only a
  Cloudflare Origin CA certificate.
- Put no application logic in Workers. Use no Cloudflare-only products.
- Make origin lockdown swappable: IP allowlist plus mTLS or a secret header,
  not features only Cloudflare has.
- Keep DNS portable.
- Push edge logs (Logpush) to S3 in India.
- Read the real client IP from a configurable header.
- Use S3 in ap-south-1 for storage, not R2.

Yotta-specific facts (edge locations, TLS termination, WAF, pricing, log
export) are **unverified**. See [edge-provider-yotta.md](edge-provider-yotta.md),
which is being written.

## Public content path (CDN)

Runs with `access_mode` `open` or `preview` and audience `all`, and the
teasers of every Run, are served to anyone from the CDN, signed in or not.
This takes the load off the origin. See [data-model.md](data-model.md).
_(proposed)_

- A worker copies the content to `public/runs/<run_id>/<rev_no>/`. The bucket
  stays private. Only Cloudflare reads it, through the authenticated origin.
  It is never a public bucket.
- Paths hold `rev_no`, so objects are immutable. A new revision moves the
  `current_rev` pointer. Pointer and catalogue pages get a short cache time.
- Suspending a Run or narrowing its access removes the public copy and purges
  the CDN cache. This is audited.
- Public content holds no personal data and no answer keys.
- Other content is gated: served from a separate content host with a
  path-scoped cookie, and checked file by file with the API (api.md flow 3).
  No S3 URL reaches the client. Only items whose `starts_at` has passed.
- This stays switchable to another edge provider: no Workers logic, plain
  cache rules.

## Decisions from the SWAYAM review

Source: [future-swayam.md](future-swayam.md). Listed in priority order.
"Now" means decide and build from the start; "Later" means decide now,
implement later.

| #  | Decision                                                                 | When  |
|----|--------------------------------------------------------------------------|-------|
| 1  | Data centre in India (for example AWS ap-south-1)                        | Now   |
| 2  | End-to-end HTTPS: origin to Cloudflare, Cloudflare to AWS                | Now   |
| 3  | OIDC identity. ID is not UIDAI. APAAR/ABC ID optional                    | Now   |
| 4  | Legal identity and DOB lock, mutable only in a "hot" on-boarding period. Minors included | Now   |
| 5  | Consent and notice ledger                                                | Now   |
| 6  | Accessibility: WCAG 2.1 AA                                               | Now   |
| 7  | Hardware-level clock sync, with a firewall/WAF exception                 | Now   |
| 8  | Cloudflare passes client information through to EC2 (read as client IP; to confirm) | Now   |
| 9  | ID verification via DigiLocker, APAAR, NAD, through the HEIs             | After 3, 4 |
| 10 | 3-2-1 log retention, all in India: AWS cold storage plus a physical copy every few months | Later, low priority |
| 11 | Breach and incident workflow (6h, 72h), CERT-In alert contacts           | Later, low priority |
| 12 | Forum moderation and grievance workflow (IT Rules)                       | Later, low priority |
| 13 | Cloudflare India-specific, only if readily available                     | Later, low priority |

Items 7 and 8 are one-time configuration at provisioning. Do them early.

## Open questions

- Storage provider: S3 in ap-south-1, per the frozen edge decision. R2 is out.
- Uploads: through the API, in parts split by the client, into a dedicated
  `uploads` bucket. Clients never write to S3. A worker, never the API server,
  validates and extracts the ZIP. Decided in review 2026-12-10.
- Which reverse proxy: nginx or Caddy?
- What outbound access do the servers need?
- Where are secrets and logs kept?
