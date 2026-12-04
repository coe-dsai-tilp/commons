# Future SWAYAM connection: compliance and architecture impact

As of 2026-12-04. This is research, not legal advice. Anything that would bind
us legally should be confirmed by a lawyer. Anything about how SWAYAM or
SWAYAM Plus would work with us should be confirmed with the relevant National
Coordinator (NC) or the SWAYAM Plus team at IIT Madras.

Each claim carries one of these labels:

- **[Official]**: from a regulation, guideline, government page or primary
  document, linked inline.
- **[Commentary]**: from law firms, the press, vendors or researchers.
- **[Judgement]**: my own reasoning or recommendation.
- **[Unverified]**: I could not check it against a primary source, or the
  sources conflict.

## Summary

- **SWAYAM is a single government-run platform, not a federation.** UGC's
  regulations define the SWAYAM platform as the IT platform built by the
  Government of India. Courses are produced through National Coordinators
  and hosted centrally. I found **no published technical specification** (no
  API, LTI, SCORM, xAPI or data-exchange standard) that lets an outside
  platform host, federate with, or feed credits into SWAYAM. **[Official,
  plus absence of evidence]**
- **The realistic future relationships** are:
  1. Our faculty or partners offer a course *on* SWAYAM through an NC. The
     course then runs on SWAYAM and its copyright goes to SWAYAM.
  2. We become a **SWAYAM Plus** course partner. The SWAYAM Plus site says
     learners "learn on the SWAYAM Plus LMS or get signed in to a partner
     LMS". That points to a single sign-on hand-off to partner platforms,
     but the hand-off specification (an SOP dated October 2025) was not
     retrievable.
  3. A university uses *our* platform for its own online degree programmes.
     That is **not** SWAYAM: the platform then needs UGC approval as a
     "non-SWAYAM platform" against Annexure IX of the UGC ODL and Online
     Programmes Regulations, 2020. Annexure IX is the most concrete published
     list of platform requirements I found.
- **Credit transfer** under the UGC SWAYAM Regulations, 2021 is between
  higher education institutions (HEIs) and SWAYAM courses only. Credits
  reach the Academic Bank of Credits (ABC) through HEIs registered on
  NAD/DigiLocker. A private platform has no direct role. **[Official]**
- **What binds us now, with or without SWAYAM**, as a private body corporate
  serving Indian users:
  - **CERT-In Directions (2022)**, in force since 27 June 2022: report
    incidents within 6 hours; keep 180 days of ICT logs within Indian
    jurisdiction; sync clocks to NIC/NPL or a traceable source; name a point
    of contact.
  - **IT Intermediary Rules** apply if we host user content such as forums.
  - **RPwD Act accessibility duties** (section 46 covers private service
    providers).
- **What binds us from about 13 May 2027:** the core obligations of the
  **DPDP Act and Rules 2025**: notice and consent, security safeguards
  including **one-year log retention**, 72-hour breach reports to the Board,
  **verifiable parental consent for under-18s**, and rights requests answered
  within 90 days. **[Official]** A January 2026 proposal to shorten parts of
  this timeline was not confirmed as notified. **[Unverified]**
- **What binds only government sites or government procurement** (it would
  matter only if we host for, or are procured by, a government body): GIGW
  3.0 in full, STQC certification, a "safe to host" audit, and
  MeitY-empanelled cloud. **[Official]**

## Recommendations

**[Judgement]** throughout. Section 3 gives the reasoning and the mapping to
`docs/architecture.md`.

**Decide now** (costly to retrofit):

1. **Host everything that holds personal data in an Indian AWS region.**
   Use ap-south-1 (Mumbai) or ap-south-2 (Hyderabad); both are
   MeitY-empanelled. This covers the EC2 instance, database, backups,
   uploads, certificates and logs.
2. **Use S3 in that region, not R2, for personal data.** R2 offers no India
   jurisdiction; its APAC placement is best-effort only. R2 stays an option
   for public, non-personal course media.
3. **Build a log pipeline now.** Logs leave the box, are kept in India for
   at least one year (this covers CERT-In's 180 days and the DPDP one-year
   rule), and are tamper-resistant. The pipeline covers:
   - origin logs that record the real client IP behind Cloudflare,
   - Cloudflare logs pushed to S3 in India,
   - SSM session logs and AWS CloudTrail.
4. **Sync clocks with chrony to NIC/NPL NTP servers, or a source traceable
   to them.** This adds outbound UDP 123 to the allowed connections.
5. **Settle identity and the data model:**
   - never collect or store Aadhaar numbers;
   - optional, verifiable APAAR/ABC ID fields;
   - legal name and date of birth that lock once a certificate is issued;
   - a date of birth or age flag, so that minors can be identified;
   - an identity layer that can speak OIDC, for later federation.
6. **Keep a consent and notice ledger from the first user:** notice
   version, purposes, timestamps and withdrawals.
7. **Decide whether under-18 learners are in scope.** If they are, plan for
   verifiable parental consent and no behavioural tracking of children by
   May 2027.
8. **Set content production standards now:** captions and transcripts for
   every video, WCAG 2.1 AA, and licence and provenance metadata for every
   asset. Retrofitting these onto a recorded catalogue is the most
   expensive item on this list.

**Design to allow:** LTI 1.3 and content export (SCORM, Common Cartridge
or OLX); credit and NCrF fields; separate internal and end-term
assessment; proctoring hooks; DigiLocker and APAAR integration through a
partner HEI; a consent-manager hook; a payment gateway; a forum grievance
workflow; and a Cloudflare setup that can be switched to India-only TLS
termination or removed.

**Can wait:** GIGW/STQC certification, MeitY empanelment of our own
service, Aadhaar authentication (avoid it), Significant Data Fiduciary
duties, UGC non-SWAYAM platform approval, and high availability.

**Process items, not architecture, but due before launch:**

- register a CERT-In point of contact;
- write an incident runbook that meets the 6-hour CERT-In and 72-hour DPDP
  deadlines;
- name a DPDP contact person;
- commission a security assessment (VAPT) by a CERT-In-empanelled auditor.

## 1. What are SWAYAM's compliance requirements?

### 1.1 How SWAYAM is organised

