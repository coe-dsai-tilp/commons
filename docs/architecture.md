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
    CF -->|"CNAME, authenticated origin"| STORAGE[("Private Storage")]
    API -->|"HTTPS, IAM"| STORAGE
    DB -.->|"backups (proposed)"| STORAGE
```

## Allowed connections

Anything not listed is denied.

| From          | To            | Protocol / port   | Control                                      |
|---------------|---------------|-------------------|----------------------------------------------|
| WWW           | Cloudflare    | HTTPS 443         | WAF, CDN cache                               |
| Cloudflare    | Reverse proxy | HTTPS 443         | Cloudflare only _(proposed enforcement)_     |
| Cloudflare    | Storage       | HTTPS 443         | CNAME, authenticated origin _(proposed)_     |
| Reverse proxy | API server    | HTTP              | Private network                              |
| API server    | DB server     | DB port           | Private network                              |
| API server    | Storage       | HTTPS 443         | IAM role _(proposed)_                        |
| DB server     | Storage       | HTTPS 443         | Backups _(proposed)_                         |
| Admin         | EC2           | SSM               | No public SSH _(proposed)_                   |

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

- Which storage provider: R2 or S3? (Decision 1 favours an Indian region.)
- Do uploads go through the API, or directly with signed URLs?
- Which reverse proxy: nginx or Caddy?
- What outbound access do the servers need?
- Where are secrets and logs kept?
