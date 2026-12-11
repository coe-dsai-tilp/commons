# Future

Things deliberately left out of the current design. Nothing here blocks the
current work. See [data-model.md](data-model.md).

- **HEI as a tenant.** Today an HEI is an Org that verifies people. Later it
  may own Courses, Runs and cohorts as a tenant.
- **Tightening approval.** Today authors hold `course_moderator` and can
  approve their own Run. Later, per Org or for credit-bearing Runs, stop
  granting it by default. No schema change.
- **ABAC.** Roles are collectors of permissions now. Later, checks gain
  attribute conditions over users and resources.
- **ID verification beyond OIDC and email.** DigiLocker, APAAR, NAD through
  HEIs, using `user_org_verification`.
- **Certificate verification.** Public verification, signing key custody, and
  behaviour after erasure. SWAYAM compliance milestone.
- **Guardian model for minors.** SWAYAM compliance milestone.
- **Forge-management service.** A platform micro-service, possibly on its own
  sub-domain, that manages a git forge for people who do not use git. The Org
  side must use the same OIDC as the platform. The basic Forgejo integration is
  already designed (api.md, Forge).
- **Grievance workflow.** Private threads in the separate forum service.
- **Item id rule.** `ccc-rrr-ii` is a platform admin setting and expected to
  change.
- **Certificate rules.** Their schema and what triggers issue. Until quizzes
  exist, no certificate is issued.
- **Quiz.** Quiz descriptors, attempts and grading. Only the question bank
  and its samplers are in scope now.
- **More roles.** `hei_verifier`, `guardian` and `tenant_admin`.
- **CDN egress cost.** Large video in open Runs may make egress cost matter.
  Check pricing, and rate limits at the edge against abuse.
- **Takedown purge latency.** How fast a takedown must reach every CDN edge.
