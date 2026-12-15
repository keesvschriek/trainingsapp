import { easyText } from './zones';
import { addDays, diffDays, inRange, mondayOf, type ISODate } from './dates';
import type { Block, Move } from './db';

// ---------------------------------------------------------------------------
// Trainingsschema: de fitste versie van jezelf.
// Prioriteit: 1 uithouding, 2 kracht, 3 lichaamssamenstelling.
// Doelen: 3000 m op de Cooper-test, 10 km onder 43 minuten, fitte bouw.
//
// Opbouw in blokken. Blok 1 duurt 11 weken (incl. eindbivak en de halve marathon van
// Montferland op zondag 17 januari 2027), daarna steeds 8 weken:
//   week 1-3 opbouwen, week 4 licht, week 5-7 opbouwen, week 8 testweek.
// Het schema loopt door zonder einddatum.
// ---------------------------------------------------------------------------

export const PLAN_START: ISODate = '2026-11-16';

export type ItemKind = 'run' | 'strength' | 'rest' | 'free' | 'test' | 'race';

export interface Exercise {
  name: string;
  weight: string;
  sets: number;
  reps: string;
  defaultKg: number;
  defaultReps: number;
  light?: boolean;
}

export interface PlannedItem {
  slotId: string;
  kind: ItemKind;
  title: string;
  detail?: string;
  minutes?: number;
  optional?: boolean;
  exercises?: Exercise[];
}

// ---------------------------------------------------------------------------
// Blokken
// ---------------------------------------------------------------------------

export interface PlanBlock {
  nr: number;
  firstWeek: number;
  lastWeek: number;
  name: string;
  focus: string;
}

const FIRST_BLOCK_WEEKS = 11;
const BLOCK_WEEKS = 8;

export function blockOfWeek(week: number): PlanBlock {
  if (week <= FIRST_BLOCK_WEEKS) {
    return { nr: 1, firstWeek: 1, lastWeek: FIRST_BLOCK_WEEKS, name: 'Basis', focus: 'Vaker lopen, alles rustig. Drie korte krachttrainingen per week worden routine. Halve marathon Montferland op 17 januari, daarna een herstelweek en de eerste testweek.' };
  }
  const nr = 2 + Math.floor((week - FIRST_BLOCK_WEEKS - 1) / BLOCK_WEEKS);
  const firstWeek = FIRST_BLOCK_WEEKS + 1 + (nr - 2) * BLOCK_WEEKS;
  const hills = nr % 2 === 1;
  return {
    nr,
    firstWeek,
    lastWeek: firstWeek + BLOCK_WEEKS - 1,
    name: hills ? 'Heuvels en tempo' : 'Tempo',
    focus: hills
      ? 'Om de week een heuvelloop in plaats van de tempoloop. Kracht zwaarder.'
      : 'Elke dinsdag een tempoloop die langer wordt. Lange loop tot bijna 2 uur.',
  };
}

/** Weeknummer sinds de start (1 = week van 16 november 2026). */
export function weekOf(date: ISODate): number {
  return Math.floor(diffDays(date, PLAN_START) / 7) + 1;
}

export function mondayOfWeek(week: number): ISODate {
  return addDays(PLAN_START, (week - 1) * 7);
}

/** Week binnen het blok, 1-based. */
export function weekInBlock(week: number): number {
  return week - blockOfWeek(week).firstWeek + 1;
}

export function isTestWeek(week: number): boolean {
  return week >= 1 && week === blockOfWeek(week).lastWeek;
}

// ---------------------------------------------------------------------------
// Krachtoefeningen: drie korte trainingen per week, per spiergroep.
// Niveau 0 = blok 1, daarna zwaarder (max niveau 2).
// "bijna max" = zoveel als je kunt, met 1 herhaling over.
// ---------------------------------------------------------------------------

const ex = (name: string, weight: string, sets: number, reps: string, defaultKg: number, defaultReps: number): Exercise => ({ name, weight, sets, reps, defaultKg, defaultReps });
const pick = <T,>(level: number, options: T[]): T => options[Math.min(level, options.length - 1)];

// Opzet (nov 2026, op basis van de oefeningen die je zelf graag doet): groei en praktische kracht.
// Groei: per spiergroep 10 tot 20 sets per week, 6 tot 15 herhalingen dicht bij falen.
// Praktisch: clean and press, swings en squats met de kettlebell, pull-ups aan de stang.
// Kettlebells: 20 en 28 kg. Zwaarder worden gaat via herhalingen, sets en langzamer zakken.

