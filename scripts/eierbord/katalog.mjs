// Katalogen i eierbordet: møbler, ting på veggen, klær, kjæledyr og rommet, slik appen har dem.
// Alt leses fra appens kjerne (ios/App/App/Etasje/motor.js), så bildene er de ekte tingene. Endringer skrives i kilden
// (scripts/etasje/prototype.html, og startpakken i src/lib/leilighet.js), og så bygges kjernen og serverprisene på nytt
// (scripts/bygg-etasje.mjs + scripts/bygg-leilighet-varer.mjs). Går byggingen galt, settes filene tilbake.
// Eierbordet gir aldri ting eller vorskroner til noen, og rører ikke det folk allerede eier.
import { readFileSync, writeFileSync, statSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const ROT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const PROTO = join(ROT, 'scripts', 'etasje', 'prototype.html');
const MOTOR = join(ROT, 'ios', 'App', 'App', 'Etasje', 'motor.js');
const LEIL = join(ROT, 'src', 'lib', 'leilighet.js');
const VARER = join(ROT, 'src', 'lib', 'leilighet-varer.js');

// ---------------- lese ----------------
let cache = null;
/** Kjører kjernen (samme fil som appen kjører) og henter katalogen med bilder */
function kjerne() {
  const t = statSync(MOTOR).mtimeMs;
  if (cache && cache.t === t) return cache.d;
  const ctx = vm.createContext({ console, APPDEMO: 1 });
  vm.runInContext(readFileSync(MOTOR, 'utf8'), ctx, { filename: 'motor.js' });
  const d = JSON.parse(vm.runInContext(`JSON.stringify((() => {
    const ting = (k) => ({ id: k.id, navn: k.navn, stil: k.tema, pris: k.pris || 0, sj: k.sj || 0, ny: k.ny ? 1 : 0, hylle: typeAv(k), w: k.w, d: k.d || 0, svg: mini(k) });
    const grunn = JSON.parse(JSON.stringify(meg0));
    const paFigur = (slot, id) => { const o = JSON.parse(JSON.stringify(grunn)); try { GARD[slot].sett(o, id); } catch (e) {} return '<svg viewBox="-26 -104 52 108">' + fig(o, 1, 0, false) + '</svg>'; };
    return {
      mobler: Object.values(kat).map(ting), vegg: Object.values(vkat).map(ting),
      plagg: Object.entries(GARD).flatMap(([slot, g]) => g.ting.map((t) => ({ id: t.id, slot, slotNavn: g.navn, bryter: g.bryter ? 1 : 0, navn: t.navn, pris: t.pris || 0, sj: t.sj || 0, svg: paFigur(slot, t.id) }))),
      slotter: Object.entries(GARD).map(([s, g]) => [s, g.navn]),
      dyr: Object.entries(DYRDEF).map(([id, D]) => ({ id, navn: D.navn, pris: D.pris || 0, unik: D.unik ? 1 : 0, svg: '<svg viewBox="-34 -52 68 60">' + dyrTegn(id, false, 0, false, '', 0, 0) + '</svg>' })),
      stiler: STIL.filter((s) => s[0]), hyller: TEMA.filter(([id]) => !['ny', 'rar', 'sekk', 'rom', 'vegg', 'gulv'].includes(id)),
      vegg_f: VEGGF, gulv_f: GULVF, utvid: UTVID,
    };
  })())`, ctx));
  cache = { t, d };
  return d;
}

const S = "'((?:[^'\\\\]|\\\\.)*)'";
const jsStr = (s) => "'" + s.replace(/\\/g, '\\\\').replace(/'/g, "\\'") + "'";
const rx = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
// Møbler skrives K(...), gulvfliser FL(...) og ting på veggen VK(...): id, navn, stil, pris, sjeldenhet
const tingRx = (id, vegg) => new RegExp(`\\n(${vegg ? 'VK' : 'K|FL'})\\('${rx(id)}', ${S}, '(\\w+)', (\\d+), (\\d), `, 'g');
const NY_RX = /\n\[([^\]]*)\]\.forEach\(\(id\) => \{ \(kat\[id\] \|\| vkat\[id\]\)\.ny = 1; \}\);/;
const SKJULT_RX = /\n\[([^\]]*)\]\.forEach\(\(id\) => \{ const k = kat\[id\] \|\| vkat\[id\]; if \(k && k\.sj < 2\) k\.sj = 3; \}\);/;
const PRIS_RX = /\nObject\.entries\(\{([^}]*)\}\)\.forEach\(\(\[id, p\]\) => \{ const k = kat\[id\] \|\| vkat\[id\]; if \(k && k\.sj < 2\) k\.pris = p; \}\);/;
const TYPE_RX = /const TYPEKART = \{[\s\S]*?\};/;
const START_RX = /(eid: \{ mobler: )\{([^}]*)\}/;
const idListe = (m) => (m ? m[1].split(',').map((x) => x.trim().replace(/^'|'$/g, '')).filter(Boolean) : []);
const prisTabell = (raa) => Object.fromEntries([...(raa.match(PRIS_RX) || ['', ''])[1].matchAll(/(\w+): (\d+)/g)].map((m) => [m[1], Number(m[2])]));

