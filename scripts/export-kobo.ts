// Zet de vragen van Kees Study om naar één JSON-bestand voor de Kobo-app.
// Gebruik: npx tsx scripts/export-kobo.ts kobo/app/data
import { mkdirSync, writeFileSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { BANK } from '../src/quiz/bank';
import { CATS, GROUPS } from '../src/quiz/model';

const out = process.argv[2] ?? 'kobo/app/data';
mkdirSync(out, { recursive: true });

const packs = JSON.parse(readFileSync('quiz-packs/index.json', 'utf8')) as { packs: { id: string; questions: { cat: string; q: string; a: string[]; why?: string; asOf?: string }[] }[] };
// topografie en aardrijkskunde staan niet op de Kobo
const CATS_KOBO = CATS.filter(c => c.key !== 'aardrijkskunde');
const known = new Set(CATS_KOBO.map(c => c.key));

const questions = [
  ...BANK.filter(q => known.has(q.cat)).map(q => ({ id: q.id, cat: q.cat, q: q.q, a: q.a, why: q.why ?? '', asOf: q.asOf ?? '' })),
  ...packs.packs.flatMap(p => p.questions.filter(q => known.has(q.cat)).map(q => ({ id: 'p:' + p.id + ':' + q.q.length + ':' + q.q.slice(0, 24), cat: q.cat, q: q.q, a: q.a, why: q.why ?? '', asOf: q.asOf ?? '' }))),
];

const data = {
  // geen datum: anders ziet de Kobo elke dag een "nieuwe versie" terwijl er niets veranderd is
  version: `${questions.length}`,
  groups: GROUPS,
  cats: CATS_KOBO,
  questions,
};
writeFileSync(join(out, 'quiz.json'), JSON.stringify(data));
console.log(`${questions.length} vragen -> ${join(out, 'quiz.json')}`);