// Stangoefeningen vanaf week 3 (30 november 2026): rek, olympische stang en 70 kg schijven.
// Maandag: row en curl met de stang. Woensdag: squat met de stang in plaats van de goblet squat
// (ver van de lange zaterdag). Startgewichten zijn een voorzet; de app onthoudt wat je deed.
const BAR_ROW = [ex('Row met stang', 'stang', 4, '8 tot 10', 40, 8), ex('Row met stang', 'stang', 4, '8 tot 10', 40, 8), ex('Row met stang, 2 sec stil bovenin', 'stang', 4, '8', 40, 8)];
const BAR_CURL = [ex('Curl met stang', 'stang', 3, '8 tot 10', 25, 8), ex('Curl met stang', 'stang', 3, '8 tot 12', 25, 8), ex('Curl met stang, 3 sec zakken', 'stang', 3, '8 tot 10', 25, 8)];
// Maandag lichter (meer herhalingen, ruim over), woensdag zwaarder.
const BAR_SQUAT_LIGHT = [ex('Squat met stang', 'stang', 3, '8', 20, 8), ex('Squat met stang', 'stang', 3, '8', 20, 8), ex('Squat met stang', 'stang', 4, '6 tot 8', 20, 6)];
const BAR_SQUAT = [ex('Squat met stang', 'stang', 3, '6 tot 8', 20, 6), ex('Squat met stang', 'stang', 4, '5', 20, 5), ex('Squat met stang', 'stang', 5, '3 tot 5', 20, 3)];

/** Maandag: trekken en benen */
function backDay(level: number, bar = false): Exercise[] {
  return [
    pick(level, [ex('Pull-ups', 'lichaamsgewicht', 5, '3 tot 5', 0, 3), ex('Pull-ups', 'lichaamsgewicht', 5, '4 tot 6', 0, 4), ex('Pull-ups, 3 sec zakken', 'lichaamsgewicht', 5, '3 tot 5', 0, 3)]),
    pick(level, [ex('Chin-ups (onderhands)', 'lichaamsgewicht', 5, '2 tot 4', 0, 2), ex('Chin-ups (onderhands)', 'lichaamsgewicht', 5, '3 tot 5', 0, 3), ex('Chin-ups, 3 sec zakken', 'lichaamsgewicht', 5, '3 tot 5', 0, 3)]),
    bar ? pick(level, BAR_SQUAT_LIGHT) : pick(level, [ex('Goblet squat', '28 kg', 3, '8 tot 10', 28, 8), ex('Goblet squat', '28 kg', 4, '8 tot 10', 28, 8), ex('Goblet squat, 3 sec zakken', '28 kg', 4, '8', 28, 8)]),
    bar ? pick(level, BAR_ROW) : pick(level, [ex('Eenarmige row', '28 kg', 3, '10 tot 12 per arm', 28, 10), ex('Eenarmige row', '28 kg', 4, '10 tot 12 per arm', 28, 10), ex('Eenarmige row, 3 sec zakken', '28 kg', 4, '10 per arm', 28, 10)]),
    bar ? pick(level, BAR_CURL) : pick(level, [ex('Kettlebell curl', '20 kg', 3, '8 tot 10', 20, 8), ex('Kettlebell curl', '20 kg', 3, '10 tot 12', 20, 10), ex('Kettlebell curl, 3 sec zakken', '20 kg', 3, '8 tot 10', 20, 8)]),
    pick(level, [ex('Ab wheel op de knieën', 'lichaamsgewicht', 3, '4 tot 6', 0, 4), ex('Ab wheel op de knieën', 'lichaamsgewicht', 3, '6 tot 8', 0, 6), ex('Ab wheel op de knieën', 'lichaamsgewicht', 3, '8 tot 10', 0, 8)]),
  ];
}

// Bankdrukken vanaf 2 december 2026 (week 3): rek, stang en bank zijn er dan.
// Het vervangt de push-ups in beide trainingen; push-ups doe je al dagelijks tussendoor.
// Vrijdag zwaar (minder herhalingen), woensdag lichter met meer herhalingen.
// Gewicht: de app onthoudt wat je de vorige keer deed. Haal je alle sets aan de bovenkant
// van de range met 2 herhalingen over, dan de volgende keer 2,5 kg erbij.
const BENCH_HEAVY = [ex('Bankdrukken', 'stang', 4, '6 tot 8', 20, 6), ex('Bankdrukken', 'stang', 4, '5 tot 6', 20, 5), ex('Bankdrukken', 'stang', 5, '4 tot 6', 20, 4)];
const BENCH_VOLUME = [ex('Bankdrukken', 'stang', 3, '8 tot 10', 20, 8), ex('Bankdrukken', 'stang', 3, '8 tot 10', 20, 8), ex('Bankdrukken', 'stang', 4, '8 tot 10', 20, 8)];

