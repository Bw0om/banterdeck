// Lager ios/App/App/Etasje/motor.js av scripts/etasje/prototype.html: den delte kjernen for etasjene (figurer, møbler,
// gange, sitting, dyr, prat). Kjernen er ren JavaScript uten nettside: appen kjører den i JavaScriptCore og tegner selv.
// Kjør `node scripts/bygg-etasje.mjs` når prototypen endres. `--test` kjører kjernen her og måler den.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import vm from 'node:vm';

const html = readFileSync(new URL('./etasje/prototype.html', import.meta.url), 'utf8').replace(/\r\n/g, '\n');   // samme resultat uansett linjeskift i arbeidsmappa
let js = html.slice(html.indexOf('<script>') + 8, html.lastIndexOf('</script>'));
const bytt = (a, b) => { const n = js.split(a).length - 1; if (n !== 1) throw new Error(`Fant ${n} av: ${a.slice(0, 80)}`); js = js.replace(a, () => b); };

// Møbler tegnes én gang og huskes til de flyttes, snus, slås av eller (for dem som rører seg) til neste bilde
bytt('s = `<g data-i="${i}"${pr}>${m.av ? slukk(bakSort(k.tegn(lok(Pz, m))), m.k) : bakSort(k.tegn(lok(Pz, m)))}</g>`;',
  's = APPM(m, [i, pr, m.k, m.x, m.y, m.rot | 0, m.av ? 1 : 0, hz, k.kant ? soneNok(soneStil(c, m.x, m.y)) : 0], () => `<g data-i="${i}"${pr}>${m.av ? slukk(bakSort(k.tegn(lok(Pz, m))), m.k) : bakSort(k.tegn(lok(Pz, m)))}</g>`);');
bytt('s: `<g pointer-events="none"${w.prove ? \' opacity=".6"\' : \'\'}>${w.av ? slukk(k.tegn(vlok(P, w)), w.k) : k.tegn(vlok(P, w))}</g>` });',
  's: APPM(w, [w.k, w.v, w.a, w.b, w.av ? 1 : 0, w.prove ? 1 : 0], () => `<g pointer-events="none"${w.prove ? \' opacity=".6"\' : \'\'}>${w.av ? slukk(k.tegn(vlok(P, w)), w.k) : k.tegn(vlok(P, w))}</g>`) });');
bytt("document.getElementById('ting').innerHTML = sorter(liste).map((t) => t.s).join('') + skilt;", 'APPUT.deler = sorter(liste); APPUT.skilt = skilt;');

// Garderoben lytter på et element appen kan nå (APP.klikk('skap', …))
bytt("document.querySelector('.skap').addEventListener", "document.getElementById('skap').addEventListener");
// Speilet og profilfiguren fra nettsiden tegnes ikke i appen, og oppdelte steg (APPHOPP) regner uten å tegne
bytt("  tegn();\n  document.getElementById('speil').innerHTML = fig(meg0, speilRetn, tid * 9, speilGaar, 0);\n  const pf = document.getElementById('pfig');", "  if (!APPHOPP) tegn();\n  const pf = null;");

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
    insertAdjacentHTML: function (p, h) { this.innerHTML += h; }, focus: function () {}, scrollIntoView: function () {}, appendChild: function () {}, remove: function () {},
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
var APPUT = { deler: [], skilt: '' }, APPSVG = {}, APPN = 1, APPANIM = {}, APPHOPP = 0, APPLYD = [];
/* Løkka: alt som gjentar seg (møbler som rører seg, dans, spilling) går rundt på 2π sekunder, delt i APP_N bilder
   (24 i sekundet). Bevegelsene i kjernen bruker bare heltall-takter, så løkka går rundt uten hopp. APPA = noe gikk i
   løkka i dette bildet: da tegner appen 24 bilder i sekundet. */
