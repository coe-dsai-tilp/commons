type Grant = { id: string; who: string; role: string; scope: string; valid_from: string; valid_to: string | null };
const from = '2026-11-01T09:00:00+05:30';
export const grants: Grant[] = [
  { id: 'g1', who: 'Farid Khan', role: 'author', scope: 'course a3f', valid_from: from, valid_to: null },
  { id: 'g2', who: 'Asha Verma', role: 'learner', scope: 'run a3f-0b4', valid_from: from, valid_to: null }
];