/** Vrijdag: duwen en heupen, praktische kracht */
function chestDay(level: number, bench = false): Exercise[] {
  return [
    ...(bench ? [pick(level, BENCH_HEAVY)] : []),
    pick(level, [ex('Clean and press', '20 kg', 4, '5 tot 6 per arm', 20, 5), ex('Clean and press', '20 kg', 5, '5 tot 6 per arm', 20, 5), ex('Clean and press', '20 kg', 5, '6 tot 8 per arm', 20, 6)]),
    ...(bench ? [] : [pick(level, [ex('Push-ups', 'lichaamsgewicht', 5, '10 tot 12', 0, 10), ex('Push-ups', 'lichaamsgewicht', 5, '12 tot 15', 0, 12), ex('Push-ups, 3 sec zakken', 'lichaamsgewicht', 5, '10 tot 12', 0, 10)])]),
    pick(level, [ex('Kettlebell swing', '28 kg', 5, '15', 28, 15), ex('Kettlebell swing', '28 kg', 6, '15', 28, 15), ex('Kettlebell swing, eenarmig', '28 kg', 6, '10 per arm', 28, 10)]),
    pick(level, [ex('Kettlebell squat in de rack', '28 kg', 4, '6 tot 8 per kant', 28, 6), ex('Kettlebell squat in de rack', '28 kg', 4, '8 tot 10 per kant', 28, 8), ex('Kettlebell squat in de rack, 2 sec pauze', '28 kg', 4, '8 per kant', 28, 8)]),
    pick(level, [ex('Ab wheel op de knieën', 'lichaamsgewicht', 3, '4 tot 6', 0, 4), ex('Ab wheel op de knieën', 'lichaamsgewicht', 3, '6 tot 8', 0, 6), ex('Ab wheel op de knieën', 'lichaamsgewicht', 3, '8 tot 10', 0, 8)]),
  ];
}

/** Woensdag: KB Pure, veel werk in korte tijd */
function mixDay(level: number, bench = false): Exercise[] {
  return [
    pick(level, [ex('Kettlebell swing', '28 kg', 10, '10', 28, 10), ex('Kettlebell swing', '28 kg', 10, '12', 28, 12), ex('Kettlebell swing', '28 kg', 10, '15', 28, 15)]),
    pick(level, [ex('Pull-ups', 'lichaamsgewicht', 5, '3', 0, 3), ex('Pull-ups', 'lichaamsgewicht', 5, '4', 0, 4), ex('Pull-ups', 'lichaamsgewicht', 5, '5', 0, 5)]),
    bench
      ? pick(level, BENCH_VOLUME)
      : pick(level, [ex('Push-ups', 'lichaamsgewicht', 5, '10', 0, 10), ex('Push-ups', 'lichaamsgewicht', 5, '12', 0, 12), ex('Push-ups', 'lichaamsgewicht', 5, '15', 0, 15)]),
    bench ? pick(level, BAR_SQUAT) : pick(level, [ex('Goblet squat', '28 kg', 3, '8 tot 10', 28, 8), ex('Goblet squat', '28 kg', 3, '10 tot 12', 28, 10), ex('Goblet squat, 3 sec zakken', '28 kg', 3, '8 tot 10', 28, 8)]),
    pick(level, [ex('Eenarmige row', '28 kg', 3, '12 per arm', 28, 12), ex('Eenarmige row', '28 kg', 3, '12 tot 15 per arm', 28, 12), ex('Eenarmige row', '28 kg', 4, '12 tot 15 per arm', 28, 12)]),
    ...(bench ? [] : [pick(level, [ex('Kettlebell curl', '20 kg', 3, '8 tot 10', 20, 8), ex('Kettlebell curl', '20 kg', 3, '10 tot 12', 20, 10), ex('Kettlebell curl', '20 kg', 4, '10 tot 12', 20, 10)])]),
    pick(level, [ex('Ab wheel op de knieën', 'lichaamsgewicht', 3, '4 tot 6', 0, 4), ex('Ab wheel op de knieën', 'lichaamsgewicht', 3, '6 tot 8', 0, 6), ex('Ab wheel op de knieën', 'lichaamsgewicht', 3, '8 tot 10', 0, 8)]),
  ];
}

type StrengthDay = 'rug' | 'borst' | 'mix';
const BENCH_SAFETY = 'Bankdrukken altijd met de vangarmen of vangbokken 2 tot 3 cm onder je borst. 2 herhalingen over houden, 2 min rust.';
const STRENGTH_DAY: Record<StrengthDay, { title: string; list: (l: number, bench?: boolean) => Exercise[]; minutes: number; detail: string; benchDetail?: string; benchMinutes?: number }> = {
  rug: { title: 'Kracht: trekken en benen', list: backDay, minutes: 35, detail: 'Pull-ups en chin-ups om en om: 20 sec rust ertussen, 1:30 na elk paar. De rest dicht bij falen (1 tot 2 herhalingen over), 1 min rust.',
    benchDetail: 'Pull-ups en chin-ups om en om: 20 sec rust ertussen, 1:30 na elk paar. Squat met stang licht: 3 herhalingen over, vangarmen net onder je diepste punt. Row met stang: voorovergebogen, rug recht, stang naar je navel. De rest dicht bij falen (1 tot 2 herhalingen over), 1 min rust.' },
  borst: { title: 'Kracht: duwen en heupen', list: chestDay, minutes: 35, detail: 'Clean and press: elke herhaling opnieuw cleanen, per set van arm wisselen. Swings explosief uit de heupen. 1 min rust tussen sets.',
    benchMinutes: 40, benchDetail: `Eerst bankdrukken, zwaar. ${BENCH_SAFETY} Clean and press: elke herhaling opnieuw cleanen, per set van arm wisselen. Swings explosief uit de heupen. De rest 1 min rust.` },
  mix: { title: 'Kracht: KB Pure', list: mixDay, minutes: 40, detail: 'Swings op elke minuut (10 rondes). Daarna pull-ups en push-ups met 40 sec rust, de rest met 1 min rust. Liever goede herhalingen dan veel.',
    benchDetail: `Swings op elke minuut (10 rondes). Daarna pull-ups en bankdrukken om en om, 1 min rust. ${BENCH_SAFETY.split('.')[0]}. Squat met stang: vangarmen net onder je diepste punt, 2 tot 3 herhalingen over, 2 min rust. De rest 1 min rust. Liever goede herhalingen dan veel.` },
};

