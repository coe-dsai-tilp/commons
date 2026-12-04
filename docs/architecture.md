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

## Open questions

- Which storage provider: R2 or S3?
- Do uploads go through the API, or directly with signed URLs?
- Which reverse proxy: nginx or Caddy?
- What outbound access do the servers need?
- Where are secrets and logs kept?
