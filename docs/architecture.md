# Architecture

```mermaid
flowchart TB
    WWW["WWW"]
    FRONT["DNS<br/>Firewall / Proxy<br/>(FRONT)"]
    STORAGE(["STORAGE"])

    subgraph EC2["EC2"]
        direction TB
        RP(["Reverse Proxy"])
        VPC(["VPC - Networking"])
        DB["DB<br/>Server"]
        API["API<br/>Server"]

        RP --- VPC
        VPC --- DB
        VPC --- API
    end

    WWW --- FRONT
    FRONT --- RP
    FRONT ---|CNAME| STORAGE
    API --- STORAGE
```