const lighten = (list: Exercise[]): Exercise[] => list.map(e => ({ ...e, light: true, sets: Math.max(1, Math.ceil(e.sets / 2)), reps: e.reps.replace('bijna max', 'rustig, ver van falen') }));

const strengthItem = (day: StrengthDay, level: number, light = false, bench = false): PlannedItem => {
  const d = STRENGTH_DAY[day];
  const list = d.list(level, bench);
  return {
    slotId: `kracht-${day}`,
    kind: 'strength',
    title: d.title,
    minutes: light ? 15 : (bench && d.benchMinutes) || d.minutes,
    exercises: light ? lighten(list) : list,
    detail: light ? 'Licht: halve sets, ruim binnen je kunnen.' : (bench && d.benchDetail) || d.detail,
  };
};

// ---------------------------------------------------------------------------
// Looptrainingen
// ---------------------------------------------------------------------------

const STRIDES = 'Sluit af met 6 keer 20 sec soepel versnellen, 1 min wandelen tussendoor.';

const easy = (minutes: number, strides = false): PlannedItem => ({
  slotId: 'run-easy',
  kind: 'run',
  title: strides ? 'Rustige loop met versnellingen' : 'Rustige loop',
  minutes,
  detail: `Rustig: ${easyText()}, je kunt in hele zinnen praten.${strides ? ' ' + STRIDES : ''}`,
});

const commute = (): PlannedItem => ({
  slotId: 'run-commute',
  kind: 'run',
  title: 'Teruglopen van werk',
  minutes: 80,
  detail: '15 km rustig. De auto gaat met je vriendin mee terug. Lukt het niet, dan een rustige loop van 50 min.',
});

const progression = (minutes: number): PlannedItem => ({
  slotId: 'run-quality',
  kind: 'run',
  title: 'Progressieve duurloop',
  minutes,
  detail: 'Rustig beginnen, de laatste 10 min comfortabel hard (losse woorden, geen zinnen).',
});

const tempo = (tempoMin: number): PlannedItem => ({
  slotId: 'run-quality',
  kind: 'run',
  title: `Tempoloop, ${tempoMin} min tempo`,
  minutes: 25 + tempoMin,
  detail: `15 min inlopen, ${tempoMin} min comfortabel hard aan 1 stuk (rond je 10 km-tempo of iets langzamer), 10 min uitlopen. Geen baan nodig.`,
});

const hills = (minutes: number): PlannedItem => ({
  slotId: 'run-quality',
  kind: 'run',
  title: 'Heuvelloop',
  minutes,
  detail: 'Route met heuvels. Elke klim stevig omhoog, boven rustig herstellen, de rest rustig. Geen vaste herhalingen.',
});

const long = (minutes: number, terrain: 'weg' | 'trail'): PlannedItem => ({
  slotId: 'run-long',
  kind: 'run',
  title: `Lange loop (${terrain})`,
  minutes,
  detail: terrain === 'trail' ? `Rustig (${easyText()}). Heuvels omhoog mag stevig, omlaag rustig.` : `Rustig: ${easyText()}, je moet kunnen praten.`,
});

const optionalEasy = (minutes: number): PlannedItem => ({ ...easy(minutes), slotId: 'run-extra', title: 'Extra rustige loop', optional: true });
// Halve marathon Montferland, zondag 17 januari 2027.
// HM-tempo als richtpunt: iets langzamer dan je drempeltempo (4:53), rond 5:05 per km. Ga op gevoel:
// comfortabel hard, losse woorden, geen zinnen.
const HM_PACE = 'rond 5:05 per km, iets langzamer dan je drempeltempo';

const hmTempo = (): PlannedItem => ({
  slotId: 'run-quality',
  kind: 'run',
  title: 'Duurloop met HM-tempo',
  minutes: 50,
  detail: `15 min inlopen, 2 keer 10 min op HM-tempo (${HM_PACE}) met 3 min rustig ertussen, 10 min uitlopen.`,
});

