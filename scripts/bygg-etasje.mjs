// Lager ios/App/App/Etasje/motor.js av scripts/etasje/prototype.html: den delte kjernen for etasjene (figurer, møbler,
// gange, sitting, dyr, prat). Kjernen er ren JavaScript uten nettside: appen kjører den i JavaScriptCore og tegner selv.
// Kjør `node scripts/bygg-etasje.mjs` når prototypen endres. `--test` kjører kjernen her og måler den.
import { readFileSync, writeFileSync } from 'node:fs';
import vm from 'node:vm';

const html = readFileSync(new URL('./etasje/prototype.html', import.meta.url), 'utf8');
let js = html.slice(html.indexOf('<script>') + 8, html.lastIndexOf('</script>'));
const bytt = (a, b) => { const n = js.split(a).length - 1; if (n !== 1) throw new Error(`Fant ${n} av: ${a.slice(0, 80)}`); js = js.replace(a, () => b); };

// Møbler tegnes én gang og huskes til de flyttes, snus, slås av eller (for dem som rører seg) til neste bilde
bytt('s = `<g data-i="${i}"${pr}>${m.av ? slukk(bakSort(k.tegn(lok(Pz, m))), m.k) : bakSort(k.tegn(lok(Pz, m)))}</g>`;',
  's = APPM(m, [i, pr, m.k, m.x, m.y, m.rot | 0, m.av ? 1 : 0, hz], () => `<g data-i="${i}"${pr}>${m.av ? slukk(bakSort(k.tegn(lok(Pz, m))), m.k) : bakSort(k.tegn(lok(Pz, m)))}</g>`);');
bytt('s: `<g pointer-events="none"${w.prove ? \' opacity=".6"\' : \'\'}>${w.av ? slukk(k.tegn(vlok(P, w)), w.k) : k.tegn(vlok(P, w))}</g>` });',
  's: APPM(w, [w.k, w.v, w.a, w.b, w.av ? 1 : 0, w.prove ? 1 : 0], () => `<g pointer-events="none"${w.prove ? \' opacity=".6"\' : \'\'}>${w.av ? slukk(k.tegn(vlok(P, w)), w.k) : k.tegn(vlok(P, w))}</g>`) });');
bytt("document.getElementById('ting').innerHTML = sorter(liste).map((t) => t.s).join('') + skilt;", 'APPUT.deler = sorter(liste); APPUT.skilt = skilt;');

const FOR = String.raw`/* LAGET AV scripts/bygg-etasje.mjs – ikke rediger for hånd. Kilden er scripts/etasje/prototype.html. */
'use strict';
var __klokke = 0, __tidere = [], __tid = 1, __el = {};
function __ny(id) {
  var lyttere = {}, attr = {};
  return { id: id, innerHTML: '', textContent: '', hidden: id === 'oppgang' || id === 'bytte' || id === 'fkort', value: '', dataset: {}, style: {}, title: '', onclick: null, __lyttere: lyttere, __attr: attr,
    classList: { toggle: function () {}, add: function () {}, remove: function () {}, contains: function () { return false; } },
    addEventListener: function (t, f) { (lyttere[t] = lyttere[t] || []).push(f); },
    setAttribute: function (k, v) { attr[k] = String(v); }, getAttribute: function (k) { return attr[k] == null ? null : attr[k]; },
    querySelector: function () { return __ny(''); }, querySelectorAll: function () { return []; }, closest: function () { return null; },
    focus: function () {}, scrollIntoView: function () {}, appendChild: function () {}, remove: function () {},
    getScreenCTM: function () { return { inverse: function () { return null; } }; },
    getBoundingClientRect: function () { return { x: 0, y: 0, left: 0, top: 0, width: 0, height: 0 }; } };
}
globalThis.window = globalThis;
globalThis.document = { getElementById: function (id) { return __el[id] || (__el[id] = __ny(id)); }, querySelector: function () { return __ny(''); }, querySelectorAll: function () { return []; }, addEventListener: function () {}, createElement: function (t) { return __ny(t); }, body: __ny('body') };
globalThis.performance = { now: function () { return __klokke; } };
globalThis.requestAnimationFrame = function () { return 0; };
globalThis.setTimeout = function (f, ms) { var id = __tid++; __tidere.push({ id: id, t: __klokke + (ms || 0), f: f }); return id; };
globalThis.clearTimeout = function (id) { __tidere = __tidere.filter(function (q) { return q.id !== id; }); };
globalThis.DOMPoint = function (x, y) { this.x = x; this.y = y; }; globalThis.DOMPoint.prototype.matrixTransform = function () { return this; };
var APPUT = { deler: [], skilt: '' }, APPSVG = {}, APPN = 1, APPANIM = {};
`;

