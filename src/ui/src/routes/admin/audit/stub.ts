import type { AuditEvent } from '#lib/api/schema.ts';

const ev = (id: string, occurred_at: string, action: AuditEvent['action'], name: string | null, type: string, detail: Record<string, unknown> = {}): AuditEvent =>
  ({ id, occurred_at, action, actor: name ? { id: name } : null, object: { type, id: 'x' }, org: null, run: null, client_ip: name ? '203.0.113.7' : null, request_id: null, detail }) as AuditEvent;

export const events: AuditEvent[] = [
  ev('e4', '2026-12-10T16:00:00+05:30', 'run.suspend', 'Joseph Mathew', 'run', { reason: 'licence dispute' }),
  ev('e3', '2026-12-10T16:00:20+05:30', 'run.purge', null, 'run', { result: 'ok' }),
  ev('e2', '2026-12-09T09:12:00+05:30', 'user.login', 'Asha Verma', 'user'),
  ev('e1', '2026-12-08T11:00:00+05:30', 'role.grant', 'Joseph Mathew', 'role_grant', { role: 'author' })
];
