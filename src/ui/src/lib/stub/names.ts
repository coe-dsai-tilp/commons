// Stub of GET /users/me/display-name-suggestions (data-model.md, User, note 5):
// a kind adjective and the first given name, with matching initials where possible.
// With no usable name in Latin script, an adjective and an animal.
const adjectives = ['Amazing', 'Bright', 'Curious', 'Daring', 'Gentle', 'Happy', 'Kind', 'Lively', 'Merry', 'Noble', 'Radiant', 'Sunny'];
const animals = ['Koel', 'Mynah', 'Otter', 'Panda', 'Tiger'];

export function suggest(legalName: string, round: number): string[] {
  const given = legalName.split(/\s+/).find((w) => /^[A-Za-z]{2,}$/.test(w));
  const rotate = <T>(a: T[]) => a.map((_, i) => a[(i + round * 3) % a.length]);
  if (!given) return rotate(adjectives).slice(0, 3).map((a, i) => `${a} ${animals[(i + round) % animals.length]}`);
  const same = adjectives.filter((a) => a[0] === given[0].toUpperCase());
  return [...new Set([...same, ...rotate(adjectives)])].slice(0, 3).map((a) => `${a} ${given}`);
}

// Same rule as the API and the database: not empty, at most 64 characters, at least one letter.
export function validName(v: string): string | null {
  const t = v.trim();
  if (!t) return 'a display name is required.';
  if (t.length > 64) return 'at most 64 characters.';
  if (!/\p{L}/u.test(t)) return 'it needs at least one letter (Alpha123 is fine, 123 is not).';
  return null;
}
