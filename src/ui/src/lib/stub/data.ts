// Shared stub entities in api.json shapes. Screen-only data sits beside each route.
import type { Course, Enrolment, OutlineItem, Run, User } from '#lib/api/schema.ts';

export const now = '2026-12-11T10:00:00+05:30';
const stamp = { created_at: now, updated_at: now };
export const org = { id: 'org-1', name: 'Example HEI' };

export const runShort = (code: string, rrr: string) => `${code}-${rrr}`;

function run(over: Partial<Run> & Pick<Run, 'id' | 'code' | 'name' | 'status' | 'access_mode'>): Run {
  return {
    short: `a3f-${over.code}`,
    course: { id: 'course-1', code: 'a3f', short: 'data-literacy', title: 'Data literacy' },
    org,
    starts_at: '2027-01-05T09:00:00+05:30',
    ends_at: '2027-04-30T18:00:00+05:30',
    enrol_opens_at: '2026-12-01T00:00:00+05:30',
    enrol_closes_at: '2027-01-20T23:59:00+05:30',
    capacity: 200,
    access_audience: over.access_mode === 'closed' ? null : 'all',
    current_rev: 2,
    public_base: null,
    repo_ssh_url: `ssh://git@forge.example:2222/org-1-a3f/${over.code}.git`,
    certificate_rules: { pass_mark: 60 },
    meta: { language: 'en' },
    approved_by: null,
    approved_at: null,
    ...stamp,
    ...over
  } as Run;
}

export const runs: Run[] = [
  run({ id: 'run-t1', code: '0b2', name: 'T1: 2025 batch', status: 'archived', access_mode: 'open', starts_at: '2025-01-06T09:00:00+05:30', ends_at: '2025-04-30T18:00:00+05:30' }),
  run({ id: 'run-t2', code: '0b3', name: 'T2: Jan 2027 batch', status: 'enrolling', access_mode: 'preview' }),
  run({ id: 'run-t3', code: '0b4', name: 'T3: self-paced', status: 'running', access_mode: 'closed', ends_at: null, capacity: 1 }),
  run({ id: 'run-t4', code: '0b5', name: 'T4: draft', status: 'draft', access_mode: 'closed', current_rev: null }),
  run({ id: 'run-t5', code: '0b6', name: 'T5: awaiting review', status: 'submitted', access_mode: 'closed' })
];

export const courses: Course[] = [
  { id: 'course-1', code: 'a3f', slug: 'data-literacy', org, title: 'Data literacy', summary: 'Read, question and present data.', meta: { language: 'en', licence: 'CC BY-SA 4.0' }, current_runs: [], ...stamp },
  { id: 'course-2', code: 'b10', slug: 'civic-tech', org, title: 'Civic tech', summary: 'Build small public services.', meta: { language: 'en' }, current_runs: [], ...stamp }
];

export interface Item extends Omit<OutlineItem, 'read' | 'path'> { module: string }
const item = (n: string, module: string, title: string, kind: string, teaser = false, preview = false, hidden = false): Item => ({
  item_id: n, module, title, kind,
  flags: { teaser, preview, hidden },
  starts_at: n.endsWith('04') ? '2027-02-01T09:00:00+05:30' : null,
  ends_at: null
});
export const items = (rrr: string): Item[] => [
  item(`a3f-${rrr}-01`, 'Week 1', 'Welcome', 'video', true, true),
  item(`a3f-${rrr}-02`, 'Week 1', 'Reading a chart', 'reading', false, true),
  item(`a3f-${rrr}-03`, 'Week 2', 'Quiz: charts', 'quiz'),
  item(`a3f-${rrr}-04`, 'Week 2', 'Telling the story', 'reading'),
  item(`a3f-${rrr}-05`, 'Week 2', 'Old exercise', 'reading', false, false, true)
];

const user = (id: string, legal_name: string | null, over: Partial<User> = {}): User => ({
  id, legal_name, date_of_birth: '2001-04-12', is_minor: false, email: `${id}@students.example.ac.in`,
  apaar_abc_id: null, apaar_locks_at: null, status: 'active',
  onboarding: { finished: true, finished_at: now, ends_at: now, identity_locked_at: now },
  grants: [], notices: [], meta: {}, ...stamp, ...over
});

export const users: Record<string, User> = {
  learner: user('learner', 'Asha Verma'),
  newuser: user('newuser', 'Ravi Kumar', { date_of_birth: null, is_minor: null, onboarding: { finished: false, finished_at: null, ends_at: '2026-12-18T10:00:00+05:30', identity_locked_at: null } }),
  minor: user('minor', 'Meena Das', { date_of_birth: '2011-06-01', is_minor: true }),
  author: user('author', 'Farid Khan'),
  moderator: user('moderator', 'Latha Rao'),
  org_admin: user('org_admin', 'Joseph Mathew'),
  platform_admin: user('platform_admin', 'Neha Singh'),
  privacy_officer: user('privacy_officer', 'Arun Iyer'),
  log_auditor: user('log_auditor', 'Divya Nair'),
  forum_moderator: user('forum_moderator', 'Sunil Bose')
};

export const personas = ['visitor', ...Object.keys(users)];

export const enrolments: Enrolment[] = [
  { id: 'enr-1', user: { id: 'learner' }, run: { id: 'run-t3', short: 'a3f-0b4', name: 'T3: self-paced' }, status: 'enrolled', enrolled_at: now, joined_rev: 1, source: 'self', progress_summary: { done: 1, in_progress: 1, total: 4 }, ...stamp }
];

// Role grants carry a UserRef: an id and no name.
export interface Grant { id: string; user: { id: string }; role: string; scope: string; valid_from: string; valid_to: string | null }
const from = '2026-11-01T09:00:00+05:30';
export const grants: Grant[] = [
  { id: 'g1', user: { id: 'author' }, role: 'author', scope: 'course a3f', valid_from: from, valid_to: null },
  { id: 'g2', user: { id: 'learner' }, role: 'learner', scope: 'run a3f-0b4', valid_from: from, valid_to: null }
];

// Forum service: private threads (content problem reports and grievances). Not in api.json.
export interface Thread { id: string; type: 'content_report' | 'grievance'; by: string; title: string; status: 'open' | 'closed' }
export const threads: Thread[] = [];
