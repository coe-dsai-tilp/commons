import type { AuditEvent } from '#lib/api/schema.ts';

const ev = (id: string, occurred_at: string, action: AuditEvent['action'], by: string | null, type: string | null, detail: Record<string, unknown> = {}): AuditEvent =>
  ({ id, occurred_at, action, actor: by ? { id: by } : null, object: type ? { type, id: 'x' } : null, org: null, run: null, client_ip: by ? '203.0.113.7' : null, request_id: null, detail }) as AuditEvent;

export const events: AuditEvent[] = [
  ev('e5', '2026-12-10T17:00:00+05:30', 'user.read', 'org_admin', null, { ids: ['author', 'learner'] }),
  ev('e4', '2026-12-10T16:00:00+05:30', 'run.suspend', 'org_admin', 'run', { reason: 'licence dispute' }),
  ev('e3', '2026-12-10T16:00:20+05:30', 'run.purge', null, 'run', { result: 'ok' }),
  ev('e2', '2026-12-09T09:12:00+05:30', 'user.login', 'learner', 'user'),
  ev('e1', '2026-12-08T11:00:00+05:30', 'role.grant', 'org_admin', 'role_grant', { role: 'author' })
];
