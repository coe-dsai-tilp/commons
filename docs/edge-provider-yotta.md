# Edge provider candidate: Yotta (Yntraa Cloud and Suraksha)

Research date: 8 December 2026. Web sources only. Public pages only; no
sales contact.

Companion to [edge-providers.md](edge-providers.md), which covers
Cloudflare, AWS and Akamai with the same criteria. Law and CERT-In
background is in section 6 of that file and is not repeated here.

Tags:

- **[Official]**: Yotta's own pages, a partner's own pages, or law text.
- **[Commentary]**: press or third-party analysis.
- **[Unverified]**: not confirmed by a source I could read, or my inference.

Note: "Yottaa" (US web-performance company) and "Yotta Labs" (GPU cloud)
are different companies. Their pages are excluded.

## Summary

- **Yntraa Cloud** is Yotta's Indian public, private and hybrid cloud,
  run from its data centres in Navi Mumbai and Greater Noida. **Suraksha**
  is Yotta's managed cybersecurity portfolio (launched May 2024), largely
  built on partner products (Radware, Check Point, IBM QRadar and others).
- **There is a CDN product**, but public detail is thin: no PoP list, no
  docs on origins, purge, logs or WAF. Its listed price has a **minimum of
  25 TB/month at Rs 5/GB** plus what looks like a Rs 5 lakh one-time fee.
  That is far above our scale.
- **WAF/WAAP and DDoS** are managed services (Radware-based, by inference).
  They claim to cover public-cloud apps. Where TLS terminates, where
  scrubbing happens and where logs are kept are **not stated publicly**.
- **DNS** exists (Rs 100 per domain per month, DNSSEC claimed), but it is
  unclear whether it is a public authoritative service.
- **Object storage** is S3-compatible (Rs 1.14 to 2.14/GB, egress
  Rs 1.50/GB). Presigned URLs and bucket policies are not documented.
- **MeitY empanelment** (announced Dec 2022, public, private and
  government community cloud) and ISO 27001/27017/27018, PCI DSS, SOC and
  Uptime Tier IV are claimed. CERT-In auditor empanelment: not found.
- **No public developer docs, API reference or Terraform provider found.**
- **Recommendation**: do not plan on Yotta as the edge today. Keep the
  architecture vendor-neutral (section 7) so a later switch is cheap, and
  ask Yotta the open questions if a government partner requires an Indian,
  MeitY-empanelled provider.

## 1. What Yntraa and Suraksha offer at the edge

