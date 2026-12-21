// In-memory stand-in for the API. Each action names the call it stands for.
import * as d from './data.ts';
import type { Run, RunStatus } from '#lib/api/schema.ts';
import type { DateChange, EnrolmentNext, NoticeNext, UserNext } from '#lib/api/pending.ts';

const clone = <T>(v: T): T => JSON.parse(JSON.stringify(v));

export const ui = $state({ persona: 'visitor', message: '' });
export const db = $state({
  runs: clone(d.runs),
  courses: clone(d.courses),
  users: clone(d.users),
  enrolments: clone(d.enrolments),
  grants: clone(d.grants),
  notices: clone(d.notices),
  // run.meta.date_history and the last rejection, kept per Run id in the stub.
  dateHistory: {} as Record<string, DateChange[]>,
  rejections: {} as Record<string, { reason: string; by: string; at: string }>,
  jobs: [] as { id: string; run: string; kind: string; status: 'queued' | 'succeeded' | 'failed'; warnings: string; trace?: string }[],
  audit: [] as { id: string; occurred_at: string; action: string; actor: string | null; object: string | null; detail: Record<string, unknown> }[],
  progress: { 'a3f-0b4-01': 'done', 'a3f-0b4-02': 'in_progress' } as Record<string, string>
});

export const say = (m: string) => (ui.message = m);
export const me = (): UserNext | undefined => db.users[ui.persona];
export const active = () => me()?.status === 'active';

// A Notice for one User, written by the call that causes it (api.md section 3).
export function notify(userId: string, kind: NoticeNext['kind'], text: string, link: string | null = null) {
  db.notices[userId] ??= [];
  db.notices[userId].unshift({ id: `n${Date.now()}${Math.random()}`, kind, text, created_at: d.now, read_at: null, link });
}
export function audit(action: string, object: string | null, detail: Record<string, unknown> = {}) {
  db.audit.unshift({ id: `a${db.audit.length + 1}`, occurred_at: d.now, action, actor: me()?.id ?? null, object, detail });
}

// Links out to the forum service (docs/forum/ui.md, "Links from the platform UI").
export const forum = {
  discussion: (r: Run) => `${d.FORUM}/runs/${r.short}/discussions`,
  problem: (r: Run, item: string) => `${d.FORUM}/report-problem?run=${r.short}&item=${item}`,
  grievance: `${d.FORUM}/grievances/new`,
  moderation: `${d.FORUM}/moderation`
};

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
// A suspended User holds no permissions, but may still file grievances (decided 2026-12-17).
export const can = (p: string) => active() !== false && (perms[ui.persona] ?? []).includes(p);
export const isStaff = () => can('run.write') || can('run.takedown');

export const hidden = (r: Run) => ['draft', 'submitted', 'suspended'].includes(r.status);
export const visibleRuns = () => db.runs.filter((r) => !hidden(r) || isStaff());
export const current = (r: Run) => ['scheduled', 'enrolling', 'running'].includes(r.status);
export const courseOf = (r: Run) => db.courses.find((c) => c.id === r.course.id)!;
export const findRun = (id: string) => db.runs.find((r) => r.id === id);
export const enrolmentFor = (runId: string) => db.enrolments.find((e) => e.user.id === ui.persona && e.run.id === runId);
export const isEnrolled = (runId: string) => ['enrolled', 'completed', 'certified'].includes(enrolmentFor(runId)?.status ?? '');

// POST /users/lookup (api.md 5.1). Unseen or unknown ids are left out.
// display_name is always given; name (legal) only with user.read.
export function lookupUsers(ids: string[]): { items: { id: string; display_name: string; name: string | null }[] } {
  const seen = (id: string) => can('user.read') || (can('role.read') && db.grants.some((g) => g.user.id === id));
  return {
    items: [...new Set(ids)].flatMap((id) => {
      const u = db.users[id];
      return u && seen(id) ? [{ id, display_name: u.display_name, name: can('user.read') && u.onboarding.finished ? u.legal_name : null }] : [];
    })
  };
}
export const names = (ids: string[]) =>
  new Map(lookupUsers(ids).items.map((u) => [u.id, u.name ? `${u.display_name} (${u.name})` : u.display_name]));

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
  if (u.status !== 'active') return !say('403 forbidden: your account is not active.');
  if (!run.enrol_opens_at || !run.enrol_closes_at || d.now < run.enrol_opens_at || d.now > run.enrol_closes_at) return !say('409 enrolment-closed.');
  const taken = db.enrolments.filter((e) => e.run.id === run.id && e.status === 'enrolled' && e.user.id !== u.id).length;
  if (run.capacity !== null && taken >= run.capacity) return !say('409 run full. Try another current Run of this course.');
  const old = enrolmentFor(run.id);
  if (old) old.status = 'enrolled';
  else
    db.enrolments.push({ id: `enr-${db.enrolments.length + 1}`, user: { id: u.id }, run: { id: run.id, short: run.short, name: run.name }, status: 'enrolled', enrolled_at: d.now, joined_rev: run.current_rev ?? 1, source: 'self', progress_summary: { done: 0, in_progress: 0, total: 4 }, created_at: d.now, updated_at: d.now } as EnrolmentNext);
  // A minor may enrol; the guardian is told by email (api.md flow 4, decided 2026-12-16).
  say(u.is_minor ? `201 enrolled. Your guardian (${u.guardian_email}) is told by email.` : '201 enrolled.');
  return true;
}

