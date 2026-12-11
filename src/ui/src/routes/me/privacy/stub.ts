import type { Consent } from '#lib/api/schema.ts';

const base = { notice_version: 'https://forge.example/privacy/raw/commit/4f1c9e2/notice.md', notice_sha256: 'a'.repeat(64), source: 'web' as const, given_by: null };
const at = '2026-11-02T11:20:00+05:30';
export const history: Consent[] = [
  { id: 'c1', purpose: 'platform_use', action: 'grant', recorded_at: at, created_at: at, ...base },
  { id: 'c2', purpose: 'marketing', action: 'grant', recorded_at: at, created_at: at, ...base }
];