const hmSharpen = (): PlannedItem => ({
  slotId: 'run-quality',
  kind: 'run',
  title: 'Kort op HM-tempo',
  minutes: 40,
  detail: `15 min inlopen, 3 keer 5 min op HM-tempo (${HM_PACE}) met 2 min rustig ertussen, 10 min uitlopen. Het moet makkelijk voelen.`,
});

const hmRace = (): PlannedItem => ({
  slotId: 'race',
  kind: 'race',
  title: 'Halve marathon Montferland',
  detail: `10 min rustig inlopen met een paar versnellingen. De eerste 5 km bewust rustig, daarna op HM-tempo (${HM_PACE}). Voelt het na 15 km goed, dan mag het harder. Onderweg drinken.`,
});

const rest = (title = 'Rust', detail?: string): PlannedItem => ({ slotId: 'rust', kind: 'rest', title, detail });
const free = (): PlannedItem => ({ slotId: 'vrij', kind: 'free', title: 'Vrij', detail: 'Rustig fietsen, wandelen of niks. Niet hard fietsen na een lange zaterdag.' });

// ---------------------------------------------------------------------------
// Testweek
// ---------------------------------------------------------------------------

function testWeek(level: number): PlannedItem[][] {
  return [
    [
      { slotId: 'test-pullups', kind: 'test', title: 'Test: strikte pull-ups', detail: 'Uitgerust, na een korte warming-up. Zoveel mogelijk strikte herhalingen in 1 set.' },
      { slotId: 'test-pushups', kind: 'test', title: 'Test: push-ups', detail: 'Na de pull-uptest en voor de krachttraining. 1 set zo veel mogelijk, borst tot vlak boven de vloer, lichaam recht. Stop als je romp doorzakt. Vandaag geen push-ups tussendoor.' },
      strengthItem('rug', level, true, true),
    ],
    [{ slotId: 'test-cooper', kind: 'test', title: 'Test: Cooper (12 min)', minutes: 40, detail: '15 min inlopen met een paar versnellingen, dan 12 min zo ver mogelijk, daarna uitlopen. Vlak parcours. Doel: 3000 m.' }],
    [
      strengthItem('borst', level, true, true),
      { slotId: 'test-press', kind: 'test', title: 'Test: press 28 kg', optional: true, detail: 'Strikte press met 28 kg, zwakste arm telt. Alleen als je fris bent.' },
    ],
    [easy(30)],
    [rest()],
    [{ slotId: 'test-10k', kind: 'test', title: 'Test: 10 km', minutes: 70, detail: '15 min inlopen, dan 10 km zo snel als je kunt, of een 10 km-wedstrijd. Doel: onder 43 min.' }],
    [{ slotId: 'test-meten', kind: 'test', title: 'Rust en meten', detail: 'Gewicht en buikomtrek op navelhoogte, na het opstaan en voor het ontbijt.' }],
  ];
}

// ---------------------------------------------------------------------------
// Weekschema
// ---------------------------------------------------------------------------

interface WeekSpec {
  light?: boolean;
  test?: boolean;
  note?: string;
  days: PlannedItem[][];
}

// Woensdag KB Pure, vrijdag duwen en heupen: zo zit de zware swingdag niet vlak voor de lange zaterdag.
// Week 1 houdt de oude volgorde, omdat duwen en heupen op woensdag 18 november al gedaan is.
// Stang en bankdrukken zitten erin vanaf week 3 (30 november 2026); weken 1 en 2 blijven zoals ze gedaan zijn.
function standard(o: { level: number; tue: PlannedItem; thu: PlannedItem; sat: PlannedItem; sun?: PlannedItem[]; light?: boolean; note?: string; oldOrder?: boolean; noBench?: boolean }): WeekSpec {
  const bench = !o.noBench;
  // Eén rustige loop per week met versnellingen: dinsdag, anders donderdag (niet in een lichte week)
  const hasStrides = (i: PlannedItem) => !!i.detail?.includes('versnellen');
  if (!o.light && !hasStrides(o.tue) && !hasStrides(o.thu)) {
    if (o.tue.slotId === 'run-easy') o = { ...o, tue: easy(o.tue.minutes ?? 40, true) };
    else if (o.thu.slotId === 'run-easy') o = { ...o, thu: easy(o.thu.minutes ?? 40, true) };
  }
  const wed: StrengthDay = o.oldOrder ? 'borst' : 'mix';
  const fri: StrengthDay = o.oldOrder ? 'mix' : 'borst';
  return {
    light: o.light,
    note: o.note,
    days: [
      [strengthItem('rug', o.level, o.light, bench)],
      [o.tue],
      [strengthItem(wed, o.level, o.light, bench)],
      [o.thu],
      [strengthItem(fri, o.level, o.light, bench)],
      [o.sat],
      o.sun ?? [free()],
    ],
  };
}

