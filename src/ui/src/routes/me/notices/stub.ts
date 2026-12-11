import type { Notice } from '#lib/api/schema.ts';

export const notices: Notice[] = [
  { id: 'n1', kind: 'run', text: 'The run "T2: Jan 2027 batch" is paused.', created_at: '2026-12-10T16:00:00+05:30', read_at: null },
  { id: 'n2', kind: 'incident', text: 'Some email addresses were exposed on 2 December. Be careful with unexpected mail.', created_at: '2026-12-03T09:00:00+05:30', read_at: null }
];