// The status the dates imply at a time t (api.md 5.4, Run states).
export function implied(r: Run, t = d.now): RunStatus {
  if (r.ends_at && t >= r.ends_at) return 'closed';
  if (r.starts_at && t >= r.starts_at) return 'running';
  if (r.enrol_opens_at && t >= r.enrol_opens_at) return 'enrolling';
  return 'scheduled';
}

// POST /runs/{run}/{submit|approve|reject|archive|suspend|restore} (api.md 5.4, Run states)
const moves: Record<string, [RunStatus[], string]> = {
  submit: [['draft'], 'run.submit'],
  approve: [['draft', 'submitted'], 'run.approve'],
  reject: [['submitted'], 'run.reject'],
  archive: [['closed'], 'run.write'],
  suspend: [['submitted', 'scheduled', 'enrolling', 'running', 'closed', 'archived'], 'run.takedown'],
  restore: [['suspended'], 'run.restore']
};
export const actions = Object.keys(moves);
export const allowed = (run: Run, a: string) => moves[a][0].includes(run.status) && can(moves[a][1]);
// Stub: the author personas hold author on every Run.
const authorsOf = (_run: Run) => ['author', 'moderator'];
const learnersOf = (run: Run) => db.enrolments.filter((e) => e.run.id === run.id && e.status === 'enrolled').map((e) => e.user.id);

export function act(run: Run, a: string, reason = '') {
  if (!allowed(run, a)) return say('409 invalid-transition.');
  if (['reject', 'suspend', 'restore'].includes(a) && !reason.trim()) return say('422 validation: a reason is required.');
  if (a === 'approve') {
    const missing = [!run.current_rev && 'current_rev', !run.starts_at && 'starts_at', !run.enrol_opens_at && 'enrol_opens_at', !run.enrol_closes_at && 'enrol_closes_at'].filter(Boolean);
    if (missing.length) return say(`409 invalid-transition. Missing: ${missing.join(', ')}.`);
  }
  const from = run.status;
  if (a === 'suspend') run.meta = { ...run.meta, suspended_from: run.status };
  run.status =
    a === 'submit' ? 'submitted'
    : a === 'approve' ? implied(run)
    : a === 'reject' ? 'draft'
    : a === 'archive' ? 'archived'
    : a === 'suspend' ? 'suspended'
    : (() => { const kept = (run.meta?.suspended_from as RunStatus) ?? 'running'; return ['scheduled', 'enrolling', 'running'].includes(kept) ? implied(run) : kept; })();
  audit(`run.${a}`, `run ${run.short}`, { from, to: run.status, ...(reason ? { reason } : {}) });
  if (a === 'reject') {
    // Notice to each author with the reason, and a staff note in the forum (api.md section 3, Rejection).
    db.rejections[run.id] = { reason, by: me()?.display_name ?? '', at: d.now };
    authorsOf(run).forEach((id) => notify(id, 'run', `"${run.name}" was sent back to draft. Reason: ${reason}`, `${d.FORUM}/notes/new-thread`));
  }
  if (a === 'suspend' || a === 'restore') learnersOf(run).forEach((id) => notify(id, 'run', `"${run.name}" was ${a === 'suspend' ? 'paused' : 'restored'}.`));
  say(`200 ${a}: ${run.name} is now ${run.status}.`);
}

// PATCH /runs/{run}: a date change moves the status and is kept in meta.date_history (api.md 5.4).
export function saveDates(run: Run, next: Partial<Record<'starts_at' | 'ends_at' | 'enrol_opens_at' | 'enrol_closes_at', string | null>>) {
  db.dateHistory[run.id] ??= [];
  const log = db.dateHistory[run.id];
  for (const [k, v] of Object.entries(next) as [keyof typeof next, string | null][]) {
    if ((run[k] ?? null) === v) continue;
    log.unshift({ field: k, old: run[k] ?? null, new: v, by: me()?.display_name ?? '', at: d.now });
    run[k] = v;
  }
  if (['scheduled', 'enrolling', 'running', 'closed'].includes(run.status)) {
    const to = implied(run);
    if (to !== run.status) {
      audit('run.move', `run ${run.short}`, { from: run.status, to });
      run.status = to;
    }
  }
}

// A failed Job rolls back, leaves job.fail with a trace, and sends an incident Notice (api.md section 3).
export function failJob(run: Run, kind: string, trace: string) {
  db.jobs.unshift({ id: `job-${db.jobs.length + 10}`, run: run.id, kind, status: 'failed', warnings: '', trace });
  audit('job.fail', `run ${run.short}`, { kind, trace });
  notify(ui.persona, 'incident', `The ${kind} job for "${run.name}" failed and was rolled back. You can try again.`);
}