function block1Week(w: number): WeekSpec {
  switch (w) {
    case 1: return standard({ level: 0, tue: easy(35), thu: easy(40), sat: long(90, 'weg'), oldOrder: true, noBench: true });
    case 2: return standard({ level: 0, tue: easy(40), thu: easy(45), sat: long(95, 'trail'), noBench: true });
    case 3: return standard({ level: 0, tue: easy(45, true), thu: commute(), sat: long(95, 'weg'), note: 'Nieuw: oefeningen met de stang. Bankdrukken vanaf woensdag 2 december. Begin elke nieuwe oefening met de lege stang (20 kg): stel de vangarmen af en zoek je startgewicht.' });
    case 4: return standard({ level: 0, tue: easy(40), thu: easy(40), sat: long(75, 'weg'), sun: [rest()], light: true, note: 'Lichte week.' });
    case 5: return standard({ level: 0, tue: progression(50), thu: commute(), sat: long(100, 'trail') });
    case 6: return standard({ level: 0, tue: progression(50), thu: easy(50), sat: long(105, 'weg') });
    case 7: return standard({ level: 0, tue: hmTempo(), thu: easy(55), sat: long(120, 'weg'), note: 'Laatste zware week voor de halve marathon: duurloop met HM-tempo en je langste loop (2 uur rustig).' });
    case 8: return {
      light: true,
      note: 'Lichte week.',
      days: [[easy(40)], [strengthItem('rug', 0, true, true)], [rest()], [rest()], [rest()], [rest()], [rest('Rust', 'Morgen wandelen of 30 min heel rustig.')]],
    };
    case 9: return {
      light: true,
      note: 'Wedstrijdweek: halve marathon Montferland op zondag 17 januari. Weinig volume, frisse benen.',
      days: [[easy(30)], [hmSharpen()], [strengthItem('rug', 0, true, true)], [easy(30, true)], [rest()], [{ ...easy(20, true), title: 'Benen los voor de wedstrijd' }], [hmRace()]],
    };
    case 10: return {
      light: true,
      note: 'Herstelweek na de halve marathon. Alles rustig, de testweek volgt.',
      days: [[rest('Rust', 'Wandelen mag.')], [easy(30)], [strengthItem('mix', 0, true, true)], [easy(40)], [strengthItem('borst', 0, true, true)], [long(60, 'weg')], [free()]],
    };
    default: return { test: true, note: 'Testweek: meet waar je staat.', days: testWeek(0) };
  }
}

function laterWeek(blockNr: number, w: number): WeekSpec {
  const level = Math.min(blockNr - 1, 2);
  const extra = Math.min(blockNr - 2, 3) * 5; // elke blok iets langer, max +15 min
  const hillsBlock = blockNr % 2 === 1;
  if (w === 8) return { test: true, note: 'Testweek: meet waar je staat.', days: testWeek(level) };
  if (w === 4) {
    return standard({ level, tue: easy(40, true), thu: easy(40), sat: long(75, 'weg'), light: true, note: 'Lichte week.' });
  }
  const idx = w < 4 ? w - 1 : w - 2; // 0..5 voor de opbouwweken
  const tempoMin = Math.min([20, 20, 25, 25, 30, 30][idx] + extra, 40);
  const tue = hillsBlock && idx % 2 === 1 ? hills(50 + extra) : tempo(tempoMin);
  const thu = w === 2 || w === 6 ? commute() : easy(45 + idx * 2 + extra);
  const sat = long(Math.min([90, 95, 100, 100, 105, 110][idx] + extra, 120), idx % 2 === 0 ? 'trail' : 'weg');
  return standard({ level, tue, thu, sat, sun: [optionalEasy(40), free()] });
}

export function weekSpec(week: number): WeekSpec {
  const b = blockOfWeek(week);
  const w = week - b.firstWeek + 1;
  return b.nr === 1 ? block1Week(w) : laterWeek(b.nr, w);
}

// ---------------------------------------------------------------------------
// Verschuiven
// Een shift op dag a zet daar een rustdag neer; alles vanaf a schuift een dag op
// tot de eerstvolgende rust- of vrije dag, die verdwijnt. Is er geen vrije dag meer
// in de week, dan schuift de laatste dag door naar de maandag van de week erna.
// ---------------------------------------------------------------------------

const isEmptyDay = (d: PlannedItem[]) => d.every(i => i.kind === 'rest' || i.kind === 'free' || i.optional);

const shiftedRest = (): PlannedItem => ({ slotId: 'rust', kind: 'rest', title: 'Rust (verschoven)', detail: 'De training van vandaag staat nu op een latere dag.' });

function insertAt(days: PlannedItem[][], a: number, content: PlannedItem[]): PlannedItem[] | null {
  const j = days.findIndex((d, idx) => idx > a && isEmptyDay(d));
  if (j >= 0) {
    days.splice(j, 1);
    days.splice(a, 0, content);
    return null;
  }
  const overflow = days[6];
  days.splice(6, 1);
  days.splice(a, 0, content);
  return isEmptyDay(overflow) ? null : overflow;
}

const weekCache = new Map<string, { days: PlannedItem[][]; carry: PlannedItem[] | null; moved: boolean }>();

