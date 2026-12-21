# UI sync checklist (iteration 2)  
  
Each screen in ==src/ui/== was compared with ==docs/== (api.md, data-model.md, the scenarios, forum/ui.md) and the "Pending in src/" list in HANDOVER.md. ==docs/== is the authority. ==api.json== is behind ==docs/== on the items marked "pending".  
  
Still a grey-box prototype. No styling was added.  
  
**Screens**  

| Screen | Out of sync before | Done now | Source |
| -------------------------- | ----------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------- |
| Layout (all pages) | One flat menu. No account area. No grievance link | Menus grouped Learn, Teach, Administer. Account bar with display name, Profile, Privacy, Grievance link, Switch account. Footer with the Grievance link only. Banner for suspended and erasure-pending Users | forum/ui.md, Links from the platform UI |
| /runs/[id]/forum | A mocked forum with posts, reports and grievances | Removed. The forum is a separate service | api.md 5.8, HANDOVER |
| /staff/reports | A mocked forum moderation screen | Removed. Forum moderators get a link to the forum service | api.md 5.8, HANDOVER |
| /runs/[id] | "Forum" link to the mock. A page-level report button. Certificate shown with a pass mark | "Discussion" links to /runs/{run}/discussions on the forum. Report moved to the item page. Certificate says none until quizzes exist | forum/ui.md; future.md |
| /runs/[id]/items/[item] | Report opened a mock private thread | "Report a problem" links to /report-problem?run=&item= on the forum | forum/ui.md |
| /onboarding | No display name. Minors told they cannot enrol | New step to pick, shuffle or type a display name, with the API rule. A minor must give a guardian's email | data-model.md User note 5; api.md 5.1, flow 1 step 6 |
| /runs/[id]/enrol | Minors refused (minor-enrolment-blocked) | Minors may enrol. The page says the guardian gets an email | api.md section 7 point 20 |
| /me | One list of enrolments | Learner dashboard: unread notices first, then Current, Completed, Certified, Withdrawn | api.md 5.7 |
| /me/enrolments/[id] | A fake certificate issued when all items were done | "Mark complete", with the option to mark unfinished items done. No certificate until quizzes exist | api.md 5.7; future.md |
| /me/profile | Legal name only | Editable display name (never empty). Guardian's email shown for minors | api.md 5.1 |
| /me/privacy | "Cancel erasure" button. One checkbox | No cancel. Two confirmations. Says it is irreversible, with a 7 day grace period, and only an admin can stop it | api.md 5.1, decided 2026-12-17 |
| /me/notices | Fixed list. No forum kind. No link | Notices per User, with forum kind and a "Read more" link. Made by the actions below | api.md section 3, Notice |
| /staff/runs | A table only | Staff dashboard: "Needs your attention" with runs waiting for approval, runs sent back with the reason, failed jobs | api.md 5.4, section 3 |
| /staff/runs/[id] | Status buttons for all actions, greyed out. Approve always gave scheduled. No date history. Reject gave no notice | Status and the open actions first, with plain labels. Approve and restore give the status the dates imply. Date change moves the status, also backward, and is listed in Date history. Reject needs a reason, notifies the authors and shows the reason. Take down allowed from submitted too | api.md 5.4, Run states, PATCH rules; section 3, Rejection |
| /staff/runs/[id]/revisions | No failed jobs | A prototype switch makes a build fail: rolled back, job.fail audited, incident notice, shown in Jobs | api.md section 3, Failed Jobs |
| /staff/courses | Only for course.create (authors could not see it) | Open to course.update. Shows Courses with no current run. Create stays with course.create | api.md 5.3, decided 2026-12-17 |
| /staff/roles, /admin/audit | Legal names from the lookup | Display names for all. Legal name added only with user.read | api.md 5.1, POST /users/lookup |
| /admin/users | Legal name and status | Display name, guardian for minors, note on stopping an erasure | api.md 5.1; sop-erasure-cancel.md |
| /admin/settings | No erasure_grace_period | Added, P7D | data-model.md |
| Suspended User | Not modelled | New persona suspended. No permissions, but sees notices and the grievance link | api-internal.md, decided 2026-12-17 |
  
  
  
Unchanged and in sync: ==/==, ==/courses/[slug]==, ==/signin== (now shows display  
names), ==/staff/question-banks==, ==/admin/incidents==, ==/verify== (future).  
  
## Checks  
  
- ==npm run check==: 0 errors, 0 warnings.  
- ==npm run build==: passes.  
- ==npm run smoke==: 41 of 41 (was 32). New checks cover the forum links, the  
- display name step, the three lists, erasure, date history, the approval  
- queue, Courses with no current run and display names in lookups.  
