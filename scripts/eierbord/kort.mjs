// Kortene i eierbordet: leser og skriver kortfilene i kodemappa (src/data). Ingenting går ut før det er lagt ut.
// - decks.json + decks.en.json: kortstokkene til lekene. Kortene står i samme rekkefølge på norsk og engelsk,
//   så et kort legges til, endres og fjernes på samme plass i begge filene.
// - quiz/*.json: Kategorikongen, én fil per kategori, med de seks spørsmålsformene (src/lib/quiz.ts).
import { readFileSync, writeFileSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const DATA = join(dirname(fileURLToPath(import.meta.url)), '..', '..', 'src', 'data');
const DECKS = join(DATA, 'decks.json'), DECKS_EN = join(DATA, 'decks.en.json'), QUIZ = join(DATA, 'quiz');

/** Leser en JSON-fil og husker teksten, så bare den delen som endres skrives om */
function les(fil) {
  const raa = readFileSync(fil, 'utf8');
  return { fil, raa, data: JSON.parse(raa), crlf: raa.includes('\r\n') };
}
/** Bytter ut innholdet i én liste i filteksten (fra linja etter «"navn": [» til linja med «]»), med samme innrykk som før.
 *  Resten av filen står urørt. Før filen skrives, sjekkes det at den nye teksten gir nøyaktig de dataene vi ville ha. */
function skrivListe(f, fra, navn, innrykk, linjer) {
  const nl = f.crlf ? '\r\n' : '\n';
  const start = f.raa.indexOf(nl + innrykk + JSON.stringify(navn) + ': [', fra);
  if (start < 0) throw new Error('fant ikke ' + navn);
  const forsteLinje = f.raa.indexOf(nl, start + nl.length) + nl.length;
  const slutt = f.raa.indexOf(nl + innrykk + ']', forsteLinje - nl.length);
  if (slutt < 0) throw new Error('fant ikke slutten på ' + navn);
  let midt = linjer.length ? linjer.join(',\n') + '\n' : '';
  if (f.crlf) midt = midt.replace(/\n/g, '\r\n');
  const ny = f.raa.slice(0, forsteLinje) + midt + f.raa.slice(slutt + nl.length);
  if (JSON.stringify(JSON.parse(ny)) !== JSON.stringify(f.data)) throw new Error('filen ville blitt feil – ingenting er lagret');
  f.ny = ny;
}
/** Én verdi på én linje, slik Kategorikongen-filene er skrevet: { "q": "…", "alt": ["a", "b"], "svar": 1 } */
function enLinje(v) {
  if (Array.isArray(v)) return '[' + v.map(enLinje).join(', ') + ']';
  if (v && typeof v === 'object') return '{ ' + Object.entries(v).map(([k, x]) => JSON.stringify(k) + ': ' + enLinje(x)).join(', ') + ' }';
  return JSON.stringify(v);
}
/** Samme rekkefølge på feltene som i et kort som finnes fra før, så filen bare endres der teksten er endret */
function ordne(obj, mal) {
  if (typeof obj !== 'object') return obj;
  const ut = {};
  for (const k of Object.keys(mal && typeof mal === 'object' ? mal : {})) if (obj[k] !== undefined) ut[k] = obj[k];
  for (const k of Object.keys(obj)) if (ut[k] === undefined) ut[k] = obj[k];
  return ut;
}
/** Norsk og engelsk skrives sammen: begge sjekkes før noen av dem lagres */
function skrivBegge(F, E, slug) {
  skrivStokk(F, slug); skrivStokk(E, slug);
  writeFileSync(F.fil, F.ny); writeFileSync(E.fil, E.ny);
}
/** Kortene i én stokk i decks.json/decks.en.json: hver stokk står med ett mellomroms innrykk */
function skrivStokk(f, slug) {
  const fra = f.raa.indexOf((f.crlf ? '\r\n' : '\n') + ' ' + JSON.stringify(slug) + ': {');
  if (fra < 0) throw new Error('fant ikke ' + slug);
  const linjer = f.data[slug].items.map((it) => JSON.stringify(it, null, 1).replace(/\n/g, '\n   ').replace(/^/, '   '));
  skrivListe(f, fra, 'items', '  ', linjer);
}
/** Spørsmålene i én Kategorikongen-fil: enten ett spørsmål per linje eller utbrettet, slik filen er fra før */
function skrivQuiz(f) {
  const perLinje = /\n    \{ "q"/.test(f.raa);
  const linjer = f.data.sporsmal.map((s) => perLinje ? '    ' + enLinje(s) : JSON.stringify(s, null, 1).replace(/\n/g, '\n  ').replace(/^/, '  '));
  skrivListe(f, 0, 'sporsmal', perLinje ? '  ' : ' ', linjer);
}

const slugify = (s) => s.toLowerCase().replace(/æ/g, 'ae').replace(/ø/g, 'o').replace(/å/g, 'a').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
/** Navnet på hver lek, fra lekelista (content.json) */
function lekenavn() {
  const c = JSON.parse(readFileSync(join(DATA, 'content.json'), 'utf8'));
  const ut = {};
  for (const g of (c.find((x) => x.id === 'spill') || { groups: [] }).groups) for (const it of g.items) {
    const navn = (it.name && it.name.no) || '';
    ut[it.slug || slugify(navn)] = navn;
  }
  return ut;
}
// Leker som ikke står i lekelista får navnet sitt fra id-en: «sannhet-eller-drikk» → «Sannhet eller drikk»
const pent = (id) => id.charAt(0).toUpperCase() + id.slice(1).replace(/-/g, ' ').replace(/^(\d+) (\d+)$/, '$1-$2');
const FELT_NAVN = { t: 'Kortet', d: 'Forklaring', r: 'Kort navn på hjulet', k: 'Starten på kortet' };
const tekst = (x, n = 600) => String(x ?? '').replace(/[\u0000-\u0008\u000b-\u001f]/g, '').trim().slice(0, n);

/** Feltene en kortstokk har: t alltid, m (nivå) når stokken har nivåer, og de andre feltene kortene bruker */
function felter(lek) {
  if (lek.kind === 'rules') return [{ n: 't', navn: 'Regelen', paakrevd: true }];
  const nokler = new Set();
  for (const it of lek.items) for (const k of Object.keys(it)) if (k !== 'm') nokler.add(k);
  nokler.add('t');
  const antall = (k) => lek.items.filter((it) => it[k]).length;
  return [...nokler].sort((a, b) => (a === 't' ? -1 : b === 't' ? 1 : 0)).map((k) => ({ n: k, navn: FELT_NAVN[k] || k, paakrevd: antall(k) === lek.items.length }));
}
const somKort = (lek, it) => (lek.kind === 'rules' ? { t: it } : it);

// ---------------- Kategorikongen ----------------
const FORMER = ['valg', 'utenfor', 'sant', 'tall', 'rekke', 'fritt'];
/** Sjekker og rydder ett spørsmål. Svarer { s } eller { feil }. Samme regler som gyldig() i src/lib/quiz.ts. */
function rensSporsmal(inn) {
  const type = FORMER.includes(inn.type) ? inn.type : 'valg';
  const s = {};
  if (type !== 'valg') s.type = type;
  s.q = tekst(inn.q, 300);
  if (s.q.length < 5) return { feil: 'Skriv spørsmålet.' };
  const alt = Array.isArray(inn.alt) ? inn.alt.map((a) => tekst(a, 80)) : [];
  const fire = alt.length === 4 && alt.every(Boolean) && new Set(alt).size === 4;
  if (type === 'valg' || type === 'utenfor' || type === 'rekke') {
    if (!fire) return { feil: 'Skriv fire ulike alternativer.' };
    s.alt = alt;
  }
  if (type === 'valg' || type === 'utenfor') {
    const svar = Number(inn.svar);
    if (!(svar >= 0 && svar < 4)) return { feil: 'Velg hvilket alternativ som er riktig.' };
    s.svar = svar;
  }
  if (type === 'sant') {
    if (typeof inn.svar !== 'boolean') return { feil: 'Velg sant eller usant.' };
    s.svar = inn.svar;
  }
  if (type === 'tall') {
    const svar = Number(inn.svar), min = Number(inn.min), max = Number(inn.max), steg = Number(inn.steg);
    if (![svar, min, max].every(Number.isFinite)) return { feil: 'Skriv svaret, fra og til som tall.' };
    if (!(min < svar && svar < max)) return { feil: 'Svaret må ligge mellom fra og til.' };
    s.svar = svar;
    s.enhet = tekst(inn.enhet, 20);
    s.min = min; s.max = max;
    if (steg > 0) s.steg = steg;
  }
  if (type === 'fritt') {
    s.svar = tekst(inn.svar, 60);
    if (!s.svar) return { feil: 'Skriv svaret.' };
    const godtas = (Array.isArray(inn.godtas) ? inn.godtas : String(inn.godtas || '').split(',')).map((g) => tekst(g, 60)).filter(Boolean);
    if (godtas.length || Array.isArray(inn.godtas)) s.godtas = godtas;
  }
  const niva = Number(inn.niva);
  if (niva >= 1 && niva <= 3) s.niva = niva;
  const info = tekst(inn.info, 300);
  if (info) s.info = info;
  return { s };
}
const quizFiler = () => readdirSync(QUIZ).filter((f) => f.endsWith('.json')).sort();

// ---------------- svarene til eierbordet ----------------
export function leker() {
  const d = les(DECKS).data, en = les(DECKS_EN).data, navn = lekenavn();
  const stokker = Object.entries(d).filter(([, v]) => Array.isArray(v.items)).map(([id, v]) => ({
    id: 'deck:' + id, navn: navn[id] || pent(id), gruppe: 'Kortleker', antall: v.items.length,
    utenEngelsk: v.items.filter((it, i) => { const e = en[id] && en[id].items[i]; return !e || JSON.stringify(e) === JSON.stringify(it); }).length,
  })).sort((a, b) => a.navn.localeCompare(b.navn, 'nb'));
  const quiz = quizFiler().map((f) => {
    const q = les(join(QUIZ, f)).data;
    return { id: 'quiz:' + f.replace(/\.json$/, ''), navn: q.navn, gruppe: 'Kategorikongen', antall: q.sporsmal.length, droy: !!q.droy };
  }).sort((a, b) => a.navn.localeCompare(b.navn, 'nb'));
  return { leker: [...stokker, ...quiz] };
}

function finnQuiz(id) {
  const f = id.slice(5) + '.json';
  if (!quizFiler().includes(f)) return null;
  return join(QUIZ, f);
}

export function lek(id) {
  if (id.startsWith('quiz:')) {
    const fil = finnQuiz(id);
    if (!fil) return { feil: 'Fant ikke kategorien.' };
    const q = les(fil).data;
    return { id, navn: q.navn, type: 'quiz', droy: !!q.droy, kort: q.sporsmal.map((s, i) => ({ i, s })) };
  }
  const slug = id.slice(5), d = les(DECKS).data[slug], en = les(DECKS_EN).data[slug];
  if (!d || !Array.isArray(d.items)) return { feil: 'Fant ikke leken.' };
  return {
    id, navn: lekenavn()[slug] || pent(slug), type: 'deck', kind: d.kind, modes: d.modes || [], felter: felter(d),
    kort: d.items.map((it, i) => ({ i, no: somKort(d, it), en: en && en.items[i] !== undefined ? somKort(en, en.items[i]) : null })),
  };
}

/** Legger til (i = null) eller endrer ett kort. Kortstokker: no og en; Kategorikongen: s. */
export function lagre(b) {
  const id = String(b.id || '');
  const i = b.i === null || b.i === undefined ? null : Number(b.i);
  if (id.startsWith('quiz:')) {
    const fil = finnQuiz(id);
    if (!fil) return { feil: 'Fant ikke kategorien.' };
    const r = rensSporsmal(b.s || {});
    if (r.feil) return r;
    const f = les(fil);
    const sp = f.data.sporsmal, type = r.s.type || 'valg';
    if (i === null) sp.push(ordne(r.s, sp.find((x) => (x.type || 'valg') === type)));
    else if (Number.isInteger(i) && i >= 0 && i < sp.length) sp[i] = ordne(r.s, sp[i]);
    else return { feil: 'Fant ikke spørsmålet. Last siden på nytt.' };
    skrivQuiz(f);
    writeFileSync(fil, f.ny);
    return { ok: true };
  }
  const slug = id.slice(5), F = les(DECKS), E = les(DECKS_EN), d = F.data[slug], en = E.data[slug];
  if (!d || !Array.isArray(d.items) || !en || !Array.isArray(en.items)) return { feil: 'Fant ikke leken.' };
  const fl = felter(d);
  const bygg = (inn, sprak) => {
    if (d.kind === 'rules') { const t = tekst(inn && inn.t); return t ? { v: t } : { feil: 'Skriv regelen' + sprak + '.' }; }
    const it = {};
    for (const f of fl) {
      const v = tekst(inn && inn[f.n]);
      if (v) it[f.n] = v;
      else if (f.paakrevd) return { feil: 'Fyll ut «' + f.navn + '»' + sprak + '.' };
    }
    if (d.modes && d.modes.length) {
      const m = String((b.no && b.no.m) || '');
      if (!d.modes.some((x) => x.v === m)) return { feil: 'Velg nivå.' };
      it.m = m;
    }
    return { v: ordne(it, i === null ? d.items[0] : d.items[i]) };
  };
  const no = bygg(b.no, '');
  if (no.feil) return no;
  // Engelsk er valgfritt: mangler det, står den norske teksten til den er oversatt (vises som «mangler engelsk»)
  const harEn = b.en && Object.values(b.en).some((x) => tekst(x));
  const ennes = harEn ? bygg({ ...b.en, m: b.no && b.no.m }, ' på engelsk') : no;
  if (ennes.feil) return ennes;
  if (i === null) { d.items.push(no.v); en.items.push(ennes.v); }
  else if (Number.isInteger(i) && i >= 0 && i < d.items.length) { d.items[i] = no.v; en.items[i] = ennes.v; }
  else return { feil: 'Fant ikke kortet. Last siden på nytt.' };
  skrivBegge(F, E, slug);
  return { ok: true };
}

export function slett(b) {
  const id = String(b.id || ''), i = Number(b.i);
  if (id.startsWith('quiz:')) {
    const fil = finnQuiz(id);
    if (!fil) return { feil: 'Fant ikke kategorien.' };
    const f = les(fil);
    if (!(Number.isInteger(i) && i >= 0 && i < f.data.sporsmal.length)) return { feil: 'Fant ikke spørsmålet.' };
    if (b.tekst !== undefined && f.data.sporsmal[i].q !== b.tekst) return { feil: 'Kortet er endret siden du åpnet siden. Last siden på nytt.' };
    f.data.sporsmal.splice(i, 1);
    skrivQuiz(f);
    writeFileSync(fil, f.ny);
    return { ok: true };
  }
  const slug = id.slice(5), F = les(DECKS), E = les(DECKS_EN), d = F.data[slug], en = E.data[slug];
  if (!d || !en || !(Number.isInteger(i) && i >= 0 && i < d.items.length)) return { feil: 'Fant ikke kortet.' };
  const naa = somKort(d, d.items[i]).t;
  if (b.tekst !== undefined && naa !== b.tekst) return { feil: 'Kortet er endret siden du åpnet siden. Last siden på nytt.' };
  d.items.splice(i, 1); en.items.splice(i, 1);
  skrivBegge(F, E, slug);
  return { ok: true };
}