/** Dagen van een week na verschuivingen, plus wat doorschuift naar de week erna. */
export function daysOfWeek(week: number, moves: Move[] = [], depth = 0): { days: PlannedItem[][]; carry: PlannedItem[] | null; moved: boolean } {
  const live = moves.filter(m => !m.deleted);
  const key = `${week}|${live.map(m => `${m.id}:${m.updatedAt}:${m.op}:${m.week}:${m.a}:${m.b ?? ''}:${m.at}`).join(',')}`;
  const hit = weekCache.get(key);
  if (hit) return hit;

  const days = weekSpec(week).days.map(d => d.map(i => ({ ...i })));
  let carry: PlannedItem[] | null = null;
  let moved = false;

  // Doorgeschoven training uit de vorige week komt op maandag
  if (depth < 6 && live.some(m => m.week === week - 1 || m.week < week - 1)) {
    const prev = daysOfWeek(week - 1, live, depth + 1);
    if (prev.carry) {
      carry = insertAt(days, 0, prev.carry);
      moved = true;
    }
  }

  for (const m of live.filter(m => m.week === week && m.op !== 'busy').sort((x, y) => x.at - y.at)) {
    moved = true;
    if (m.op === 'swap' && m.b != null) {
      [days[m.a], days[m.b]] = [days[m.b], days[m.a]];
    } else if (m.op === 'shift') {
      const out = insertAt(days, m.a, [shiftedRest()]);
      if (out) carry = carry ? [...carry, ...out] : out;
    }
  }

  const result = { days, carry, moved };
  if (weekCache.size > 500) weekCache.clear();
  weekCache.set(key, result);
  return result;
}

// ---------------------------------------------------------------------------
// Plan voor een dag, rekening houdend met blokken (Defensie, ziek, wedstrijd)
// ---------------------------------------------------------------------------

export interface DayPlan {
  date: ISODate;
  week: number;
  block?: PlanBlock;
  items: PlannedItem[];
  event?: Block;
  lightWeek: boolean;
  testWeek: boolean;
  weekNote?: string;
  status: 'voor' | 'actief';
  moved?: boolean;
  busy?: boolean;
}

// ---------------------------------------------------------------------------
// Drukke week: alleen de kern blijft staan
// ---------------------------------------------------------------------------

export const BUSY_NOTE = 'Drukke week: alleen de lange loop (iets korter), één andere loop en één krachttraining. De rest vervalt en telt niet als gemist.';

export function isBusyWeek(week: number, moves: Move[] = []): boolean {
  return busyFrom(week, moves) !== null;
}

/** Vanaf welke dag (0 = maandag) de drukke week geldt, of null. */
export function busyFrom(week: number, moves: Move[] = []): number | null {
  const m = moves.find(m => !m.deleted && m.op === 'busy' && m.week === week);
  return m ? m.a : null;
}

/**
 * Welke trainingen blijven staan in een drukke week: per dag de slotIds.
 * Dagen voor `from` blijven zoals ze waren en tellen mee voor de kern.
 */
export function busyKeep(days: PlannedItem[][], from = 0): Set<string> {
  const keep = new Set<string>();
  const past = days.slice(0, from).flat().filter(i => !i.optional);
  for (let d = 0; d < from; d++) for (const i of days[d]) keep.add(`${d}:${i.slotId}`);
  const find = (pred: (i: PlannedItem) => boolean) => {
    for (let d = from; d < days.length; d++) {
      const it = days[d].find(i => !i.optional && pred(i));
      if (it) return `${d}:${it.slotId}`;
    }
    return null;
  };
  const had = (pred: (i: PlannedItem) => boolean) => past.some(pred);
  const long = had(i => i.slotId === 'run-long') ? null : find(i => i.slotId === 'run-long');
  const run = had(i => i.kind === 'run' && i.slotId !== 'run-long') ? null : find(i => i.slotId === 'run-quality') ?? find(i => i.kind === 'run' && i.slotId !== 'run-long');
  const strength = had(i => i.kind === 'strength') ? null : find(i => i.slotId === 'kracht-mix') ?? find(i => i.kind === 'strength');
  for (const k of [long, run, strength]) if (k) keep.add(k);
  return keep;
}

function applyBusy(items: PlannedItem[], wd: number, keep: Set<string>): PlannedItem[] {
  return items.map(i => {
    if (i.kind === 'rest' || i.kind === 'free' || i.kind === 'test') return i;
    if (keep.has(`${wd}:${i.slotId}`)) {
      return i.slotId === 'run-long' && i.minutes ? { ...i, minutes: Math.round((i.minutes * 0.8) / 5) * 5 } : i;
    }
    return { slotId: `vervallen-${i.slotId}`, kind: 'rest', title: `Vervallen: ${i.title.charAt(0).toLowerCase()}${i.title.slice(1)}`, detail: 'Drukke week. Bewust overgeslagen, telt niet als gemist.' };
  });
}