| Service | Offered? | Detail | Tag and source |
|---|---|---|---|
| CDN | Yes, listed | "Yotta's CDN service" on "edge infrastructure"; "optimized for VOD, live streaming, and adaptive bitrate streaming"; FAQ lists "DDoS protection, TLS/SSL encryption, token-based authentication, geo filtering, and custom security policies". No PoP count or list. No partner named. | [Official] [CDN page](https://yntraacloud.ai/network-services/content-delivery-network-service/) |
| CDN network behind it | Unclear | Network page names nodes in Mumbai, Delhi NCR, Bengaluru, Hyderabad, Pune, Chennai, GIFT City and Kolkata but does not tie them to the CDN. | [Official] [network services](https://yotta.com/network-services/) |
| Zenlayer link | Not a Yotta CDN | In July 2022 Zenlayer put its own CDN PoP in Yotta NM1. The release does not say Yotta resells Zenlayer's CDN. | [Official] [Yotta release](https://yotta.com/?p=11187) |
| WAF / WAAP | Yes, managed | "Managed WAAP": "150+ known attack vectors", OWASP Top 10, API protection, bot management, HTTP DDoS, "patented keyless SSL protection technology". "Compatible with any application architecture" incl. "public clouds". | [Official] [WAAP page](https://suraksha.yotta.com/managed-web-application-and-api-protection-waap-solutions/) |
| WAAP vendor | Radware (inferred) | Radware logo on the WAAP and DDoS pages. Radware was a named partner at the 2022 security launch. "Keyless SSL" matches Radware wording. | [Official] [2022 launch](https://yotta.com/press-releases/yotta-forays-into-cybersecurity-arena/); vendor for WAAP [Unverified] |
| DDoS | Yes, managed | Two models. On-Demand: NetFlow detection; "Traffic diverted only for volumetric attacks after detection and customer confirmation"; "Several minutes to detect and start diversion". Always On: "Traffic always routed through Scrubbing Center". Scrubbing location and capacity not stated. BGP or DNS diversion not stated. | [Official] [DDoS page](https://suraksha.yotta.com/managed-ddos-protection/) |
| Bot protection | Yes, in WAAP | Good and bad bot separation, adjustable policies. | [Official] [WAAP page](https://suraksha.yotta.com/managed-web-application-and-api-protection-waap-solutions/) |
| DNS | Yes | A, AAAA, CNAME, MX, TXT, SRV, PTR; alias to load balancers or CDN endpoints; DNSSEC; health checks; weighted, geo, latency and failover routing; data in "compliant Indian data centres". CAA not listed. Anycast not mentioned. Price line describes internal resolution, so public authoritative use is unclear. | [Official] [DNS page](https://yntraacloud.ai/public-cloud/compute-service/dns-service/); public role [Unverified] |
| TLS termination | Partly | CDN "includes" SSL certificates for extra domains. Load balancer offers SSL offloading. Custom certificate upload not documented. | [Official] [CDN page](https://yntraacloud.ai/network-services/content-delivery-network-service/), [pricing](https://yntraacloud.ai/pricing/) |
| SOC / SIEM | Yes | "Yotta Smart CSOC", "powered by IBM QRadar". | [Official] [CSOC](https://suraksha.yotta.com/yotta-smart-csoc/) |

So: Yotta has data centres **and** a listed CDN, but the CDN looks like a
media-delivery product for large customers, not a self-service edge like
Cloudflare. CDN, WAAP and DDoS are separate products; I found no single
integrated edge (DNS + CDN + WAF + DDoS in one proxy). [Unverified:
inference from the product pages above]

## 2. TLS termination, inspection and logs in India

| Question | Answer |
|---|---|
| Does TLS terminate only in India? | **Not stated.** CDN edge locations are not listed. WAAP says only that it "can inspect TLS connections" ([WAAP](https://suraksha.yotta.com/managed-web-application-and-api-protection-waap-solutions/)). [Official, by absence] |
| Where is DDoS scrubbed? | **Not stated** ([DDoS](https://suraksha.yotta.com/managed-ddos-protection/)). [Official, by absence] Radware announced cloud security service centres in Chennai and Mumbai in 2025 ([Radware](https://www.radware.com/newsevents/pressreleases/2025/radware-launches-new-cloud-security-service-centers-in-india-and-kenya/), page blocked to my fetch; read via search summary). [Official, partial] Whether Yotta's service uses them: [Unverified]. |
| Where are logs kept? | **Not stated** for CDN, WAAP, DDoS or CSOC. CDN offers "detailed analytics" (traffic, cache hits, security events), not raw logs ([CDN](https://yntraacloud.ai/network-services/content-delivery-network-service/)). CSOC page gives no log location or retention ([CSOC](https://suraksha.yotta.com/yotta-smart-csoc/)). [Official, by absence] |
| Log export to S3 ap-south-1 or Yotta storage? | **Not found.** No log push feature is documented. [Unverified] |
| CERT-In 180-day logs mentioned? | **Not found** on the Suraksha pages read. [Official, by absence] |

It is plausible that everything runs in Yotta's Indian data centres, since
Yotta markets "sovereign" infrastructure. But no page I read says so for
the edge services. [Unverified] Compare Cloudflare, which documents India-
only decryption (see [edge-providers.md](edge-providers.md) section 1).

## 3. Origin lockdown; can the origin stay on AWS?

- **Origin can likely stay on AWS.** WAAP claims support for "public
  clouds" ([WAAP](https://suraksha.yotta.com/managed-web-application-and-api-protection-waap-solutions/));
  DDoS Always On suits "applications hosted on the cloud"
  ([DDoS](https://suraksha.yotta.com/managed-ddos-protection/)); the CDN
  FAQ mentions "multi-cloud, hybrid, and on-prem deployments"
  ([CDN](https://yntraacloud.ai/network-services/content-delivery-network-service/)).
  [Official] AWS is not named, and CDN origin-pull from an external origin
  is not documented. [Unverified]
- **Yotta is an AWS Advanced Tier Services Partner** and offers managed AWS
  operations and security ([AWS page](https://yntraacloud.ai/aws-cloud/)).
  [Official] Yotta and AWS worked together on NIC's MeghRaj 2.0 hybrid cloud
  (Feb 2026, [media page](https://yotta.com/?p=405)). [Official headline]
  So Yotta is not hostile to AWS origins. [Unverified]
- **Lockdown mechanisms: not found.** No published edge IP ranges, no
  origin mTLS, no tunnel, no shared-secret header feature. [Official, by
  absence] A DDoS scrubbing service with BGP diversion would normally need
  our own IP prefix, which an EC2 origin does not have. [Unverified]
- **Hybrid link**: Global Cloud Konnect (DE-CIX) and leased lines are
  listed ([network services](https://yotta.com/network-services/)).
  AWS Direct Connect is not mentioned. [Official]

## 4. Private object storage and video

| Item | Finding | Tag and source |
|---|---|---|
| S3-compatible API | Yes: "Standard S3-compatible APIs" | [Official] [object storage](https://yntraacloud.ai/public-cloud/storage-as-a-service/object-storage/) |
| Encryption, versioning | "encrypted at rest and in transit"; versioning; "optional immutability"; up to eleven nines durability | [Official] same page |
| Presigned URLs, bucket policies, IAM, object lock, endpoints | Not documented; "Fine-grained permissions" only | [Official, by absence] same page |
| Region | Navi Mumbai and Greater Noida data centres; which hosts object storage not stated | [Official] same page |
| Price | Standard Rs 1.14/GB, Performance Rs 2.14/GB, ingress free, egress Rs 1.50/GB, PUT Rs 3.23 and GET Rs 0.26 per 10,000 | [Official] same page, [pricing](https://yntraacloud.ai/pricing/) |
| CDN in front of object storage | Not documented | [Official, by absence] |
| Video | CDN claims VOD, live and adaptive bitrate; token auth. HLS, signed cookies and token format not documented | [Official] [CDN](https://yntraacloud.ai/network-services/content-delivery-network-service/) |

A beta product site (`betayantra.yotta.com`) still ranks in search and
served an expired TLS certificate when fetched on 8 Dec 2026. [Unverified:
my observation]

## 5. Certifications, empanelment and public-sector customers

| Item | Finding | Tag and source |
|---|---|---|
| MeitY empanelment | Announced 13 Dec 2022, "Public, Private Cloud and Government Community Cloud"; services incl. "network, security" | [Official] [release](https://yotta.com/press-releases/yotta-gets-empanelled-with-meity-as-accredited-cloud-service-provider/) |
| Current validity, STQC audit date | Not found. Empanelment is subject to annual STQC surveillance audits | [Official] [AWS MeitY page](https://aws.amazon.com/compliance/MeitY/) (process only) |
| Whether CDN/WAAP fall under empanelment | Not found | [Unverified] |
| ISO 27001, 27017, 27018, 20000-1; PCI DSS; AICPA SOC; Uptime Tier IV Gold (NM1) | Claimed in the 2022 release; certificate dates not found | [Official] [release](https://yotta.com/press-releases/yotta-gets-empanelled-with-meity-as-accredited-cloud-service-provider/) |
| Uptime Tier IV | NM1 confirmed by Uptime Institute | [Official] [Uptime](https://uptimeinstitute.com/clients/yotta) |
| ISO 42001, GDPR, NIS2 | Listed on Suraksha home under an AI section; scope unclear | [Official] [Suraksha](https://suraksha.yotta.com/) |
| CERT-In empanelled auditor | Not found | [Unverified, by absence] |
| IndiaAI Mission empanelment | Feb 2025 headline (GPU cloud) | [Official] [media page](https://yotta.com/?p=405) |
| Government customers | NIC MeghRaj 2.0 with AWS (Feb 2026); Telangana AI supercomputer (Sep 2024) | [Official headlines] [media page](https://yotta.com/?p=405) |
| Education | MoUs with GGSIP University (Dec 2025) and DES Pune University (Nov 2024); "EdUniverse" university management system (2022). Education page names no customers and no MOOC or video use | [Official] [media page](https://yotta.com/?p=405), [education](https://yntraacloud.ai/industry-solution/education) |
| SWAYAM / NPTEL link | Not found | [Unverified, by absence] |

## 6. Pricing (public pages only, INR, GST extra)

| Item | Price | Source |
|---|---|---|
| CDN | Rs 5/GB egress; "Data transfer -Minimum 25 TB/Month"; 10M requests/month free; one domain included; a Rs 5,00,000 figure in the OTC column (table garbled) | [Official] [CDN](https://yntraacloud.ai/network-services/content-delivery-network-service/) |
| CDN minimum, worked out | 25 TB x Rs 5/GB = about Rs 1.25 lakh/month, plus Rs 5 lakh one-time if OTC | [Unverified: my arithmetic and column reading] |
| DNS | Rs 100 per domain per month | [Official] [pricing](https://yntraacloud.ai/pricing/) |
| Load balancer (L4/L7, SSL offload) | 25 Mbps: Rs 6,000 OTC + Rs 2,200/month; 100 Mbps: Rs 15,000 + Rs 5,000/month | [Official] [pricing](https://yntraacloud.ai/pricing/) |
| Object storage | See section 4 | [Official] |
| Bandwidth | Rs 530 per Mbps per month committed | [Official] [pricing](https://yntraacloud.ai/pricing/) |
| WAAP, DDoS | Not found ("Book Free Trial", "flexible pricing options") | [Official] [WAAP](https://suraksha.yotta.com/managed-web-application-and-api-protection-waap-solutions/), [DDoS](https://suraksha.yotta.com/managed-ddos-protection/) |
| Older "Managed WAF" at Rs 200 per Mbps per month | Search snippet only; page now 404 | [Unverified] |

For our scale (about 10 courses, 100 concurrent users), the CDN minimum
alone costs far more than Cloudflare Pro or CloudFront flat-rate.
[Unverified: comparison with prices in edge-providers.md section 4]

## 7. Compatibility checklist: make a later switch cheap

Build these now, whatever the current edge:

1. **Origin is edge-agnostic.** Publicly trusted certificate on the origin
   (ACM on an ALB, or ACME), so any edge can connect over verified TLS.
2. **Lockdown in layers we own.** Security group allowlist fed from a
   config list, plus a secret request header checked by the app or ALB.
   Use Cloudflare Authenticated Origin Pulls too, but do not make
   Cloudflare Tunnel the only path in; Yotta documents no tunnel. [Unverified]
3. **Client IP from a configurable header.** Read `X-Forwarded-For` (or a
   configured header) with a trusted-proxy list, not only
   `CF-Connecting-IP`.
4. **DNS portable.** Zone kept as code (OctoDNS or Terraform) with
   exportable records. No apex CNAME flattening tricks; use an ALB or
   alias-capable record. Add CAA entries for every CA either edge may use.
   Short TTLs before any cut-over.
5. **No business logic at the edge.** No Workers, Snippets or Transform
   Rules that the app depends on. Keep auth, redirects and headers in the
   app.
6. **Pluggable media signing.** One module issues video access tokens or
   signed URLs. Today: Cloudflare token or S3 presigned URL. Later: Yotta
   CDN token format (unknown) or Yotta S3-compatible presigned URL.
7. **Media in S3-compatible storage with standard APIs only.** Plain
   S3 calls (no S3-only features like Object Lambda), HLS with relative
   segment paths, so the bucket can move to Yntraa object storage. Do not
   use Cloudflare Stream or R2.
8. **Logs normalised by us.** Edge logs land in S3 ap-south-1 and are
   mapped to one internal schema, so a new edge needs only a new mapper.
   Origin/ALB logs are the CERT-In copy of last resort.
9. **WAF rules written down vendor-neutrally.** A short list (OWASP
   managed set, rate limits by path, geo or bot rules) that can be
   re-created on Radware-based WAAP. App-level rate limits on login and
   OTP routes so we do not rely on the edge alone.
10. **No hard dependency on Turnstile or edge challenges.** Wrap CAPTCHA
    behind an interface.
11. **Contracts.** Keep the edge provider listed as a processor in our
    DPDP records so a swap is a paperwork change, not a redesign.

## 8. Assessment and recommendation

| Criterion | Assessment |
|---|---|
| Maturity of edge products | Low visibility. CDN has no PoP list, no docs, high minimum. WAAP and DDoS are managed services on partner technology. [Unverified: inference from sections 1 and 6] |
| Docs and API | No public developer docs, API reference or Terraform provider found. [Unverified, by absence] |
| Support | "24x7 support" and "performance-based SLA" claimed for WAAP ([WAAP](https://suraksha.yotta.com/managed-web-application-and-api-protection-waap-solutions/)); DDoS "Guaranteed Uptime of 99.99%" ([DDoS](https://suraksha.yotta.com/managed-ddos-protection/)). [Official] |
| India residency | Likely, given Indian-only data centres, but not stated for the edge. [Unverified] |
| Compliance signal | Strong on paper: MeitY empanelment, ISO 27001 family, Indian ownership. [Official] |
| Risks | Unknown TLS and log locations; minimum commit; sales-led setup and change; on-demand DDoS needs "customer confirmation" and minutes to divert; likely BGP-based scrubbing that does not fit an EC2 origin; Radware dependency means policy features follow Radware. [Unverified] |

**Recommendation**

- **Now**: stay with the plan in [edge-providers.md](edge-providers.md)
  (Cloudflare, built switchable). Apply the checklist in section 7.
- **Yotta becomes worth a quote only if** a government partner or SWAYAM
  requires an Indian-owned or MeitY-empanelled provider for the edge, or
  if Cloudflare Regional Services (India) is unaffordable and we need
  in-India inspection with a CDN. Even then, compare with the no-CDN option
  (ALB plus regional AWS WAF in ap-south-1), which keeps TLS and WAF data
  in India with public pricing.
- **Most likely Yotta fit, if any**: Suraksha WAAP (Radware) in front of
  the AWS origin, without the Yotta CDN, since the CDN minimum is far above
  our traffic. [Unverified]

## Open questions

Ask Yotta sales, in writing:

- Where do CDN TLS termination, WAAP inspection and DDoS scrubbing happen?
  India only? Is there any failover abroad (for example to Radware global
  centres)?
- Is the CDN Yotta-operated or a partner network? List of PoPs.
- Is the Rs 5 lakh a one-time fee? Is the 25 TB/month minimum negotiable
  for small education customers?
- WAAP and DDoS pricing and minimum term. Is DDoS BGP or DNS/proxy based?
  Does it work for an origin on AWS without our own IP prefix?
- Origin lockdown: published egress IP ranges, origin mTLS with our
  client certificate, or a custom header?
- Raw logs: fields (client IP, TLS version, WAF rule), format, delivery to
  S3 ap-south-1 or Yntraa object storage, retention, storage location.
- Custom certificate upload, ACME support, HTTP/2 and HTTP/3, HSTS.
- Public authoritative DNS with DNSSEC signing? Anycast? Zone import and
  export? API?
- Object storage: presigned URLs, bucket policies, object lock, endpoint
  names, which data centre.
- Are CDN, WAAP and DDoS inside the MeitY-empanelled service scope?
  Current STQC audit date. Copies of ISO 27001 and SOC 2 reports.
- Will Yotta sign a DPDP-compliant processor agreement and support
  CERT-In 6-hour incident reporting and log production?
- Public API or Terraform provider for config-as-code?

## Sources

Yotta and Yntraa

- [Yotta home](https://yotta.com/)
- [Yotta network services](https://yotta.com/network-services/)
- [Yntraa CDN service](https://yntraacloud.ai/network-services/content-delivery-network-service/)
- [Yntraa public cloud](https://yntraacloud.ai/public-cloud/)
- [Yntraa pricing](https://yntraacloud.ai/pricing/)
- [Yntraa DNS service](https://yntraacloud.ai/public-cloud/compute-service/dns-service/)
- [Yntraa object storage](https://yntraacloud.ai/public-cloud/storage-as-a-service/object-storage/)
- [Yntraa AWS services](https://yntraacloud.ai/aws-cloud/)
- [Yntraa education](https://yntraacloud.ai/industry-solution/education)
- [Yntraa case studies](https://yntraacloud.ai/case-studies/)
- [Suraksha home](https://suraksha.yotta.com/)
- [Suraksha managed WAAP](https://suraksha.yotta.com/managed-web-application-and-api-protection-waap-solutions/)
- [Suraksha managed DDoS](https://suraksha.yotta.com/managed-ddos-protection/)
- [Suraksha Smart CSOC](https://suraksha.yotta.com/yotta-smart-csoc/)
- [Yotta MeitY empanelment release, Dec 2022](https://yotta.com/press-releases/yotta-gets-empanelled-with-meity-as-accredited-cloud-service-provider/)
- [Yotta cybersecurity launch, Oct 2022](https://yotta.com/press-releases/yotta-forays-into-cybersecurity-arena/)
- [Yotta Suraksha launch, May 2024](https://yotta.com/press-releases/yotta-announces-suraksha-a-comprehensive-cybersecurity-portfolio/)
- [Zenlayer PoP at Yotta NM1, Jul 2022](https://yotta.com/?p=11187)
- [Yotta in media (headlines)](https://yotta.com/?p=405)

Others

- [Uptime Institute: Yotta client story](https://uptimeinstitute.com/clients/yotta)
- [Radware India and Kenya service centres, 2025](https://www.radware.com/newsevents/pressreleases/2025/radware-launches-new-cloud-security-service-centers-in-india-and-kenya/)
- [AWS MeitY compliance page (empanelment process)](https://aws.amazon.com/compliance/MeitY/)