var APP_N = 151, APP_DT = 2 * Math.PI / 151, APPA = 0;
function APPNR() { return Math.floor(tid / APP_DT) % APP_N; }
function APPLOOP() { return APPNR() * APP_DT; }
`;

const ETTER = '\n' + readFileSync(new URL('./etasje/dor.js', import.meta.url), 'utf8').replace(/\r\n/g, '\n');

const ut = FOR + js + ETTER;
writeFileSync(new URL('../ios/App/App/Etasje/motor.js', import.meta.url), ut);

// Nettsiden og TV-en kjører samme kjerne i en egen tråd (Web Worker) og får ferdige SVG-lag tilbake. src/klient/leilighet.js tegner dem.
const ARBEIDER = String.raw`
;(function () {
  var sist = { vb: '', s: -1, f: -1, d: '', m: '', ti: '' }, paa = true, rolig = 0;
  function send() {
    var b = JSON.parse(APP.steg(33)), ut = { t: 'b' }, endret = false;
    var vb = b.vb.join(' '); if (vb !== sist.vb) { sist.vb = vb; ut.vb = b.vb; endret = true; }
    if (b.s !== sist.s) { sist.s = b.s; ut.s = APP.lag('s'); endret = true; }
    if (b.f !== sist.f) { sist.f = b.f; ut.f = APP.lag('f'); endret = true; }
    if (b.m !== sist.m) { sist.m = b.m; ut.m = b.m; endret = true; }
    var d = ''; for (var i = 0; i < b.d.length; i++) d += '<g data-t="' + b.d[i][2] + '"' + (b.d[i].length > 4 ? ' transform="translate(' + b.d[i][3] + ' ' + b.d[i][4] + ')"' : '') + '>' + APP.svg(b.d[i][1]) + '</g>'; d += b.k;   /* figurer og dyr kommer uten plassen i bildet: den settes her */
    if (d !== sist.d) { sist.d = d; ut.d = d; endret = true; }
    if (b.ti !== sist.ti) { sist.ti = b.ti; ut.ti = b.ti; endret = true; }
    rolig = b.g ? 0 : rolig + 1;
    if (endret) postMessage(ut);
  }
  var n = 0;
  setInterval(function () {
    if (!paa) return;
    /* Står alt stille, holder det med noen få bilder i sekundet (blunking og lamper) */
    n++; if (rolig > 30 && n % 4) { APP.steg(33); return; }
    try { send(); } catch (e) { postMessage({ t: 'feil', m: String(e && e.message || e) }); }
  }, 33);
  onmessage = function (e) {
    var q = e.data || {};
    if (q.t === 'paa') { paa = !!q.v; return; }
    if (q.t === 'kall' && typeof APP[q.m] === 'function') {
      var v = ''; try { v = APP[q.m].apply(APP, q.a || []); } catch (x) { v = ''; }
      rolig = 0;
      if (q.id) postMessage({ t: 'svar', id: q.id, v: v == null ? '' : v });
    }
  };
  postMessage({ t: 'klar' });
})();
`;
mkdirSync(new URL('../public/etasje/', import.meta.url), { recursive: true });
writeFileSync(new URL('../public/etasje/arbeider.js', import.meta.url), ut + ARBEIDER);
writeFileSync(new URL('../src/lib/etasje-versjon.js', import.meta.url), `// LAGET AV scripts/bygg-etasje.mjs – ikke rediger her.\nexport const ETASJE_VERSJON = '${createHash('sha1').update(ut + ARBEIDER).digest('hex').slice(0, 10)}';\n`);
console.log('motor.js skrevet:', Math.round(ut.length / 1024), 'kB');

// Nettsiden og TV-en tegner samme figur: figuren og standardblokka klippes ut av prototypen til en liten modul
const figurNett = (() => {
  const L = readFileSync(new URL('./etasje/prototype.html', import.meta.url), 'utf8').split(/\r?\n/);
  const linje = (start) => { const x = L.find((l) => l.startsWith(start)); if (!x) throw new Error('figur-ny: fant ikke ' + start); return x; };
  const fra = L.findIndex((l) => l.startsWith('const ERME = ')), figStart = L.findIndex((l) => l.startsWith('function fig(')), til = L.findIndex((l, i) => i > figStart && l === '}');
  const s0 = L.findIndex((l) => l.startsWith('/* <FIGUR-STANDARD>')), s1 = L.findIndex((l) => l.startsWith('/* </FIGUR-STANDARD>'));
  if (fra < 0 || figStart < fra || til < 0 || s0 < 0 || s1 < s0) throw new Error('figur-ny: fant ikke figuren i prototypen');
  return ['// LAGET AV scripts/bygg-etasje.mjs fra scripts/etasje/prototype.html – ikke rediger her.', '// Den nye figuren (samme tegning som i appen), til hodene på nettsiden og TV-en.',
    linje('const B = '), linje('const F = '), linje('const mork = '), linje('const st = '), ...L.slice(fra, til + 1), linje('const HUD = '), linje('const HAARF = '), linje('const KLF = '), ...L.slice(s0, s1 + 1),
    'export { fig, standardFig, portrettFig, FIGUR_VALG };', ''].join('\n');
})();
writeFileSync(new URL('../src/lib/figur-ny.js', import.meta.url), figurNett);
console.log('figur-ny.js skrevet:', Math.round(figurNett.length / 1024), 'kB');