const BLOCKING: Block['kind'][] = ['defensie', 'ziek', 'anders'];

export function eventOn(date: ISODate, events: Block[]): Block | undefined {
  return events.find(b => !b.deleted && inRange(date, b.start, b.end));
}

export function planForDay(date: ISODate, events: Block[] = [], moves: Move[] = []): DayPlan {
  const week = weekOf(date);
  const wd = (diffDays(date, mondayOf(date)) + 7) % 7;
  const event = eventOn(date, events);

  if (week < 1) {
    return { date, week, items: [rest('Nog niet begonnen', 'Het schema start maandag 16 november 2026.')], lightWeek: false, testWeek: false, status: 'voor', event };
  }

  const spec = weekSpec(week);
  const weekDays = daysOfWeek(week, moves);
  let items = weekDays.days[wd].map(i => ({ ...i }));

  // Defensieweek telt als lichte week: lopen 30% korter
  const weekStart = mondayOfWeek(week);
  const weekEnd = addDays(weekStart, 6);
  const defensieInWeek = events.some(b => !b.deleted && b.kind === 'defensie' && b.start <= weekEnd && b.end >= weekStart);
  let lightWeek = !!spec.light;
  let weekNote = spec.note;
  if (defensieInWeek && !spec.light && !spec.test) {
    lightWeek = true;
    weekNote = 'Defensieweek: lichte week, lopen 30% korter.';
    items = items.map(i => (i.kind === 'run' && i.minutes ? { ...i, minutes: Math.round((i.minutes * 0.7) / 5) * 5 } : i));
  }

  const from = busyFrom(week, moves);
  const busy = from !== null && !spec.test;
  if (busy && wd >= from) {
    items = applyBusy(items, wd, busyKeep(weekDays.days, from));
    weekNote = BUSY_NOTE;
  }

  if (event && BLOCKING.includes(event.kind)) {
    const detail = event.kind === 'defensie' ? 'Geen training. Dit telt als belasting.' : event.kind === 'ziek' ? 'Herstellen. Niet inhalen.' : undefined;
    items = [rest(event.label, detail)];
  } else if (event && event.kind === 'wedstrijd') {
    items = [{ slotId: 'race', kind: 'race', title: event.label, detail: 'Wedstrijd. Rustig inlopen, de dag erna rustig of vrij.' }];
  } else {
    const after = events.find(b => !b.deleted && b.kind === 'defensie' && addDays(b.end, 1) === date);
    if (after) items = [rest('Herstel na Defensie', 'Rust of wandelen. Je eerste loop daarna is rustig en kort.')];
    // Dag voor een wedstrijd: kort en rustig
    const before = events.find(b => !b.deleted && b.kind === 'wedstrijd' && addDays(b.start, -1) === date);
    if (before) items = [easy(20, true)];
  }

  return { date, week, block: blockOfWeek(week), items, event, lightWeek, testWeek: !!spec.test, weekNote, status: 'actief', moved: weekDays.moved, busy };
}

export function planForWeek(week: number, events: Block[] = [], moves: Move[] = []): DayPlan[] {
  const start = mondayOfWeek(week);
  return Array.from({ length: 7 }, (_, i) => planForDay(addDays(start, i), events, moves));
}

/** Geplande loopminuten in een week (zonder optionele lopen). */
export function plannedRunMinutes(week: number, events: Block[] = [], moves: Move[] = []): number {
  return planForWeek(week, events, moves)
    .flatMap(d => d.items)
    .filter(i => (i.kind === 'run' || (i.kind === 'test' && i.minutes)) && !i.optional)
    .reduce((s, i) => s + (i.minutes ?? 0), 0);
}

/** Pull-ups tussendoor ('grease the groove') op ma t/m vr. */
export function gtgDay(date: ISODate): boolean {
  const wd = (diffDays(date, mondayOf(date)) + 7) % 7;
  return weekOf(date) >= 1 && wd < 5;
}

/** Eerstvolgende testweek (maandag) vanaf een datum. */
export function nextTestWeek(date: ISODate): ISODate {
  let w = Math.max(weekOf(date), 1);
  while (!isTestWeek(w)) w++;
  return mondayOfWeek(w);
}

// ---------------------------------------------------------------------------
// Doelen
// ---------------------------------------------------------------------------

export type GoalMetric = 'cooper' | 'tenK' | 'waist';

export interface Goal {
  id: string;
  title: string;
  metric: GoalMetric;
  target?: number;
  lowerIsBetter?: boolean;
  unit: string;
}

export const GOALS: Goal[] = [
  { id: 'cooper', title: '3000 m op de Cooper-test', metric: 'cooper', target: 3000, unit: 'm' },
  { id: 'tenK', title: '10 km onder 43 minuten', metric: 'tenK', target: 43 * 60, lowerIsBetter: true, unit: '' },
  { id: 'build', title: 'Fitte bouw', metric: 'waist', lowerIsBetter: true, unit: 'cm buikomtrek' },
];
