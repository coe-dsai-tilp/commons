# Frappe Framework and Frappe Learning: due-diligence review

As of 2026-12-04. Desk research only: public advisories, docs, source code
read on GitHub and forum posts. Nothing was installed, probed or load tested.
Items marked † come from background knowledge and were not checked.
Judgements are labelled as such; everything else has a source.

Scope: Frappe Framework (`frappe/frappe`) running Frappe Learning
(`frappe/lms`) as a MOOC-style LMS of about 10 courses and a peak of about
100 concurrent users, on the setup in [architecture.md](architecture.md)
(Cloudflare, one EC2 instance with reverse proxy, app and database, separate
object storage).

## Verdict

- **Usable for a pilot of this size, but only with disciplined patching.**
  The load is small: one 4 vCPU / 16 GB instance should carry it if video is
  kept off the app server (estimate, to be confirmed by a load test).
- **Security record is the main risk.** 98 published advisories for the
  framework and 59 for the LMS, 65 and 48 of them in 2026 alone. Most are
  missing or broken authorisation checks; the rest are SQL injection, XSS,
  path traversal and template-sandbox escapes, including several critical
  ones in SCORM handling and template rendering. The vendor fixes quickly but
  often publishes advisories months after the fix, so you must track
  releases, not advisories.
- **Do not serve video from the app.** Uploaded lesson videos are private
  files, marked uncacheable, capped at 25 MB by default, and Cloudflare's
  non-Enterprise terms restrict serving video through its CDN. Use an
  external video host that the LMS tracks progress for (YouTube, Vimeo or
  Bunny Stream).
- **Use nginx, not Caddy, as the reverse proxy** unless Caddy can be made to
  honour `X-Accel-Redirect` (judgement; see section 2).
- **Single vendor, small LMS team.** Two people wrote 58% of LMS commits in the
  last year. Licence: framework MIT, LMS AGPL-3.0.

## 1. Security

### 1.1 Advisory record

Counts from the GitHub Security Advisories API on 2026-12-04 (published
advisories only).

| Repo | Total | 2023 | 2024 | 2025 | 2026 | Critical | High | With CVE |
|---|---|---|---|---|---|---|---|---|
| frappe/frappe | 98 | 10 | 6 | 17 | 65 | 6 | 31 | 70 |
| frappe/lms | 59 | 1 | 0 | 10 | 48 | 3 | 7 | 26 |

Related components: `frappe/payments` (an LMS dependency), `frappe-ui`,
`bench` and `helm` have no published advisories. `frappe_docker` has one
(GHSA-94mh-qq29-qwrf, high, 2026-11-20: the image's nginx `/files/` rule was
case-sensitive, letting uploaded SVG or HTML skip forced download, which
allowed stored XSS).

Sources: <https://github.com/frappe/frappe/security/advisories>,
<https://github.com/frappe/lms/security/advisories>,
<https://github.com/frappe/frappe_docker/security/advisories>.

### 1.2 Critical and high advisories

Framework: all critical, and high from 2025 onward. The full lists are in
the appendices. A CVSS score is shown where GitHub records one.

