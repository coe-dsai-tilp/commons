// In-memory stand-in for the API. Each action names the call it stands for.
import * as d from './data.ts';
import type { Enrolment, Run, RunStatus, User } from '#lib/api/schema.ts';

const clone = <T>(v: T): T => JSON.parse(JSON.stringify(v));

export const ui = $state({ persona: 'visitor', message: '' });
export const db = $state({
  runs: clone(d.runs),
  courses: clone(d.courses),
  users: clone(d.users),
  enrolments: clone(d.enrolments),
  grants: clone(d.grants),
  threads: clone(d.threads),
  progress: { 'a3f-0b4-01': 'done', 'a3f-0b4-02': 'in_progress' } as Record<string, string>
});

export const say = (m: string) => (ui.message = m);
export const me = (): User | undefined => db.users[ui.persona];

// Default role permissions, data-model.md "Role".
const author = ['run.create', 'run.write', 'repo.read', 'revision.append', 'qb.write', 'run.submit', 'course.update'];
const moderator = [...author, 'run.approve', 'run.reject', 'role.grant:author', 'role.grant:learner', 'role.read'];
const perms: Record<string, string[]> = {
  // A run's creator holds author and course_moderator by default, so self-approval is the default.
  author: moderator,
  moderator,
  org_admin: [...moderator, 'course.create', 'run.takedown', 'run.restore', 'org.update', 'user.read'],
  platform_admin: ['setting.update', 'role.update', 'run.takedown', 'run.restore', 'user.suspend', 'user.correct_identity', 'user.read', 'role.read'],
  privacy_officer: ['consent.read', 'erasure.process', 'incident.manage', 'user.read', 'audit.read'],
  log_auditor: ['audit.read'],
  forum_moderator: ['post.moderate', 'report.handle']
};
export const can = (p: string) => (perms[ui.persona] ?? []).includes(p);
export const isStaff = () => can('run.write') || can('run.takedown');

export const hidden = (r: Run) => ['draft', 'submitted', 'suspended'].includes(r.status);
export const visibleRuns = () => db.runs.filter((r) => !hidden(r) || isStaff());
export const current = (r: Run) => ['scheduled', 'enrolling', 'running'].includes(r.status);
export const courseOf = (r: Run) => db.courses.find((c) => c.id === r.course.id)!;
export const findRun = (id: string) => db.runs.find((r) => r.id === id);
export const enrolmentFor = (runId: string) => db.enrolments.find((e) => e.user.id === ui.persona && e.run.id === runId);
export const isEnrolled = (runId: string) => ['enrolled', 'completed'].includes(enrolmentFor(runId)?.status ?? '');

// POST /users/lookup. Unseen or unknown ids are left out. The caller sees a
// user with user.read, or through a grant it can read (stub: any grant).
export function lookupUsers(ids: string[]): { items: { id: string; name: string | null }[] } {
  const seen = (id: string) => can('user.read') || (can('role.read') && db.grants.some((g) => g.user.id === id));
  return {
    items: [...new Set(ids)].flatMap((id) => {
      const u = db.users[id];
      return u && seen(id) ? [{ id, name: u.onboarding.finished ? u.legal_name : null }] : [];
    })
  };
}
export const names = (ids: string[]) => new Map(lookupUsers(ids).items.map((u) => [u.id, u.name]));

// Forum service: open a private thread.
export function openThread(type: d.Thread['type'], title: string) {
  if (!me()) return say('401 unauthenticated. Sign in first.');
  db.threads.push({ id: `t${db.threads.length + 1}`, type, by: ui.persona, title, status: 'open' });
  say(type === 'grievance' ? 'Grievance filed. Only you and the Grievance Officer see it.' : 'Reported. Only you and the authors of this run see it.');
}

// Flow 3: may this persona read this item?
export function readable(run: Run, item: d.Item): { ok: boolean; why: string } {
  if (isEnrolled(run.id) || isStaff()) {
    if (item.starts_at && item.starts_at > d.now && !isStaff()) return { ok: false, why: `Available from ${item.starts_at}` };
    return { ok: true, why: 'gated' };
  }
  if (hidden(run)) return { ok: false, why: 'Not available' };
  if (item.flags.teaser) return { ok: true, why: 'teaser' };
  const inMode = run.access_mode === 'open' || (run.access_mode === 'preview' && item.flags.preview);
  if (!inMode) return { ok: false, why: 'Enrol to read' };
  if (run.access_audience === 'run_auditor' && !me()) return { ok: false, why: 'Sign in to read' };
  return { ok: true, why: run.access_audience === 'all' ? 'public copy' : 'gated' };
}

// POST /runs/{run}/enrolments
export function enrol(run: Run): boolean {
  const u = me();
  if (!u) return !say('401 unauthenticated. Sign in first.');
  if (!u.onboarding.finished) return !say('403 onboarding-required.');
  if (u.is_minor) return !say('403 minor-enrolment-blocked. Guardian consent is not built yet.');
  if (!run.enrol_opens_at || !run.enrol_closes_at || d.now < run.enrol_opens_at || d.now > run.enrol_closes_at) return !say('409 enrolment-closed.');
  const taken = db.enrolments.filter((e) => e.run.id === run.id && e.status === 'enrolled' && e.user.id !== u.id).length;
  if (run.capacity !== null && taken >= run.capacity) return !say('409 run full. Try another current Run of this course.');
  const old = enrolmentFor(run.id);
  if (old) old.status = 'enrolled';
  else
    db.enrolments.push({ id: `enr-${db.enrolments.length + 1}`, user: { id: u.id }, run: { id: run.id, short: run.short, name: run.name }, status: 'enrolled', enrolled_at: d.now, joined_rev: run.current_rev ?? 1, source: 'self', progress_summary: { done: 0, in_progress: 0, total: 4 }, created_at: d.now, updated_at: d.now } as Enrolment);
  say('201 enrolled.');
  return true;
}

// POST /runs/{run}/{submit|approve|reject|archive|suspend|restore}
const moves: Record<string, [RunStatus[], RunStatus, string]> = {
  submit: [['draft'], 'submitted', 'run.submit'],
  approve: [['draft', 'submitted'], 'scheduled', 'run.approve'],
  reject: [['submitted'], 'draft', 'run.reject'],
  archive: [['closed'], 'archived', 'run.write'],
  suspend: [['scheduled', 'enrolling', 'running', 'closed', 'archived'], 'suspended', 'run.takedown'],
  restore: [['suspended'], 'running', 'run.restore']
};
export const actions = Object.keys(moves);
export const allowed = (run: Run, a: string) => moves[a][0].includes(run.status) && can(moves[a][2]);
export function act(run: Run, a: string, reason = '') {
  if (!allowed(run, a)) return say('409 invalid-transition.');
  if (['reject', 'suspend', 'restore'].includes(a) && !reason.trim()) return say('422 validation: a reason is required.');
  if (a === 'approve' && (!run.current_rev || !run.starts_at || !run.enrol_opens_at || !run.enrol_closes_at))
    return say('409 invalid-transition: needs a revision and all dates.');
  if (a === 'suspend') run.meta = { ...run.meta, suspended_from: run.status };
  run.status = a === 'restore' ? ((run.meta?.suspended_from as RunStatus) ?? 'running') : moves[a][1];
  say(`200 ${a}: ${run.name} is now ${run.status}.`);
}