const ETTER = '\n' + readFileSync(new URL('./etasje/dor.js', import.meta.url), 'utf8');

const ut = FOR + js + ETTER;
writeFileSync(new URL('../ios/App/App/Etasje/motor.js', import.meta.url), ut);
console.log('motor.js skrevet:', Math.round(ut.length / 1024), 'kB');

if (process.argv.includes('--test')) {
  const ctx = vm.createContext({ console }); vm.runInContext(ut, ctx, { filename: 'motor.js' });
  const kjor = (k) => vm.runInContext(k, ctx);
  let maks = 0, sum = 0, n = 0, tegn = 0; const sett = new Set();
  const steg = () => { const t0 = performance.now(), b = JSON.parse(kjor('APP.steg(33)')), dt = performance.now() - t0; maks = Math.max(maks, dt); sum += dt; n++; tegn += JSON.stringify(b).length; for (const d of b.d) if (d[0] === 0 && !sett.has(d[1])) { sett.add(d[1]); if (!kjor(`APP.svg(${d[1]})`)) throw new Error('mangler svg ' + d[1]); } return b; };
  let b; for (let i = 0; i < 90; i++) b = steg();
  console.log('rom:', b.rom, b.ti, '| deler:', b.d.length, 'faste:', b.d.filter((d) => d[0] === 0).length, '| statisk', kjor("APP.lag('s')").length, 'flatt', kjor("APP.lag('f')").length);
  // Husket tegning skal være lik fersk tegning for møbler som ikke rører seg
  console.log('husk-avvik:', kjor(`(() => { const c = ROM[naa]; let feil = []; c.ting.forEach((m) => { const k = kat[m.k]; if (k.flis || k.flat || !m.__s) return; const hz = hoydeAv(m.x, m.y), Pz = hz ? (x, y, z = 0) => P(x, y, z + hz) : P; const f = (m.av ? slukk(bakSort(k.tegn(lok(Pz, m))), m.k) : bakSort(k.tegn(lok(Pz, m)))); if (!m.__s.includes(f) && !Object.keys(APPANIM).some((n) => APPANIM[n] && n.split('|')[2] === m.k)) feil.push(m.k); }); return feil.join(',') || 'ingen'; })()`));
  kjor('APP.trykk(ox + 0, oy + 16 * 6, "")'); for (let i = 0; i < 60; i++) b = steg(); console.log('etter trykk på gulvet:', b.st);
  const fig0 = b.d.find((d) => d[2].startsWith('f:')); kjor(`APP.trykk(0, 0, ${JSON.stringify(fig0[2])})`); b = steg(); console.log('kort:', b.ko, kjor('APP.kort()').slice(0, 90)); kjor("APP.kortValg('venn'); APP.kortValg('lukk')"); b = steg(); console.log('kort lukket:', b.ko === '');
  kjor("APP.klikk('prat', { si: '0' }); APP.klikk('prat', { gjor: 'juble' })"); for (let i = 0; i < 40; i++) b = steg(); console.log('snakkeboble i skilt:', b.k.includes('Skål!'));
  const et = JSON.parse(kjor('APP.etasjer()')); console.log('etasjer:', et.map((e) => e.etg + ' ' + e.navn + (e.dor !== 'apen' ? ' (' + e.dor + ')' : '')).join(' · '));
  for (const e of et) { kjor(`APP.gaaInn(${JSON.stringify(e.id)})`); for (let i = 0; i < 75; i++) b = steg(); if (b.rom !== e.id) console.log('  kom ikke inn i', e.id, '→', b.st); }
  // Innredning: prøve, kjøpe, sette ut fra Sekken
  kjor("APP.gaaInn(MITT)"); for (let i = 0; i < 80; i++) b = steg();
  console.log('innred på:', kjor('APP.innred(1)'), '| rom', b.rom); let k = JSON.parse(kjor("APP.katalog('sitte', '', '')")); console.log('katalog sitte:', k.varer.length, 'varer,', k.faner.length, 'faner,', k.stiler.length, 'stiler');
  let ledig = kjor(`(() => { const c = ROM[naa]; for (let x = 0; x < c.nx; x++) for (let y = 1; y < c.ny; y++) if (passer(T('${k.varer[0].id}', x, y))) return [x, y]; return null; })()`);
  kjor(`APP.klikk('butikk', { vare: '${k.varer[0].id}' })`); b = steg(); console.log('valgt vare:', JSON.stringify(b.v));
  const s0 = b.saldo; kjor(`APP.trykk(ox + (${ledig[0]} - ${ledig[1]}) * 32, oy + (${ledig[0]} + ${ledig[1]} + 1) * 16, '')`); b = steg(); console.log('på prøve:', JSON.stringify(b.v), 'prøver', b.pr, '|', b.st);
  kjor("APP.klikk('valgt', { h: 'snu' })"); b = steg(); console.log('snudd:', b.st); kjor("APP.klikk('valgt', { h: 'kjopen' })"); b = steg(); console.log('kjøpt:', b.st, '| saldo', s0, '→', b.saldo, 'prøver', b.pr);
  kjor("APP.klikk('valgt', { h: 'fjern' })"); b = steg(); k = JSON.parse(kjor("APP.katalog('sekk', '', '')")); console.log('i Sekken:', b.st, '|', k.faner.find((f) => f[0] === 'sekk')[1], k.varer.length, 'slag');
  k = JSON.parse(kjor("APP.katalog('rom', '', '')")); kjor("APP.klikk('butikk', { rm: 'veggM', x: 'stripe' })"); kjor("APP.klikk('butikk', { rm: 'dorL', x: 'ringe' })"); console.log('rom:', k.rom.nx + '×' + k.rom.ny, 'utvid', k.rom.utv, '| veggmønster', kjor('ROM[naa].veggM'), '| dør', kjor('ROM[naa].dorL'));
  k = JSON.parse(kjor("APP.katalog('ny', '', 'sofa')")); console.log('søk sofa:', k.info);
  let minier = 0; for (const id of JSON.parse(kjor('JSON.stringify([...Object.keys(kat), ...Object.keys(vkat)])'))) { const m = kjor(`APP.mini(${JSON.stringify(id)})`); if (!m || !JSON.parse(m).svg) throw new Error('mini mangler: ' + id); minier++; } console.log('småbilder:', minier);
  // Profil, bytting og gaver
  let pf = JSON.parse(kjor('APP.profil()')); kjor("APP.klikk('profil', { pt: '2' }); APP.klikk('profil', { pm: '1' }); APP.klikk('profil', { pdans: '6' }); APP.klikk('profil', { pd: 'katt' }); APP.klikk('profil', { pv: '0' })"); let pf2 = JSON.parse(kjor('APP.profil()'));
  console.log('profil: tittel', pf.titler[pf.tittel][0], '→', pf2.titler[pf2.tittel][0], '| dans:', pf2.melding, '| dyr:', pf2.dyr.filter((d) => d.valgt).map((d) => d.navn).join(), '| hylle', pf.hylle.map((h) => h && h.navn).join('/'), '→', pf2.hylle.map((h) => h && h.navn).join('/'), '| saldo', pf.saldo, '→', pf2.saldo);
  kjor('APP.innred(0)'); kjor('APP.gaaInn(VERT)'); for (let i = 0; i < 80; i++) b = steg();
  kjor("APP.trykk(0, 0, 'f:ida')"); b = steg(); let kk = JSON.parse(kjor('APP.kort()')); console.log('kort: merker', kk.merker.length, 'hylle', kk.hylle.map((h) => h.navn).join('/'), 'kan gi', kk.gaver.length, 'slag');
  kjor(`APP.klikk('fkort', { gi: '${kk.gaver[0].id}' })`); b = steg(); console.log('gave:', b.st, '| kort lukket:', b.ko === '');
  kjor("APP.trykk(0, 0, 'f:ida')"); steg(); kjor("APP.kortValg('bytt')"); b = steg(); let bt = JSON.parse(kjor('APP.bytte()')); console.log('bytte åpnet med', bt.navn, '| kort lukket:', b.ko === '', '| kan legge inn', bt.sekk.length, 'slag');
  kjor(`APP.klikk('bytte', { inn: '${bt.sekk[0].id}' }); APP.klikk('bytte', { kr: '50' })`); for (let i = 0; i < 50; i++) b = steg(); bt = JSON.parse(kjor('APP.bytte()')); console.log('tilbud: gir', bt.mitt.map((x) => x.navn).join(), '+', bt.kr, 'kr, får', bt.deres.map((x) => x.navn).join());
  kjor("APP.klikk('bytte', { b: 'godta' })"); for (let i = 0; i < 90; i++) b = steg(); console.log('bytte ferdig:', b.by === '', '|', b.st);
  b = steg(); console.log('innred av:', b.inn, '|', b.st.slice(0, 60));
  console.log(`steg: snitt ${(sum / n).toFixed(2)} ms, verst ${maks.toFixed(1)} ms, ${n} bilder, snitt ${Math.round(tegn / n / 1024)} kB per bilde, ${sett.size} faste tegninger`);
}
