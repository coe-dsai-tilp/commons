// Fields decided in docs/ that api.json does not carry yet (HANDOVER.md, "Pending in src/").
// Remove each line when api.json is regenerated and schema.ts has it.
import type { Enrolment, JobKind, Notice, NoticeKind, User } from './schema.ts';

// data-model.md, User, note 5. api.md 5.1.
export type UserNext = User & { display_name: string; guardian_email: string | null };

// api.md 5.7, decided 2026-12-16.
export type EnrolmentStatusNext = Enrolment['status'] | 'certified';
export type EnrolmentNext = Omit<Enrolment, 'status'> & { status: EnrolmentStatusNext };

// api.md section 3, Notice: kind forum and link (assumed in the docs).
export type NoticeNext = Omit<Notice, 'kind'> & { kind: NoticeKind | 'forum'; link?: string | null };

// api.md section 3, notice.fanout.
export type JobKindNext = JobKind | 'notice.fanout';

// api.md 5.4, Date history. One row per changed field.
export type DateChange = { field: string; old: string | null; new: string | null; by: string; at: string };