if (process.argv.includes('--test')) {
  // Slik appen kjører kjernen: bare det som er ekte
  { const ekte = vm.createContext({ console }); vm.runInContext(ut, ekte, { filename: 'motor.js' }); const k = (x) => vm.runInContext(x, ekte); let b; for (let i = 0; i < 60; i++) b = JSON.parse(k('APP.steg(33)'));
    const pf = JSON.parse(k('APP.profil()')), bs = JSON.parse(k('APP.besok()')), g = JSON.parse(k("APP.garderobe('over')")); k('APP.gardFerdig()');
    { const p0 = k("APP.portrett('', 'spiller-a', '')"), p1 = k("APP.portrett('', 'spiller-a', '')"), p2 = k("APP.portrett('', 'spiller-b', 'oi')"), p3 = k("APP.portrett('', 'spiller-a', 'flat')");
      const egen = k(`APP.portrett('{"hud":"#8A5A3A","haar":{"t":"bolle","f":"#1C1B1F"},"over":{"t":"topp","f":"#FFD23F"},"briller":"briller"}', 'x', '')`);
      console.log('portrett: likt hver gang:', p0 === p1 && p0.length > 500, '| oi og flat er egne:', p2 !== p0 && p3 !== p0 && p2.includes('#7CC6FE'), '| egen figur:', egen.includes('#8A5A3A') && egen.includes('#FFD23F'), '| tåler tull:', k("APP.portrett('{tull', 'y', '')").length > 500 && k("APP.portrett('{\"hud\":1}', 'y', '')").length > 500);
      { const N = await import('../src/lib/figur-ny.js?' + Date.now()); let ulike = 0, n = 0;
        const figs = k(`JSON.stringify(Object.entries(GARD).flatMap(([slot, g]) => g.bryter ? [] : g.ting.map((t) => { const o = { hud: "#F2C6A0", haar: { t: "lang", f: "#E8B84A" }, over: { t: "tee", f: "#FFF8EE" }, under: { t: "shorts", f: "#1C1B1F" }, sko: { t: "sko", f: "#1C1B1F" }, hatt: { t: "ingen", f: "#FF5B1F" }, hals: { t: "ingen", f: "#D8362F" }, briller: "" }; g.sett(o, t.id); return o; })))`);
        for (const o of JSON.parse(figs)) for (const u of ['', 'oi', 'flat']) { n++; if (N.fig(N.portrettFig(o, 'x', null), 0, 0, false, 0, u ? { ut: u } : null) !== k(`APP.portrett(${JSON.stringify(JSON.stringify(o))}, 'x', '${u}')`)) ulike++; }
        const pj = '{"fhud":"#5A3A26","fh":"#FF9CC2","ftopp":"#D8362F","haar":"mohawk","skjegg":"bart"}', gjest = k(`APP.portrett('', 'gjest', '', '${pj}')`);
        console.log('figur-ny (nett) mot kjernen:', n, 'tegninger,', ulike, 'ulike | gjestens valg:', gjest === N.fig(N.portrettFig(null, 'gjest', JSON.parse(pj)), 0, 0, false, 0, null) && gjest.includes('#5A3A26') && gjest.includes('#FF9CC2') && gjest.includes('#D8362F') && gjest !== k("APP.portrett('', 'gjest', '')")); }
      if (process.env.PORTRETT_UT) writeFileSync(process.env.PORTRETT_UT, JSON.stringify(['spiller-a', 'spiller-b', 'vert', 'Ola', 'k3j2', 'zz9'].flatMap((n) => ['', 'oi', 'flat'].map((u) => k(`APP.portrett('', '${n}', '${u}')`))).concat(['', 'oi', 'flat'].map((u) => k(`APP.portrett('{"hud":"#8A5A3A","haar":{"t":"bolle","f":"#1C1B1F"},"over":{"t":"topp","f":"#FFD23F"},"briller":"briller","hatt":{"t":"krone","f":"#F2B92C"},"skjegg":"full"}', 'x', '${u}')`))))); }
    console.log('EKTE: rom', k('Object.keys(ROM).join()'), '|', b.ti, '| figurer', b.d.filter((d) => d[2].startsWith('f:')).length, '| møbler', k('ROM[MITT].ting.map((m) => m.k).join()'), '| står lovlig:', k("(() => { const c = ROM[MITT], alle = c.ting; let ok = true; alle.forEach((m, i) => { c.ting = alle.filter((x) => x !== m); beregn(); if (!passer(m)) ok = false; }); c.ting = alle; beregn(); return ok; })()"));
    console.log('EKTE: saldo', b.saldo, '| Sekken', k('Object.keys(sekk).length'), '| gave', JSON.stringify(b.gave), '| å besøke', bs.grupper.reduce((n, x) => n + x.rom.length, 0), '| nivå', pf.niva, 'stat', pf.stat.join(), 'venner', pf.venner.length, '| titler', pf.titler.filter((t) => t[1]).map((t) => t[0]).join(), '| merker', pf.merker.filter((m) => m[2]).length, '| dans', pf.dans.filter((d) => d[1]).length, '| dyr', pf.dyr.filter((d) => d.eid).length);
    console.log('EKTE: har på', g.paa.map((x) => x.navn).join(', '), '| mangler', g.kjop.length + g.laast.length, '| gratis overdeler', g.kort.filter((x) => x.under === 'Har').length); k("APP.navn('Jonas')");
    // Serveren svarer slik (tilApp i src/lib/leilighet.js): saldo, skap og Sekk er dens – og et besøk er en annens rom
    console.log('EKTE: fra serveren:', k(`APP.last(JSON.stringify({ v: 1, ny: 1, saldo: 0, eier: [], sekk: { sofa: 1, bord: 1, lampe: 1, plante: 1 }, dans: [1, 1], dyrEid: {}, fig: null, prof: null, rom: null }))`) === '1' && k('Object.keys(sekk).length') === 0, '(ny konto: tom Sekk) |', k(`APP.last(JSON.stringify({ v: 1, ny: 0, saldo: 120, eier: ['over:skjorte'], sekk: { stol: 2 }, dans: [1, 1, 0, 0, 0, 0, 1, 0, 0], dyrEid: { katt: 1 }, fig: null, prof: null, rom: null }))`) === '1', '| saldo', k('saldo'), '| Sekken', k('JSON.stringify(sekk)'), '| møbler står', k('ROM[MITT].ting.length'), '| dyr eid', k('Object.keys(PROF.dyrEid).join()'), '| dans', k('DANSER.filter((x) => x[1]).length'));
    { const id = k(`APP.besokRom(JSON.stringify({ pid: 'abc123def456', navn: 'Kari', besok: 4, liker: 2, likt: true, prof: { dyr: 'katt' }, rom: { nx: 6, ny: 5, vegg: '#2B3560', gulv: ['#C89A6A', '#BC8C5C'], ting: [{ k: 'sofa', x: 0, y: 2, rot: 1 }, { k: 'finnesikke', x: 1, y: 1 }], vegger: [] } }))`); let b2; for (let i = 0; i < 40; i++) b2 = JSON.parse(k('APP.steg(33)'));
      console.log('EKTE: besøk:', id, '|', b2.ti, '| mitt', b2.mitt, '| liker', b2.lik.join(), '| møbler', k('ROM[naa].ting.length'), '| kan innrede', k('kanInnrede()')); k('APP.settLik(3, 0)'); b2 = JSON.parse(k('APP.steg(33)')); k('APP.hjem()'); const b3 = JSON.parse(k('APP.steg(33)')); console.log('EKTE: liker fra serveren', b2.lik.join(), '| hjem', b3.mitt, '| rom igjen', k('Object.keys(ROM).join()')); }
    k('APP.last(JSON.stringify({ v: 1, saldo: 0, eier: [], sekk: {}, dans: [1, 1], dyrEid: {} }))');
    const lagret = k('APP.lagre()'), c2 = vm.createContext({ console }); vm.runInContext(ut, c2); vm.runInContext("APP.navn('Jonas')", c2); console.log('EKTE: lagring rundt:', vm.runInContext(`APP.last(${JSON.stringify(lagret)})`, c2) === '1' && vm.runInContext('APP.lagre()', c2) === lagret, '| navn', k('meg0.navn')); }
  const ctx = vm.createContext({ console, APPDEMO: 1 }); vm.runInContext(ut, ctx, { filename: 'motor.js' });
  const kjor = (k) => vm.runInContext(k, ctx);
  let maks = 0, sum = 0, n = 0, tegn = 0; const sett = new Set();
  const steg = () => { const t0 = performance.now(), b = JSON.parse(kjor('APP.steg(33)')), dt = performance.now() - t0; maks = Math.max(maks, dt); sum += dt; n++; tegn += JSON.stringify(b).length; for (const d of b.d) if (!sett.has(d[1])) { sett.add(d[1]); if (!kjor(`APP.svg(${d[1]})`)) throw new Error('mangler svg ' + d[1]); } return b; };
  let b; for (let i = 0; i < 90; i++) b = steg();
  console.log('rom:', b.rom, b.ti, '| deler:', b.d.length, 'faste:', b.d.filter((d) => d[0] === 0).length, '| statisk', kjor("APP.lag('s')").length, 'flatt', kjor("APP.lag('f')").length);
  // Husket tegning skal være lik fersk tegning for møbler som ikke rører seg
  console.log('husk-avvik:', kjor(`(() => { const c = ROM[naa]; let feil = []; c.ting.forEach((m) => { const k = kat[m.k]; if (k.flis || k.flat || !m.__s) return; const hz = hoydeAv(m.x, m.y), Pz = hz ? (x, y, z = 0) => P(x, y, z + hz) : P; const f = (m.av ? slukk(bakSort(k.tegn(lok(Pz, m))), m.k) : bakSort(k.tegn(lok(Pz, m)))); if (!m.__s.includes(f) && !Object.keys(APPANIM).some((n) => APPANIM[n] && n.split('|')[2] === m.k)) feil.push(m.k); }); return feil.join(',') || 'ingen'; })()`));
  console.log('hjemme alene:', b.mitt === 1 && !b.d.some((d) => d[2].startsWith('f:')), '|', b.ti);
  // Står alt stille, skal figurene gi samme tekst bilde etter bilde (da tegner appen ingenting nytt)
  { let like = 0, forr = ''; for (let i = 0; i < 120; i++) { b = steg(); const naaF = b.d.filter((d) => d[0] === 1).map((d) => d[1]).join(); if (naaF === forr) like++; forr = naaF; } console.log('rolige bilder hjemme:', like, 'av 120'); }
  { const t0 = kjor('tid'); kjor('APP.steg(100)'); console.log('langt steg (100 ms) flytter tida', (kjor('tid') - t0).toFixed(2), 's'); }
  // Garderoben: bytte plagg og farge, prøve noe du ikke eier, kjøpe, angre ved lukking, tilfeldig, hele antrekk
  { let g = JSON.parse(kjor("APP.garderobe('haar')")); console.log('garderobe:', g.faner.length, 'faner,', g.kort.length, 'frisyrer,', g.farger.liste.length, 'farger, figur', g.figur.length, 'tegn');
    for (const [f] of g.faner) { const x = JSON.parse(kjor(`APP.garderobe(${JSON.stringify(f)})`)); if (!x.kort.length || x.kort.some((k) => !k.svg)) throw new Error('garderobe tom: ' + f); }
    g = JSON.parse(kjor("APP.garderobe('over')")); const gratis = g.kort.find((k) => k.under === 'Har' && !k.paa), dyr = g.kort.find((k) => / vorskroner$/.test(k.under));
    kjor(`APP.gardValg({ gt: '${gratis.id}' })`); kjor(`APP.gardValg({ gc: '${g.farger.liste[3]}' })`); g = JSON.parse(kjor('APP.garderobe()')); console.log('  byttet til', g.kort.find((k) => k.paa).navn, 'farge', g.farger.valgt, '| å kjøpe:', g.kjop.join() || 'ingenting');
    kjor(`APP.gardValg({ gt: '${dyr.id}' })`); g = JSON.parse(kjor('APP.garderobe()')); console.log('  prøver', g.kjop.join(), 'for', g.sum); kjor('APP.gardFerdig()'); g = JSON.parse(kjor('APP.garderobe()')); console.log('  lukket uten å kjøpe → har på', g.kort.find((k) => k.paa).navn);
    kjor(`APP.gardValg({ gt: '${dyr.id}' })`); const s0 = kjor('saldo'); kjor("APP.gardValg({ id: 'gkjopKn' })"); g = JSON.parse(kjor('APP.garderobe()')); console.log('  kjøpt', g.kort.find((k) => k.paa).navn, '| saldo', s0, '→', g.saldo, '| mangler', g.kjop.length);
    kjor('APP.gardValg({ tilf: 1 })'); kjor('APP.gardValg({ snu: 1 })'); kjor("APP.gardValg({ sett: '3' })"); g = JSON.parse(kjor("APP.garderobe('sett')")); console.log('  hele antrekk:', g.kort.length, '| har på', g.paa.map((x) => x.navn).join(', ')); kjor('APP.gardFerdig()'); }
  // Lagring: det som er ditt skal overleve en omstart
  { const lagret = kjor('APP.lagre()'), c2 = vm.createContext({ console, APPDEMO: 1 }); vm.runInContext(ut, c2); const ok = vm.runInContext(`APP.last(${JSON.stringify(lagret)})`, c2), igjen = vm.runInContext('APP.lagre()', c2);
    console.log('lagring:', Math.round(lagret.length / 1024), 'kB, lest inn:', ok === '1', '| likt etter omstart:', igjen === lagret, '| søppel tåles:', vm.runInContext("APP.last('tull')", c2) === '' && JSON.parse(vm.runInContext('APP.steg(33)', c2)).d.length > 3); }
  // Døra: leilighetene i lobbyen først, så noen å utforske
  { const bs = JSON.parse(kjor('APP.besok()')); console.log('besøk:', bs.grupper.map((g) => g.navn + ' ' + g.rom.length).join(' · '), '| eget rom i lista:', bs.grupper.some((g) => g.rom.some((r) => r.id === kjor('MITT')))); }
  kjor('APP.gaaInn(VERT)'); for (let i = 0; i < 80; i++) b = steg(); console.log('på besøk:', b.ti, '| mitt', b.mitt);
  kjor('APP.trykk(ox + 0, oy + 16 * 6, "")'); for (let i = 0; i < 60; i++) b = steg(); console.log('etter trykk på gulvet:', b.st);
  const fig0 = b.d.find((d) => d[2].startsWith('f:')); kjor(`APP.trykk(0, 0, ${JSON.stringify(fig0[2])})`); b = steg(); console.log('kort:', b.ko, kjor('APP.kort()').slice(0, 90)); kjor("APP.kortValg('venn'); APP.kortValg('lukk')"); b = steg(); console.log('kort lukket:', b.ko === '');
  kjor("APP.klikk('prat', { si: '0' }); APP.klikk('prat', { gjor: 'juble' })"); for (let i = 0; i < 40; i++) b = steg(); console.log('snakkeboble i skilt:', b.k.includes('Skål!'));
  const et = Object.values(Object.fromEntries(JSON.parse(kjor('APP.besok()')).grupper.flatMap((g) => g.rom).map((r) => [r.id, r]))); console.log('leiligheter:', et.map((e) => e.etg + ' ' + e.navn + (e.dor !== 'apen' ? ' (' + e.dor + ')' : '')).join(' · '));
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
  kjor('APP.hjem()'); b = steg(); console.log('hjem igjen:', b.mitt === 1, b.ti);
  b = steg(); console.log('innred av:', b.inn, '|', b.st.slice(0, 60));
  console.log(`steg: snitt ${(sum / n).toFixed(2)} ms, verst ${maks.toFixed(1)} ms, ${n} bilder, snitt ${Math.round(tegn / n / 1024)} kB per bilde, ${sett.size} faste tegninger`);
}
