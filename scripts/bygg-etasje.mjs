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

const ETTER = String.raw`
/* ---------- Appens dør inn til kjernen ---------- */
function APPM(m, deler, lag) {
  const hva = deler.join('|'); let anim = APPANIM[hva];
  if (anim === undefined) { const t0 = tid, a = lag(); tid = t0 + .37; const b = lag(); tid = t0; anim = APPANIM[hva] = a !== b; }
  const n = anim ? hva + '|' + Math.floor(tid * 5) : hva;
  if (m.__n !== n) { if (m.__id) delete APPSVG[m.__id]; m.__n = n; m.__s = lag(); m.__id = APPN++; APPSVG[m.__id] = m.__s; }
  return m.__s;
}
globalThis.APP = (() => {
  let statisk = '', flatt = '', sv = 0, fv = 0;
  const falsk = (tag) => ({ closest(sel) { const m = /^\[data-([a-z]+)\]$/.exec(sel); if (!m || !tag) return null; const [hva, verdi] = tag.split(':'); return hva === m[1] ? { dataset: { [hva]: verdi == null ? '1' : verdi } } : null; } });
  const kall = (id, type, e) => { for (const f of (__el[id] && __el[id].__lyttere[type]) || []) f(e); };
  const merkeAv = (ref, c) => ref === meg ? 'meg' : folk.includes(ref) ? 'f:' + ref.id : dyrene.includes(ref) ? 'dyr:' + dyrene.indexOf(ref) : c.ting.includes(ref) ? 'i:' + c.ting.indexOf(ref) : '';
  return {
    /* Ett steg fram i tid (ms). Svaret er bildet som skal tegnes, som JSON. */
    steg(ms) {
      __klokke += ms;
      const naaT = __tidere.filter((q) => q.t <= __klokke); __tidere = __tidere.filter((q) => q.t > __klokke); for (const q of naaT) q.f();
      bilde(__klokke);
      const c = ROM[naa], s = __el.statisk.innerHTML, f = __el.flatt.innerHTML;
      if (s !== statisk) { statisk = s; sv++; } if (f !== flatt) { flatt = f; fv++; }
      const vb = (__el.rom.__attr.viewBox || '0 0 600 500').split(' ').map(Number);
      return JSON.stringify({ vb: [vb[2], vb[3]], s: sv, f: fv, m: __el.merke.innerHTML, k: APPUT.skilt,
        d: APPUT.deler.map((t) => t.ref.__s === t.s ? [0, t.ref.__id, merkeAv(t.ref, c)] : [1, t.s, merkeAv(t.ref, c)]),
        st: __el.status.textContent, ti: __el.tittel.textContent, op: !__el.oppgang.hidden, ko: fkort ? fkort.id : '', rom: naa, lik: [c.liker, LIKT.has(naa) ? 1 : 0], gave: GAVER.length ? FOLK[GAVER[0].fra].navn : '' });
    },
    svg(id) { return APPSVG[id] || ''; },
    lag(hva) { return hva === 's' ? statisk : flatt; },
    trykk(x, y, tag) { kall('rom', 'pointerdown', { clientX: x, clientY: y, target: falsk(tag) }); },
    klikk(id, data) { kall(id, 'click', { target: { id, closest: () => ({ dataset: data }) }, currentTarget: __el[id] }); },
    valg() { return JSON.stringify({ fraser: FRASER, gester: GESTER }); },
    etasjer() { const topp = Math.max(...Object.values(ROM).map((x) => x.liker)); __el.oppgang.hidden = true;
      return JSON.stringify(Object.entries(ROM).sort((a, b) => b[1].etg - a[1].etg).map(([id, c]) => ({ id, navn: c.navn, etg: c.etg, liker: c.liker, besok: c.besok, her: id === naa, mitt: id === MITT, vert: id === VERT, dor: id === MITT ? 'apen' : c.dorL, topp: c.liker === topp }))); },
    gaaInn(id) { if (id !== naa) gaaInn(id); },
    kort() { if (!fkort) return ''; const id = fkort.id, p = NPROF[id] || NPROF.emil; return JSON.stringify({ id, navn: FOLK[id].navn, tittel: p.tittel, niva: p.niva, motto: p.motto, farge: p.farge, venn: VENNER.has(id), figur: fig(FOLK[id], 0, 0, false, 0) }); },
    kortValg(h) { if (fkort) APP.klikk('fkort', { fk: h }); },
  };
})();
`;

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
  console.log(`steg: snitt ${(sum / n).toFixed(2)} ms, verst ${maks.toFixed(1)} ms, ${n} bilder, snitt ${Math.round(tegn / n / 1024)} kB per bilde, ${sett.size} faste tegninger`);
}
