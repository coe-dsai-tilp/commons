# Edge providers: India-only TLS, logs and origin lockdown

Research date: 7 December 2026. Web sources only.

Scope: Cloudflare, AWS (CloudFront + WAF + Shield) and Akamai. Other
providers (Azure Front Door, Google Cloud CDN, Fastly, Bunny, Indian
providers) were dropped from scope and not researched.

Context: the plan in [architecture.md](architecture.md) puts Cloudflare in
front of an origin in AWS ap-south-1, with private S3 storage.
[future-swayam.md](future-swayam.md) ("Cloudflare in front" and "Object
storage") covers the compliance background.

Tags:

- **[Official]**: vendor documentation, vendor pricing page, or law text.
- **[Commentary]**: law firm, press or third-party analysis.
- **[Unverified]**: not confirmed by a source I could read, or my inference.

## Summary

- **No law found that mandates India-only TLS termination today** for a
  private edtech platform. DPDP allows transfers abroad unless a country is
  notified, and none was notified as of September 2026. CERT-In requires
  logs "within the Indian jurisdiction", but its own FAQ allows logs to be
  stored outside India too. See section 6.
- **Cloudflare** is the only provider here with a documented, generally
  available "decrypt only in India" switch: Regional Services (India).
  It needs Enterprise plus a paid add-on. Price is not public.
- **Akamai** lists India as a geo in its Delivery Policy Manager
  ("Opt-Inside" policies). The docs found do not say in plain words that TLS
  terminates only in India. Price is not public.
- **CloudFront** has no setting to keep TLS termination in India. Price
  classes and geo restriction do not do this. But CloudFront has strong
  AWS-native origin lockdown (VPC origins, OAC, origin mTLS) and cheap
  flat-rate plans.
- **A no-CDN option keeps everything in India**: an Application Load
  Balancer with a regional AWS WAF web ACL in ap-south-1. AWS says WAF keeps
  data for regional resources in that Region.
- **Recommendation**: keep Cloudflare (Pro or Business) now, built so that
  it can be switched to Regional Services (India) or swapped out. Fallback:
  CloudFront flat-rate with VPC origins and OAC. If India-only termination
  becomes mandatory and Cloudflare Enterprise is unaffordable: ALB plus
  regional AWS WAF in ap-south-1. See section 7.

## 1. Can TLS termination and inspection stay in India?

| Provider | India-only TLS termination? | How | Plan needed | Price |
|---|---|---|---|---|
| Cloudflare | **Yes** [Official] | Regional Services, region "India": "Cloudflare will only use data centers that are physically located within India to decrypt and service HTTPS traffic" ([region support](https://developers.cloudflare.com/data-localization/region-support/)) | Enterprise; Data Localization Suite is an "Enterprise-only paid add-on" ([DLS](https://developers.cloudflare.com/data-localization/)) | Not public |
| AWS CloudFront | **No setting found** [Official, by absence] | Price classes and geo restriction do not control where TLS terminates (see below) | n/a | n/a |
| AWS ALB + regional WAF (no CDN) | **Yes, by design** [Official] | TLS terminates at the load balancer in ap-south-1; WAF "keeps all data in the same Region as the protected resource" ([WAF resources](https://docs.aws.amazon.com/waf/latest/developerguide/how-aws-waf-works-resources.html)) | Any account | ALB price not checked; WAF see section 4 |
| Akamai | **Possibly** [Official for the feature; Unverified for TLS] | Delivery Policy Manager "Opt-Inside" geo policies; India is a listed geo ([Data Boundary brief, Aug 2024](https://www.akamai.com/site/en/documents/brief/2025/akamai-data-boundary-product-brief-2024-08.pdf)) | Contract; services listed: Ion, DSA, APIx, AMD, DD, OD | Not public |

### Cloudflare details

- Regional Services accepts traffic at any Cloudflare data centre. Outside
  the region it does network-layer DDoS protection and forwards the
  encrypted request without "TLS unwrapping". Caching, WAF, Bot Management,
  Workers and Load Balancing run only in-region
  ([Regional Services](https://developers.cloudflare.com/data-localization/regional-services/)).
  [Official]
- It is "a compliance solution, not a performance optimization". For
  single-country regions other than the US, there is "no automatic failover
  if in-country capacity is unavailable"
  ([Regional Services](https://developers.cloudflare.com/data-localization/regional-services/)).
  [Official]
- Compatible with Regional Services: caching/CDN, WAF, Advanced DDoS, Bot
  Management, Logpush, Workers, and "Stream Delivery". Cloudflare Stream
  (developer platform) is **not** compatible. R2 only via a custom domain
  ([compatibility](https://developers.cloudflare.com/data-localization/compatibility/)).
  [Official]
- Geo Key Manager v2 supports India, so the private key can also be kept in
  India ([region support](https://developers.cloudflare.com/data-localization/region-support/)).
  [Official]

### AWS CloudFront details

- Price classes are about cost. India is in Price Class 200 and All. AWS
  says: "From time to time, your content may be served from an edge location
  that is not included in your price class"
  ([pay-as-you-go pricing](https://aws.amazon.com/cloudfront/pricing/pay-as-you-go/)).
  [Official] So a price class cannot guarantee termination location.
- Geo restriction acts on the **viewer's** country, not the edge location.
  AWS's own example routes a user to an edge in another country, which then
  returns 403
  ([geo restriction](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/georestrictions.html)).
  [Official]
- India has 7 regular PoP cities and 46 embedded PoP cities (inside ISP
  networks) ([features](https://aws.amazon.com/cloudfront/features/)).
  [Official] Indian learners are likely served in India, but this is not a
  guarantee. [Unverified]
- WAF web ACLs for CloudFront must be created in us-east-1
  ([WAF resources](https://docs.aws.amazon.com/waf/latest/developerguide/how-aws-waf-works-resources.html)).
  [Official] This is a configuration location; rules run at the edge.
  Where WAF stores its own data for CloudFront web ACLs was not found.
- I found no AWS page that offers a regional-only mode for CloudFront.
  [Unverified: absence of evidence]

### Akamai details

- Data Boundary brief (published August 2024): Delivery Policy Manager
  "offers delivery policies that allow customers to control how the traffic
  is served from a given geographic boundary (geo)". Geos: EU,
  EU-Great Britain-Switzerland, United States, India. India covers Ion, DSA,
  APIx (v1.0, 30 Aug 2024) and AMD, DD, OD (v1.2, 30 Sep 2024)
  ([brief](https://www.akamai.com/site/en/documents/brief/2025/akamai-data-boundary-product-brief-2024-08.pdf)).
  [Official]
- DataStream 2 log fields show what "Opt-Inside" means: status 1 is a
  request "served from a GeoX server with active Opt-Inside GeoX policy";
  status 2 is "served from a GeoY server with active Opt-Inside GeoX policy.
  It can indicate a traffic error"
  ([data set parameters](https://techdocs.akamai.com/datastream2/docs/data-set-parameters)).
  [Official] So delivery is meant to stay inside the geo, but out-of-geo
  serving can still occur and is logged. Whether TLS termination and WAF
  inspection are also kept inside India is not stated. [Unverified]
- An older Akamai data-flow document (2022) says Akamai "does not control
  which server delivers a given web property or when and where a TLS
  termination ... occurs"
  ([data flows](https://www.akamai.com/site/en/documents/corporate/akamai-services-data-flows-data-transfer-risks.pdf)).
  [Official, but predates Delivery Policy Manager]

## 2. Where do the provider's own logs and analytics live?

| Provider | Provider-side logs and analytics | Push to S3 in ap-south-1? |
|---|---|---|
| Cloudflare | Without Customer Metadata Boundary, "logs may be stored in Cloudflare's core data centers globally" ([CMB](https://developers.cloudflare.com/data-localization/metadata-boundary/)). CMB supports only `eu` and `us`; India is not available ([region support](https://developers.cloudflare.com/data-localization/region-support/)). [Official] | **Yes.** Logpush to S3 asks for the bucket region; only China regions are excluded; GovCloud uses a different endpoint ([Logpush S3](https://developers.cloudflare.com/logs/logpush/logpush-job/enable-destinations/aws-s3/)). Logpush is on all plans since 30 Sep 2026 ([changelog](https://developers.cloudflare.com/changelog/post/2026-09-30-logpush-usage-based-pricing/)). Dataset availability "depends on the Cloudflare products on your account" ([Logpush](https://developers.cloudflare.com/logs/logpush/)). [Official] Which fields each plan gets ([datasets](https://developers.cloudflare.com/logs/logpush/logpush-job/datasets/)) was not checked. [Unverified] |
| AWS CloudFront | Standard logging (v2) is configured through the CloudWatch API in us-east-1 "even if you want to enable cross Region delivery" ([standard logging v2](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/standard-logging.html)). [Official] Whether log records transit us-east-1 before delivery is not stated. [Unverified] | **Yes, to S3.** S3 buckets in any Region including opt-in Regions; Firehose destination must be in us-east-1 ([standard logging v2](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/standard-logging.html)). [Official] |
| AWS WAF (CloudFront scope) | CloudWatch log group must be in the same Region as the web ACL, which for CloudFront is us-east-1 ([WAF to CloudWatch](https://docs.aws.amazon.com/waf/latest/developerguide/logging-cw-logs.html), [WAF resources](https://docs.aws.amazon.com/waf/latest/developerguide/how-aws-waf-works-resources.html)). [Official] | **Yes, to S3** (bucket name must start `aws-waf-logs-`) ([WAF to S3](https://docs.aws.amazon.com/waf/latest/developerguide/logging-s3.html)). Cross-Region S3 delivery is described by AWS re:Post ([knowledge center](https://repost.aws/knowledge-center/waf-send-logs-centralized-account)). [Official] |
| AWS WAF (regional, on ALB) | "AWS WAF keeps all data in the same Region as the protected resource" ([WAF resources](https://docs.aws.amazon.com/waf/latest/developerguide/how-aws-waf-works-resources.html)). [Official] | Yes, same Region. [Official] |
| Akamai | Log data localization exists only for EU (EU logs stay in EU); non-EU logs: "Region of Akamai Connected Cloud server deployment". Security event data localization: EU only, on request ([Data Boundary brief](https://www.akamai.com/site/en/documents/brief/2025/akamai-data-boundary-product-brief-2024-08.pdf)). The 2022 data-flow doc says logs of suspicious requests "are transferred to the USA" ([data flows](https://www.akamai.com/site/en/documents/corporate/akamai-services-data-flows-data-transfer-risks.pdf)). Support staff in other regions "may ... access log data ... remotely" (brief). [Official] | **Yes.** DataStream 2 to S3 takes "the AWS region code where the bucket resides"; ap-south-1 is the example given ([DataStream S3](https://techdocs.akamai.com/datastream2/docs/stream-amazon-s3)). [Official] |

So: every provider can deliver a copy of edge logs to S3 in ap-south-1.
None of the CDNs (Cloudflare, CloudFront, Akamai) documents keeping its
**own** analytics copy in India.

## 3. Origin lockdown

| Provider | Mechanisms | Notes |
|---|---|---|
| Cloudflare | (a) Authenticated Origin Pulls (mTLS), all plans. Three levels: global (certificate "shared across all Cloudflare accounts"), zone-level and per-hostname (your own certificate, "exclusive to your account") ([AOP](https://developers.cloudflare.com/ssl/origin-configuration/authenticated-origin-pull/)). (b) Allowlist Cloudflare IP ranges; they are "shared by all proxied hostnames" ([IP addresses](https://developers.cloudflare.com/fundamentals/concepts/cloudflare-ip-addresses/)). (c) Cloudflare Tunnel: "outbound-only connections", no publicly routable IP, firewall can "block all inbound traffic" ([Tunnel](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/)). [Official] | Use zone-level or per-hostname AOP, not global, since IP allowlists and the global cert do not prove the traffic is for our account. With Regional Services, Dedicated CDN Egress IPs are recommended for "guaranteed egress geolocation or origin allowlisting" ([Regional Services](https://developers.cloudflare.com/data-localization/regional-services/)). [Official] Tunnel pricing not found. |
| AWS CloudFront | (a) **VPC origins**: ALB, NLB or EC2 in private subnets; ap-south-1 supported; security group can allow only `CloudFront-VPCOrigins-Service-SG`, which "restricts the traffic only to your CloudFront distributions" ([VPC origins](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-vpc-origins.html)). (b) Managed prefix list `com.amazonaws.global.cloudfront.origin-facing` in security groups ([edge IPs](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/LocationsOfEdgeServers.html)). (c) **Origin mTLS** (announced 2026), no extra charge; client cert must be in ACM us-east-1 ([what's new](https://aws.amazon.com/about-aws/whats-new/2026/01/amazon-cloudfront-mutual-tls-for-origins), [docs](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/origin-mtls-authentication.html)). (d) Custom header shared secret ([private content](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/PrivateContent.html)). [Official] | VPC origins is the strongest fit for an EC2 origin: no public IP at all. VPC origins do not support Lambda@Edge origin triggers or gRPC. [Official] |
| AWS ALB (no CDN) | Origin is the ALB itself; EC2 behind it in private subnets. [Unverified: standard AWS pattern, not researched here] | Nothing to lock to an edge. |
| Akamai | (a) Site Shield: "cloaks websites from the public Internet"; you allow the map's listed addresses through your firewall and acknowledge changes ([Site Shield](https://techdocs.akamai.com/site-shield/docs/welcome/llms.txt), [firewall](https://techdocs.akamai.com/site-shield/docs/allow-site-shield-ip-addresses-through-your-firewall)). (b) mTLS Origin Keystore: client certificates "for mTLS authentication between the Akamai edge server and the origin" ([keystore](https://techdocs.akamai.com/mtls-origin-keystore/docs/llms.txt)). [Official] | Whether Site Shield is a separate contract item was not found. |

## 4. Rough pricing at small scale (public pages only)

| Item | Price | Source |
|---|---|---|
| Cloudflare Free / Pro / Business | $0 / $20 / $200 per month billed annually; $0 / $25 / $250 billed monthly. WAF with Free Managed Ruleset and unmetered DDoS on all plans. | [plans](https://www.cloudflare.com/plans/network-cdn/) [Official] |
| Cloudflare Enterprise and Data Localization Suite (Regional Services) | Not public ("Custom") | [plans](https://www.cloudflare.com/plans/network-cdn/), [DLS](https://developers.cloudflare.com/data-localization/) [Official] |
| Cloudflare Logpush | Per account per month: 25 GB external export included, then $0.10/GB | [Logpush pricing](https://developers.cloudflare.com/logs/logpush/pricing/) [Official] |
| Cloudflare Stream | From $5/month; Pro and Business include 100 minutes stored and 10,000 minutes delivered | [plans](https://www.cloudflare.com/plans/network-cdn/) [Official] |
| CloudFront flat-rate | Free $0 (1M requests, 100 GB); Pro $15 (10M requests, 50 TB, 25 WAF rules); Business $200 (125M requests, 50 TB, 50 WAF rules); Premium $1,000. Per distribution. WAF and DDoS included; "No overage charges"; logging (CloudWatch Logs ingestion) from Pro up. | [pricing](https://aws.amazon.com/cloudfront/pricing/) [Official] |
| CloudFront pay-as-you-go, India | First 1 TB/month free, then $0.109/GB (next 9 TB); HTTPS $0.0120 per 10,000 after 10M free | [pay-as-you-go](https://aws.amazon.com/cloudfront/pricing/pay-as-you-go/) [Official] |
| AWS WAF (to 31 Jan 2027) | $5 per web ACL/month, $1 per rule/month, $0.60 per million requests | [WAF pricing](https://aws.amazon.com/waf/pricing/) [Official] |
| AWS WAF (from 1 Feb 2027) | $0.01/hour per protected resource (about $7.30/month), $0.60 per million requests | [WAF pricing](https://aws.amazon.com/waf/pricing/) [Official] |
| AWS Shield Standard / Advanced | Standard: no extra cost. Advanced: $3,000/month, 1-year commitment | [Shield pricing](https://aws.amazon.com/shield/pricing/) [Official] |
| CloudFront VPC origins, origin mTLS | Origin mTLS: no extra charge ([what's new](https://aws.amazon.com/about-aws/whats-new/2026/01/amazon-cloudfront-mutual-tls-for-origins)). VPC origins: not found. | [Official] |
| ALB in ap-south-1 | Not checked in this research | — |
| Akamai (CDN, App & API Protector, Site Shield, Delivery Policy Manager) | Not public. Third-party listings say custom pricing; an AWS Marketplace hybrid listing exists but is a different deployment | [TrustRadius](https://www.trustradius.com/products/akamai-app-and-api-protector/pricing) [Commentary] |

For roughly 10 courses and 100 concurrent users, the public-price options
are Cloudflare Pro ($20-25) or Business ($200-250), or CloudFront flat-rate
Pro ($15) or Business ($200). Whether 10M requests per month is enough for
HLS video at our usage is not estimated here. [Unverified]

## 5. Private storage and video delivery

| Provider | Private S3 pattern | Viewer access control |
|---|---|---|
| Cloudflare | Transform Rule with `sign_sigv4_hmac_sha256()` signs GET/HEAD requests to a private S3 bucket; needs Pro, Business or Enterprise. Caveats: secrets sit in the rule expression; no uploads or presigned URLs; temporary credentials need manual rotation; "Any visitor who matches the rule can trigger a signed origin read" ([sign private storage](https://developers.cloudflare.com/rules/transform/examples/sign-private-storage-requests/)). [Official] Older alternative: bucket policy allowing only Cloudflare IPs (bucket then effectively public to all Cloudflare customers). [Unverified] | Token authentication with `is_timed_hmac_valid_v0()`, Pro and up ([token auth](https://developers.cloudflare.com/waf/custom-rules/use-cases/configure-token-authentication/)). [Official] |
| Cloudflare R2 | Not suitable for personal data in India: jurisdictions are `eu`, `fedramp`, `us`; location hints are "best effort and not a guarantee"; India not listed ([R2 data location](https://developers.cloudflare.com/r2/reference/data-location/)). [Official] | — |
| AWS CloudFront | Origin access control (OAC): bucket policy allows `cloudfront.amazonaws.com` only for our distribution (`AWS:SourceArn`); supports SSE-KMS and all Regions ([OAC](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-s3.html)). [Official] | Signed URLs or signed cookies with trusted key groups ([private content](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/PrivateContent.html)). [Official] |
| AWS ALB (no CDN) | No edge cache. App issues S3 presigned URLs; files download straight from S3 in ap-south-1. [Unverified: standard pattern, not researched here] | Presigned URL expiry. |
| Akamai | Cloud Access Manager stores AWS keys encrypted and signs origin requests to private buckets; availability "depends on your Akamai contract" (search summary of [CAM docs](https://techdocs.akamai.com/cloud-access-mgr/docs/welcome-cloud-access-mgr), [AMD CAM](https://techdocs.akamai.com/adaptive-media-delivery/docs/add-cloud-access-manager)). [Official, read via search summary] | Token auth exists in Akamai media products. [Unverified: not researched] |

Video: for HLS/DASH from S3, each provider can cache segments at the edge
with token or signed-cookie access. Cloudflare Stream is a separate hosted
product and is **not** compatible with Regional Services
([compatibility](https://developers.cloudflare.com/data-localization/compatibility/)).
[Official] Keep video in S3 so the delivery layer stays swappable.

## 6. Does any law mandate India-only TLS termination today?

**Short answer: no requirement found.** Details:

| Instrument | What it says | Effect on TLS termination |
|---|---|---|
| DPDP Act 2023, s.16(1) | "The Central Government may, by notification, restrict the transfer of personal data ... to such country or territory outside India as may be so notified" ([s.16](https://dpdpa.com/dpdpa2023/chapter-4/section16.html)). [Official] | Blacklist model. "As of September 2026 ... no such restricted-country list has been notified" ([Legal500/Mondaq, 17 Sep 2026](https://www.legal500.com/intelligence/india/privacy/cross-border-data-transfers-under-indias-dpdp-act-rules-restrictions-and-compliance-roadmap-for-2027)). [Commentary] |
| DPDP Act s.16(2) | Other laws with "a higher degree of protection for or restriction on transfer" still apply ([s.16](https://dpdpa.com/dpdpa2023/chapter-4/section16.html)). [Official] | Sector rules (e.g. RBI) do not bind an edtech platform as such. [Unverified] |
| DPDP Rules 2025, Rule 15 | Personal data "may be transferred outside the territory of India", subject to government orders ([Rule 15](https://dpdpa.com/dpdparules/rule15.html)). [Official] | Allowed. |
| DPDP Rules 2025, Rule 13(4) | A **Significant Data Fiduciary** must ensure that personal data specified by government, on a committee's advice, and "the traffic data pertaining to its flow is not transferred outside the territory of India" ([Rule 13](https://dpdpa.com/dpdparules/rule13.html)). [Official] | Would bite only if we were designated an SDF **and** our data category were specified. No categories notified "As of September 2026" ([Legal500/Mondaq](https://www.legal500.com/intelligence/india/privacy/cross-border-data-transfers-under-indias-dpdp-act-rules-restrictions-and-compliance-roadmap-for-2027)). [Commentary] Rule 13 applies from about May 2027 ([DSCI brief](https://www.dsci.in/files/content/knowledge-centre/2025/Insight-Brief-on-DPDP-Rules.pdf)). [Commentary] |
| CERT-In Directions, 28 Apr 2022, (iv) | Entities must "enable logs of all their ICT systems and maintain them securely for a rolling period of 180 days and the same shall be maintained within the Indian jurisdiction" ([Directions](https://www.cert-in.org.in/PDF/CERT-In_Directions_70B_28.04.2022.pdf)). [Official] | About **logs**, not where TLS terminates. |
| CERT-In FAQs, May 2022, Q35 | "Is it required to store copy of logs in India only?" Ans.: "The logs may be stored outside India also as long as the obligation to produce logs to CERT-In is adhered to by the entities in a reasonable time." Q36: financial-transaction logs must be kept "in Indian jurisdiction" ([FAQs](https://www.cert-in.org.in/PDF/FAQs_on_CyberSecurityDirections_May2022.pdf)). [Official] | Keep a copy of edge logs in India (Logpush / CloudFront / DataStream to ap-south-1). Commentators call the FAQ and Directions inconsistent ([Khaitan](https://khaitanco.com/thought-leaderships/Decoding-the-new-CERT-In-Directions:-Government-releases-the-much-awaited-FAQs)). [Commentary] |
| CERT-In Directions (i) | Sync to NIC or NPL NTP, or servers traceable to them ([Directions](https://www.cert-in.org.in/PDF/CERT-In_Directions_70B_28.04.2022.pdf)). [Official] | Origin concern, not edge. |
| MeitY cloud procurement guidelines | Government cloud procurement requires data and processing in India; does not govern private procurement ([Mondaq, 2022](https://www.mondaq.com/india/government-contracts-procurement-ppp/1233354/cloud-governance-101-public-procurement-of-cloud-services)). [Commentary] | Relevant only if a government body (for example, for SWAYAM) procures or hosts with us. Whether a CDN counts is unclear. [Unverified] |

Precise reading: today, India-only termination is a **choice**, not a
duty. The live duties are a 180-day log copy reachable in India (CERT-In),
one-year log retention (DPDP Rule 6, from May 2027; see future-swayam.md),
and processor contracts with the edge provider.

## 7. Recommendation

**Primary: Cloudflare Pro now (Business if we need its WAF features or
SLA), built to be switchable.**

1. TLS at Cloudflare's nearest data centre. Sign Cloudflare's DPA.
2. Origin lock: zone-level or per-hostname Authenticated Origin Pulls
   (our own client certificate) plus a security group limited to Cloudflare
   ranges. Consider Cloudflare Tunnel instead, so EC2 needs no inbound port.
3. Publicly trusted certificate at the origin, so a swap to another edge is
   a DNS change.
4. Logpush HTTP requests and firewall events to S3 in ap-south-1 (25 GB
   free, then $0.10/GB). Retain at least 365 days.
5. Private S3: course media through the SigV4 Transform Rule (Pro+) with
   token authentication; personal uploads and downloads with S3 presigned
   URLs straight to ap-south-1, not through the edge cache.
6. Do not use Cloudflare Stream or R2 for anything personal, since neither
   fits an India-only path.

Why: it is the only option researched with a documented, GA switch to
India-only decryption (Regional Services India plus Geo Key Manager v2). If
a regulator, SWAYAM or a government partner later asks for it, the change
is a plan upgrade and configuration, not a re-architecture. Risk: the
Enterprise price is unknown.

**Fallback A: CloudFront flat-rate (Pro $15 or Business $200).**
Use if Cloudflare costs too much or a single vendor is preferred. VPC
origins (EC2 with no public IP), OAC for S3, signed cookies for video, WAF
and DDoS included, logs and WAF logs to S3 in ap-south-1. Trade-off: no
India-only termination switch at all, and WAF configuration lives in
us-east-1.

**Fallback B, only if India-only termination becomes mandatory and
Cloudflare Enterprise is unaffordable: no CDN.**
ALB plus a regional AWS WAF web ACL in ap-south-1 (Shield Standard
included). All TLS, inspection and WAF data stay in the Region. Video and
files by S3 presigned URLs from ap-south-1. Trade-offs: no edge cache, weaker
volumetric DDoS absorption than a CDN, higher S3 egress. Akamai with an
India Opt-Inside policy is the other option, by quote only.

## Open questions

- Cloudflare Enterprise plus Data Localization Suite price for a small
  zone. Ask sales.
- Which Logpush `http_requests` fields are available on Pro versus
  Business? Is client IP always included?
- Does Cloudflare Tunnel work with Regional Services (India), and from
  which data centres does it connect?
- Do CloudFront standard logs or WAF logs transit or get stored in
  us-east-1 before delivery to an ap-south-1 bucket?
- Where does AWS WAF keep its own data for CloudFront-scoped web ACLs?
- CloudFront flat-rate: what happens when a plan's request allowance is
  exceeded, given "no overage charges"? Is 10M requests enough for HLS at
  our scale?
- Akamai: does an India Opt-Inside policy also keep TLS termination and
  App & API Protector inspection in India? Price and minimum contract.
- Would SWAYAM, a government partner, or MeitY procurement rules treat a
  CDN as a "cloud service" that must be in India?
- Will we be designated a Significant Data Fiduciary, and will any
  education data be specified under Rule 13(4)? Lawyer.

## Sources

Cloudflare

- [Regional Services](https://developers.cloudflare.com/data-localization/regional-services/)
- [Region support](https://developers.cloudflare.com/data-localization/region-support/)
- [Data Localization Suite](https://developers.cloudflare.com/data-localization/)
- [DLS compatibility](https://developers.cloudflare.com/data-localization/compatibility/)
- [Customer Metadata Boundary](https://developers.cloudflare.com/data-localization/metadata-boundary/)
- [Logpush](https://developers.cloudflare.com/logs/logpush/)
- [Logpush to S3](https://developers.cloudflare.com/logs/logpush/logpush-job/enable-destinations/aws-s3/)
- [Logpush pricing](https://developers.cloudflare.com/logs/logpush/pricing/)
- [Logpush usage-based pricing changelog, 30 Sep 2026](https://developers.cloudflare.com/changelog/post/2026-09-30-logpush-usage-based-pricing/)
- [Network and CDN plans](https://www.cloudflare.com/plans/network-cdn/)
- [Authenticated Origin Pulls](https://developers.cloudflare.com/ssl/origin-configuration/authenticated-origin-pull/)
- [Cloudflare IP addresses](https://developers.cloudflare.com/fundamentals/concepts/cloudflare-ip-addresses/)
- [Cloudflare Tunnel](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/)
- [Sign private storage requests](https://developers.cloudflare.com/rules/transform/examples/sign-private-storage-requests/)
- [Token authentication](https://developers.cloudflare.com/waf/custom-rules/use-cases/configure-token-authentication/)
- [R2 data location](https://developers.cloudflare.com/r2/reference/data-location/)

AWS

- [CloudFront flat-rate pricing](https://aws.amazon.com/cloudfront/pricing/)
- [CloudFront pay-as-you-go pricing and price classes](https://aws.amazon.com/cloudfront/pricing/pay-as-you-go/)
- [CloudFront features and edge locations](https://aws.amazon.com/cloudfront/features/)
- [Geographic restrictions](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/georestrictions.html)
- [VPC origins](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-vpc-origins.html)
- [Edge server IPs and managed prefix list](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/LocationsOfEdgeServers.html)
- [Origin mTLS docs](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/origin-mtls-authentication.html)
- [Origin mTLS announcement](https://aws.amazon.com/about-aws/whats-new/2026/01/amazon-cloudfront-mutual-tls-for-origins)
- [Restrict access to S3 origin (OAC)](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-s3.html)
- [Signed URLs and cookies](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/PrivateContent.html)
- [CloudFront standard logging v2](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/standard-logging.html)
- [WAF protected resources](https://docs.aws.amazon.com/waf/latest/developerguide/how-aws-waf-works-resources.html)
- [WAF logs to S3](https://docs.aws.amazon.com/waf/latest/developerguide/logging-s3.html)
- [WAF logs to CloudWatch Logs](https://docs.aws.amazon.com/waf/latest/developerguide/logging-cw-logs.html)
- [WAF logs to a central account or Region (re:Post)](https://repost.aws/knowledge-center/waf-send-logs-centralized-account)
- [WAF pricing](https://aws.amazon.com/waf/pricing/)
- [Shield pricing](https://aws.amazon.com/shield/pricing/)

Akamai

- [Akamai Data Boundary product brief, Aug 2024](https://www.akamai.com/site/en/documents/brief/2025/akamai-data-boundary-product-brief-2024-08.pdf)
- [Akamai services data flows, 2022](https://www.akamai.com/site/en/documents/corporate/akamai-services-data-flows-data-transfer-risks.pdf)
- [DataStream 2 data set parameters](https://techdocs.akamai.com/datastream2/docs/data-set-parameters)
- [DataStream 2 to Amazon S3](https://techdocs.akamai.com/datastream2/docs/stream-amazon-s3)
- [Site Shield welcome](https://techdocs.akamai.com/site-shield/docs/welcome/llms.txt)
- [Site Shield firewall allowlist](https://techdocs.akamai.com/site-shield/docs/allow-site-shield-ip-addresses-through-your-firewall)
- [mTLS Origin Keystore](https://techdocs.akamai.com/mtls-origin-keystore/docs/llms.txt)
- [Cloud Access Manager](https://techdocs.akamai.com/cloud-access-mgr/docs/welcome-cloud-access-mgr)
- [Cloud Access Manager in AMD](https://techdocs.akamai.com/adaptive-media-delivery/docs/add-cloud-access-manager)
- [TrustRadius: App & API Protector pricing](https://www.trustradius.com/products/akamai-app-and-api-protector/pricing)

Law and commentary

- [DPDP Act s.16](https://dpdpa.com/dpdpa2023/chapter-4/section16.html)
- [DPDP Rules, Rule 13](https://dpdpa.com/dpdparules/rule13.html)
- [DPDP Rules, Rule 15](https://dpdpa.com/dpdparules/rule15.html)
- [CERT-In Directions, 28 Apr 2022](https://www.cert-in.org.in/PDF/CERT-In_Directions_70B_28.04.2022.pdf)
- [CERT-In FAQs, May 2022](https://www.cert-in.org.in/PDF/FAQs_on_CyberSecurityDirections_May2022.pdf)
- [Khaitan & Co on CERT-In FAQs](https://khaitanco.com/thought-leaderships/Decoding-the-new-CERT-In-Directions:-Government-releases-the-much-awaited-FAQs)
- [Legal500/Mondaq on DPDP cross-border transfers, 17 Sep 2026](https://www.legal500.com/intelligence/india/privacy/cross-border-data-transfers-under-indias-dpdp-act-rules-restrictions-and-compliance-roadmap-for-2027)
- [DSCI insight brief on DPDP Rules](https://www.dsci.in/files/content/knowledge-centre/2025/Insight-Brief-on-DPDP-Rules.pdf)
- [Mondaq on public procurement of cloud services, 2022](https://www.mondaq.com/india/government-contracts-procurement-ppp/1233354/cloud-governance-101-public-procurement-of-cloud-services)