/** Det kilden sier om hver ting (sjeldenheten før «skjult», og om tingen kan rettes herfra) */
function kilde(raa) {
  return { ny: new Set(idListe(raa.match(NY_RX))), skjult: new Set(idListe(raa.match(SKJULT_RX))), priser: prisTabell(raa), typekart: (raa.match(TYPE_RX) || [''])[0] };
}
function startpakke() {
  const m = readFileSync(LEIL, 'utf8').match(START_RX);
  return m ? Object.fromEntries([...m[2].matchAll(/(\w+): (\d+)/g)].map((x) => [x[1], Number(x[2])])) : {};
}
const lesStart = () => Number((readFileSync(LEIL, 'utf8').match(/export const START = (\d+);/) || [0, 5])[1]);

/** Hva som er låst for en ting, og hvorfor (vises i eierbordet) */
function laas(t, type) {
  if (type === 'dyr') return t.unik ? 'Unikt dyr: deles ut til én konto, kan ikke kjøpes.' : '';
  if (type === 'plagg') {
    if (t.bryter) return 'Slås av og på i ansiktet, har ingen pris.';
    if (t.sj === 2) return 'Spesialutgave: kan ikke kjøpes, og pris og sjeldenhet kan ikke endres.';
    if (!t.pris) return 'Gratis for alle. Den forblir gratis, fordi alle allerede har den.';
    return '';
  }
  if (t.sj === 2) return 'Spesialutgave: kan ikke kjøpes, og pris og sjeldenhet kan ikke endres.';
  if (!t.pris) return 'Gratis. Den forblir gratis.';
  return '';
}

export function liste(hva) {
  const d = kjerne(), raa = readFileSync(PROTO, 'utf8'), k = kilde(raa);
  if (hva === 'mobler' || hva === 'vegg') {
    const vegg = hva === 'vegg';
    const ting = d[hva].map((t) => {
      const treff = [...raa.matchAll(tingRx(t.id, vegg))];
      const sj = treff.length ? Number(treff[treff.length - 1][5]) : t.sj;
      const u = { ...t, sj, skjult: k.skjult.has(t.id) ? 1 : 0, ny: k.ny.has(t.id) ? 1 : 0 };
      return { ...u, laast: treff.length ? laas(u) : 'Står ikke på vanlig form i koden, så den kan ikke rettes herfra.', hylleLaast: vegg || t.hylle === 'gulv' ? 1 : 0 };
    });
    return { ting, stiler: d.stiler, hyller: d.hyller };
  }
  if (hva === 'plagg') return { ting: d.plagg.map((t) => ({ ...t, laast: laas(t, 'plagg') })), slotter: d.slotter };
  if (hva === 'dyr') return { ting: d.dyr.map((t) => ({ ...t, laast: laas(t, 'dyr') })) };
  if (hva === 'rom') {
    const mob = d.mobler.filter((t) => t.sj === 0 || t.sj === 1).map((t) => [t.id, t.navn]);
    return { vegg_f: d.vegg_f, gulv_f: d.gulv_f, utvid: d.utvid, start: lesStart(), maks: 10, startpakke: startpakke(), mobler: mob };
  }
  return { feil: 'Ukjent del av katalogen.' };
}