| GHSA | CVE | Severity | Published | Affected → fixed | Summary |
|---|---|---|---|---|---|
| [GHSA-vwqr-4mjv-ffrm](https://github.com/frappe/frappe/security/advisories/GHSA-vwqr-4mjv-ffrm) | none | high 8.5 | 2026-11-19 | >=16.0.0,<16.60.1 → 16.60.1; <15.127.1 → 15.127.1 | Unauthorised sending of email in email communication due to missing validation |
| [GHSA-vp4r-5v6w-r962](https://github.com/frappe/frappe/security/advisories/GHSA-vp4r-5v6w-r962) | none | high | 2026-11-12 | <16.33.0 → 16.33.0; <15.120.0 → 15.120.0 | Blind SQL Injection via X-Frappe-Request-Id header |
| [GHSA-qrxv-3vjh-gpx7](https://github.com/frappe/frappe/security/advisories/GHSA-qrxv-3vjh-gpx7) | none | high | 2026-11-12 | <16.36.0 → 16.36.0; <15.121.2 → 15.121.2 | Sandbox bypass via imported functions leaking into Jinja globals through module-path hooks |
| [GHSA-h3mh-9vmc-cpfg](https://github.com/frappe/frappe/security/advisories/GHSA-h3mh-9vmc-cpfg) | none | high | 2026-11-12 | <16.35.0 → 16.35.0; <15.121.1 → 15.121.1 | OAuth2 password grant bypasses two-factor authentication |
| [GHSA-37jh-f235-72qp](https://github.com/frappe/frappe/security/advisories/GHSA-37jh-f235-72qp) | none | high | 2026-11-07 | <15.122.0 → 15.122.0; <16.50.0 → 16.50.0 | Unauthorized document submission and modification due to missing validation in Document.update() |
| [GHSA-r8px-9662-x39c](https://github.com/frappe/frappe/security/advisories/GHSA-r8px-9662-x39c) | none | high 7.7 | 2026-11-06 | <16.33.1 → 16.33.1; <15.120.1 → 15.120.1 | Authenticated Arbitrary File Read via File Attachment Handling |
| [GHSA-r8gf-89pc-pmv3](https://github.com/frappe/frappe/security/advisories/GHSA-r8gf-89pc-pmv3) | none | high | 2026-11-06 | <16.30.0 → 16.30.0 | IDOR via an SMS Settings' API |
| [GHSA-6pmg-vc6m-6wrr](https://github.com/frappe/frappe/security/advisories/GHSA-6pmg-vc6m-6wrr) | CVE-2026-119144 | critical | 2026-10-15 | <16.21.0 → 16.21.0; <15.111.0 → 15.111.0 | Possibility of Server Side Template Injection |
| [GHSA-9pp9-wgp9-3p3j](https://github.com/frappe/frappe/security/advisories/GHSA-9pp9-wgp9-3p3j) | none | critical 9.9 | 2026-10-15 | <16.34.0 → 16.34.0; <15.121.0 → 15.121.0 | Remote code execution via path traversal |
| [GHSA-wrh5-p77r-jpvq](https://github.com/frappe/frappe/security/advisories/GHSA-wrh5-p77r-jpvq) | none | high | 2026-09-28 | <16.33.0 → 16.33.0; <15.120.0 → 15.120.0 | Unauthorized users can send sms via the API |
| [GHSA-8v98-cfpm-9p67](https://github.com/frappe/frappe/security/advisories/GHSA-8v98-cfpm-9p67) | CVE-2026-109601 | critical | 2026-09-16 | <16.30.0 → 16.30.0; <15.117.0 → 15.117.0 | Arbitrary file read via an attribute in outgoing email HTML |
| [GHSA-p25m-7rvg-6fvr](https://github.com/frappe/frappe/security/advisories/GHSA-p25m-7rvg-6fvr) | CVE-2026-66003 | high | 2026-08-18 | <15.115.0 → 15.115.0 | Access control bypass via REST API |
| [GHSA-2ph8-x773-8p2x](https://github.com/frappe/frappe/security/advisories/GHSA-2ph8-x773-8p2x) | CVE-2026-66001 | high | 2026-08-10 | <16.26.0 → 16.26.0; <15.114.0 → 15.114.0 | Improper Authorization in OAuth2 Consent Endpoint |
| [GHSA-3w78-3cj3-p949](https://github.com/frappe/frappe/security/advisories/GHSA-3w78-3cj3-p949) | CVE-2026-47194 | high | 2026-07-14 | <16.18.3 → 16.18.3; <15.108.0 → 15.108.0 | Host header poisoning can redirect magic login links to an attacker-controlled domain |
| [GHSA-58w2-4cjg-hvp6](https://github.com/frappe/frappe/security/advisories/GHSA-58w2-4cjg-hvp6) | CVE-2026-55852 | high | 2026-07-04 | <16.23.0 → 16.23.0; <15.112.0 → 15.112.0 | TarSlip RCE in Package Import |
| [GHSA-w4p4-fp9m-47gj](https://github.com/frappe/frappe/security/advisories/GHSA-w4p4-fp9m-47gj) | CVE-2026-42219 | high | 2026-06-26 | <16.19.0 → 16.19.0; <15.109.0 → 15.109.0 | Path Traversal via 'download_backups' |
| [GHSA-234v-jfr8-v2f8](https://github.com/frappe/frappe/security/advisories/GHSA-234v-jfr8-v2f8) | CVE-2026-41482 | high | 2026-06-25 | <16.18.3 → 16.18.3 | Possible Path Traversal and Local File Inclusion via Chrome PDF Generator |
| [GHSA-gvg7-4p32-j648](https://github.com/frappe/frappe/security/advisories/GHSA-gvg7-4p32-j648) | CVE-2026-47182 | high | 2026-05-27 | <16.17.4 → 16.17.4; <15.121.2 → 15.121.2 | Broken Access Control on Private Files |
| [GHSA-67rf-pxgh-vfqv](https://github.com/frappe/frappe/security/advisories/GHSA-67rf-pxgh-vfqv) | CVE-2026-39352 | critical | 2026-05-11 | <16.15.0 → 16.15.0; <15.105.0 → 15.105.0 | Arbitrary File Read via Path Traversal |
| [GHSA-583g-fg76-fhfr](https://github.com/frappe/frappe/security/advisories/GHSA-583g-fg76-fhfr) | CVE-2026-35614 | high | 2026-04-05 | <16.14.0 → 16.14.0; <15.104.0 → 15.104.0 | Possibility of SQL injection in bulk_update |
| [GHSA-5h4c-9p23-4c3m](https://github.com/frappe/frappe/security/advisories/GHSA-5h4c-9p23-4c3m) | CVE-2026-29077 | high 7.1 | 2026-03-05 | <15.98.0 → 15.98.0; <14.100.0 → 14.100.0 | Broken Access Control in DocShare |
| [GHSA-xj39-3g4p-f46v](https://github.com/frappe/frappe/security/advisories/GHSA-xj39-3g4p-f46v) | CVE-2025-68953 | high 7.5 | 2026-01-05 | <15.88.1 → 15.88.1; <14.99.6 → 14.99.6 | Path traversal allowed reading certain files |
| [GHSA-qq98-vfv9-xmxh](https://github.com/frappe/frappe/security/advisories/GHSA-qq98-vfv9-xmxh) | CVE-2025-68929 | critical 9.0 | 2025-12-29 | <15.88.1 → 15.88.1; <14.99.6 → 14.99.6 | Possibility of RCE due to SSTI |
| [GHSA-mp93-8vxr-hqq9](https://github.com/frappe/frappe/security/advisories/GHSA-mp93-8vxr-hqq9) | CVE-2025-66205 | high 7.1 | 2025-12-01 | <15.86.0 → 15.86.0; <14.99.2 → 14.99.2 | Possibility of SQL Injection due to improper validations |
| [GHSA-mggw-6xqj-rphj](https://github.com/frappe/frappe/security/advisories/GHSA-mggw-6xqj-rphj) | CVE-2025-52048 | high 8.1 | 2025-09-04 | <15.72.0 → 15.72.0; <14.96.10 → 14.96.10 | Possibility of SQL injection due to missing validation |
| [GHSA-6rpr-2hjx-w9vp](https://github.com/frappe/frappe/security/advisories/GHSA-6rpr-2hjx-w9vp) | CVE-2025-55732 | high | 2025-08-20 | <15.74.2 → 15.74.2; <14.96.15 → 14.96.15 | Possibility of SQL Injection due to improper validations |
| [GHSA-5p8f-568f-vfq2](https://github.com/frappe/frappe/security/advisories/GHSA-5p8f-568f-vfq2) | CVE-2025-55731 | high | 2025-08-20 | <15.74.2 → 15.74.2; <14.96.15 → 14.96.15 | Possibility of Authenticated SQL Injection due to improper validations |
| [GHSA-cprh-gp85-wxvq](https://github.com/frappe/frappe/security/advisories/GHSA-cprh-gp85-wxvq) | CVE-2025-28062 | high | 2025-08-04 | <15.72.0 → 15.72.0; <14.96.10 → 14.96.10 | Account takeover via CSRF |
| [GHSA-p284-r7rh-wq7j](https://github.com/frappe/frappe/security/advisories/GHSA-p284-r7rh-wq7j) | CVE-2025-52898 | high | 2025-06-30 | <15.58.0 → 15.58.0; <14.94.3 → 14.94.3 | Account takeover via password reset token leakage |
| [GHSA-hv29-66qg-2v6p](https://github.com/frappe/frappe/security/advisories/GHSA-hv29-66qg-2v6p) | CVE-2025-52896 | high | 2025-06-30 | <15.57.0 → 15.57.0; <14.94.2 → 14.94.2 | Authenticated XSS via data import |
| [GHSA-mhj8-jfhf-mcw9](https://github.com/frappe/frappe/security/advisories/GHSA-mhj8-jfhf-mcw9) | CVE-2025-52895 | high | 2025-06-30 | <15.58.0 → 15.58.0; <14.94.3 → 14.94.3 | Possibility of SQL injection due to improper validations |
| [GHSA-qrv3-jc3h-f3m6](https://github.com/frappe/frappe/security/advisories/GHSA-qrv3-jc3h-f3m6) | CVE-2025-30214 | high | 2025-03-25 | <14.89.0 → 14.89.0; <15.51.0 → 15.51.0 | Information disclosure leading to account takeover |
| [GHSA-v342-4xr9-x3q3](https://github.com/frappe/frappe/security/advisories/GHSA-v342-4xr9-x3q3) | CVE-2025-30213 | high | 2025-03-25 | <14.91.0 → 14.91.0; <15.52.0 → 15.52.0 | Possibility of Remote Code Execution due to improper validation |
| [GHSA-fxfv-7gwx-54jh](https://github.com/frappe/frappe/security/advisories/GHSA-fxfv-7gwx-54jh) | CVE-2024-24813 | critical | 2024-03-20 | <=14.63.0 → 14.64.0 | SQL Injection from reporting logic |

LMS: all critical and high. LMS versions 2.x were renumbered to 16.x on
2026-11-04 (v2.69.x was followed by v16.0.0), so a fix in 2.x is included in
every 16.x release.

| GHSA | CVE | Severity | Published | Affected → fixed | Summary |
|---|---|---|---|---|---|
| [GHSA-xh3q-jv6v-wf2m](https://github.com/frappe/lms/security/advisories/GHSA-xh3q-jv6v-wf2m) | none | high 7.7 | 2026-11-20 | <2.67.0 → 2.67.0 | Arbitrary file read via path traversal in course export |
| [GHSA-6459-9m4c-jxhc](https://github.com/frappe/lms/security/advisories/GHSA-6459-9m4c-jxhc) | CVE-2026-75582 | high 7.1 | 2026-11-20 | <2.65.0 → 2.65.0 | Unauthorised modification of other evaluators' evaluations and certificates via the document API |
| [GHSA-q8rw-p4r7-2wm7](https://github.com/frappe/lms/security/advisories/GHSA-q8rw-p4r7-2wm7) | none | high 8.1 | 2026-11-20 | <2.65.0 → 2.65.0 | Arbitrary directory deletion via path traversal in course import |
| [GHSA-4fc6-rhm3-jxgw](https://github.com/frappe/lms/security/advisories/GHSA-4fc6-rhm3-jxgw) | none | high 7.1 | 2026-11-20 | <2.64.0 → 2.64.0 | Privilege escalation to Batch Evaluator role by Course Creators |
| [GHSA-qqv6-p643-wg5x](https://github.com/frappe/lms/security/advisories/GHSA-qqv6-p643-wg5x) | none | critical 9.0 | 2026-11-20 | <2.58.0 → 2.58.0 | Privilege escalation via SCORM upload path traversal into other courses |
| [GHSA-j5mx-6qvv-hpv4](https://github.com/frappe/lms/security/advisories/GHSA-j5mx-6qvv-hpv4) | none | high 8.7 | 2026-11-20 | <2.57.0 → 2.57.0 | Stored XSS via unrestricted data-URI uploads in quiz answers |
| [GHSA-27xq-6q32-9v93](https://github.com/frappe/lms/security/advisories/GHSA-27xq-6q32-9v93) | none | high 8.7 | 2026-11-20 | <2.57.0 → 2.57.0 | Privilege escalation via stored XSS in learner assessment submissions |
| [GHSA-jf2p-m4wh-hv3x](https://github.com/frappe/lms/security/advisories/GHSA-jf2p-m4wh-hv3x) | none | high 7.5 | 2026-09-18 | <2.56.0 → 2.56.0 | Unauthorised access to restricted content due to missing validation |
| [GHSA-3mq2-3c8v-m92j](https://github.com/frappe/lms/security/advisories/GHSA-3mq2-3c8v-m92j) | CVE-2026-54343 | critical | 2026-06-04 | <=2.51.0 → 2.52.0 | Path Traversal in SCORM File Serving |
| [GHSA-mxh7-g3r7-g96h](https://github.com/frappe/lms/security/advisories/GHSA-mxh7-g3r7-g96h) | CVE-2026-39405 | critical | 2026-05-15 | <=2.49.0 → 2.50.1 | Path transversal in SCORM |

NVD spot check (NVD API, 4 records): CVE-2025-68929 is "Analyzed" with CVSS
9.0 (CWE-1336, template injection). CVE-2026-54343 (8.7, CWE-22) is "Awaiting
Analysis". CVE-2026-39352 (8.7, CWE-22) and CVE-2026-119144 (VulnCheck 8.8,
CWE-1336) are "Deferred". The scores on NVD come from the CNA (GitHub or
VulnCheck), not from NVD. Source:
<https://services.nvd.nist.gov/rest/json/cves/2.0?cveId=CVE-2025-68929>
(and the same URL with the other IDs).

### 1.3 Recurring weakness classes

Approximate counts from a keyword classification of advisory titles; one
advisory counts once.

| Class | frappe | lms | Notes |
|---|---|---|---|
| Missing or broken authorisation (IDOR, missing permission check, privilege escalation, data disclosure) | ~35 | ~43 | Dominant class in both repos |
| SQL injection | 17 | 1 | Mostly in report, list and query endpoints that accept field names or filters |
| XSS and HTML injection | 16 | 11 | Stored XSS through uploads, profile fields, rich text, quiz answers |
| Path traversal and arbitrary file read or write | ~10 | 4 | File handling, backups, PDF generation, SCORM, course import and export |
| Authentication and session (CSRF, reset tokens, 2FA bypass, host header, enumeration) | ~10 | 0 | |
| Template injection, sandbox escape, RCE | ~5 | 0 | Jinja SSTI, `safe_exec` sandbox, package import |
| Open redirect, SSRF | 5 | 0 | |
| Business logic in paid and graded content | — | ~6 | Coupon errors, price taken from the client, quiz score manipulation, enrolment without payment |

Judgement: the authorisation class is structural, not incidental (see
section 2, permission model). The 2026 LMS advisories also show that the
**Course Creator** role, which a MOOC gives to many instructors, could
escalate privileges, edit other authors' courses and reach the file system
through SCORM and course import. Treat course authors as semi-trusted.

### 1.4 Disclosure and patching

Facts:

- Reports go to security@frappe.io. The policy promises a first response in
  10 to 15 days and an escalation address after 3 months. Advisories are
  "usually" published about a month after the fix. There is no bug bounty;
  credit only. CVEs are requested from GitHub when the advisory is published.
  Source: <https://frappe.io/security>.
- Fixes ship as patch releases of each supported major; both repositories
  support 16.x and 15.x only. Sources:
  <https://github.com/frappe/frappe/security/policy>,
  <https://github.com/frappe/lms/blob/develop/SECURITY.md>.
- Observed lag between fix release and advisory (release dates from GitHub
  Releases):

| Advisory | Fixed in (date) | Advisory date | Lag |
|---|---|---|---|
| frappe GHSA-vwqr-4mjv-ffrm | 16.60.1 (2026-11-17) | 2026-11-19 | 2 days |
| frappe GHSA-67rf-pxgh-vfqv (critical) | 16.15.0 (2026-04-14) | 2026-05-11 | ~1 month |
| frappe GHSA-9pp9-wgp9-3p3j (critical) | 16.34.0 (2026-09-15) | 2026-10-15 | 1 month |
| frappe GHSA-6pmg-vc6m-6wrr (critical) | 16.21.0 (2026-06-10) | 2026-10-15 | ~4 months |
| lms GHSA-qqv6-p643-wg5x (critical) | 2.58.0 (2026-07-01) | 2026-11-20 | ~4.5 months |
| lms GHSA-4qff-6f3x-vhmm | 2.54.0 (2026-05-14) | 2026-11-20 | ~6 months |

- 27 LMS advisories were published on a single day, 2026-11-20.
- About 28 framework and 33 LMS advisories have no CVE ID, so CVE-based
  scanners will not see them.
- Three framework advisories still show "tbd" for affected and fixed
  versions (GHSA-cgwf-xgph-hxgm, GHSA-2c6h-wv85-fxvj, GHSA-rx6h-4p83-m76x).

Judgement: fixes arrive fast and in public (weekly minor releases), but
advisories lag, sometimes by months. A deployment that waits for advisories
or for CVE feeds will run known-fixed bugs for months. Subscribe to GitHub
releases for both repositories and update on a schedule. The single-day batch
of 27 LMS advisories looks like the output of a security audit. That is good
transparency, but it also says the LMS code was not hardened before.

### 1.5 Version support and end of life

| Line | Status | EOL |
|---|---|---|
| Framework v14 | Unsupported | 31 January 2026 |
| Framework v15 (since 2023-10-20) | Fixes only | End of 2027 (planned) |
| Framework v16 (since 2026-01-12) | Stable | End of 2029 (planned) |
| Learning version-15 branch | Fixes only | Not stated |
| Learning version-16 branch | Stable | Not stated |
| Learning 2.x and earlier | Unsupported (SECURITY.md) | Ended when 16.0.0 shipped, 2026-11-04 |

Sources: <https://frappe.io/support-versions>,
<https://github.com/frappe/lms/blob/develop/SECURITY.md>.

Latest releases on 2026-12-04: framework v16.63.0 and v15.130.0, LMS v16.6.0
and v15.0.1 (GitHub Releases). That is 63 framework minor releases in 11
months. Framework v16 requires Python 3.14 (`pyproject.toml` on the
version-16 branch); a forum guide adds Node 24
(<https://discuss.frappe.io/t/guide-to-upgrading-bench-frappe-and-erpnext-from-v15-to-v16-on-debian-12/159062>).

Recommendation: start on framework 16.x with LMS 16.x.

### 1.6 Hardening for operators

1. **Patch cadence.** Watch releases of `frappe/frappe` and `frappe/lms`.
   Apply patch releases at least every two weeks, and within days when a
   release mentions security. Stage on a copy first (`bench update` runs
   migrations).
2. **Server scripts stay off.** They are disabled by default since v15
   (`server_script_enabled`). Leave them off; most sandbox-escape advisories
   need them or need System Manager rights. Source:
   <https://docs.frappe.io/framework/user/en/desk/scripting/server-script>.
3. **Few privileged users.** Keep System Manager to two or three people with
   2FA. Grant Course Creator and Batch Evaluator only to vetted staff, and
   assume any of them can reach other courses' data.
4. **Disable unused surfaces.** Disable OAuth password grant, SMS, email
   accounts, data import, package import and public sign-up if not used.
   Disable LMS features you do not use (jobs board, payments).
5. **Rate limiting at the edge.** Frappe's site-wide `rate_limit` is off by
   default and per-endpoint limits are opt-in
   (<https://docs.frappe.io/framework/deployment/rate-limiting>). Turn on the
   site-wide limit, and add Cloudflare rate-limit rules for login, sign-up,
   password reset and `/api/method/*`.
6. **Lock the origin.** Accept only Cloudflare IP ranges or Authenticated
   Origin Pulls on the EC2 security group. Set the site's canonical host
   name, `host_name` in `site_config.json`†, given the host-header advisory
   GHSA-3w78-3cj3-p949. Put `/app` and `/desk` (staff UI) behind Cloudflare
   Access.
7. **Restrict outbound traffic.** Allowlist egress (SMTP relay, object
   storage, payment and video APIs). This limits the SSRF and PDF-generator
   classes.
8. **Contain the internal services.** Bind MariaDB, both Redis instances and
   the socket.io server to localhost. Give Redis passwords†. Keep
   `site_config.json` and its `encryption_key` out of backups that leave
   the instance unencrypted.
9. **Uploads.** Keep uploads private by default. Set `max_file_size`
   deliberately. Restrict allowed file extensions† and keep SVG and HTML as
   forced downloads (see the `frappe_docker` advisory).
10. **Backups and restore.** Run `bench backup --with-files`, encrypt the
    backups and send them to object storage. Test a restore every quarter.
11. **Log retention.** Enable Log Settings retention so that Error Log,
    Activity Log and similar tables do not grow without bound†.
12. **Extra apps.** Install no marketplace apps beyond `lms` and `payments`
    without reviewing them; each one adds whitelisted endpoints.

## 2. Design flaws and red flags

"Fact" means documented or read in source; "judgement" is mine.

| Area | Fact | Judgement |
|---|---|---|
| Permission model | Role and DocType permissions plus user permissions. Server-side functions exposed with `@frappe.whitelist()` must do their own permission checks†. | **Red flag.** Every whitelisted method is a separate authorisation decision. This explains why about 80 of 157 advisories are authorisation bugs. Expect more. |
| DocType and metadata | Schema is metadata kept in JSON and the database. `bench migrate` syncs tables. Generic list and report APIs take field names and filters from the client†. | Flexible and fast to build with. The generic query APIs are where most SQL injection advisories sit. Acceptable if patched. |
| Server scripts | Off by default since v15. Sandboxed with RestrictedPython. Frappe Cloud allows them only on private benches. | Sandbox escapes recur (SSTI, `safe_exec` flag, Jinja globals). **Keep disabled.** |
| Multi-tenancy | A bench runs many sites in shared processes. Each site has its own database and its own socket.io namespace. Sources: realtime docs below; server-script doc. | Not a security boundary. Irrelevant for one site; do not host untrusted tenants on one bench. |
| Python concurrency | Gunicorn sync workers, one request per process at a time. Default count 2×CPU+1. Timeout from `http_timeout` (default 120 s). Sources: [bench supervisor template](https://github.com/frappe/bench/blob/develop/bench/config/templates/supervisor.conf), [worker formula](https://github.com/frappe/bench/blob/develop/bench/config/common_site_config.py). | Fine at this scale. Slow requests (exports, PDF certificates, large uploads, SCORM extraction) each hold a worker. Bursts queue. |
| Database | MariaDB is the default and most tested. PostgreSQL is "supported but experimental"; a maintainer said it is not planned for v15 or v16. Sources: [database administration](https://docs.frappe.io/framework-git/administration/database-administration), [forum](https://discuss.frappe.io/t/postgresql-support-in-next-version-of-frappe-framework/160668). | **Use MariaDB.** No evidence that LMS is tested on Postgres. |
| Redis and background jobs | Separate Redis for cache and queue. RQ workers; one set is enough for small sites per Frappe Cloud. Source: [server-plan guidelines](https://docs.frappe.io/cloud/servers/guidelines-for-choosing-a-server-plan). | Fine. Two more processes to run and monitor. The cache can be lost safely; the queue must not be flushed during jobs. |
| Realtime | A Node socket.io server. It gets events from Python through Redis pub/sub and authenticates each connection by calling the Python web server. Source: [realtime docs](https://docs.frappe.io/framework/user/en/api/realtime). | One more runtime (Node). WebSockets pass through Cloudflare†. Low risk at 100 users. |
| Upgrades | Majors are 2 to 2.5 years apart (v15 2023-10, v16 2026-01). v16 needs Python 3.14 and Node 24. Forum reports of failed migrations, fixtures needing edits and apps without matching branches. | **Real pain.** Plan a staged rehearsal per major. Minor releases are weekly, so pin and test. |
| LMS versioning | LMS jumped from 2.69 to 16.0.0 on 2026-11-04. The 2.x line was declared unsupported at once. | An abrupt end of life with no overlap. A sign that policy changes come without notice. |
| Files and video | Uploads go to local disk by design. S3 needs third-party apps. "Storage v2" (pluggable drivers, S3, signed URLs, direct uploads) is **alpha on develop only**. Sources: [Frappe FAQ](https://docs.frappe.io/framework/help/can-i-store-my-files-on-s3-gcs-or-google-drive-instead-of-the-server), [SPEC.md](https://github.com/frappe/frappe/blob/develop/frappe/storage/SPEC.md). | **Red flag for object storage.** The architecture's "separate object storage" needs a third-party app or an alpha feature. Use it for backups and external video only. |
| Private file serving | The LMS supports direct video upload (MP4 and WebM; quizzes inside video), and the uploads are private ([docs](https://docs.frappe.io/learning/course-creation/adding-a-lesson/add-video-content)). Each private file request passes a Python permission check. If the proxy sends `X-Use-X-Accel-Redirect`, nginx then streams the file; otherwise the Python worker streams it. The response says `Cache-Control: private`. Sources: [`send_private_file`](https://github.com/frappe/frappe/blob/version-16/frappe/utils/response.py), [nginx template](https://github.com/frappe/bench/blob/develop/bench/config/templates/nginx.conf). | With bench's nginx config this is fine. **With Caddy, each video viewer could hold a sync worker for the whole download.** 60 viewers would exhaust 9 workers. Use nginx, or confirm Caddy can do the same. Cloudflare will not cache these responses. |
| Upload limits | Frappe's default `max_file_size` is 25 MB ([source](https://github.com/frappe/frappe/blob/version-16/frappe/core/api/file.py)). Bench nginx `client_max_body_size` is 50 MB. Cloudflare request bodies are capped at 100 MB on Free and Pro, 200 MB on Business ([limits](https://developers.cloudflare.com/workers/platform/limits/)). | Lecture videos cannot be uploaded through Cloudflare on Free or Pro without a bypass hostname. Host video elsewhere. |
| Video through Cloudflare | Non-Enterprise customers must use Stream, R2 or the Developer Platform to serve video through the CDN ([blog](https://blog.cloudflare.com/updated-tos/), [terms](https://www.cloudflare.com/service-specific-terms-application-services/)). The LMS tracks watch progress for uploaded, YouTube, Vimeo and Bunny Stream video, but not Cloudflare Stream. | Best fits: Bunny Stream, Vimeo or unlisted YouTube with progress tracking. R2 with a storage app is an option but loses LMS progress tracking unless it goes through Frappe's own file path†. |
| SCORM | SCORM packages can be uploaded as a chapter. They play in a sandboxed iframe with an opaque origin, a token-scoped URL and a message bridge ([source](https://github.com/frappe/lms/blob/develop/lms/lms/scorm_player.py)). Three critical path-traversal advisories in 2026. | The previous survey's "minimal SCORM support" is **partly unfounded**: SCORM exists and the player was recently redesigned with care. Compliance depth (1.2 or 2004, sequencing) is unverified. Every package asset is served through Python. |
| Self-enrolment | Per-course setting ([docs](https://docs.frappe.io/learning/setup-guide/your-first-steps-with-frappe-learning)). Paid enrolment bypass and price-manipulation advisories in 2026. | Available, so no gap here. Paid courses need extra scrutiny. |
| Live classes | Zoom or Google Meet through batch settings, with calendar invites and attendance ([docs](https://docs.frappe.io/learning/create-a-live-class)). | Media never touches the server. Negligible load. |
| Rate limiting | Site-wide limit off by default. Per-endpoint limits are opt-in decorators. | **Red flag** for a public sign-up site. Mitigate at Cloudflare. |
| Licensing | Framework MIT. LMS AGPL-3.0 (`license.txt` since 2021). | Resolves the survey's "sources conflict". AGPL: if you modify the LMS, you must offer the modified source to network users. |
| Governance and bus factor | Frappe Technologies (one company) controls both. Framework: 147 committers in 52 weeks. LMS: 66 committers. Two contributors (`raizasafeel`, `pateljannat`) wrote 58% of the 3,346 LMS commits in the last 52 weeks. An account named `claude` wrote 21% of LMS commits and 745 framework commits. LMS repo `AGENTS.md` and `skills/` present. Source: GitHub contributor stats API. | **Moderate bus-factor risk** for the LMS. Heavy AI-assisted development raises output; with the advisory volume it argues for conservative upgrades. The vendor's commercial focus is Frappe Cloud. |

Suspected flaws that turned out unfounded or out of date:

- "No native video upload": unfounded. Direct upload works, with in-video
  quizzes. The real problem is serving the video, not uploading it.
- "Minimal SCORM": partly out of date (see table).
- "Server scripts enabled by default": not since v15.
- "Private files are always streamed by Python": not with bench's nginx
  config, which hands the transfer to nginx.
- "Licence unclear": the LMS is AGPL-3.0 and the framework is MIT.

## 3. Load estimate: 10 courses, peak 100 concurrent users

### 3.1 Assumptions (all mine unless marked)

- **Concurrent user:** a signed-in learner with an LMS tab open who sent a
  request in the last 5 minutes, during the peak hour.
- **Mix at peak:** 60 watching video, 25 on quizzes or reading lessons, 10
  browsing or enrolling, 5 uploading an assignment. Live classes run in
  Zoom or Meet, so they add only page loads.
- **Frontend:** the LMS is a single-page app. Each user action calls about 4
  to 6 `/api/method` endpoints, none of them cacheable. Hashed JS, CSS and
  images are cached at Cloudflare after the first load.
- **Per-user rates (dynamic requests to gunicorn):**
  - video viewer: a progress update or navigation every ~15 s → 0.067 req/s;
  - if video is served from the app, one range-request permission check every
    ~20 s → 0.05 req/s;
  - quiz or reading: one action every 20 s × 4 calls → 0.2 req/s;
  - browsing or enrolling: one page every 15 s × 6 calls → 0.4 req/s;
  - uploading: 0.1 req/s, plus one 5 to 20 MB upload every few minutes.
- **Service time:** 80 ms mean per dynamic request, about 60% of it Python
  CPU and the rest database and Redis (estimate; Frappe publishes no
  figures).
- **Video:** 720p at 2.5 Mbps (1.125 GB per hour viewed); 1080p at 5 Mbps.
  10 courses × 6 hours of video.
- **Population:** 1,000 to 5,000 enrolled learners; 10,000 viewer-hours a
  month.

### 3.2 Requests per second

```
video      60 × 0.067 = 4.0 req/s
quiz/read  25 × 0.20  = 5.0 req/s
browse     10 × 0.40  = 4.0 req/s
upload      5 × 0.10  = 0.5 req/s
subtotal                13.5 req/s
+ video auth checks if self-hosted: 60 × 0.05 = 3.0 req/s
sustained peak         ≈ 15–17 req/s  (plan for 20)
```

Burst: a quiz or class opens at a fixed time and all 100 users load it
within about 10 s. That is 100 × 6 calls / 10 s = 60 req/s, plus the
baseline: **about 75 req/s, briefly up to 100.** Socket.io adds 100
long-lived connections and very few messages.

### 3.3 Workers and CPU (Little's law: busy workers = rate × service time)

```
sustained  20 req/s × 0.08 s = 1.6 busy workers
burst      75 req/s × 0.08 s = 6.0 busy workers
peak burst 100 req/s × 0.08 s = 8.0 busy workers
CPU at burst ≈ 6 × 0.6 = 3.6 cores of Python, plus MariaDB ≈ 0.5–1 core
```

- **Gunicorn:** 9 workers (bench default 2×4+1 on 4 vCPU). Sustained load
  uses less than 20%. A 75 req/s burst nearly saturates it and queues for a
  few seconds; a 100 req/s burst needs 8 vCPU to avoid queueing.
- **Background:** one set of RQ workers (short, default and long) is enough
  for email, certificate PDFs and SCORM extraction. Raise `background_workers`
  to 2 if certificates are issued in bulk.
- **Scheduler, Redis cache, Redis queue, socket.io:** one each.

### 3.4 Memory

| Component | Estimate | Basis |
|---|---|---|
| 9 gunicorn workers | 1.8 GB | 150 MB per worker on Frappe Cloud ([source](https://docs.frappe.io/cloud/control-resources-allocated-for-site)), padded to 200 MB for v16 and Python 3.14 |
| RQ workers (2 sets) and scheduler | 0.6 GB | 240 MB per set of three (same source) |
| Redis cache and queue | 0.6 GB | Estimate |
| Node socket.io | 0.15 GB | Estimate |
| MariaDB (2 GB buffer pool plus overhead) | 2.5 GB | Database RAM about equal to database size ([source](https://docs.frappe.io/cloud/servers/guidelines-for-choosing-a-server-plan)) |
| PDF generation spikes | 0.5 GB | Estimate |
| nginx, OS, agents | 1.0 GB | Estimate |
| **Total** | **≈ 7–8 GB** | 16 GB leaves room for page cache and growth |

### 3.5 Database and storage

- **Database:** about 500 rows per learner (enrolments, lesson progress,
  quiz submissions, video watch rows, activity and version logs) at about
  0.5 KB to 1 KB each with indexes. That is 0.25 to 0.5 MB per learner, so
  0.25 to 2.5 GB for 1,000 to 5,000 learners, plus about 0.3 GB of
  framework base. **Plan for 1 to 3 GB in year one** with log retention on.
  Compressed backups are a few hundred MB.
- **Video:** 10 courses × 6 h × 1.125 GB/h = 67.5 GB at 720p. At 1080p it
  is about 135 GB, and about 200 GB with two renditions.
- **Other files:** PDFs, images, SCORM packages and assignments: 5 to 20 GB.
- **EBS:** 60 GB gp3 if video is hosted externally; about 300 GB if videos
  live on the instance.

### 3.6 Bandwidth

```
peak video   60 viewers × 2.5 Mbps = 150 Mbps  (≈ 67.5 GB per hour)
             at 1080p: 300 Mbps
peak API     17 req/s × ~50 KB ≈ 0.85 MB/s ≈ 7 Mbps
monthly      10,000 viewer-hours × 1.125 GB ≈ 11 TB of video
```

| Video served from | Origin egress per month | Approximate cost† | Notes |
|---|---|---|---|
| EC2 through Cloudflare (private files) | ≈ 11 TB | ≈ $1,000 (EC2 egress ~$0.09/GB†) | Not cached (`Cache-Control: private`). Against Cloudflare's CDN terms for non-Enterprise plans. Disk and network sit on the app box. **Avoid.** |
| R2 behind Cloudflare | ≈ 0 from EC2 | Storage ~$1–3 a month; egress free† | Needs a third-party storage app or alpha storage v2. LMS progress tracking unclear. |
| Bunny Stream, Vimeo or YouTube | ≈ 0 from EC2 | Vendor-dependent | Progress is tracked. Uploads and transcoding are handled by the vendor. **Recommended.** |
| Cloudflare Stream | ≈ 0 from EC2 | ≈ $600 a month for 600k minutes delivered† | The LMS does not track progress for it. |

### 3.7 Recommended server

- **Video hosted externally (recommended):** **m7i.xlarge** (4 vCPU, 16 GiB)†,
  60 GB gp3. Expect under 25% CPU sustained and a short queue in bursts.
  Move to **m7i.2xlarge** (8 vCPU, 32 GiB)† if the burst test shows p95 above
  1 s. Avoid burstable t-class instances: lessons create sustained load.
- **Video on the instance:** m7i.2xlarge with about 300 GB gp3. That adds
  150 to 300 Mbps of sustained egress. Avoid it for the cost and terms
  reasons above.
- Graviton (m7g) should work but was not checked for every dependency
  (Chromium PDF, wheels)†.

### 3.8 Load test to validate

Run against a staging copy on its own instance of the same size, never
against production or a shared system. Notify Cloudflare or bypass it with
an allowlisted origin hostname, because bot protection will block the test
traffic.

1. **Seed:** 10 courses with realistic lessons, quizzes and one SCORM
   package; 1,000 test learners enrolled.
2. **Tool:** Locust or k6. Record the real API calls from a browser session
   (HAR file) for each persona, then script the personas with the mix and
   think times from 3.1.
3. **Scenarios:**
   - ramp from 0 to 100 users over 10 minutes, hold for 30 minutes;
   - spike: 100 users open the same quiz within 10 s, repeated 3 times;
   - soak: 50 users for 4 hours, to catch memory growth and log tables;
   - if any video stays on the instance, 60 parallel range downloads.
4. **Measure:** p50, p95 and p99 latency per endpoint; error and 429 rates;
   nginx `$upstream_response_time` and `$request_time` (the gap between them
   shows queueing); CPU, load average, RSS per process; MariaDB slow log and
   buffer-pool hit rate; RQ queue length; Redis memory; socket.io
   connection count.
5. **Pass criteria (proposed):** API p95 under 800 ms sustained and under
   2 s during spikes; errors under 0.5%; CPU under 70% sustained; no swap.
6. Feed the measured requests per user and service time back into 3.2 and
   3.3, and resize.

## 4. Could not verify

- Real per-page request counts and the video progress-beacon interval of the
  LMS frontend. These were assumed, not measured.
- Per-worker memory on v16 with Python 3.14. The figure used is Frappe
  Cloud's general number.
- Whether `@frappe.whitelist()` methods are documented as needing their own
  permission checks (background knowledge†).
- How fully SCORM 1.2 and 2004 runtimes and sequencing are supported.
- Whether the LMS runs on PostgreSQL.
- Whether Caddy can replicate nginx's `X-Accel-Redirect` handoff for private
  files.
- The `host_name` mitigation for host-header issues, the allowed-extensions
  setting, Redis passwords and Log Settings retention (background
  knowledge†).
- AWS instance specs and prices, EC2 egress price, R2 and Cloudflare Stream
  prices (background knowledge†).
- Whether third-party S3 storage apps keep LMS video progress tracking
  working, and their compatibility with v16.
- NVD status was checked for only 4 CVEs. Some IDs (for example
  CVE-2026-119144, CVE-2026-109601) are unusually high numbers but exist
  as reported by GitHub; CVE-2026-119144 was confirmed on NVD.
- Unpublished or draft advisories, and any fixes shipped without an
  advisory.
- The weakness-class counts are keyword approximations from titles.
- The scaling page at docs.frappe.io/customer-guide returned 404, so no
  vendor scale figures were obtained. No independent LMS benchmarks were
  found.

## 5. Sources

- Advisories: <https://github.com/frappe/frappe/security/advisories>,
  <https://github.com/frappe/lms/security/advisories>,
  <https://github.com/frappe/frappe_docker/security/advisories>
- Security policy: <https://frappe.io/security>,
  <https://github.com/frappe/frappe/security/policy>,
  <https://github.com/frappe/lms/blob/develop/SECURITY.md>
- Supported versions: <https://frappe.io/support-versions>
- Server scripts:
  <https://docs.frappe.io/framework/user/en/desk/scripting/server-script>,
  <https://docs.frappe.io/cloud/enable-server-script>
- Rate limiting: <https://docs.frappe.io/framework/deployment/rate-limiting>
- Realtime: <https://docs.frappe.io/framework/user/en/api/realtime>
- Production setup:
  <https://docs.frappe.io/framework-git/administration/production-setup>
- Sizing: <https://docs.frappe.io/cloud/servers/guidelines-for-choosing-a-server-plan>,
  <https://docs.frappe.io/cloud/control-resources-allocated-for-site>
- Database:
  <https://docs.frappe.io/framework-git/administration/database-administration>,
  <https://discuss.frappe.io/t/postgresql-support-in-next-version-of-frappe-framework/160668>
- Files: <https://docs.frappe.io/framework/help/can-i-store-my-files-on-s3-gcs-or-google-drive-instead-of-the-server>,
  <https://cloud.frappe.io/marketplace/apps/frappe_s3_attachment>,
  <https://github.com/frappe/frappe/blob/develop/frappe/storage/SPEC.md>
- Source code read: `frappe/utils/response.py` and
  `frappe/core/api/file.py` (version-16), bench
  `config/templates/nginx.conf`, `supervisor.conf` and
  `common_site_config.py`, lms `lms/lms/scorm_player.py`, `license.txt`,
  `pyproject.toml`
- LMS docs: <https://docs.frappe.io/learning>,
  <https://docs.frappe.io/learning/course-creation/adding-a-lesson/add-video-content>,
  <https://docs.frappe.io/learning/videos-from-external-sources>,
  <https://docs.frappe.io/learning/setup-guide/your-first-steps-with-frappe-learning>,
  <https://docs.frappe.io/learning/create-a-live-class>
- Upgrades:
  <https://discuss.frappe.io/t/guide-to-upgrading-bench-frappe-and-erpnext-from-v15-to-v16-on-debian-12/159062>,
  <https://discuss.frappe.io/t/mandatoryerror-when-bench-migrate/160504>,
  <https://discuss.frappe.io/t/upgrading-frappe-from-v15-to-v16-give-in-my-case-problems-with-installing-crm/159628>
- Cloudflare: <https://developers.cloudflare.com/workers/platform/limits/>,
  <https://blog.cloudflare.com/updated-tos/>,
  <https://www.cloudflare.com/service-specific-terms-application-services/>
- NVD: <https://nvd.nist.gov/vuln/detail/CVE-2025-68929>
- Repository metadata, releases and contributor statistics: GitHub REST API
  for `frappe/frappe` and `frappe/lms`, read on 2026-12-04.

## Appendix A. All published frappe/frappe advisories

Generated from the GitHub Security Advisories API on 2026-12-04, newest
first. "tbd" means the advisory does not state versions.

| GHSA | CVE | Severity | Published | Affected → fixed | Summary |
|---|---|---|---|---|---|
| [GHSA-vwqr-4mjv-ffrm](https://github.com/frappe/frappe/security/advisories/GHSA-vwqr-4mjv-ffrm) | none | high 8.5 | 2026-11-19 | >=16.0.0,<16.60.1 → 16.60.1; <15.127.1 → 15.127.1 | Unauthorised sending of email in email communication due to missing validation |
| [GHSA-89m3-vggh-725v](https://github.com/frappe/frappe/security/advisories/GHSA-89m3-vggh-725v) | CVE-2026-47278 | medium | 2026-11-12 | <16.18.3 → 16.18.3; <15.108.0 → 15.108.0 | Comment Spoofing |
| [GHSA-vp4r-5v6w-r962](https://github.com/frappe/frappe/security/advisories/GHSA-vp4r-5v6w-r962) | none | high | 2026-11-12 | <16.33.0 → 16.33.0; <15.120.0 → 15.120.0 | Blind SQL Injection via X-Frappe-Request-Id header |
| [GHSA-c76w-4wg2-hpgf](https://github.com/frappe/frappe/security/advisories/GHSA-c76w-4wg2-hpgf) | none | medium 4.6 | 2026-11-12 | <16.32.0 → 16.32.0; <15.119.0 → 15.119.0 | Stored spreadsheet formula injection in CSV and XLSX exports |
| [GHSA-qrxv-3vjh-gpx7](https://github.com/frappe/frappe/security/advisories/GHSA-qrxv-3vjh-gpx7) | none | high | 2026-11-12 | <16.36.0 → 16.36.0; <15.121.2 → 15.121.2 | Sandbox bypass via imported functions leaking into Jinja globals through module-path hooks |
| [GHSA-h3mh-9vmc-cpfg](https://github.com/frappe/frappe/security/advisories/GHSA-h3mh-9vmc-cpfg) | none | high | 2026-11-12 | <16.35.0 → 16.35.0; <15.121.1 → 15.121.1 | OAuth2 password grant bypasses two-factor authentication |
| [GHSA-37jh-f235-72qp](https://github.com/frappe/frappe/security/advisories/GHSA-37jh-f235-72qp) | none | high | 2026-11-07 | <15.122.0 → 15.122.0; <16.50.0 → 16.50.0 | Unauthorized document submission and modification due to missing validation in Document.update() |
| [GHSA-r8px-9662-x39c](https://github.com/frappe/frappe/security/advisories/GHSA-r8px-9662-x39c) | none | high 7.7 | 2026-11-06 | <16.33.1 → 16.33.1; <15.120.1 → 15.120.1 | Authenticated Arbitrary File Read via File Attachment Handling |
| [GHSA-r8gf-89pc-pmv3](https://github.com/frappe/frappe/security/advisories/GHSA-r8gf-89pc-pmv3) | none | high | 2026-11-06 | <16.30.0 → 16.30.0 | IDOR via an SMS Settings' API |
| [GHSA-7cxg-q8x5-rpjh](https://github.com/frappe/frappe/security/advisories/GHSA-7cxg-q8x5-rpjh) | none | medium 4.3 | 2026-10-23 | <16.35.0 → 16.35.0; <15.121.1 → 15.121.1 | Broken Access Control in File list/report queries |
| [GHSA-6pmg-vc6m-6wrr](https://github.com/frappe/frappe/security/advisories/GHSA-6pmg-vc6m-6wrr) | CVE-2026-119144 | critical | 2026-10-15 | <16.21.0 → 16.21.0; <15.111.0 → 15.111.0 | Possibility of Server Side Template Injection |
| [GHSA-9pp9-wgp9-3p3j](https://github.com/frappe/frappe/security/advisories/GHSA-9pp9-wgp9-3p3j) | none | critical 9.9 | 2026-10-15 | <16.34.0 → 16.34.0; <15.121.0 → 15.121.0 | Remote code execution via path traversal |
| [GHSA-p4w2-9mr5-6prj](https://github.com/frappe/frappe/security/advisories/GHSA-p4w2-9mr5-6prj) | none | medium | 2026-10-07 | <16.33.0 → 16.33.0 | Blind SQL Injection in frappe.desk.doctype.event.event.get_events |
| [GHSA-h9jq-7pgf-hw8q](https://github.com/frappe/frappe/security/advisories/GHSA-h9jq-7pgf-hw8q) | none | medium 5.4 | 2026-10-01 | <16.33.0 → 16.33.0; <15.120.0 → 15.120.0 | restrict_ip allowlist bypassed for API key, OAuth, and header-based authentication |
| [GHSA-wrh5-p77r-jpvq](https://github.com/frappe/frappe/security/advisories/GHSA-wrh5-p77r-jpvq) | none | high | 2026-09-28 | <v16.33.0 → v16.33.0; <v15.120.0 → v15.120.0 | Unauthorized users can send sms via the API |
| [GHSA-hxfh-hh23-fvch](https://github.com/frappe/frappe/security/advisories/GHSA-hxfh-hh23-fvch) | none | medium | 2026-09-22 | <v16.31.0 → v16.31.0; <v15.118.0 → v15.118.0 | Stored XSS in dashboard chart |
| [GHSA-mf6r-q34j-pjw7](https://github.com/frappe/frappe/security/advisories/GHSA-mf6r-q34j-pjw7) | CVE-2026-55823 | medium | 2026-09-16 | <16.23.0 → 16.23.0 | Possibility of SQL injection in reportview |
| [GHSA-8v98-cfpm-9p67](https://github.com/frappe/frappe/security/advisories/GHSA-8v98-cfpm-9p67) | CVE-2026-109601 | critical | 2026-09-16 | <v16.30.0 → v16.30.0; <v15.117.0 → v15.117.0 | Arbitrary file read via an attribute in outgoing email HTML |
| [GHSA-55m4-gj6h-q6rc](https://github.com/frappe/frappe/security/advisories/GHSA-55m4-gj6h-q6rc) | none | medium 5.3 | 2026-09-11 | <16.31.0 → 16.31.0; <15.118.0 → 15.118.0 | Disabled users continue to receive Document Follow email notifications |
| [GHSA-78c5-55xg-jm7m](https://github.com/frappe/frappe/security/advisories/GHSA-78c5-55xg-jm7m) | CVE-2026-66057 | medium | 2026-09-08 | <v16.29.0 → v16.29.0; <v15.116.0 → v15.116.0 | Open Redirect via Unsanitized OAuth State Param. |
| [GHSA-p25m-7rvg-6fvr](https://github.com/frappe/frappe/security/advisories/GHSA-p25m-7rvg-6fvr) | CVE-2026-66003 | high | 2026-08-18 | <v15.115.0 → v15.115.0 | Access control bypass via REST API |
| [GHSA-22v9-hw3x-x59w](https://github.com/frappe/frappe/security/advisories/GHSA-22v9-hw3x-x59w) | none | medium 4.3 | 2026-08-11 | <15.113.3 → 15.113.3; <16.25.0 → 16.25.0 | Unauthorised modification of records due to missing validation |
| [GHSA-c2xv-c53h-qvr5](https://github.com/frappe/frappe/security/advisories/GHSA-c2xv-c53h-qvr5) | CVE-2026-66002 | low | 2026-08-11 | <v16.27.0 → v16.27.0; <v15.115.0 → v15.115.0 | User Enumeration via PDDR |
| [GHSA-2ph8-x773-8p2x](https://github.com/frappe/frappe/security/advisories/GHSA-2ph8-x773-8p2x) | CVE-2026-66001 | high | 2026-08-10 | <16.26.0 → 16.26.0; <15.114.0 → 15.114.0 | Improper Authorization in OAuth2 Consent Endpoint |
| [GHSA-cgwf-xgph-hxgm](https://github.com/frappe/frappe/security/advisories/GHSA-cgwf-xgph-hxgm) | CVE-2026-63654 | low | 2026-08-10 | tbd → tbd; tbd → tbd | Unauthenticated Workflow approval |
| [GHSA-2c6h-wv85-fxvj](https://github.com/frappe/frappe/security/advisories/GHSA-2c6h-wv85-fxvj) | CVE-2026-62315 | medium | 2026-08-10 | tbd → tbd; tbd → tbd | Mass assignment in client endpoint |
| [GHSA-rx6h-4p83-m76x](https://github.com/frappe/frappe/security/advisories/GHSA-rx6h-4p83-m76x) | CVE-2026-53569 | medium | 2026-08-05 | tbd → tbd; tbd → tbd | Missing authorization in toggle_like and mark_as_seen |
| [GHSA-7f28-gm9h-q6rg](https://github.com/frappe/frappe/security/advisories/GHSA-7f28-gm9h-q6rg) | CVE-2026-49391 | low | 2026-08-03 | <16.19.0 → 16.19.0; <15.109.0 → 15.109.0 | Stored XSS via Data Import |
| [GHSA-7vpf-q96h-59x4](https://github.com/frappe/frappe/security/advisories/GHSA-7vpf-q96h-59x4) | CVE-2026-66059 | medium | 2026-07-30 | <16.23.0 → 16.23.0; <15.112.0 → 15.112.0 | Field-level permission bypass via Document Follow |
| [GHSA-fgx7-fvpx-mw3g](https://github.com/frappe/frappe/security/advisories/GHSA-fgx7-fvpx-mw3g) | CVE-2026-66058 | medium | 2026-07-30 | <16.23.0 → 16.23.0; <15.112.0 → 15.112.0 | Unrestricted access to a Document Follow API |
| [GHSA-wcm9-vvcc-r8pr](https://github.com/frappe/frappe/security/advisories/GHSA-wcm9-vvcc-r8pr) | CVE-2026-66000 | medium | 2026-07-30 | <16.23.0 → 16.23.0; <15.112.0 → 15.112.0 | Stale authorization in Document Follow allows revoked users to continue receiving document data |
| [GHSA-mcr4-jc52-ww6x](https://github.com/frappe/frappe/security/advisories/GHSA-mcr4-jc52-ww6x) | CVE-2026-47185 | medium | 2026-07-30 | <16.18.0 → 16.18.0 | Broken Access Control in Workspace Save API |
| [GHSA-3w78-3cj3-p949](https://github.com/frappe/frappe/security/advisories/GHSA-3w78-3cj3-p949) | CVE-2026-47194 | high | 2026-07-14 | <v16.18.3 → v16.18.3; <v15.108.0 → v15.108.0 | Host header poisoning can redirect magic login links to an attacker-controlled domain |
| [GHSA-cjjx-3v2x-37mf](https://github.com/frappe/frappe/security/advisories/GHSA-cjjx-3v2x-37mf) | CVE-2026-47765 | medium | 2026-07-14 | <v16.20.0 → v16.20.0; <v15.110.0 → v15.110.0 | Lack of Permissions in restore/bulk_restore |
| [GHSA-58w2-4cjg-hvp6](https://github.com/frappe/frappe/security/advisories/GHSA-58w2-4cjg-hvp6) | CVE-2026-55852 | high | 2026-07-04 | <16.23.0 → 16.23.0; <15.112.0 → 15.112.0 | TarSlip RCE in Package Import |
| [GHSA-fwrv-4rw4-97fw](https://github.com/frappe/frappe/security/advisories/GHSA-fwrv-4rw4-97fw) | CVE-2026-48127 | medium | 2026-06-26 | <16.20.0 → 16.20.0; <15.110.0 → 15.110.0 | Arbitrary File Attachment Injection via File-Handling API Endpoints |
| [GHSA-pj59-9hv9-rmrv](https://github.com/frappe/frappe/security/advisories/GHSA-pj59-9hv9-rmrv) | none | medium | 2026-06-26 | <16.17.0 → 16.17.0; <15.107.3 → 15.107.3 | Authenticated SSRF / LFI via pdfkit |
| [GHSA-r24j-xrj8-273q](https://github.com/frappe/frappe/security/advisories/GHSA-r24j-xrj8-273q) | CVE-2026-49394 | medium | 2026-06-26 | <16.19.0 → 16.19.0 | Auth. bypass via update_page |
| [GHSA-w4p4-fp9m-47gj](https://github.com/frappe/frappe/security/advisories/GHSA-w4p4-fp9m-47gj) | CVE-2026-42219 | high | 2026-06-26 | <16.19.0 → 16.19.0; <15.109.0 → 15.109.0 | Path Traversal via 'download_backups' |
| [GHSA-234v-jfr8-v2f8](https://github.com/frappe/frappe/security/advisories/GHSA-234v-jfr8-v2f8) | CVE-2026-41482 | high | 2026-06-25 | <16.18.3 → 16.18.3 | Possible Path Traversal and Local File Inclusion via Chrome PDF Generator |
| [GHSA-wx8j-cw4r-vrhv](https://github.com/frappe/frappe/security/advisories/GHSA-wx8j-cw4r-vrhv) | CVE-2026-47199 | low | 2026-06-23 | <v16.18.3 → v16.18.3; <v15.108.0 → v15.108.0 | check_safe_sql_query Permits SELECT INTO OUTFILE |
| [GHSA-3vqc-c545-w7jg](https://github.com/frappe/frappe/security/advisories/GHSA-3vqc-c545-w7jg) | CVE-2026-58503 | medium | 2026-06-19 | <v16.16.0 → v16.16.0; <v15.106.0 → v15.106.0 | Unauthenticated User Enumeration via reset_password |
| [GHSA-w8g7-j846-j248](https://github.com/frappe/frappe/security/advisories/GHSA-w8g7-j846-j248) | CVE-2026-47422 | medium | 2026-06-17 | <=v16.18.2 → >v16.18.2; <=v15.107.5 → >v15.107.5 | Unrestricted API access to an API in reportview |
| [GHSA-9cxj-48g3-jx22](https://github.com/frappe/frappe/security/advisories/GHSA-9cxj-48g3-jx22) | CVE-2026-44975 | low | 2026-06-07 | <16.17.4 → 16.17.4; <15.107.2 → 15.107.2 | Missing authorization on reset form tours |
| [GHSA-78rj-jch8-42m8](https://github.com/frappe/frappe/security/advisories/GHSA-78rj-jch8-42m8) | CVE-2026-44976 | medium | 2026-06-07 | <16.17.4 → 16.17.4; >=15.0.0,<15.123.0 → 15.123.0 | IDOR in update_onboarding_step |
| [GHSA-9c55-cq5r-qj5x](https://github.com/frappe/frappe/security/advisories/GHSA-9c55-cq5r-qj5x) | CVE-2026-44206 | medium | 2026-06-03 | <v16.17.4 → v16.17.4; <v15.107.2 → v15.107.2 | DB Schema Enumeration |
| [GHSA-rx63-c3fh-8926](https://github.com/frappe/frappe/security/advisories/GHSA-rx63-c3fh-8926) | CVE-2026-53568 | medium | 2026-06-03 | <v16.17.4 → v16.17.4; <v15.107.2 → v15.107.2 | Stored XSS in Frappe Report/List View. |
| [GHSA-xh7m-j2j2-82f2](https://github.com/frappe/frappe/security/advisories/GHSA-xh7m-j2j2-82f2) | CVE-2026-44208 | medium | 2026-06-03 | <16.17.0 → 16.17.0; <15.107.0 → v15.107.0 | IDOR in `submit_discussion()` |
| [GHSA-q6m6-759h-46jp](https://github.com/frappe/frappe/security/advisories/GHSA-q6m6-759h-46jp) | CVE-2026-50026 | medium | 2026-06-03 | <v16.17.0 → v16.17.0; <v15.107.0 → v15.107.0 | Lack of permissions checks in 'relink' and 'set_email_password' endpoints |
| [GHSA-cw6v-39qx-7r74](https://github.com/frappe/frappe/security/advisories/GHSA-cw6v-39qx-7r74) | CVE-2026-44207 | medium | 2026-06-01 | <16.17.0 → 16.17.0; <15.107.0 → 15.107.0 | Insecure Direct Object Reference for email accounts |
| [GHSA-gvg7-4p32-j648](https://github.com/frappe/frappe/security/advisories/GHSA-gvg7-4p32-j648) | CVE-2026-47182 | high | 2026-05-27 | <16.17.4 → 16.17.4; <15.121.2 → 15.121.2 | Broken Access Control on Private Files |
| [GHSA-2wx6-8gmq-x4fw](https://github.com/frappe/frappe/security/advisories/GHSA-2wx6-8gmq-x4fw) | CVE-2026-44205 | medium | 2026-05-27 | <15.106.0 → 15.106.0 | Stored Cross-Site Scripting (XSS) in User Profile through Image Upload |
| [GHSA-vxmp-h244-wv3r](https://github.com/frappe/frappe/security/advisories/GHSA-vxmp-h244-wv3r) | CVE-2026-47739 | medium | 2026-05-20 | <16.16.0 → 16.16.0; <15.106.0 → 15.106.0 | Stored XSS in Note |
| [GHSA-h9hf-57r4-cm65](https://github.com/frappe/frappe/security/advisories/GHSA-h9hf-57r4-cm65) | CVE-2026-41581 | medium | 2026-05-18 | <15.106.0 → 15.106.0; <16.16.0 → 16.16.0 | Possible SQL Injection via get_blog_list |
| [GHSA-67rf-pxgh-vfqv](https://github.com/frappe/frappe/security/advisories/GHSA-67rf-pxgh-vfqv) | CVE-2026-39352 | critical | 2026-05-11 | <16.15.0 → 16.15.0; <15.105.0 → 15.105.0 | Arbitrary File Read via Path Traversal |
| [GHSA-8ggw-hfr6-rw3x](https://github.com/frappe/frappe/security/advisories/GHSA-8ggw-hfr6-rw3x) | CVE-2026-39351 | medium | 2026-04-07 | <16.14.0 → 16.14.0; <15.104.0 → 15.104.0 | Unrestricted Doctype access via API exploit |
| [GHSA-583g-fg76-fhfr](https://github.com/frappe/frappe/security/advisories/GHSA-583g-fg76-fhfr) | CVE-2026-35614 | high | 2026-04-05 | <16.14.0 → 16.14.0; <15.104.0 → 15.104.0 | Possibility of SQL injection in bulk_update |
| [GHSA-qmhf-rgx2-8p25](https://github.com/frappe/frappe/security/advisories/GHSA-qmhf-rgx2-8p25) | CVE-2026-31879 | medium | 2026-03-11 | <16.10.0 → 16.10.0; <15.101.0 → 15.101.0; <14.100.2 → 14.100.2 | Workspace modification and stored XSS due to improper resource ownership checks |
| [GHSA-mggg-hmjm-j6c2](https://github.com/frappe/frappe/security/advisories/GHSA-mggg-hmjm-j6c2) | CVE-2026-31878 | medium 5.0 | 2026-03-11 | <16.6.0 → 16.6.0; <15.100.0 → 15.100.0; <14.100.1 → 14.100.1 | Possible SSRF by any authenticated user |
| [GHSA-2c4m-999q-xhx4](https://github.com/frappe/frappe/security/advisories/GHSA-2c4m-999q-xhx4) | CVE-2026-31877 | medium | 2026-03-11 | <15.84.0 → 15.84.0; <14.99.0 → 14.99.0 | Possibility of SQL Injection due to improper field sanitization |
| [GHSA-w3g7-m7xr-2w38](https://github.com/frappe/frappe/security/advisories/GHSA-w3g7-m7xr-2w38) | CVE-2026-29081 | medium 6.5 | 2026-03-05 | <15.100.0 → 15.100.0; <14.100.1 → 14.100.1 | Possibility of SQL Injection due to improper fieldname sanitization |
| [GHSA-5h4c-9p23-4c3m](https://github.com/frappe/frappe/security/advisories/GHSA-5h4c-9p23-4c3m) | CVE-2026-29077 | high 7.1 | 2026-03-05 | <15.98.0 → 15.98.0; <14.100.0 → 14.100.0 | Broken Access Control in DocShare |
| [GHSA-vm63-r48g-7wqh](https://github.com/frappe/frappe/security/advisories/GHSA-vm63-r48g-7wqh) | CVE-2026-28436 | low | 2026-02-28 | 16.11.0 → 16.11.0; 15.102.0 → 15.102.0 | Stored XSS in avatar_macro.html |
| [GHSA-7m8v-g2pr-h2f7](https://github.com/frappe/frappe/security/advisories/GHSA-7m8v-g2pr-h2f7) | CVE-2026-25956 | medium 6.1 | 2026-02-10 | <15.94.0 → 15.94.0; <14.99.14 → 14.99.14 | XSS and Open Redirect in Sign Up |
| [GHSA-xj39-3g4p-f46v](https://github.com/frappe/frappe/security/advisories/GHSA-xj39-3g4p-f46v) | CVE-2025-68953 | high 7.5 | 2026-01-05 | <15.88.1 → 15.88.1; <14.99.6 → 14.99.6 | Path traversal allowed reading certain files |
| [GHSA-qq98-vfv9-xmxh](https://github.com/frappe/frappe/security/advisories/GHSA-qq98-vfv9-xmxh) | CVE-2025-68929 | critical 9.0 | 2025-12-29 | <15.88.1 → 15.88.1; <14.99.6 → 14.99.6 | Possibility of RCE due to SSTI |
| [GHSA-cx24-w5gm-5vv9](https://github.com/frappe/frappe/security/advisories/GHSA-cx24-w5gm-5vv9) | none | medium 5.4 | 2025-12-24 | <15.91.1 → 15.91.1; <14.99.10 → 14.99.10 | Authenticated XSS via leaderboard |
| [GHSA-v4wg-gqfr-rpjm](https://github.com/frappe/frappe/security/advisories/GHSA-v4wg-gqfr-rpjm) | CVE-2025-66206 | medium 6.8 | 2025-12-01 | <15.86.0 → 15.86.0; <14.99.2 → 14.99.2 | Path traversal allowed reading certain files |
| [GHSA-mp93-8vxr-hqq9](https://github.com/frappe/frappe/security/advisories/GHSA-mp93-8vxr-hqq9) | CVE-2025-66205 | high 7.1 | 2025-12-01 | <15.86.0 → 15.86.0; <14.99.2 → 14.99.2 | Possibility of SQL Injection due to improper validations |
| [GHSA-qrq5-v93p-8xhw](https://github.com/frappe/frappe/security/advisories/GHSA-qrq5-v93p-8xhw) | none | medium | 2025-10-24 | <15.86.0 → 15.86.0; <14.99.2 → 14.99.2 | Possible LDAP injection due to unsanitised inputs |
| [GHSA-j9jr-qrpj-g855](https://github.com/frappe/frappe/security/advisories/GHSA-j9jr-qrpj-g855) | CVE-2025-62407 | medium 6.1 | 2025-10-16 | <15.83.0 → 15.83.0; <14.98.0 → 14.98.0 | Open Redirect on Login Page |
| [GHSA-mggw-6xqj-rphj](https://github.com/frappe/frappe/security/advisories/GHSA-mggw-6xqj-rphj) | CVE-2025-52048 | high 8.1 | 2025-09-04 | <15.72.0 → 15.72.0; <14.96.10 → 14.96.10 | Possibility of SQL injection due to missing validation |
| [GHSA-6rpr-2hjx-w9vp](https://github.com/frappe/frappe/security/advisories/GHSA-6rpr-2hjx-w9vp) | CVE-2025-55732 | high | 2025-08-20 | <15.74.2 → 15.74.2; <14.96.15 → 14.96.15 | Possibility of SQL Injection due to improper validations |
| [GHSA-5p8f-568f-vfq2](https://github.com/frappe/frappe/security/advisories/GHSA-5p8f-568f-vfq2) | CVE-2025-55731 | high | 2025-08-20 | <15.74.2 → 15.74.2; <14.96.15 → 14.96.15 | Possibility of Authenticated SQL Injection due to improper validations |
| [GHSA-cprh-gp85-wxvq](https://github.com/frappe/frappe/security/advisories/GHSA-cprh-gp85-wxvq) | CVE-2025-28062 | high | 2025-08-04 | <15.72.0 → 15.72.0; <14.96.10 → 14.96.10 | Account takeover via CSRF |
| [GHSA-p284-r7rh-wq7j](https://github.com/frappe/frappe/security/advisories/GHSA-p284-r7rh-wq7j) | CVE-2025-52898 | high | 2025-06-30 | <15.58.0 → 15.58.0; <14.94.3 → 14.94.3 | Account takeover via password reset token leakage |
| [GHSA-hv29-66qg-2v6p](https://github.com/frappe/frappe/security/advisories/GHSA-hv29-66qg-2v6p) | CVE-2025-52896 | high | 2025-06-30 | <15.57.0 → 15.57.0; <14.94.2 → 14.94.2 | Authenticated XSS via data import |
| [GHSA-mhj8-jfhf-mcw9](https://github.com/frappe/frappe/security/advisories/GHSA-mhj8-jfhf-mcw9) | CVE-2025-52895 | high | 2025-06-30 | <15.58.0 → 15.58.0; <14.94.3 → 14.94.3 | Possibility of SQL injection due to improper validations |
| [GHSA-6phg-4wmq-h5h3](https://github.com/frappe/frappe/security/advisories/GHSA-6phg-4wmq-h5h3) | CVE-2025-30217 | medium | 2025-03-26 | <14.93.2 → 14.93.2; <15.55.0 → 15.55.0 | Possibility of SQL injection due to improper validations |
| [GHSA-3hj6-r5c9-q8f3](https://github.com/frappe/frappe/security/advisories/GHSA-3hj6-r5c9-q8f3) | CVE-2025-30212 | medium | 2025-03-25 | <14.89.0 → 14.89.0; <15.51.0 → 15.51.0 | Possibility of SQL injection due to improper validations |
| [GHSA-qrv3-jc3h-f3m6](https://github.com/frappe/frappe/security/advisories/GHSA-qrv3-jc3h-f3m6) | CVE-2025-30214 | high | 2025-03-25 | <14.89.0 → 14.89.0; <15.51.0 → 15.51.0 | Information disclosure leading to account takeover |
| [GHSA-v342-4xr9-x3q3](https://github.com/frappe/frappe/security/advisories/GHSA-v342-4xr9-x3q3) | CVE-2025-30213 | high | 2025-03-25 | <14.91.0 → 14.91.0; <15.52.0 → 15.52.0 | Possibility of Remote Code Execution due to improper validation |
| [GHSA-gjqf-v2f6-962h](https://github.com/frappe/frappe/security/advisories/GHSA-gjqf-v2f6-962h) | none | high | 2024-12-17 | <15.41.0 → 15.41.0; <14.81.4 → 14.81.4 | Privilege escalation via document action |
| [GHSA-7g27-q225-j894](https://github.com/frappe/frappe/security/advisories/GHSA-7g27-q225-j894) | CVE-2024-34074 | medium 6.1 | 2024-05-09 | <=15.25.0 → 15.26.0; <=14.73.0 → 14.74.0 | Open redirect on login page |
| [GHSA-fxfv-7gwx-54jh](https://github.com/frappe/frappe/security/advisories/GHSA-fxfv-7gwx-54jh) | CVE-2024-24813 | critical | 2024-03-20 | <=14.63.0 → 14.64.0 | SQL Injection from reporting logic |
| [GHSA-hq5v-q29v-7rcw](https://github.com/frappe/frappe/security/advisories/GHSA-hq5v-q29v-7rcw) | CVE-2024-27105 | high 8.1 | 2024-03-20 | <15.16.0 → 15.16.0; <14.66.3 → 14.66.3 | File Permissions can by bypassed using certain endpoints |
| [GHSA-v248-pv3c-jvgw](https://github.com/frappe/frappe/security/advisories/GHSA-v248-pv3c-jvgw) | none | medium 4.3 | 2024-02-06 | <15.3.0 → 15.4.0; <14.57.0 → 14.58.0 | HTML injection in printview |
| [GHSA-7p3m-h76m-hg9v](https://github.com/frappe/frappe/security/advisories/GHSA-7p3m-h76m-hg9v) | CVE-2024-24812 | medium | 2024-02-06 | <15.5.0 → 15.5.0; <14.59.0 → 14.59.0 | Frappe Authenticated Reflected Cross site scripting (XSS) in portal pages |
| [GHSA-v3vh-7qx4-f582](https://github.com/frappe/frappe/security/advisories/GHSA-v3vh-7qx4-f582) | none | medium 4.9 | 2023-12-18 | <=14.58.0 → 14.59.0; <=15.4.1 → 15.5.0 | frappe.flags.in_safe_exec can become False while executing a Server Script |
| [GHSA-439c-3956-r8q7](https://github.com/frappe/frappe/security/advisories/GHSA-439c-3956-r8q7) | CVE-2023-51769 | medium | 2023-12-11 | <14.49.0 → 14.49.0 | Cross-Site Scripting (XSS) Attack on exceptions and Blog Page |
| [GHSA-j2w9-8xrr-7g98](https://github.com/frappe/frappe/security/advisories/GHSA-j2w9-8xrr-7g98) | CVE-2023-46127 | medium 4.3 | 2023-10-21 | <14.49.0 → 14.49.0 | Possible HTML injection by any Desk user |
| [GHSA-53wh-f67g-9679](https://github.com/frappe/frappe/security/advisories/GHSA-53wh-f67g-9679) | CVE-2023-41328 | medium 4.2 | 2023-09-06 | <13.46.1 → 13.46.1; <14.20.0 → 14.20.0 | Possibility of limited SQL injection due to insufficient validation |
| [GHSA-4jj9-5vgc-gc4j](https://github.com/frappe/frappe/security/advisories/GHSA-4jj9-5vgc-gc4j) | none | low | 2023-08-28 | <14.31.0 → 14.31.0; 13.52.0 → 13.52.0 | Possible HTML Injection attack |
| [GHSA-whww-ggp5-r2xq](https://github.com/frappe/frappe/security/advisories/GHSA-whww-ggp5-r2xq) | none | medium | 2023-08-28 | <13.22.0 → 13.22.0 | Improper Authorization while renaming docs |
| [GHSA-38fg-mjcm-3hc6](https://github.com/frappe/frappe/security/advisories/GHSA-38fg-mjcm-3hc6) | none | medium | 2023-08-17 | >14.0.0,<14.45.0 → 14.45.0 | Error logs could potentially leak secrets |
| [GHSA-wp7j-3w22-93j6](https://github.com/frappe/frappe/security/advisories/GHSA-wp7j-3w22-93j6) | none | medium 4.8 | 2023-07-12 | <13.46.1 → 13.46.1; <14.20.0 → 14.20.0 | html2text is not safe on user input |
| [GHSA-7xv4-ggpj-g48q](https://github.com/frappe/frappe/security/advisories/GHSA-7xv4-ggpj-g48q) | none | medium 5.9 | 2023-02-22 | <13.32.0 → 13.32.0 | Weak authentication when accessing print view using key |
| [GHSA-f939-v9q6-j3wg](https://github.com/frappe/frappe/security/advisories/GHSA-f939-v9q6-j3wg) | none | high 8.5 | 2023-02-22 | <13.46.3 → 13.46.3; <14.21.1 → 14.21.1 | Improper Access Control for Email Templates |

## Appendix B. All published frappe/lms advisories

Same source and order.

| GHSA | CVE | Severity | Published | Affected → fixed | Summary |
|---|---|---|---|---|---|
| [GHSA-mxmr-h28h-frm8](https://github.com/frappe/lms/security/advisories/GHSA-mxmr-h28h-frm8) | none | medium 4.3 | 2026-11-20 | <2.67.0 → 2.67.0 | Unauthorised passing quiz results via duplicate answer rows |
| [GHSA-hq73-77cr-mqqr](https://github.com/frappe/lms/security/advisories/GHSA-hq73-77cr-mqqr) | none | medium 5.3 | 2026-11-20 | <2.67.0 → 2.67.0 | Unauthorised disclosure of closed job opportunities to unauthenticated users |
| [GHSA-xh3q-jv6v-wf2m](https://github.com/frappe/lms/security/advisories/GHSA-xh3q-jv6v-wf2m) | none | high 7.7 | 2026-11-20 | <2.67.0 → 2.67.0 | Arbitrary file read via path traversal in course export |
| [GHSA-6627-fwv8-cxcw](https://github.com/frappe/lms/security/advisories/GHSA-6627-fwv8-cxcw) | none | medium 6.1 | 2026-11-20 | <2.67.0 → 2.67.0 | Reflected XSS via the invite code on the sign-up page |
| [GHSA-gg7r-37mg-gfvw](https://github.com/frappe/lms/security/advisories/GHSA-gg7r-37mg-gfvw) | none | medium 4.3 | 2026-11-20 | <2.67.0 → 2.67.0 | Unauthorised disclosure of user email addresses via profile details |
| [GHSA-v84c-r2f2-hhf4](https://github.com/frappe/lms/security/advisories/GHSA-v84c-r2f2-hhf4) | none | medium 5.4 | 2026-11-20 | <2.66.0 → 2.66.0 | Unauthorised enrollment in paid content without payment |
| [GHSA-3hg7-7gh5-c49x](https://github.com/frappe/lms/security/advisories/GHSA-3hg7-7gh5-c49x) | none | medium 4.3 | 2026-11-20 | <2.66.0 → 2.66.0 | Paid content sold below its price due to an inverted fixed-amount coupon discount |
| [GHSA-6459-9m4c-jxhc](https://github.com/frappe/lms/security/advisories/GHSA-6459-9m4c-jxhc) | CVE-2026-75582 | high 7.1 | 2026-11-20 | <2.65.0 → 2.65.0 | Unauthorised modification of other evaluators' evaluations and certificates via the document API |
| [GHSA-q8rw-p4r7-2wm7](https://github.com/frappe/lms/security/advisories/GHSA-q8rw-p4r7-2wm7) | none | high 8.1 | 2026-11-20 | <2.65.0 → 2.65.0 | Arbitrary directory deletion via path traversal in course import |
| [GHSA-mwf8-hq3p-56gh](https://github.com/frappe/lms/security/advisories/GHSA-mwf8-hq3p-56gh) | none | medium 6.5 | 2026-11-20 | <2.65.0 → 2.65.0 | Unauthorised access to other users' private files via file references |
| [GHSA-wv3v-72xq-xv2h](https://github.com/frappe/lms/security/advisories/GHSA-wv3v-72xq-xv2h) | none | medium 4.3 | 2026-11-20 | <2.65.0 → 2.65.0 | Unauthorised lesson completion without meeting prerequisites |
| [GHSA-9vv2-7wh5-vwj5](https://github.com/frappe/lms/security/advisories/GHSA-9vv2-7wh5-vwj5) | none | medium 6.5 | 2026-11-20 | <2.65.0 → 2.65.0 | Denial of service via unbounded archive extraction by course authors |
| [GHSA-v77j-fmhh-p36q](https://github.com/frappe/lms/security/advisories/GHSA-v77j-fmhh-p36q) | none | medium 5.3 | 2026-11-20 | <2.65.0 → 2.65.0 | Unauthorised disclosure of dashboard chart data to unauthenticated users |
| [GHSA-p3mm-49f3-vrc4](https://github.com/frappe/lms/security/advisories/GHSA-p3mm-49f3-vrc4) | none | medium 5.4 | 2026-11-20 | <2.65.0 → 2.65.0 | Unauthorised coupons for other authors' courses by Course Creators |
| [GHSA-2x4m-rmhx-8636](https://github.com/frappe/lms/security/advisories/GHSA-2x4m-rmhx-8636) | none | medium 5.3 | 2026-11-20 | <2.64.0 → 2.64.0 | Unauthorised disclosure of unpublished content to unauthenticated users |
| [GHSA-cxh4-rpw7-vjj5](https://github.com/frappe/lms/security/advisories/GHSA-cxh4-rpw7-vjj5) | none | medium 4.3 | 2026-11-20 | <2.64.0 → 2.64.0 | Unauthorised disclosure of inaccessible quizzes and their correct answers |
| [GHSA-w962-2q8h-qrxj](https://github.com/frappe/lms/security/advisories/GHSA-w962-2q8h-qrxj) | none | medium 6.5 | 2026-11-20 | <2.64.0 → 2.64.0 | Unauthorised modification of other authors' courses by Course Creators |
| [GHSA-4fc6-rhm3-jxgw](https://github.com/frappe/lms/security/advisories/GHSA-4fc6-rhm3-jxgw) | none | high 7.1 | 2026-11-20 | <2.64.0 → 2.64.0 | Privilege escalation to Batch Evaluator role by Course Creators |
| [GHSA-jm8q-hh3m-7939](https://github.com/frappe/lms/security/advisories/GHSA-jm8q-hh3m-7939) | none | medium 5.3 | 2026-11-20 | <2.59.0 → 2.59.0 | Unauthorised access to instructor-only lesson material |
| [GHSA-v59w-22c7-wh9p](https://github.com/frappe/lms/security/advisories/GHSA-v59w-22c7-wh9p) | none | medium 6.5 | 2026-11-20 | <2.59.0 → 2.59.0 | Unauthorised recording of progress and certificates for other learners |
| [GHSA-p4fv-cwvm-xhwv](https://github.com/frappe/lms/security/advisories/GHSA-p4fv-cwvm-xhwv) | none | medium 5.4 | 2026-11-20 | <2.58.0 → 2.58.0 | Unauthorised certificate evaluation booking on behalf of another user |
| [GHSA-qqv6-p643-wg5x](https://github.com/frappe/lms/security/advisories/GHSA-qqv6-p643-wg5x) | none | critical 9.0 | 2026-11-20 | <2.58.0 → 2.58.0 | Privilege escalation via SCORM upload path traversal into other courses |
| [GHSA-j5mx-6qvv-hpv4](https://github.com/frappe/lms/security/advisories/GHSA-j5mx-6qvv-hpv4) | none | high 8.7 | 2026-11-20 | <2.57.0 → 2.57.0 | Stored XSS via unrestricted data-URI uploads in quiz answers |
| [GHSA-27xq-6q32-9v93](https://github.com/frappe/lms/security/advisories/GHSA-27xq-6q32-9v93) | none | high 8.7 | 2026-11-20 | <2.57.0 → 2.57.0 | Privilege escalation via stored XSS in learner assessment submissions |
| [GHSA-8fq3-xx6p-5wjv](https://github.com/frappe/lms/security/advisories/GHSA-8fq3-xx6p-5wjv) | none | medium 6.5 | 2026-11-20 | <2.55.0 → 2.55.0 | Unauthorised modification of other batches' evaluations and certificates via evaluator endpoints |
| [GHSA-66wf-7g3p-xpmj](https://github.com/frappe/lms/security/advisories/GHSA-66wf-7g3p-xpmj) | none | medium 6.5 | 2026-11-20 | <2.55.0 → 2.55.0 | Unauthorised coursework submission on behalf of another learner |
| [GHSA-4qff-6f3x-vhmm](https://github.com/frappe/lms/security/advisories/GHSA-4qff-6f3x-vhmm) | none | medium 6.5 | 2026-11-20 | <2.54.0 → 2.54.0 | Unauthorised disclosure of assessment answer keys via answer checking |
| [GHSA-jf2p-m4wh-hv3x](https://github.com/frappe/lms/security/advisories/GHSA-jf2p-m4wh-hv3x) | none | high 7.5 | 2026-09-18 | <2.56.0 → 2.56.0 | Unauthorised access to restricted content due to missing validation |
| [GHSA-6xm2-ww9w-65m8](https://github.com/frappe/lms/security/advisories/GHSA-6xm2-ww9w-65m8) | none | medium 6.5 | 2026-09-18 | <2.59.0 → 2.59.0 | Unauthorised modification of grading data due to missing validation |
| [GHSA-ccm8-xq6c-9fmj](https://github.com/frappe/lms/security/advisories/GHSA-ccm8-xq6c-9fmj) | none | medium 4.3 | 2026-09-16 | <2.61.0 → 2.61.0 | Unauthorised disclosure of user information due to missing validation |
| [GHSA-xvj8-v87h-68vw](https://github.com/frappe/lms/security/advisories/GHSA-xvj8-v87h-68vw) | none | medium 4.3 | 2026-09-16 | <2.61.0 → 2.61.0 | Unauthorised modification of data due to missing validation |
| [GHSA-p37x-f9gw-xp5j](https://github.com/frappe/lms/security/advisories/GHSA-p37x-f9gw-xp5j) | none | medium | 2026-08-18 | <2.52.0 → >=2.52.0 | Stored XSS in Frappe Learning |
| [GHSA-5w49-rg27-9q48](https://github.com/frappe/lms/security/advisories/GHSA-5w49-rg27-9q48) | none | medium 5.4 | 2026-08-05 | <2.53.1 → 2.53.1 | Possibility of stored XSS due to missing validation |
| [GHSA-f76v-rc7m-rxq8](https://github.com/frappe/lms/security/advisories/GHSA-f76v-rc7m-rxq8) | none | low | 2026-08-05 | <2.56.0 → >=2.56.0 | Course materials public by default |
| [GHSA-wxrc-h8qf-x3fx](https://github.com/frappe/lms/security/advisories/GHSA-wxrc-h8qf-x3fx) | CVE-2026-104788 | low | 2026-07-27 | <2.54.2 → >=2.54.2 | Certified participants endpoint exposed member email addresses |
| [GHSA-xjj9-h64v-254g](https://github.com/frappe/lms/security/advisories/GHSA-xjj9-h64v-254g) | CVE-2026-61806 | low | 2026-06-24 | <2.54.2 → >=2.54.2 | Unpublished certificate access |
| [GHSA-4566-2phx-68gh](https://github.com/frappe/lms/security/advisories/GHSA-4566-2phx-68gh) | CVE-2026-61805 | medium | 2026-06-24 | <2.54.0 → >=2.54.0 | Quiz score manipulation (REST bypass) + cross-user quiz forgery / max-attempts DoS |
| [GHSA-g5jj-q8m7-359c](https://github.com/frappe/lms/security/advisories/GHSA-g5jj-q8m7-359c) | CVE-2026-61803 | medium | 2026-06-24 | <2.52.1 → 2.52.1 | Client-controlled price allows paid-course / certificate purchase for an arbitrary amount |
| [GHSA-c4xh-2rcm-6mgc](https://github.com/frappe/lms/security/advisories/GHSA-c4xh-2rcm-6mgc) | CVE-2026-39385 | low | 2026-06-24 | <=2.51.0 → 2.52.0 | Enrollment bypass in paid courses via unrelated batch |
| [GHSA-9fqj-95wr-6hm6](https://github.com/frappe/lms/security/advisories/GHSA-9fqj-95wr-6hm6) | CVE-2026-39375 | medium | 2026-06-24 | <=2.51.0 → 2.52.0 | Stored XSS in Course Meta |
| [GHSA-3mq2-3c8v-m92j](https://github.com/frappe/lms/security/advisories/GHSA-3mq2-3c8v-m92j) | CVE-2026-54343 | critical | 2026-06-04 | <=2.51.0 → 2.52.0 | Path Traversal in SCORM File Serving |
| [GHSA-2x47-gr9q-w6fv](https://github.com/frappe/lms/security/advisories/GHSA-2x47-gr9q-w6fv) | CVE-2026-46546 | medium | 2026-05-15 | <2.48.0 → =>2.48.0 | HTML injection in user-controlled metadata |
| [GHSA-mxh7-g3r7-g96h](https://github.com/frappe/lms/security/advisories/GHSA-mxh7-g3r7-g96h) | CVE-2026-39405 | critical | 2026-05-15 | <=2.49.0 → 2.50.1 | Path transversal in SCORM |
| [GHSA-9573-68xq-hwrx](https://github.com/frappe/lms/security/advisories/GHSA-9573-68xq-hwrx) | CVE-2026-39415 | medium | 2026-04-07 | 2.0.0 → 2.46.0 | Client-Side Manipulation of Quiz Scores |
| [GHSA-qf5w-r34q-c7j2](https://github.com/frappe/lms/security/advisories/GHSA-qf5w-r34q-c7j2) | CVE-2026-34606 | medium | 2026-03-31 | >=2.27.0,<2.48.0 → 2.48.0 | Stored XSS in Frappe LMS |
| [GHSA-26vf-p39q-frx3](https://github.com/frappe/lms/security/advisories/GHSA-26vf-p39q-frx3) | CVE-2026-26977 | low | 2026-02-16 | 2.0.0 → 2.45.0 | Unauthorized users were able to get details of unpublished courses |
| [GHSA-3gw9-gwjm-vcq5](https://github.com/frappe/lms/security/advisories/GHSA-3gw9-gwjm-vcq5) | CVE-2026-26031 | low | 2026-02-11 | 2.0.0 → 2.45.0 | Unauthorised user was able to access the full list of batch enrolled students |
| [GHSA-78mq-3whw-69j5](https://github.com/frappe/lms/security/advisories/GHSA-78mq-3whw-69j5) | CVE-2026-23497 | low | 2026-01-14 | 2.0.0 → 2.45.0 | Stored XSS via Unsanitized Image Filename in Course and Jobs Pages |
| [GHSA-c495-qg4v-5vr7](https://github.com/frappe/lms/security/advisories/GHSA-c495-qg4v-5vr7) | CVE-2025-67734 | low | 2025-12-11 | 2.0.0 → 2.42.0 | JavaScript was being executed through the Company Website field input of Job Form |
| [GHSA-jjc4-j3hw-33h2](https://github.com/frappe/lms/security/advisories/GHSA-jjc4-j3hw-33h2) | CVE-2025-67730 | low | 2025-12-11 | 2.0.0 → 2.42.0 | HTML and JavaScript injection in description fields |
| [GHSA-2ch7-c74m-432m](https://github.com/frappe/lms/security/advisories/GHSA-2ch7-c74m-432m) | CVE-2025-66581 | low | 2025-12-05 | 2.0.0 → 2.41.0 | Missing Server-Side Authorization in Business Logic |
| [GHSA-w2gf-rchw-x6vm](https://github.com/frappe/lms/security/advisories/GHSA-w2gf-rchw-x6vm) | CVE-2025-64707 | low | 2025-11-11 | 2.0.0 → 2.41.0 | Revoking access did not show immediate effect as roles were cached |
| [GHSA-qrvv-6g7r-g3v8](https://github.com/frappe/lms/security/advisories/GHSA-qrvv-6g7r-g3v8) | CVE-2025-64705 | low | 2025-11-11 | 2.0.0 → 2.41.0 | User was able to access the submission of other students |
| [GHSA-j6h8-qg65-3fpx](https://github.com/frappe/lms/security/advisories/GHSA-j6h8-qg65-3fpx) | CVE-2025-62779 | low | 2025-10-27 | 2.0.0 → 2.40.1 | Users were able to add HTML through input fields in the Job Form |
| [GHSA-8xvv-6v89-xxgx](https://github.com/frappe/lms/security/advisories/GHSA-8xvv-6v89-xxgx) | CVE-2025-62778 | low | 2025-10-27 | 2.0.0 → 2.40.1 | Students were able to access the Quiz Form via direct URL |
| [GHSA-h6fh-7f24-f2j5](https://github.com/frappe/lms/security/advisories/GHSA-h6fh-7f24-f2j5) | CVE-2025-62158 | low | 2025-10-10 | 2.37.0 → 2.38.0 | Attachments made by students to their assignments of type Text were public |
| [GHSA-h7gh-3vq5-96jx](https://github.com/frappe/lms/security/advisories/GHSA-h7gh-3vq5-96jx) | CVE-2025-59415 | medium 4.6 | 2025-09-17 | 2.0.0 → 2.35.0 | Potential for Malicious Content upload via Profile bio field |
| [GHSA-mvxw-r9x4-3vrr](https://github.com/frappe/lms/security/advisories/GHSA-mvxw-r9x4-3vrr) | CVE-2025-55006 | medium 4.3 | 2025-08-08 | 2.0.0 → 2.34.0 | Potential for Malicious SVG Upload in Image Upload Feature |
| [GHSA-wvq3-3wvp-6x63](https://github.com/frappe/lms/security/advisories/GHSA-wvq3-3wvp-6x63) | CVE-2023-42807 | medium 6.3 | 2023-09-20 | 1.0.0 → 1.0.0 | Frappe LMS SQL Injection Issue on People Page |