- **SWAYAM** ("SWAYAM Central", swayam.gov.in) is the Ministry of
  Education's MOOC platform. The SWAYAM site says it was developed by the
  Ministry of Education and NPTEL, IIT Madras, with help from Google and
  Persistent Systems ([about](https://swayam.gov.in/about)). **[Official]**
- A 2019 IIT Madras tender sought a cloud PaaS to host the "SWAYAM 2.0
  central application". It named Persistent as the application service
  provider and required migrating about 30 lakh users
  ([tender](https://tenders.iitm.ac.in/sites/default/files/Open%20Tender%20-%20NPTEL%20-%20SWAYAM.pdf)).
  SWAYAM is one central application, not a federation of LMSs.
  **[Official]**
- **Governance.** A SWAYAM Board, chaired by the Secretary (Higher
  Education), sets policy. This includes "accepting the content from
  foreign/private institutions/universities". A SWAYAM Academic Board sets
  quality standards. Both are described in the 2017 revised guidelines,
  which are appended to the
  [MHRD MOOC guidelines (AICTE copy)](https://aicte.gov.in/sites/default/files/MHRD%20moocs%20guidelines%20updated.pdf).
  **[Official]**
- **National Coordinators** produce and oversee courses by sector.
  - For higher education, UGC's July 2026 letter to HEIs names UGC, CEC,
    NPTEL, IGNOU, IIM Bangalore, AICTE, NITTTR and Institutions of National
    Importance
    ([UGC letter, 3 July 2026](https://www.ugc.gov.in/pdfnews/2912065_Letter-SWAYAM-MOOCs-July-Semester-2026.pdf)).
    **[Official]**
  - NCERT and NIOS cover school levels (classes 9 to 12) under the 2017
    guidelines. **[Official]**
  - A Central University of Punjab compendium lists ten NCs and gives
    AICTE's sector as "self-paced and international courses"
    ([compendium](https://cdnc.heyzine.com/flip-book/pdf/5fedca5b9054644373043a79e97f7e59e717bdeb.pdf)).
    This compendium is a university publication, not a Ministry one.
    **[Commentary]**
- **SWAYAM Plus** was launched on 27 February 2024 for industry-relevant,
  employability-focused courses. It is "implemented through the Indian
  Institute of Technology Madras"
  ([SWAYAM Plus](https://swayamplus.education.gov.in/),
  [IIT Madras release](https://www.iitm.ac.in/happenings/press-releases-and-coverages/education-minister-launches-swayam-plus-platform-enhanced)).
  **[Official]**
- **Which documents are current.**
  - The **SWAYAM Guidelines 2024** were approved by the SWAYAM Board on
    5 March 2024, according to search snippets of the cover letter. The
    official PDF on swayam.inflibnet.ac.in now returns HTTP 404, so **I
    could not read the 2024 text.** **[Unverified]**
  - Everything below that cites "the guidelines" therefore uses the 2016
    MHRD guidelines and the 2017 revision. Where the 2024 version differs,
    it wins.
  - The UGC regulations of 2021 are still the ones UGC cites in July 2026.
    **[Official]**

### 1.2 Possible relationships, and who is eligible

The word **"host"** in SWAYAM documents means a **Host Institution**: the
institution of the course coordinator, which examines and certifies. It
does not mean a hosting platform
([UGC Regs 2021, reg. 3(1)(j)](https://www.legitquest.com/act/university-grants-commission-credit-framework-for-online-learning-courses-through-study-webs-of-active-learning-for-young-aspiring-minds-regulations-2021/CB8E)).
**[Official]**

| Relationship | What it means | Who is eligible | Published technical requirement on our platform? |
|---|---|---|---|
| A. Offer a course on SWAYAM | Course built with an NC and delivered on SWAYAM | Credit courses: a course coordinator from a recognised university, INI or degree-awarding institution, with a Host Institution undertaking to examine and certify. Non-credit courses: subject specialists from the public or private sector. A private person or institution may lead only with a public co-applicant authorised to award credit, under an MoU approved by the NC or SWAYAM Board (2017 guidelines, 6.1(b), (c), (g)). **[Official]** | None. Content is produced to the NC's standards and hosted on SWAYAM. |
| B. "Host" or partner platform for SWAYAM courses | Our platform delivers SWAYAM credit courses | No published route. The UGC regulations tie credit to "the SWAYAM platform". **[Official]** | None published. |
| C. SWAYAM Plus course partner | Industry, academic, edtech or individual offering courses on SWAYAM Plus | Any organisation, institute or individual can submit an Expression of Interest. Vetting covers "industry relevance, course quality, and NCrF alignment", with review "within five working days" ([FAQ](https://swayamplus.education.gov.in/faq), [EoI](https://swayamplus.education.gov.in/eoi)). **[Official]** | Learners "get signed in to a partner LMS". The protocol, data shared and contract terms sit in an October 2025 SOP I could not retrieve. **[Unverified]** |
| D. Federate or integrate an external platform | Catalogue, SSO, results or credit exchange with SWAYAM | No published scheme. | None published. Not inferred here. |
| E. Credit transfer | HEIs accept SWAYAM credits (up to 40% per semester) | HEIs under the UGC Act that adopt the 2021 regulations ([steps, Aug 2024](https://storage.googleapis.com/swayam2_central/assets/pdf/SWAYAM%20Steps%20for%20Credit%20Transfer%20for%20univColl21%20August%202024.pdf)). **[Official]** | None on us. Records flow SWAYAM → HEI → NAD/ABC. |
| F. (Not SWAYAM) An HEI runs online degrees on our platform | UGC ODL and Online Programmes Regulations, 2020 | HEIs meeting NAAC or NIRF thresholds | Yes: UGC Technical Expert Committee approval against **Annexure IX** (section 1.3.F). **[Official]** |

### 1.3 Requirements by relationship

#### A. Offering a course on SWAYAM

**[Official]** unless marked. Sources: the 2017 revised guidelines and the
2016 guidelines (AICTE copy above), the UGC 2021 regulations, and the
credit-transfer steps.

- **Selection.** The NC advertises an Expression of Interest. An Academic
  Advisory Council and Subject Matter Expert Groups review proposals. The
  coordinator then has about 6 months to build the course.
  - The compendium describes the practice: 1 to 2 weeks of content are
    built and reviewed before the rest is funded. Recording is usually done
    at UGC EMRC studios. **[Commentary]**
- **Who may develop.** Under the UGC regulations, credit courses are
  "developed, delivered and assessed only by the course-coordinator"
  (reg. 4(2)).
- **Content standard.** The course must follow the four-quadrant approach
  (section 1.4).
  - The 2016 guidelines also require a standard MHRD template for look and
    feel, a syllabus template, pre- and post-course surveys, and a landing
    page that includes a welcome video and faculty details.
  - They also set studio-grade production specifications.
- **IP.** Content funded by the programme is SWAYAM property, and courses
  posted on SWAYAM are copyrighted to SWAYAM (section 1.6).
- **Assessment and certification:**
  - internal assessment is capped at 30%; a proctored end-term exam is
    conducted by NTA/NPTEL or, since 2024, by adopting universities;
  - the Host Institution awards marks within 4 weeks;
  - certificates are signed by the NC and the Host Institution and posted
    on SWAYAM (UGC Regs 2021, regs. 4(4) and 5).
- **Platform impact.** None directly. Our platform would simply not be the
  delivery platform for that course.

#### B. Being a host or partner platform for SWAYAM courses

- I found **no** published mechanism, tender or guideline that lets a
  third-party platform deliver SWAYAM credit courses. **[Official absence;
  my search may have missed it]**
- UGC regs. 3(1)(r) and 4(3) to 4(6) tie the course list, delivery and
  certificate posting to the SWAYAM platform. **[Official]**
- Each NC runs course delivery for its sector. For example, NPTEL courses
  are served from NPTEL's own portal. That is an internal arrangement
  between government institutions, not an open partner programme.
  **[Unverified, background knowledge]**

#### C. SWAYAM Plus partner

**[Official]**, from the SWAYAM Plus site:

- Partners apply by Expression of Interest. The form's first step asks for
  name, address, contact, website, year of establishment and sector.
- The FAQ headings cover who delivers, how credit works, partner cost,
  reconciliation and payouts, and languages. The answers are not in the
  served HTML, and the "SOP and Guideline Document" link is client-side
  only. **I could not read either.** **[Unverified]**
- The home and FAQ pages say learners "earn NCrF credit" where applicable,
  and "learn on the SWAYAM Plus LMS or get signed in to a partner LMS".
  The site lists "UGC Validated Courses".
- The SWAYAM Plus privacy policy invokes the DPDP Act and lists data
  principal rights. It does **not** say what learner data goes to partners,
  where data is stored, or what partners must do
  ([privacy policy](https://swayamplus.education.gov.in/privacy-policy)).

**[Commentary]**, from the university compendium:

- Courses with NCrF levels (credit-bearing) are generally paid; courses
  without NCrF levels are free.
- Final exams are generally online under an honour code rather than
  proctored.
- For credit, the NCrF level must match the programme: 4.5 to 5.5 and
  above for UG, 6.5 and above for PG, 8 and above for PhD.

**[Judgement]**

- A partner LMS will receive learner identity and progress data from a
  government platform. Expect contractual DPDP terms: purpose limits,
  security, breach notice and erasure.
- Also expect some form of SSO (OIDC or SAML are the likely choices) and a
  way to report completions back. None of this is published, so the
  identity layer should be able to accept an external identity provider.

#### D. Federation or integration

- **No published SWAYAM API, LTI, SCORM, xAPI or credit-exchange
  specification was found.** **[Official absence]**
- Related open networks exist but are **not** SWAYAM.
  - ONEST is a Beckn-based "Open Network for Education and Skilling"
    with a public specification
    ([ONEST spec](https://github.com/ONEST-Network/ONEST-Specification),
    [DSEP](https://github.com/beckn/DSEP-Specification)). **[Official for
    ONEST]**
  - I found no evidence that SWAYAM or SWAYAM Plus consume ONEST.
    **[Unverified]**
- ABC/NAD has an institution-facing flow, and a CAG circular mentions APIs
  for creating and verifying APAAR IDs. Those APIs are for registered
  institutions; I found no public specification (see section 1.5).
  **[Commentary/Unverified]**

#### E. Credit transfer for institutions

- **Source:** the UGC (Credit Framework for Online Learning Courses through
  SWAYAM) Regulations, 2021, notified 25 March 2021, superseding the 2016
  regulations ([text](https://www.legitquest.com/act/university-grants-commission-credit-framework-for-online-learning-courses-through-study-webs-of-active-learning-for-young-aspiring-minds-regulations-2021/CB8E)).
  UGC still cites them in July 2026. **[Official]**
  - I found no newer notified version. A Careers360 report says a
    parliamentary panel proposed a 20% mandatory minimum. **[Commentary]**
- **Who is bound.** Universities and colleges under UGC, and deemed
  universities (reg. 2). AICTE has its own 2016 SWAYAM credit regulation
  ([AICTE 2016](https://thc.nic.in/Central%20Governmental%20Regulations/AICTE%20(Credit%20Frame%20work%20for%20online%20learning%20courses%20through%20SWAYAM)%20Regulation%202016.pdf)).
  Press reports say AICTE also adopted the 40% limit. **[Official / Commentary]**
- **Rules:**
  - Up to 40% of courses per programme per semester may be SWAYAM courses
    (reg. 4(7)).
  - Course lists are notified by 1 June and 1 November.
  - Institutions decide within 4 weeks.
  - No university may refuse credit mobility (reg. 6(2)).
  - Institutions must amend their ordinances (reg. 7).
- **Process** ([steps, Aug 2024](https://storage.googleapis.com/swayam2_central/assets/pdf/SWAYAM%20Steps%20for%20Credit%20Transfer%20for%20univColl21%20August%202024.pdf)):
  - The university sets up a SWAYAM Advisory Committee and a Nodal Officer
    who registers on SWAYAM, with UGC verifying approval documents.
  - The university can run end-term exams itself under the
    [27 Aug 2024 framework](https://www.ugc.gov.in/pdfnews/2912065_Letter-SWAYAM-MOOCs-July-Semester-2026.pdf).
    The Nodal Officer then uploads marks out of 70 to SWAYAM, and the
    university must make sure marks show up in students' ABC accounts.
  - Otherwise NTA/NPTEL run the exams and the certificate goes to the
    Controller of Examinations.
  - The pass mark is 40% (12/30 internal, 28/70 end-term). **[Official]**
  - The compendium says 50%. **[Commentary, conflicts]**
- **Our role.** None directly.
  - Some universities also accept Coursera or Udemy credits under their own
    statutes. That is outside these regulations (Careers360, April 2026).
    **[Commentary]**
  - A university could do the same for our courses, but that is the
    university's academic decision. It is not a SWAYAM credit.
    **[Judgement]**

#### F. Related but not SWAYAM: an HEI's online degrees on our platform

This matters if a partner university wants to run UGC-recognised online
programmes on our platform.

**Source:** the
[UGC (ODL and Online Programmes) Regulations, 2020](https://www.legitquest.com/act/university-grants-commission-open-and-distance-learning-programmes-and-online-programmes-regulations-2020/CB92)
(Gazette 4 September 2020; amended in 2022 and 2024 per the
[UGC regulations page](https://www.ugc.gov.in/regulations)). **[Official]**

- **Platform approval.** Delivery must be on SWAYAM or on a platform
  "duly approved by the Commission on the recommendation of the Technical
  Expert Committee", broadly complying with **Annexure IX**
  (reg. 13(1)(C)(iv)).
- **Annexure IX, Part I (features):**
  - role-based authentication, profiles, dashboards and activity
    analytics;
  - an **API for integration with external apps and tools**;
  - all file types and "e-learning formats";
  - personalised learning paths;
  - chat, forums, groups and messaging;
  - all question types;
  - access on PCs, tablets and phones;
  - "privacy controls, protected logins, secure server locations".
- **Annexure IX, Part II (assessment parameters)**, including:
  - content storage, naming the cloud provider and streaming services;
  - synchronous and asynchronous interaction;
  - adaptive learning;
  - mentoring at 1 mentor per 250 learners;
  - proctored exams: question bank, scheduling, grades, learner
    authentication;
  - plagiarism checking;
  - a payment gateway;
  - the four-quadrant approach;
  - online award of certificates and degrees;
  - security features "including IP tracking of learners";
  - scalability: maximum users and simultaneous logins;
  - the organisational set-up to run the platform.
- **Text checked.** I read Annexure IX via LegitQuest's reproduction. The
  university-hosted copies would not load (TLS errors), and a vendor
  summary
  ([D2L](https://www.d2l.com/wp-content/uploads/2022/12/UGC-online-version-final.pdf))
  matches it. I did not confirm that the 2022 and 2024 amendments left
  Annexure IX unchanged. **[Unverified]**
- **Aadhaar.** Reg. 4(C)(iv)(a) requires learner authentication "linked to
  Aadhaar" for Indian learners. Reg. 15(C)(3) requires biometric
  attendance authentication (Aadhaar for Indians, passport for foreigners)
  in exams. This interacts with Aadhaar restrictions (section 1.7);
  **lawyer to confirm**.
- **What Annexure IX does not say:** nothing on server location in India,
  SCORM, LTI or xAPI. **[Official absence]**

### 1.4 Content and assessment standards

**The four-quadrant approach** **[Official]**, as defined in the 2017
revised guidelines and referenced by UGC Regs 2021, reg. 3(1)(h):

1. **e-Tutorial:** video and audio, animations, simulations and virtual
   labs, "along with the transcription of the video".
2. **e-Content:** self-instructional material, e-books, case studies and
   web resources.
3. **Discussion forum:** doubts cleared "on a near real time basis" by the
   coordinator's team.
4. **Assessment:** MCQ, fill-in-the-blank, matching, short and long answer,
   quizzes, assignments and FAQs.

(The 2016 version had Web Resources as a separate quadrant and folded
forums into self-assessment.)

**Size and duration** **[Official]**, from the 2016 guidelines:

- A course is about 40 hours, including about 20 hours of video.
- A 1 to 4 credit course runs 4 to 12 weeks.
- One credit is 13 to 15 hours of learning.
- UGC Regs 2021 define 1 credit as the equivalent of 15 hours of classroom
  teaching.

The compendium's rule of thumb: about 10 modules of 40 minutes per credit,
often split into 10-minute videos. **[Commentary]**

**Assessment** **[Official]**:

- internal assessment is at most 30%; the end-term exam is proctored;
- proctoring may be human or technology-enabled, and must ensure "the
  identity of the test taker and the integrity of the test taking
  environment" (reg. 3(1)(n));
- the course coordinator announces whether the exam is online or pen and
  paper (reg. 5(3)).

Learners must pass both components; a scorecard alone is not a certificate.
**[Commentary, compendium]**

**Language and accessibility.** No SWAYAM-specific accessibility standard
was found in the documents I read. Video transcription is required, as
above. **[Official]** Accessibility law applies separately (section 1.7).

### 1.5 ABC, APAAR, DigiLocker and NCrF

- **ABC** runs on the NAD infrastructure, and DigiLocker is NAD's
  repository. Only institutions registered with NAD can join ABC.
  - UGC told HEIs to upload 2025 records with APAAR IDs to NAD-ABC by
    30 June 2026
    ([Careers360](https://news.careers360.com/ugc-education-ministry-heis-abc-platform-nad-directs-universities-colleges-vc-upload-academic-records-marksheets-june-30-apaar-id/amp),
    [PIB factsheet](https://www.pib.gov.in/FactsheetDetails.aspx?id=150693)).
    **[Official/Commentary]**
  - Credits are valid for up to 7 years (PIB factsheet). **[Official]**
- **APAAR ID** is a 12-digit lifelong academic ID that is pushed into
  DigiLocker. DigiLocker is also used for e-KYC when the ID is created
  ([MoE APAAR note](https://education.gov.in/sites/upload_files/mhrd/files/nep/APAARID.pdf),
  compendium). **[Official/Commentary]**
- On SWAYAM, learners are told to link their APAAR ID in their profile.
  Name, date of birth and APAAR ID cannot be changed after a certificate is
  issued. **[Commentary, compendium]**
- **NCrF** levels decide whether a SWAYAM Plus course counts toward a
  programme (section 1.3.C). **[Commentary]**
- **Technical integration.** I found no public API specification for ABC
  or NAD for non-institutions. The NAD resource centre publishes data
  definitions and user manuals for institutions
  ([NAD resource centre](https://nad.digilocker.gov.in/resource-center)).
  **[Official]**
- **Implication.** A private platform cannot itself deposit credits. Any
  ABC flow would go through a partner HEI's NAD account. **[Judgement]**

### 1.6 Content licensing and IP

**[Official]**, from the 2017 revised guidelines, section 9 (the 2016
guidelines, section 14, are similar):

- The course coordinator must obtain copyright clearance for third-party
  readings, images and clips, and give the NC an undertaking.
- "All contents ... developed with the funding of NMEICT will be the
  property of SWAYAM."
- "All courses and contents posted in SWAYAM will be copyrighted to
  SWAYAM."
- The coordinator may make books and other derivative materials, even
  commercially, provided "contents published in SWAYAM shall remain
  there".
- The Ministry may publish an Open Educational Resources policy.

I could not check whether the 2024 guidelines changed this. **[Unverified]**

**[Judgement]**

- A course we build and later place on SWAYAM may end up with SWAYAM
  holding copyright in the posted version.
- Keep master files and licences for our own version, record the
  provenance and licence of every asset, and avoid third-party material we
  cannot clear for all channels.
- If we choose Creative Commons for our own content, check compatibility
  with the SWAYAM copyright clause **with the NC** before submitting.

### 1.7 Indian laws and standards that would bind such a platform

"Binds us?" assumes we are a private body corporate running a platform
for learners in India. If the operator is a university or a government
body, re-check every row.

| Instrument | Binds a private platform? | Status and dates | Key obligations |
|---|---|---|---|
| **DPDP Act 2023 + DPDP Rules 2025** | **Yes**: any Data Fiduciary processing digital personal data in India. **[Official]** | Rules notified 13/14 Nov 2025 ([PIB](https://static.pib.gov.in/WriteReadData/specificdocs/documents/2025/nov/doc20251117695301.pdf)). Rule 1: Rules 1, 2, 17–21 immediately; Rule 4 (consent managers) after 1 year (**in force since Nov 2026**); Rules 3, 5–16, 22, 23 after 18 months, **about 13 May 2027** ([Rule 1](https://dpdpa.com/dpdparules/rule1.html)). A Jan 2026 proposal to shorten some timelines ([Mondaq](https://www.mondaq.com/india/data-protection/1773554/meity-plans-to-cut-short-dpdp-compliance-timeline-and-notify-cross-border-restrictions-for-sdfs)) was **not confirmed as notified**. The Oct 2026 Removal of Difficulties Order only fixed wording ([SCC Online](https://www.scconline.com/blog/post/2026/10/15/dpdp-removal-of-difficulties-order-2026/)). | Notice and consent (Rule 3). Security safeguards: encryption or masking, access control, **logs retained one year** (Rule 6(1)(e)), backups, processor contracts ([Rule 6](https://dpdpa.com/dpdparules/rule6.html)). Breach: notify affected people without delay and the Board with a **detailed report within 72 h** ([Rule 7](https://dpdpa.com/dpdparules/rule7.html)). Keep personal data, traffic data and logs **at least 1 year** for Seventh Schedule purposes (Rule 8(3), [Rule 8](https://dpdpa.com/dpdparules/rule8.html)). Rights requests answered within 90 days. Cross-border transfer allowed subject to government orders ([Rule 15](https://dpdpa.com/dpdparules/rule15.html)). Penalties up to ₹250 crore. |
| **Children's data** (DPDP s.9, Rule 10, Fourth Schedule) | **Yes** if anyone under 18 uses the platform. **[Official]** | Same 18-month date (May 2027). | Verifiable parental consent, using identity and age details already held, details provided voluntarily, or a virtual token, including via DigiLocker ([Rule 10](https://dpdpa.com/dpdparules/rule10.html)). No tracking, behavioural monitoring or targeted ads aimed at children (s.9(3)). The "educational institution" exemption covers only tracking for educational activities or children's safety ([Fourth Schedule](https://dpdpa.com/schedule/schedule4.html)). **Whether a private MOOC platform counts as an "educational institution" is unclear: lawyer.** Penalty up to ₹200 crore. |
| **CERT-In Directions, 28 Apr 2022** (s.70B(6) IT Act) | **Yes**: "service providers, intermediaries, data centres, body corporate and Government organisations". **[Official]** | In force since 27 June 2022 ([directions](https://www.cert-in.org.in/PDF/CERT-In_Directions_70B_28.04.2022.pdf)). | (i) Sync clocks to NIC/NPL NTP or traceable servers; multi-geography entities may use another accurate source that does not deviate from them. (ii) Report Annexure I incidents **within 6 hours**. (iii) Name a point of contact. (iv) Keep **logs of all ICT systems for a rolling 180 days within Indian jurisdiction**. The May 2022 FAQs reportedly allow logs abroad if a copy stays in India ([AZB](https://www.azbpartners.com/bank/cert-in-directions/)) **[Commentary]**. (v) Subscriber KYC rules apply only to data centres, VPS, cloud and VPN providers. |
| **CERT-In Cyber Security Audit Policy Guidelines v1.0, 25 Jul 2025** | **Unclear.** The text binds empanelled auditors and auditee entities "covered under the relevant provisions". It applies to public and private organisations "required to or are seeking to" evaluate their posture, and says auditees "are expected to" audit all ICT systems "at least once a year" ([copy](https://it.delhi.gov.in/sites/default/files/IT/generic_multiple_files/comprehensive.pdf)). **[Official]** The press calls it mandatory for private firms. **[Commentary]** | In force. | Annual comprehensive audit by a CERT-In-empanelled auditor; auditors report metadata to CERT-In. **Lawyer to confirm** whether we are "covered". |
| **IT (Intermediary) Rules 2021, as amended Feb 2026** | **Yes** if we host user-generated content (forums, peer review). **[Official]** | 2026 amendment in force 20 Feb 2026 ([Khaitan](https://khaitanco.com/sites/default/files/2026-02/ERGO%20-%20IT%20Rules%20Amendment%20-%2016%20February%202026.pdf)). | Grievance officer; shorter takedown windows (reported as 3 h for lawful orders, 2 h for intimate imagery, 7 days for grievances); labelling of AI-generated audio-visual content. **[Commentary on exact scope]** |
| **IT Act s.43A + SPDI Rules 2011** | **Yes**, until replaced by DPDP. | The DPDP Act s.44(2) omits s.43A when the rest of the Act commences. **[Unverified, from memory]** | "Reasonable security practices", for example ISO 27001. |
| **RPwD Act 2016 + Rules (Rule 15, IS 17802 from 2023)** | **Yes**: s.46 covers service providers "whether public or private". A 2022 Chief Commissioner order applied it to a private health platform ([Vidhi](https://vidhilegalpolicy.in/blog/towards-disability-inclusion-making-private-service-providers-accountable/)). **[Official / Commentary]** | 2023 amendment added IS 17802 for ICT ([SCC Online](https://www.scconline.com/blog/post/2023/05/12/ministry-of-social-justice-and-empowerment-notified-rights-of-persons-with-disabilities-amendment-rules-2023-legal-news/)). A **draft 2026 amendment**, following *Rajive Raturi* (SC, 8 Nov 2024), would make standards mandatory with a 2-year window; it was **not final** when found ([IndiaLaw](https://www.indialaw.in/blog/regulatory/rpwd-amendment-rules-2026/)). | Accessible web and ICT. Rule 15 points to GIGW for websites (effectively WCAG 2.1 AA) and to IS 17802 for ICT. **[Unverified exact wording of Rule 15]** |
| **GIGW 3.0** | **No**, unless the site is a government site. It covers websites and apps of central and state ministries, departments, PSUs, autonomous bodies and local administrations ([scope](https://guidelines.india.gov.in/scope-and-objective/)). **[Official]** | Current. | WCAG 2.1 AA; STQC CQW certification; a "safe to host" certificate from a CERT-In or STQC empanelled auditor, NIC or STQC before production hosting; a CERT-In cybersecurity chapter. |
| **MeitY cloud empanelment (MeghRaj)** | **No.** It governs government procurement of cloud. **[Official]** | AWS is empanelled for **Mumbai and Hyderabad**, via AWS India ([AWS](https://aws.amazon.com/compliance/MeitY/)). **[Official, vendor page]** | Only matters if a government body procures or hosts with us. |
| **Data localisation** | **No general rule** for a private edtech platform. DPDP allows transfers abroad unless restricted (Rule 15); Significant Data Fiduciaries may face localisation directions. CERT-In logs must be kept in India. **[Official]** | — | RBI payment-data storage falls on payment system operators, not on us as a merchant. **[Unverified]** |
| **Aadhaar** | **Restricted.** Since the Jan 2025 Good Governance amendment, private entities may run Aadhaar authentication only with MeitY approval on UIDAI's recommendation ([UIDAI](https://uidai.gov.in/images/Press_Release-Aadhaar_Authentication_Good_Governace.pdf), [SOP](https://www.uidai.gov.in//images/SOP_Application_form_Template_of_letters_for_Private_entities_11032025.pdf)). **[Official]** | In force. | Storing full Aadhaar numbers needs an **Aadhaar Data Vault** with a dedicated HSM ([ADV FAQ, Nov 2025](https://www.uidai.gov.in/images/FAQs_Aadhaar_Data_Vault_03112025_v10.pdf)). This conflicts with the UGC ODL/Online regulations' Aadhaar-linked authentication (section 1.3.F): **lawyer**. |

Payments, consumer protection and tax laws were not researched.

## 2. What the web says (commentary and experience)

Reliability: these are news reports, university handbooks, academic
abstracts, law-firm notes and vendor pages. The university compendium is
useful practice guidance but not authoritative. Law-firm notes are good on
the law but often written to sell compliance work. I read news and
compendium items in full; academic papers mostly as abstracts.
**[Commentary]** throughout.

**Institutions' experience with credit transfer**
([Careers360, 3 Apr 2026](https://news.careers360.com/swayam-nptel-portal-ugc-online-mooc-course-university-credit-transfer-coursera-udemy-few-takers-nta-naac-du-manav-rachna-higher-ed/amp)):

- 415 universities adopted the framework, but a parliamentary panel said
  actual use is unclear.
- Participation ranges from under 1% (Mody University) to 15–20%
  (Kumaun University).
- Pitfalls named:
  - no NTA exam centre nearby (Nagaland);
  - syllabus mapping is hard outside STEM;
  - most courses are only in English or Hindi;
  - results can be delayed by exam timing;
  - learners need constant mentoring;
  - faculty opposed it at Delhi University over workload.
- The panel recommended a 20% minimum from 2026–27, flagging
  non-compliance in NAAC, and 500 courses in each of the 22 scheduled
  languages by 2028.

**Practical pitfalls for learners and institutions** (CU Punjab
compendium):

- Profile name, date of birth and APAAR ID are frozen once a certificate is
  issued.
- Internal and proctored components must be passed separately.
- Registration servers get "overwhelmed" near deadlines.
- Credits from a university-run re-exam are not "SWAYAM credits".
- The compendium also gives the pass mark as 50%, which conflicts with the
  official 40%.

**Course creators' experience**: research abstracts surfaced by search,
not read in full; for example, [Asian J. Distance Education](https://asianjde.com/ojs/index.php/AsianJDE/article/download/301/274)
and [NCERT IJET](https://journals.ncert.gov.in/IJET/article/download/497/233).
**[Unverified details]**

- Coordinators are broadly satisfied with the platform.
- They need real ICT skill to run a course.
- They struggle with time against normal teaching loads.
- One paper cites a completion rate of about 4.6%, and many learners never
  intended to earn a certificate.

**Platform history**:

- Class Central reported that SWAYAM was meant to use Open edX but went
  with a Microsoft-built platform. An official was quoted saying "All that
  appears 'free' is not always free!"
  ([Class Central](https://classcentral.com/report/?p=63911)).
- The later tender names Persistent.
- **Reading:** SWAYAM is built as a central bespoke system, which is
  consistent with having no federation standard.

**DPDP and edtech**
([LiveLaw](https://www.livelaw.in/articles/dpdp-child-data-rules-demand-edtech-platforms-555317),
[S.S. Rana](https://ssrana.in/articles/schools-coaching-centres-platforms-processing-childrens-data-are-you-compliant/),
[ORF](https://www.orfonline.org/research/governing-learner-data-risks-in-india-the-dpdp-act-and-the-case-for-edtech-specific-regulation)):

- The under-18 threshold pulls test-prep and college-prep platforms into
  scope.
- Edtech vendors probably cannot rely on the school exemption.
- Learning analytics and AI personalisation for minors are at risk because
  of the behavioural-monitoring ban.
- Sources disagree on how prescriptive the parental-verification methods
  are.
- ORF argues for edtech-specific regulation.

**CERT-In criticism**:

- The Internet Society called the NTP and logging mandates overbroad
  ([ISOC](https://www.internetsociety.org/resources/doc/2022/internet-impact-brief-india-cert-in-cybersecurity-directions-2022/)).
- Privacy commentators object to blanket 180-day logging.
- The rules still apply.

**Aadhaar**: critics say the 2025 amendment re-creates private use struck
down in *Puttaswamy*
([TechCrunch](https://techcrunch.com/2025/02/02/india-expands-aadhaar-authentication-for-businesses-raising-privacy-concerns/)).
That is another reason to avoid Aadhaar.

## 3. Do any of these requirements dictate architecture now?

### 3.1 Classification

Only CERT-In (now), the DPDP Act (May 2027) and accessibility (now, with
tightening expected) bind us regardless of SWAYAM. Everything SWAYAM-
specific is either absent or only in documents I could not read, so it
goes under "design to allow" rather than "decide now". **[Judgement]**

| Requirement | Driver | Class | Why |
|---|---|---|---|
| Personal data, backups and logs in India | CERT-In logs in India; government-facing options (MeitY); future SWAYAM Plus or HEI partners | **Decide now** | Moving databases, buckets and logs between regions later is costly. In India from day one costs nothing extra on AWS. |
| Logs ≥ 1 year, off-box, tamper-resistant, in India | CERT-In (180 d, now); DPDP Rules 6 and 8(3) (1 yr, May 2027) | **Decide now** | Logs lost with a single EC2 instance cannot be recovered. |
| Real client IP and identity in logs | CERT-In incident handling; Annexure IX "IP tracking" | **Decide now** | Behind Cloudflare the origin sees Cloudflare IPs unless configured. |
| Clock sync to NIC/NPL or traceable | CERT-In (i) | **Decide now** | Cheap; affects the outbound firewall rules. |
| No Aadhaar; optional APAAR/ABC ID | Aadhaar law; ABC ecosystem | **Decide now** | Schema and privacy notice. |
| Locked legal identity fields for certificates | SWAYAM practice; certificate integrity | **Decide now** | Retrofitting certificate integrity is messy. |
| Age or DOB capture; minors in scope or not | DPDP s.9 and Rule 10 | **Decide now** (policy); implement by May 2027 | Drives consent flows, analytics and AI features. |
| Consent and notice ledger | DPDP s.5, s.6; Rule 3 | **Decide now** | Past consent cannot be reconstructed later. |
| Captions, transcripts, WCAG 2.1 AA, asset licence metadata | RPwD; SWAYAM e-Tutorial "transcription"; IP clauses | **Decide now** (content standards) | Retrofitting a recorded catalogue is expensive. |
| Encryption at rest and in transit; processor contracts (Cloudflare, AWS) | DPDP Rule 6 | **Decide now** (cheap) | Defaults on AWS; agreements to sign. |
| Cloudflare TLS termination location | DPDP allows transfer; possible future India-only demands | **Design to allow** | Keep a path to Regional Services (India) or removal of Cloudflare. |
| LTI 1.3, OIDC SSO, content export (SCORM/CC/OLX), REST API | Annexure IX API; SWAYAM Plus partner LMS hand-off (unpublished) | **Design to allow** | No published SWAYAM spec; choose components that support these. |
| Credit, NCrF and assessment split in the data model | UGC regs (30/70), NCrF | **Design to allow** | Fields, not systems. |
| Proctoring, payment gateway, plagiarism checks | Annexure IX; SWAYAM exams | **Design to allow** | Only for credit-bearing use. |
| DigiLocker / APAAR / NAD integration | ABC via HEIs | **Design to allow** | Through a partner HEI. |
| Breach and incident workflow (6 h, 72 h) | CERT-In, DPDP | **Decide now** (process) | Needs alerting and contacts. |
| Forum moderation and grievance workflow | IT Rules | **Design to allow** | Needed once forums go live. |
| Annual VAPT by an empanelled auditor | CERT-In audit guidelines (unclear scope) | **Can wait** until before launch | Good practice; mandatory scope unclear. |
| GIGW, STQC, "safe to host", MeitY empanelment | Government sites only | **Can wait** | Only if hosting for government. |
| High availability, multi-AZ | Annexure IX "scalability"; exam peaks | **Can wait** | No rule requires HA. |
| Significant Data Fiduciary duties, localisation orders | DPDP s.10, Rule 13 | **Can wait** | Unlikely to apply. |

### 3.2 Concrete changes against `docs/architecture.md`

**[Judgement]** unless marked. Suggested edits; none were made to that
file.

**Cloud provider and region**

- Pin the VPC, EC2, EBS, S3, backups, CloudWatch/CloudTrail and SSM to
  **ap-south-1 (Mumbai)** or **ap-south-2 (Hyderabad)**. Both are
  MeitY-empanelled for AWS India. **[Official, vendor page]**
- Add a short "Data residency" section: personal data, backups and logs
  stay in India, with a copy of all ICT logs in India.
- If a government relationship ever needs MeitY-empanelled cloud, check
  that our AWS contract is with AWS India. **[Unverified]**

**Single EC2 instance**

- Acceptable for now; no requirement found dictates HA.
- Logs and backups must not live only on the instance. Ship logs
  continuously; snapshot EBS and dump the DB to S3 in-region (this resolves
  the proposed "backups" edge).
- Record capacity limits. Annexure IX asks for "maximum users and
  simultaneous logins" if an HEI ever seeks UGC approval.
- If the platform is Open edX with MySQL, MongoDB and Redis
  (`competitor-survey.md`), "DB Server" becomes several stores. Each needs
  encryption at rest, backup and logging.

**Cloudflare in front: TLS termination and logs**

Today TLS terminates at whichever Cloudflare data centre is nearest. That
may be outside India for some Indian users. Cloudflare then sees decrypted
learner traffic, so it is a **DPDP Data Processor**: sign Cloudflare's DPA.

Legally this is allowed now, because DPDP permits transfers abroad absent a
restriction. **[Official]**

Options if India-only decryption is ever required:

- **Regional Services (India)** restricts decryption and inspection to
  Indian data centres ([region support](https://developers.cloudflare.com/data-localization/region-support/),
  [blog](https://blog.cloudflare.com/regional-services-comes-to-apac/)).
  **[Official]** It is part of the Data Localization Suite, which I believe
  is an Enterprise add-on. **[Unverified]**
- **Customer Metadata Boundary**, which keeps logs and analytics in a
  region, is **not available for India**. Cloudflare's own logs and
  analytics therefore stay outside India. **[Official]**

To make the swap or removal cheap:

- Use a **publicly trusted certificate at the origin** (for example ACME via
  Caddy), not only a Cloudflare Origin CA certificate.
- Enforce "Cloudflare only" with authenticated origin pulls (mTLS) plus a
  security group limited to Cloudflare IP ranges.
- Keep application logic out of Workers.

Logs:

- At the origin, log the real client IP from `CF-Connecting-IP`, trusting
  that header only from Cloudflare ranges.
- **Push Cloudflare HTTP and firewall logs (Logpush) to S3 in India** so a
  copy of edge logs is held in India. Cloudflare's docs now list Logpush on
  all plans, but which fields are available depends on the plan
  ([Logpush](https://developers.cloudflare.com/logs/logpush/)). Check our
  plan. **[Unverified for our plan]**
- Add "Cloudflare → S3 (Logpush)" to the allowed connections table.

**Object storage: R2 or S3**

- R2 has jurisdictions only for EU, FedRAMP and US. Its `apac` location
  hint is "best effort and not a guarantee"
  ([R2 data location](https://developers.cloudflare.com/r2/reference/data-location/)).
  **[Official]**
- So use **S3 in the Indian region** for anything personal: uploads,
  submissions, proctoring media, certificates, exports, backups and logs.
- R2 remains an option for public, non-personal course media, if egress
  cost matters.
- Turn on default encryption (SSE-KMS) and block public access.
- Use **S3 Object Lock (governance mode) or versioning with lifecycle
  rules** on the log bucket for about 13 months, then expire to respect
  storage limitation.
- On uploads: signed URLs are fine. Turn on S3 data-event logging
  (CloudTrail) so direct uploads still leave an audit trail.

**Log retention: answers "where are logs kept?"**

- Keep application logs, reverse-proxy logs, auth and admin events, DB
  audit logs, Cloudflare logs, CloudTrail and SSM session logs.
- Retain them for **at least 365 days** (CERT-In 180 d now; DPDP 1 yr from
  May 2027).
- Store them in S3 in India, with restricted access.
- Do not log passwords, tokens, exam answers or full request bodies. This
  is data minimisation and also limits breach impact.

**Time sync**

- Run chrony against NIC or NPL NTP servers (or pool members traceable to
  them). Hostnames to confirm with NIC/NPL. **[Unverified]**
- Amazon Time Sync can stay as a secondary source. Whether it counts as
  "traceable" is untested. **[Unverified]**
- Add **outbound UDP 123** to the allowed connections table.
- Log in UTC with ISO 8601 timestamps.

**Outbound access: answers that open question**

Minimum outbound:

- NTP;
- AWS APIs, preferably through VPC endpoints for S3, SSM, CloudWatch Logs
  and KMS;
- an email or SMS provider for breach and consent notices;
- OS and package updates.

Later: DigiLocker/APAAR APIs through a partner HEI, a payment gateway, and
an LTI or SSO partner. Deny everything else.

**Identity**

- Use an identity layer that can act as an **OIDC/SAML relying party and
  provider**. Open edX supports third-party auth and LTI. **[Unverified]**
  This allows:
  - a future SWAYAM Plus "signed in to a partner LMS" hand-off;
  - institutional SSO for a partner HEI;
  - DigiLocker-based age or parental verification (Rule 10).
- Admin access stays on SSM with no public SSH, as proposed. Use MFA for
  all staff and keep admin roles separate.

**Consent**

- Add a consent service or tables holding: notice version, language,
  purposes, timestamp, channel, withdrawal, and parental consent evidence
  (a token reference, not the documents).
- Build a data-subject request queue with the 90-day clock.
- A consent-manager integration point (Rule 4) is optional.

**Data model**

- **User:**
  - internal ID;
  - legal name and DOB, locked once a certificate is issued, with an
    audited correction process;
  - display name;
  - age or minor flag and guardian link;
  - optional APAAR ID and ABC ID with a "verified via" field;
  - **no Aadhaar number**.
- **Course:**
  - level, credits, NCrF level and notional hours;
  - language(s);
  - quadrant tag per component;
  - host or partner institution;
  - course coordinator.
- **Asset:** licence, source, clearance status and owner.
- **Assessment:**
  - internal vs end-term components and their weights (30/70 is the
    SWAYAM default);
  - proctoring mode;
  - attempt logs with IP and time.
- **Certificate:**
  - a stable ID and verification URL;
  - credits, grade and issuer signatories;
  - export in a format a partner HEI can upload to NAD (data definitions in
    the NAD resource centre).
- **Retention:** retention class per table, plus erasure jobs that also
  cover backups on a defined schedule.

**Content standards**

- Captions and transcripts for every video (SWAYAM Quadrant I and RPwD).
- WCAG 2.1 AA for templates and authored content (GIGW reference; IS 17802).
- Four-quadrant structure, so that a course can be submitted to an NC
  without restructuring.
- Keep source masters for re-recording (the NC controls re-recording).

**APIs and interoperability**

- No SWAYAM standard exists to target. **[Official absence]**
- Prefer components with LTI 1.3 (as tool and as platform), Common
  Cartridge or SCORM import and export, a documented REST API and webhooks.
  This satisfies Annexure IX's "API integration" and "e-learning formats",
  and keeps options open for SWAYAM Plus and ONEST.

**Secrets**

- No requirement found. Use AWS Secrets Manager or Parameter Store in the
  same region, with KMS. **[Judgement]**

## Open questions

For the **National Coordinator or SWAYAM Plus (IIT Madras)**:

- Can the SWAYAM Guidelines 2024 be supplied? Did they change the IP,
  four-quadrant or eligibility rules?
- Can the SWAYAM Plus "SOP and Guideline Document" (Oct 2025) be supplied?
  - What is the partner LMS hand-off protocol (OIDC, SAML, LTI or other)?
  - What learner data is shared? How are completions reported back?
  - What do the data-processing terms, hosting or location requirements,
    accessibility and security-audit expectations, partner fees and payout
    model say?
- Can a SWAYAM course built by a private entity with a public co-applicant
  also stay available on our platform under our own licence?

For a **lawyer**:

- Are we a "body corporate" (or "service provider") under the CERT-In
  directions, given our legal form? Are we "covered" by the 2025 audit
  guidelines?
- Does a private MOOC platform qualify as an "educational institution" for
  the DPDP Fourth Schedule?
- How do the UGC ODL/Online regulations' Aadhaar-linked authentication and
  biometric exam attendance square with the Aadhaar Act and the 2025
  Good Governance rules, if an HEI partner asks for them?
- Exact text of RPwD Rule 15 as amended, and the status of the 2026 draft.
- Whether the compressed DPDP timeline proposed in January 2026 was ever
  notified.
- Copyright assignment for faculty-created content (us, the faculty member,
  the host institution, SWAYAM).

For **us**:

- Are under-18 learners in scope?
- Will credit-bearing assessment ever run on our platform? (That brings in
  proctoring, payment and Annexure IX.)
- Which Cloudflare plan? Is India-only TLS termination likely to be asked
  for?

## Sources

Primary or official:

- UGC (Credit Framework for Online Learning Courses through SWAYAM)
  Regulations, 2021: [text (LegitQuest)](https://www.legitquest.com/act/university-grants-commission-credit-framework-for-online-learning-courses-through-study-webs-of-active-learning-for-young-aspiring-minds-regulations-2021/CB8E),
  [UGC letter 2021](https://www.ugc.gov.in/pdfnews/2702581_SWAYAM_letter_for_Regulations__2021.pdf)
- UGC letter on July 2026 SWAYAM MOOCs, D.O. 1-8/2017 (SWAYAM), 3 Jul 2026:
  [PDF](https://www.ugc.gov.in/pdfnews/2912065_Letter-SWAYAM-MOOCs-July-Semester-2026.pdf)
- Steps for Adopting MOOC Courses through SWAYAM, Aug 2024:
  [PDF](https://storage.googleapis.com/swayam2_central/assets/pdf/SWAYAM%20Steps%20for%20Credit%20Transfer%20for%20univColl21%20August%202024.pdf)
- MHRD Guidelines for Development and Implementation of MOOCs (2016) and
  Revised Guidelines for developing online courses for SWAYAM (2017):
  [AICTE copy](https://aicte.gov.in/sites/default/files/MHRD%20moocs%20guidelines%20updated.pdf)
- SWAYAM Guidelines 2024 (not retrievable, HTTP 404):
  [URL](https://swayam.inflibnet.ac.in/home_assets/download/SWAYAM%20Guidelines%202024.pdf)
- AICTE (Credit Framework ... SWAYAM) Regulation 2016:
  [PDF](https://thc.nic.in/Central%20Governmental%20Regulations/AICTE%20(Credit%20Frame%20work%20for%20online%20learning%20courses%20through%20SWAYAM)%20Regulation%202016.pdf)
- SWAYAM: [about](https://swayam.gov.in/about)
- SWAYAM Plus: [home](https://swayamplus.education.gov.in/),
  [partner FAQ](https://swayamplus.education.gov.in/faq),
  [EoI](https://swayamplus.education.gov.in/eoi),
  [privacy policy](https://swayamplus.education.gov.in/privacy-policy),
  [IIT Madras launch release](https://www.iitm.ac.in/happenings/press-releases-and-coverages/education-minister-launches-swayam-plus-platform-enhanced)
- IIT Madras SWAYAM 2.0 cloud tender (2019):
  [PDF](https://tenders.iitm.ac.in/sites/default/files/Open%20Tender%20-%20NPTEL%20-%20SWAYAM.pdf)
- UGC (ODL and Online Programmes) Regulations, 2020, incl. Annexure IX:
  [text (LegitQuest)](https://www.legitquest.com/act/university-grants-commission-open-and-distance-learning-programmes-and-online-programmes-regulations-2020/CB92),
  [Annexure IX copy (not loaded)](https://www.sanskrit.nic.in/msp/upload/2023_Annexures/Annexure_IX.pdf),
  [UGC regulations list](https://www.ugc.gov.in/regulations)
- ABC, APAAR, NAD: [PIB factsheet](https://www.pib.gov.in/FactsheetDetails.aspx?id=150693),
  [MoE APAAR](https://education.gov.in/sites/upload_files/mhrd/files/nep/APAARID.pdf),
  [NAD resource centre](https://nad.digilocker.gov.in/resource-center)
- ONEST: [specification](https://github.com/ONEST-Network/ONEST-Specification),
  [DSEP](https://github.com/beckn/DSEP-Specification)
- DPDP: [PIB explainer, 17 Nov 2025](https://static.pib.gov.in/WriteReadData/specificdocs/documents/2025/nov/doc20251117695301.pdf),
  [Rules (MeitY, returned 403 to me)](https://www.meity.gov.in/static/uploads/2025/11/53450e6e5dc0bfa85ebd78686cadad39.pdf),
  [Act (MeitY)](https://www.meity.gov.in/static/uploads/2024/06/2bf1f0e9f04e6fb4f8fef35e82c42aa5.pdf).
  I read the rule text through dpdpa.com, a third-party reproduction:
  [Rule 1](https://dpdpa.com/dpdparules/rule1.html),
  [Rule 6](https://dpdpa.com/dpdparules/rule6.html),
  [Rule 7](https://dpdpa.com/dpdparules/rule7.html),
  [Rule 8](https://dpdpa.com/dpdparules/rule8.html),
  [Rule 10](https://dpdpa.com/dpdparules/rule10.html),
  [Rule 15](https://dpdpa.com/dpdparules/rule15.html),
  [Third Schedule](https://dpdpa.com/schedule/schedule3.html),
  [Fourth Schedule](https://dpdpa.com/schedule/schedule4.html),
  [Seventh Schedule](https://dpdpa.com/schedule/schedule7.html)
- CERT-In Directions, 28 Apr 2022:
  [PDF](https://www.cert-in.org.in/PDF/CERT-In_Directions_70B_28.04.2022.pdf)
- CERT-In Comprehensive Cyber Security Audit Policy Guidelines v1.0,
  25 Jul 2025: [Delhi govt copy](https://it.delhi.gov.in/sites/default/files/IT/generic_multiple_files/comprehensive.pdf)
- GIGW 3.0: [portal](https://guidelines.india.gov.in/),
  [scope](https://guidelines.india.gov.in/scope-and-objective/),
  [security](https://guidelines.india.gov.in/security-guidelines-and-attributes/),
  [STQC certification](https://stqc.gov.in/website-quality-certification-0)
- Aadhaar: [UIDAI press release](https://uidai.gov.in/images/Press_Release-Aadhaar_Authentication_Good_Governace.pdf),
  [SOP for private entities](https://www.uidai.gov.in//images/SOP_Application_form_Template_of_letters_for_Private_entities_11032025.pdf),
  [ADV FAQ](https://www.uidai.gov.in/images/FAQs_Aadhaar_Data_Vault_03112025_v10.pdf)
- Cloud and CDN vendor documentation:
  [AWS MeitY](https://aws.amazon.com/compliance/MeitY/),
  [AWS Hyderabad empanelment](https://aws.amazon.com/blogs/publicsector/accelerating-indias-digital-future-meity-empanels-aws-asia-pacific-hyderabad-region-government-workloads),
  [Cloudflare region support](https://developers.cloudflare.com/data-localization/region-support/),
  [Cloudflare Regional Services APAC](https://blog.cloudflare.com/regional-services-comes-to-apac/),
  [R2 data location](https://developers.cloudflare.com/r2/reference/data-location/),
  [Logpush](https://developers.cloudflare.com/logs/logpush/)

Commentary and secondary:

- [Compendium of SWAYAM and SWAYAM Plus Guidelines, CU Punjab](https://cdnc.heyzine.com/flip-book/pdf/5fedca5b9054644373043a79e97f7e59e717bdeb.pdf)
- [Careers360, credit transfer few takers, 3 Apr 2026](https://news.careers360.com/swayam-nptel-portal-ugc-online-mooc-course-university-credit-transfer-coursera-udemy-few-takers-nta-naac-du-manav-rachna-higher-ed/amp)
- [Careers360, ABC upload by 30 June](https://news.careers360.com/ugc-education-ministry-heis-abc-platform-nad-directs-universities-colleges-vc-upload-academic-records-marksheets-june-30-apaar-id/amp)
- [Class Central on SWAYAM platform choice](https://classcentral.com/report/?p=63911)
- [D2L summary of non-SWAYAM parameters](https://www.d2l.com/wp-content/uploads/2022/12/UGC-online-version-final.pdf)
- Research: [Asian J. Distance Education](https://asianjde.com/ojs/index.php/AsianJDE/article/download/301/274),
  [NCERT IJET](https://journals.ncert.gov.in/IJET/article/download/497/233)
- DPDP timeline: [YourStory](https://yourstory.com/2025/11/digital-personal-data-protection-dpdp-rules-2025-rollout-over-18-months),
  [Mondaq on proposed compression](https://www.mondaq.com/india/data-protection/1773554/meity-plans-to-cut-short-dpdp-compliance-timeline-and-notify-cross-border-restrictions-for-sdfs),
  [SCC Online on Removal of Difficulties Order](https://www.scconline.com/blog/post/2026/10/15/dpdp-removal-of-difficulties-order-2026/)
- Children and edtech: [LiveLaw](https://www.livelaw.in/articles/dpdp-child-data-rules-demand-edtech-platforms-555317),
  [S.S. Rana](https://ssrana.in/articles/schools-coaching-centres-platforms-processing-childrens-data-are-you-compliant/),
  [ORF](https://www.orfonline.org/research/governing-learner-data-risks-in-india-the-dpdp-act-and-the-case-for-edtech-specific-regulation)
- CERT-In: [AZB & Partners](https://www.azbpartners.com/bank/cert-in-directions/),
  [Internet Society](https://www.internetsociety.org/resources/doc/2022/internet-impact-brief-india-cert-in-cybersecurity-directions-2022/),
  [Mondaq on audit guidelines](https://www.mondaq.com/india/new-technology/1665256/what-do-cert-ins-cyber-security-audit-policy-guidelines-2025-mean-for-your-business)
- IT Rules 2026: [Khaitan](https://khaitanco.com/sites/default/files/2026-02/ERGO%20-%20IT%20Rules%20Amendment%20-%2016%20February%202026.pdf),
  [Bar & Bench](https://www.barandbench.com/news/law-policy/centre-amends-it-rules-to-regulate-ai-generated-content-takedown-timelines-reduced)
- Accessibility: [SCC Online on RPwD 2023](https://www.scconline.com/blog/post/2023/05/12/ministry-of-social-justice-and-empowerment-notified-rights-of-persons-with-disabilities-amendment-rules-2023-legal-news/),
  [IndiaLaw on draft 2026](https://www.indialaw.in/blog/regulatory/rpwd-amendment-rules-2026/),
  [Vidhi on private providers](https://vidhilegalpolicy.in/blog/towards-disability-inclusion-making-private-service-providers-accountable/)
- Aadhaar criticism: [TechCrunch](https://techcrunch.com/2025/02/02/india-expands-aadhaar-authentication-for-businesses-raising-privacy-concerns/)