/** Økonomien slik den står nå, mot en tidligere versjon (standard: siste versjon i GitHub; «Legg ut» bruker sist utlagte): før → etter */
export function okonomi(base = 'HEAD') {
  const les = (tekst) => JSON.parse(tekst.slice(tekst.indexOf('export default ') + 15).trim().replace(/;$/, ''));
  let gammel, gStart = {};
  try {
    gammel = les(execFileSync('git', ['show', base + ':src/lib/leilighet-varer.js'], { cwd: ROT, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }));
    const m = execFileSync('git', ['show', base + ':src/lib/leilighet.js'], { cwd: ROT, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).match(START_RX);
    if (m) gStart = Object.fromEntries([...m[2].matchAll(/(\w+): (\d+)/g)].map((x) => [x[1], Number(x[2])]));
  } catch { return { endringer: [] }; }
  const ny = les(readFileSync(VARER, 'utf8')), d = kjerne(), ut = [];
  const navn = { ...ny.navn, ...Object.fromEntries(d.plagg.map((t) => [t.slot + ':' + t.id, t.navn + ' (' + t.slotNavn.toLowerCase() + ')'])), ...Object.fromEntries(d.dyr.map((t) => [t.id, t.navn])) };
  const SJ = ['vanlig', 'sjelden', 'kan ikke kjøpes', 'skjult fra butikken'];
  for (const del of ['mobler', 'plagg']) for (const id of new Set([...Object.keys(gammel[del] || {}), ...Object.keys(ny[del] || {})])) {
    const a = (gammel[del] || {})[id], b = (ny[del] || {})[id];
    if (!a || !b) { ut.push({ hva: navn[id] || id, for: a ? a[0] + ' kr' : 'fantes ikke', etter: b ? b[0] + ' kr' : 'borte' }); continue; }
    if (a[0] !== b[0]) ut.push({ hva: navn[id] || id, for: a[0] + ' kr', etter: b[0] + ' kr' });
    if (a[1] !== b[1]) ut.push({ hva: navn[id] || id, for: SJ[a[1]] || a[1], etter: SJ[b[1]] || b[1] });
  }
  for (const id of new Set([...Object.keys(gammel.dyr || {}), ...Object.keys(ny.dyr || {})])) if ((gammel.dyr || {})[id] !== (ny.dyr || {})[id]) ut.push({ hva: navn[id] || id, for: (gammel.dyr || {})[id] + ' kr', etter: (ny.dyr || {})[id] + ' kr' });
  if (JSON.stringify(gammel.utvid) !== JSON.stringify(ny.utvid)) ut.push({ hva: 'Større rom', for: gammel.utvid.join(' + ') + ' kr', etter: ny.utvid.join(' + ') + ' kr' });
  const sp = (o) => Object.entries(o).map(([k, n]) => (ny.navn[k] || k) + (n > 1 ? ' × ' + n : '')).join(', ') || 'ingenting';
  if (JSON.stringify(gStart) !== JSON.stringify(startpakke())) ut.push({ hva: 'Startpakken', for: sp(gStart), etter: sp(startpakke()) });
  return { endringer: ut };
}

// ---------------- skrive ----------------
const navnOk = (s) => typeof s === 'string' && s.trim().length >= 1 && s.trim().length <= 40 && !/[<>\u0000-\u001f]/.test(s);
const heltall = (x, min, maks) => Number.isInteger(x) && x >= min && x <= maks;
function bytt(raa, re, fn, minst = 1) {
  let n = 0;
  const ut = raa.replace(re, (...m) => { n++; return fn(...m); });
  if (n < minst) throw new Error('fant ikke stedet i koden');
  return ut;
}
function endreListe(raa, re, id, med) {
  return bytt(raa, re, (hel, inn) => {
    const l = idListe([hel, inn]).filter((x) => x !== id);
    if (med) l.push(id);
    return hel.replace('[' + inn + ']', () => '[' + l.map((x) => "'" + x + "'").join(', ') + ']');
  });
}

/** Bygger kjernen og serverprisene på nytt. Går det galt, settes filene tilbake og byggingen kjøres igjen. */
function byggMed(filer) {
  const for_ = filer.map(([f]) => [f, readFileSync(f, 'utf8')]);
  for (const [f, tekst] of filer) writeFileSync(f, tekst);
  const bygg = () => {
    execFileSync(process.execPath, [join(ROT, 'scripts', 'bygg-etasje.mjs')], { cwd: ROT, stdio: 'pipe' });
    execFileSync(process.execPath, [join(ROT, 'scripts', 'bygg-leilighet-varer.mjs')], { cwd: ROT, stdio: 'pipe' });
  };
  try { bygg(); cache = null; kjerne(); }
  catch (e) {
    for (const [f, tekst] of for_) writeFileSync(f, tekst);
    try { bygg(); } catch {}
    cache = null;
    throw new Error('Appen kunne ikke bygges med endringen, så ingenting er lagret. (' + String(e.stderr || e.message).split('\n').filter(Boolean).slice(-1)[0] + ')');
  }
}

export function lagre(b) {
  try { return lagreInne(b); } catch (e) { return { feil: e.message }; }
}
function lagreInne(b) {
  const hva = String(b.hva || ''), id = String(b.id || '');
  let raa = readFileSync(PROTO, 'utf8');
  if (hva === 'mobler' || hva === 'vegg') {
    const vegg = hva === 'vegg', l = liste(hva), t = l.ting.find((x) => x.id === id);
    if (!t) return { feil: 'Fant ikke tingen.' };
    if (!navnOk(b.navn)) return { feil: 'Navnet må være 1–40 tegn.' };
    if (!l.stiler.some(([s]) => s === b.stil) && b.stil !== t.stil) return { feil: 'Velg en stil.' };
    const kan = !t.laast, pris = kan ? Number(b.pris) : t.pris, sj = kan ? Number(b.sj) : t.sj;
    if (kan && !heltall(pris, 1, 100000)) return { feil: 'Prisen må være et helt tall fra 1 til 100 000.' };
    if (kan && sj !== 0 && sj !== 1) return { feil: 'Velg vanlig eller sjelden.' };
    if (t.laast && /koden/.test(t.laast)) return { feil: t.laast };
    const iTabell = id in prisTabell(raa);
    // Alle stedene tingen er skrevet (noen er tegnet på nytt senere i koden, og den siste gjelder) får samme verdier
    raa = bytt(raa, tingRx(id, vegg), (hel, fn, n, s, p, j) => `\n${fn}('${id}', ${jsStr(b.navn.trim())}, '${b.stil}', ${iTabell || !kan ? p : pris}, ${kan ? sj : j}, `);
    if (iTabell && kan) raa = bytt(raa, PRIS_RX, (hel) => hel.replace(new RegExp(`([{ ])${rx(id)}: \\d+`), (m, f) => `${f}${id}: ${pris}`));
    raa = endreListe(raa, NY_RX, id, !!b.ny);
    if (kan || t.skjult) raa = endreListe(raa, SKJULT_RX, id, !!b.skjult);
    if (!t.hylleLaast && b.hylle && b.hylle !== t.hylle) {
      if (!l.hyller.some(([h]) => h === b.hylle) || b.hylle === 'gulv') return { feil: 'Velg en hylle.' };
      raa = bytt(raa, TYPE_RX, (blokk) => {
        let ny = blokk.replace(/(\w+): '([^']*)'/g, (m, k, ids) => `${k}: '${ids.split(' ').filter((x) => x && x !== id).join(' ')}'`);
        if (b.hylle !== 'pynt') ny = bytt(ny, new RegExp(`(\\b${b.hylle}: ')([^']*)'`), (m, f, ids) => `${f}${ids ? ids + ' ' : ''}${id}'`);
        return ny;
      });
    }
    byggMed([[PROTO, raa]]);
    return { ok: true };
  }
  if (hva === 'plagg') {
    const slot = String(b.slot || ''), t = kjerne().plagg.find((x) => x.id === id && x.slot === slot);
    if (!t) return { feil: 'Fant ikke plagget.' };
    if (!navnOk(b.navn)) return { feil: 'Navnet må være 1–40 tegn.' };
    const kan = !laas(t, 'plagg'), pris = kan ? Number(b.pris) : t.pris, sj = kan ? Number(b.sj) : t.sj;
    if (kan && !heltall(pris, 1, 100000)) return { feil: 'Prisen må være et helt tall fra 1 til 100 000.' };
    if (kan && sj !== 0 && sj !== 1) return { feil: 'Velg vanlig eller sjelden.' };
    const start = raa.search(new RegExp(`\\n  ${rx(slot)}: \\{ navn: `));
    if (start < 0) return { feil: 'Fant ikke plassen i garderoben.' };
    const etter = raa.slice(start + 1).search(/\n {2}\w+: \{ navn: |\n\};/);
    const slutt = start + 1 + etter;
    const del = bytt(raa.slice(start, slutt), new RegExp(`GT\\('${rx(id)}', ${S}((?:, \\d+)?(?:, \\d)?)\\)`, 'g'),
      () => `GT('${id}', ${jsStr(b.navn.trim())}${pris || sj ? ', ' + pris : ''}${sj ? ', ' + sj : ''})`);
    byggMed([[PROTO, raa.slice(0, start) + del + raa.slice(slutt)]]);
    return { ok: true };
  }
  if (hva === 'dyr') {
    const t = kjerne().dyr.find((x) => x.id === id);
    if (!t) return { feil: 'Fant ikke dyret.' };
    if (!navnOk(b.navn)) return { feil: 'Navnet må være 1–40 tegn.' };
    const pris = t.unik ? 0 : Number(b.pris);
    if (!t.unik && !heltall(pris, 1, 100000)) return { feil: 'Prisen må være et helt tall fra 1 til 100 000.' };
    raa = bytt(raa, new RegExp(`\\n  ${rx(id)}: \\{ navn: ${S}([^\\n]*)`), (hel, n, rest) =>
      `\n  ${id}: { navn: ${jsStr(b.navn.trim())}${t.unik ? rest : rest.replace(/pris: \d+/, 'pris: ' + pris)}`);
    byggMed([[PROTO, raa]]);
    return { ok: true };
  }
  if (hva === 'rom') {
    const hex = (l) => Array.isArray(l) && l.length >= 2 && l.length <= 24 && l.every((f) => /^#[0-9A-Fa-f]{6}$/.test(f)) && new Set(l.map((f) => f.toUpperCase())).size === l.length;
    const filer = [];
    if (b.vegg_f || b.gulv_f || b.utvid) {
      if (b.vegg_f) { if (!hex(b.vegg_f)) return { feil: 'Veggfargene må være 2–24 ulike farger.' }; raa = bytt(raa, /const VEGGF = \[[^\]]*\];/, () => `const VEGGF = [${b.vegg_f.map((f) => "'" + f.toUpperCase() + "'").join(', ')}];`); }
      if (b.gulv_f) { if (!hex(b.gulv_f)) return { feil: 'Gulvfargene må være 2–24 ulike farger.' }; raa = bytt(raa, /const GULVF = \[[^\]]*\];/, () => `const GULVF = [${b.gulv_f.map((f) => "'" + f.toUpperCase() + "'").join(', ')}];`); }
      if (b.utvid) {
        const [a, c] = b.utvid.map(Number);
        if (!heltall(a, 1, 100000) || !heltall(c, 0, 100000)) return { feil: 'Prisene for større rom må være hele tall.' };
        raa = bytt(raa, /const UTVID = \[\d+, \d+\];/, () => `const UTVID = [${a}, ${c}];`);
      }
      filer.push([PROTO, raa]);
    }
    if (b.startpakke) {
      const lov = new Map(liste('rom').mobler), sp = Object.entries(b.startpakke);
      if (sp.length > 12 || sp.some(([k, n]) => !lov.has(k) || !heltall(Number(n), 1, 5))) return { feil: 'Startpakken kan ha opptil 12 slags vanlige møbler, 1–5 av hver.' };
      const leil = bytt(readFileSync(LEIL, 'utf8'), START_RX, (hel, f) => `${f}{ ${sp.map(([k, n]) => `${k}: ${Number(n)}`).join(', ')} }`);
      filer.push([LEIL, leil]);
    }
    if (!filer.length) return { feil: 'Ingenting å lagre.' };
    byggMed(filer);
    return { ok: true };
  }
  return { feil: 'Ukjent del av katalogen.' };
}
