/* LAGET AV scripts/bygg-etasje.mjs – ikke rediger for hånd. Kilden er scripts/etasje/prototype.html. */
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

const B = '#16120F', HVIT = '#FFF8EE';
const F = { rust: '#FF5B1F', mint: '#63E2A8', gul: '#FFD23F', rosa: '#FF9CC2', bla: '#5A8DEE', sort: '#1C1B1F', graa: '#B9B2A7', jeans: '#3F6FD1', brun: '#7A4A2A', gronn: '#3E9E62', rod: '#D8362F', eik: '#B8793A', gull: '#F2B92C', marine: '#27335C', flaske: '#1F5A3D', beige: '#E3CFA4', stein: '#9A9388', vann: '#5CC8F0' };
const mork = (hex, k = .72) => { const n = parseInt(hex.slice(1), 16); return '#' + [n >> 16, (n >> 8) & 255, n & 255].map((v) => Math.max(0, Math.min(255, Math.round(v * k))).toString(16).padStart(2, '0')).join(''); };
const st = (w = 2) => `stroke="${B}" stroke-width="${w}" stroke-linejoin="round" stroke-linecap="round"`;
let tid = 0;

/* ================= FIGUREN ================= */
const FOLK = {
  ida: { navn: 'Ida', hud: '#F2C6A0', haar: { t: 'lang', f: '#E8B84A' }, over: { t: 'kjole', f: F.rust }, under: { t: 'shorts', f: F.sort }, sko: { t: 'sko', f: F.sort }, vipper: 1 },
  marius: { navn: 'Marius', hud: '#C68E62', haar: { t: 'kort', f: F.sort }, over: { t: 'skjorte', f: F.bla }, under: { t: 'bukse', f: F.sort }, sko: { t: 'stovler', f: F.brun }, skjegg: 1 },
  sara: { navn: 'Sara', hud: '#8A5A3A', haar: { t: 'bolle', f: F.sort }, over: { t: 'topp', f: F.gul }, under: { t: 'skjort', f: F.rosa }, sko: { t: 'sko', f: HVIT }, briller: 'briller' },
  emil: { navn: 'Emil', hud: '#E9B58E', haar: { t: 'kort', f: F.brun }, over: { t: 'tee', f: HVIT }, under: { t: 'shorts', f: F.graa }, sko: { t: 'sko', f: HVIT }, hatt: { t: 'ingen', f: F.rust } },
};
const ERME = { fotball: 9, trening: 22, allvaer: 22, band: 9, batikk: 9, paljett: 0, regnbue: 9, russ: 22, bunad: 22, singlet: 0, tee: 9, hette: 22, skjorte: 22, topp: 0, kjole: 6, jakke: 22, strikk: 22, dress: 22, blazer: 22, hawaii: 9, polo: 9, boble: 22 };
/* Hatter som dekker issen: håret tegnes da bare der det faktisk stikker ut under hatten */
const TETT = { hijab: 1, turban: 1, russelue: 1, nisselue: 1, viking: 1, caps: 1, lue: 1, botte: 1, cowboy: 1, solhatt: 1, floss: 1 };
/* retning: 0 = mot deg til høyre, 1 = mot deg til venstre, 2 = fra deg til venstre, 3 = fra deg til høyre. sitt: 0..1 */
/* Krona glitrer: små stjerner som tennes etter tur rundt taggene (klokka finnes ikke på nettsidens stillbilder – da står de stille) */
function kroneGlitter() {
  const k = Math.floor((typeof tid === 'number' ? tid : 0) * 2.5) % 5;
  const stj = (x, y, s) => `<path transform="translate(${x} ${y}) scale(${s})" d="M0 -3.4L.9 -.9L3.4 0L.9 .9L0 3.4L-.9 .9L-3.4 0L-.9 -.9z" fill="#fff" stroke="${B}" stroke-width=".7" stroke-linejoin="round"/>`;
  return k === 0 ? stj(-13, -93, 1) : k === 1 ? stj(-13, -93, .6) + stj(12.6, -96, 1) : k === 2 ? stj(12.6, -96, .6) + stj(0, -99, 1.1) : k === 3 ? stj(0, -99, .6) : '';
}
function fig(o, retning, fase, gaar, sitt = 0, pose = null) {
  const PH = pose ? pose.h : null, PV = pose ? pose.v : null, BH = pose && pose.hb, BV = pose && pose.vb, UT = (pose && pose.ut) || '', LAG = !!(pose && pose.lag); /* LAG: stua-klassene (arm-ro, oyne, pupiller, munn-s) som CSS-bevegelsene på nettsiden styrer. UT: '' | 'oi' (store øyne, åpen munn) | 'flat' – brukes av portrettene i spillene */
  const bak = retning >= 2, snu = retning === 1 || retning === 2;
  const s = gaar ? Math.sin(fase) : 0, hopp = gaar ? -Math.abs(Math.cos(fase)) * 1.8 : 0;
  const S = (w = 2.3) => st(w);
  const r = (x, y, w, h, f, rx = 2.5) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${rx}" fill="${f}" ${S()}/>`;
  const p = (d, f, w) => `<path d="${d}" fill="${f}" ${S(w)}/>`;
  const skV = (x, y, w, h, rx = 2) => `<rect x="${x + 1.2}" y="${y + 1.2}" width="${w * .3 - 1.2}" height="${h - 2.4}" rx="${rx}" fill="${B}" opacity=".17"/>`;
  const skH = (x, y, w, h, rx = 2) => `<rect x="${x + w * .66}" y="${y + 1.2}" width="${w * .34 - 1.2}" height="${h - 2.4}" rx="${rx}" fill="${B}" opacity=".15"/>`;
  const sk = bak ? skH : skV;
  const h = o.haar && o.haar.t !== 'ingen' && !(o.hatt && o.hatt.t === 'hijab') ? o.haar : null, hf = h && h.f, ht = h ? h.t : '', ov = o.over, un = o.under || { t: 'shorts', f: F.graa }, kjole = ov.t === 'kjole', bukse = !!{ bukse: 1, jogge: 1, russ: 1 }[un.t] && !kjole;
  const hatt = o.hatt && o.hatt.t !== 'ingen' ? o.hatt : null, sko = o.sko || { t: 'sko', f: HVIT }, hals = o.hals && o.hals.t !== 'ingen' ? o.hals : null;
  const tett = !!(hatt && TETT[hatt.t]), loft = ({ krus: 7, pigg: 3, sleik: 3, kortkrus: 2 })[ht] || 0, lav = tett || !!(hatt && { hodetlf: 1, krone: 1, partyhatt: 1, grunnl: 1, krans: 1, idakrans: 1 }[hatt.t]);
  const c = bak ? 0 : 2.5; /* midten av halsen: alt på overkroppen måles herfra */
  const L = 27;
  const prikker = (x0, y0, w, hh, f) => [[.25, .3], [.7, .22], [.45, .62], [.8, .7], [.18, .8]].map(([a, b]) => `<circle cx="${x0 + w * a}" cy="${y0 + hh * b}" r="1.5" fill="${f}"/>`).join('');
  /* Sittende: kroppen synker SD ned i setet, låret peker fram (forfra ned mot deg, bakfra opp fra deg) og leggen henger ned til føttene */
  const SD = 10 * sitt;
  const beinSitt = (x) => {
    const kx = 8 * sitt, ky = (bak ? -4 : 4) * sitt, kne = -30 + ky + 4, fot = -SD - 1, lf = bukse || (!kjole && (un.t === 'shorts' || un.t === 'bade')) ? un.f : o.hud, lx = x + kx;
    const laar = `<path d="M${x} -31h8l${kx} ${ky}v8h-8l${-kx} ${-ky}z" fill="${lf}" ${S()} stroke-linejoin="round"/>`, legg = r(lx, kne, 8, Math.max(4, fot - kne), bukse ? un.f : o.hud, 2);
    const fx = lx - 1 - (bak ? 2 : 0), sk = sko.t === 'stovler' ? r(lx - .5, fot - 9, 9, 9, sko.f, 2) + `<rect x="${fx + .5}" y="${fot - 1}" width="11" height="4" rx="1.5" fill="${sko.f}" ${S()}/>` : `<rect x="${fx}" y="${fot - 2}" width="12" height="${sko.t === 'sandaler' ? 2.6 : 5}" rx="2" fill="${sko.f}" ${S()}/>`;
    return bak ? laar : laar + legg + sk; };
  const bein = (x, v, loftB) => {
    if (sitt > .01) return beinSitt(x);
    let u = r(x, -30, 8, L, bukse ? un.f : o.hud, 2);
    if (bukse && un.t === 'jogge') u += `<path d="M${x + (bak ? 6.4 : 1.6)} -28.5v${L - 4}" stroke="${HVIT}" stroke-width="1.5" stroke-linecap="round"/>`;
    if (bukse && un.t === 'russ') u += `<rect x="${x + 1.6}" y="${-30 + L * .42}" width="4.8" height="4.8" rx="1" fill="${HVIT}" ${S(.8)}/><path d="M${x + 1.2} ${-30 + L * .8}h5.6" stroke="${HVIT}" stroke-width="1.3"/>`;
    if (!kjole && (un.t === 'shorts' || un.t === 'bade')) u += r(x - .5, -31, 9, 12, un.f, 2) + (un.t === 'bade' ? prikker(x, -30, 8, 10, HVIT) : '');
    if (sko.t === 'stovler') u += r(x - .5, -39 + L, 9, 9, sko.f, 2) + `<rect x="${x - .5}" y="${-31 + L}" width="${bak ? 9 : 11}" height="4" rx="1.5" fill="${sko.f}" ${S()}/>`;
    else if (sko.t === 'loafers') u += `<rect x="${x - 1}" y="${-31 + L}" width="${bak ? 10 : 12}" height="4" rx="1.8" fill="${sko.f}" ${S()}/>` + (bak ? '' : `<circle cx="${x + 6.5}" cy="${-29 + L}" r="1.1" fill="${F.gull}"/>`);
    else if (sko.t === 'sandaler') u += `<rect x="${x - 1}" y="${-29.5 + L}" width="${bak ? 10 : 12}" height="2.6" rx="1.2" fill="${sko.f}" ${S(1.8)}/><path d="M${x} ${-32.5 + L}h8" stroke="${B}" stroke-width="3.6"/><path d="M${x + .6} ${-32.5 + L}h6.8" stroke="${sko.f}" stroke-width="1.8"/>`;
    else if (sko.t === 'hael') u += `<rect x="${x - 1}" y="${-32.4 + L}" width="${bak ? 10 : 12}" height="3.6" rx="1.7" fill="${sko.f}" ${S()}/><rect x="${bak ? x + 2.6 : x - .4}" y="${-29.6 + L}" width="2.6" height="3.4" fill="${B}"/>`;
    else if (sko.t === 'sko') u += `<rect x="${x - 1}" y="${-32 + L}" width="${bak ? 10 : 12}" height="5" rx="2" fill="${sko.f}" ${S()}/>`;
    return `<g transform="translate(0 ${-loftB}) rotate(${v} ${x + 4} -30)">${u}</g>`;
  };
  const erme = ERME[ov.t];
  /* b: albuen bøyd (grader): overarmen ned til albuen, underarmen dreid rundt den */
  const arm = (x, v, b) => {
    if (b) {
      const E = -42, ned = erme ? Math.min(erme, 13) : 0;
      let ov2 = r(x, -55, 6, 14, o.hud, 3) + (ned ? r(x, -55, 6, ned + (erme > 13 ? 1 : 0), ov.t === 'bunad' ? HVIT : ov.f, 2) : '');
      let un2 = r(x, E - 1, 6, 12, o.hud, 3);
      if (erme > 13) un2 += r(x, E - 1, 6, Math.min(12, erme - 12), ov.t === 'bunad' ? HVIT : ov.f, erme > 20 ? 3 : 2);
      if (erme > 20) un2 += `<rect x="${x}" y="${E + 7.5}" width="6" height="5.5" rx="2.7" fill="${o.hud}" ${S()}/>`;
      return `<g transform="rotate(${v} ${x + 3} -53)"><g transform="rotate(${b} ${x + 3} ${E + 1})">${un2}</g>${ov2}</g>`;
    }
    let u = r(x, -55, 6, 24, o.hud, 3);
    if (erme) u += r(x, -55, 6, erme, ov.t === 'bunad' ? HVIT : ov.f, erme > 20 ? 3 : 2);
    if (ov.t === 'trening' || ov.t === 'russ') u += `<path d="M${x + 3} -53.5v19" stroke="${HVIT}" stroke-width="1.5" stroke-linecap="round"/>`;
    if (ov.t === 'fotball') u += `<path d="M${x + .8} -47.6h4.4" stroke="${HVIT}" stroke-width="1.6"/>`;
    if (erme > 20) u += `<rect x="${x}" y="-35.5" width="6" height="5.5" rx="2.7" fill="${o.hud}" ${S()}/><path d="M${x + .8} -38.4h4.4" ${S(1.2)} opacity=".55"/>`;
    return `<g transform="rotate(${v} ${x + 3} -53)">${u}</g>`;
  };
  const hd = (x) => `<g transform="translate(${bak ? 0 : 2} ${hopp}) translate(0 -59) scale(1.22) translate(0 59)">${x}</g>`;
  let u = `<ellipse cx="1" cy="0" rx="16" ry="4.5" fill="${B}" opacity="${(.2 * (1 - sitt)).toFixed(2)}"/>`;
  const sky = (pts, rr, sv = 1) => `M${pts[0][0]} ${pts[0][1]}` + pts.slice(1).map(([x, y]) => `A${rr} ${rr} 0 0 ${sv} ${x} ${y}`).join('');
  const ring = (cx, cy, rx, ry, a0, a1, n) => Array.from({ length: n + 1 }, (_, i) => { const a = (a0 + (a1 - a0) * i / n) * Math.PI / 180; return [+(cx + rx * Math.cos(a)).toFixed(1), +(cy - ry * Math.sin(a)).toFixed(1)]; });
  const tone = (d, op = .17) => `<path d="${d}" fill="${B}" opacity="${op}"/>`;
  const strek = (d, op = .45) => `<path d="${d}" fill="none" stroke="${B}" stroke-width="1.15" stroke-linecap="round" opacity="${op}"/>`;
  const krusM = (dy) => strek(`M-9 ${-86 + dy}a3 3 0 0 1 5 -1.4M3 ${-89 + dy}a3 3 0 0 1 5 .6M-15 ${-75 + dy}a3 3 0 0 1 3 -4M11 ${-80 + dy}a3 3 0 0 1 4.6 1.6`);
  const puff = () => p(sky([[-13, -77], [-19, -73], [-20, -66.5], [-16.5, -61], [-12, -62.5]], 4.3, 0) + 'Z', hf) + p(sky([[13, -77], [19, -73], [20, -66.5], [16.5, -61], [12, -62.5]], 4.3) + 'Z', hf);
  /* Hår bak hodet, sett forfra */
  if (!bak && h) {
    let b = '';
    if (ht === 'lang' || ht === 'langlugg') b = p('M-15 -76V-52q3.75 2.6 7.5 0q3.75 2.6 7.5 0q3.75 2.6 7.5 0q3.75 2.6 7.5 0V-76z', hf);
    if (ht === 'bolger') b = p('M-16 -76V-57q4 3.2 8 0q4 3.2 8 0q4 3.2 8 0q4 3.2 8 0V-76z', hf);
    if (ht === 'bob') b = p('M-15 -76V-62q0 3 3 3h24q3 0 3 -3V-76z', hf);
    if (ht === 'krus') b = tett ? puff() : p(sky(ring(0, -75, 19, 18, 212, -32, 9), 5) + 'Z', hf) + krusM(0);
    if (ht === 'hestehale') b = `<g transform="translate(0 ${tett ? 5 : 0})">${p('M-10 -84q-10 0 -11.5 12q-.8 9 3.5 15q1.5 -3 1 -6q2.5 2 3 -1q-2 -8 2 -14z', hf)}</g>`;
    if (b) u += hd(b);
  }
  u += bak ? bein(-9, s * 24, 0) + bein(1, -s * 24, 0) : bein(2, -s * 4, 1.5 + Math.max(0, -s) * 5) + bein(-8, s * 4, Math.max(0, s) * 5);
  const ro = (x, k) => (LAG ? `<g class="arm-ro ${k}">${x}</g>` : x);
  let kr = bak ? arm(-15.5, PV ?? -s * 26, BV) : ro(arm(8, PH ?? s * 13, BH), 'arm-ro-h');
  if (!bak && ov.t === 'hette') kr += r(c - 10, -61, 20, 9, ov.f, 4.5);
  if (!bak && (ov.t === 'boble' || ov.t === 'allvaer' || ov.t === 'trening')) kr += r(c - 7.5, -60, 15, 7, ov.f, 3.5);
  if (kjole) kr += `<path d="M-9 -56h18q2 0 2 2v21l5 14q.6 2-1.5 2h-29q-2.1 0-1.5-2l5-14v-21q0-2 2-2z" fill="${ov.f}" ${S()}/><path d="${bak ? 'M5 -55h4q1.5 0 1.5 1.5v20.5l4.6 13h-6z' : 'M-5 -55h-4q-1.5 0-1.5 1.5v20.5l-4.6 13h6z'}" fill="${B}" opacity=".16"/><path d="M-11 -37h22" ${S(1.6)}/>`;
  else {
    if (un.t === 'skjort') kr += `<path d="M-11 -33h22l4 13q.5 2-1.5 2h-27q-2 0-1.5-2z" fill="${un.f}" ${S()}/><path d="${bak ? 'M5 -32h6l3.6 12h-6z' : 'M-5 -32h-6l-3.6 12h6z'}" fill="${B}" opacity=".16"/>`;
    const kortO = ov.t === 'topp' || ov.t === 'paljett', th = kortO ? 23 : 27;
    if (kortO) kr += r(-10, -40, 20, 11, o.hud, 2);
    kr += r(-11, -56, 22, th, ov.f, 3) + sk(-11, -56, 22, th);
    if (ov.t === 'strikk') kr += `<path d="M-10 -45l3.3 -4 3.4 4 3.3 -4 3.4 4 3.3 -4 3.3 4" fill="none" stroke="${HVIT}" stroke-width="1.8" stroke-linejoin="round"/><path d="M-10 -39.5h20" stroke="${HVIT}" stroke-width="1.4" stroke-dasharray="2 2"/>`;
    if (ov.t === 'hawaii') kr += prikker(-10, -55, 20, 25, HVIT) + [[-6, -47], [5, -37]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="2" fill="${F.gul}"/>`).join('');
    if (ov.t === 'boble') kr += `<path d="M-11 -48.5h22M-11 -41h22M-11 -34h22" ${S(1.3)} opacity=".7"/>`;
    if (ov.t === 'fotball') kr += [-7.6, -1.5, 4.6].map((x) => `<rect x="${x}" y="-54.8" width="3" height="24.6" fill="${HVIT}" opacity=".9"/>`).join('') + (bak ? `<text x="0" y="-38" text-anchor="middle" font-size="10" font-weight="900" fill="${B}">10</text>` : '');
    if (ov.t === 'trening') kr += `<path d="M-10 -46.5h20" stroke="${HVIT}" stroke-width="3"/><path d="M-10 -31.6h20" stroke="${mork(ov.f, .75)}" stroke-width="2.6"/>`;
    if (ov.t === 'allvaer') kr += `<rect x="-9.8" y="-42" width="19.6" height="11.8" rx="1.5" fill="${mork(ov.f, .72)}"/><path d="M-10 -42h20" ${S(1.2)}/>`;
    if (ov.t === 'batikk') kr += [[9, HVIT], [6, F.gul], [3, HVIT]].map(([rr, f]) => `<circle cx="0" cy="-43" r="${rr}" fill="none" stroke="${f}" stroke-width="1.7" opacity=".85"/>`).join('');
    if (ov.t === 'regnbue') kr += [F.rod, F.rust, F.gul, F.gronn, F.bla].map((f, i) => `<rect x="-9.8" y="${-50 + i * 2.6}" width="19.6" height="2.6" fill="${f}"/>`).join('');
    if (ov.t === 'paljett') kr += prikker(-10, -55, 20, 21, F.gull) + prikker(-9, -52, 17, 17, '#fff');
    if (ov.t === 'russ') kr += `<path d="M-10 -40h20" stroke="${HVIT}" stroke-width="1.6"/>`;
    if (ov.t === 'bunad') kr += `<path d="M-10 -33.6h20M-10 -36.4h20" stroke="${F.gull}" stroke-width="1.2"/>` + (bak ? '' : '');
    if (ov.t === 'singlet') kr += `<path d="M-10 -40.5h20" stroke="${HVIT}" stroke-width="2"/>` + (bak ? `<text x="0" y="-43" text-anchor="middle" font-size="8" font-weight="900" fill="${HVIT}">23</text>` : '');
  }
  if (!bak) {
    kr += `<g transform="translate(${c - 4} 0)">`;
    if ({ tee: 1, topp: 1, strikk: 1, kjole: 1, hette: 1, fotball: 1, band: 1, batikk: 1, regnbue: 1, paljett: 1, singlet: 1 }[ov.t]) kr += `<path d="M-.4 -56q4.4 4.6 8.8 0" fill="${o.hud}" ${S(1.6)}/>`;
    if (ov.t === 'hette') kr += `<path d="M-3 -39h12l-1 6h-10z" fill="none" ${S(1.6)}/><path d="M1 -53v6M7 -53v6" ${S(1.5)}/>`;
    if (ov.t === 'skjorte' || ov.t === 'hawaii') kr += `<path d="M4 -54v24" ${S(1.3)}/>` + [-48, -42, -36].map((y) => `<circle cx="4" cy="${y}" r="1" fill="${B}"/>`).join('') + `<path d="M-2 -56l6 5 6-5" fill="${ov.t === 'hawaii' ? ov.f : HVIT}" ${S(1.6)}/>`;
    if (ov.t === 'polo') kr += `<path d="M4 -51v8" ${S(1.3)}/><circle cx="4" cy="-47" r=".9" fill="${B}"/><path d="M-2 -56l6 5 6-5" fill="${mork(ov.f, .85)}" ${S(1.6)}/>`;
    if (ov.t === 'boble') kr += `<path d="M4 -55v26" ${S(1.5)}/>`;
    if (ov.t === 'jakke') kr += `<rect x="1" y="-55" width="6.5" height="25" fill="${HVIT}"/><path d="M1 -55l-3 8 3 3v14M7.5 -55l3 8-3 3v14" fill="none" ${S(1.3)}/>`;
    if (ov.t === 'dress') kr += `<path d="M-2 -55.5l6 13 6-13z" fill="${HVIT}" ${S(1.3)}/><path d="M4 -42.5v12" ${S(1.3)}/><circle cx="6.4" cy="-37" r="1.1" fill="${F.gull}"/>`;
    if (ov.t === 'blazer') kr += `<path d="M-2 -55.5l6 11 6-11z" fill="${HVIT}" ${S(1.3)}/><path d="M4 -44v14" ${S(1.3)}/><circle cx="6.6" cy="-40" r="1.3" fill="${F.gull}" ${S(.7)}/><circle cx="6.6" cy="-35" r="1.3" fill="${F.gull}" ${S(.7)}/>`;
    if (ov.t === 'band') kr += `<path d="M.6 -46.4q0 -4.4 3.4 -4.4t3.4 4.4q0 2 -1.2 2.8v1.8h-4.4v-1.8q-1.2 -.8 -1.2 -2.8z" fill="${HVIT}" ${S(.9)}/><circle cx="2.7" cy="-46.4" r=".9" fill="${B}"/><circle cx="5.3" cy="-46.4" r=".9" fill="${B}"/><path d="M-1.6 -38.6h11.2" stroke="${HVIT}" stroke-width="1.2" stroke-dasharray="2 1.2"/>`;
    if (ov.t === 'trening' || ov.t === 'allvaer' || ov.t === 'russ') kr += `<path d="M4 -55v25" ${S(1.4)}/><rect x="3" y="-52.6" width="2" height="3" fill="${F.graa}" ${S(.6)}/>`;
    if (ov.t === 'russ') kr += `<rect x="-2.6" y="-50" width="4.6" height="5.4" fill="${HVIT}" ${S(.7)}/><path d="M6.4 -49.4h3.4M6.4 -47h3.4M6.4 -44.6h2.4" stroke="${HVIT}" stroke-width="1.1"/>`;
    if (ov.t === 'bunad') kr += `<path d="M1.2 -55.6h5.6v25h-5.6z" fill="${HVIT}" ${S(1.1)}/><path d="M1.2 -50l5.6 3M6.8 -50l-5.6 3M1.2 -44l5.6 3M6.8 -44l-5.6 3" stroke="${F.gull}" stroke-width=".9"/><circle cx="4" cy="-54" r="2.2" fill="#DDE3EA" ${S(.9)}/><circle cx="4" cy="-54" r=".7" fill="${F.rod}"/>`;
    if (ov.t === 'singlet') kr += `<text x="4" y="-44.4" text-anchor="middle" font-size="7" font-weight="900" fill="${HVIT}">23</text>`;
    kr += '</g>';
  } else if (ov.t === 'hette') kr += r(-8.5, -60, 17, 11, ov.f, 5.5);
  else if (ov.t === 'boble' || ov.t === 'allvaer' || ov.t === 'trening') kr += r(-7.5, -60, 15, 7, ov.f, 3.5);
  kr += bak ? arm(9.5, PH ?? s * 26, BH) : ro(arm(-14, PV ?? -s * 13, BV), 'arm-ro-v');
  kr += `<rect x="${c - 3.5}" y="-60" width="7" height="6" fill="${o.hud}" ${S()}/>`;
  /* Rundt halsen: festes til halsen og følger kroppen i alle retninger */
  const hij = !!(hatt && hatt.t === 'hijab'), krFor = kr;
  if (hals) {
    const hfg = hals.f || F.rod, kj = `M${c - 3.4} -57Q${c - 3.8} -47.6 ${c} -46.2Q${c + 3.8} -47.6 ${c + 3.4} -57`, kjB = 'M-3.6 -57.5q3.6 2.8 7.2 0';
    if (hals.t === 'kjede') kr += `<path d="${bak ? kjB : kj}" fill="none" stroke="${B}" stroke-width="3.2" stroke-linecap="round"/><path d="${bak ? kjB : kj}" fill="none" stroke="${F.gull}" stroke-width="1.6" stroke-linecap="round"/>` + (bak ? '' : `<circle cx="${c}" cy="-45.2" r="2" fill="${F.gull}" ${S(.9)}/>`);
    if (hals.t === 'perler') kr += (bak ? [[-3, -57], [-1, -56.2], [1, -56.2], [3, -57]] : [[-3.5, -54.6], [-3.1, -51.2], [-1.7, -48.5], [0, -47.4], [1.7, -48.5], [3.1, -51.2], [3.5, -54.6]]).map(([x, y]) => `<circle cx="${c + x}" cy="${y}" r="1.5" fill="#fff" ${S(.8)}/>`).join('');
    if (hals.t === 'skjerf') kr += (bak ? '' : `<path d="M${c - .5} -55h6v13.5h-6z" fill="${hfg}" ${S(1.8)}/><path d="M${c + 1.5} -43.5v2M${c + 3.5} -43.5v2" ${S(1)}/>`) + r(c - 6.8, -60.5, 13.6, 7.5, hfg, 3.6) + `<path d="M${c - 2.2} -59.5v5.5M${c + 2.2} -59.5v5.5" ${S(1)} opacity=".5"/>`;
    if (hals.t === 'choker') kr += `<path d="M${c - 3.4} -57.2h6.8" stroke="${B}" stroke-width="3.8"/><path d="M${c - 3.4} -57.2h6.8" stroke="${hfg}" stroke-width="2"/>` + (bak ? '' : `<circle cx="${c}" cy="-56.2" r="1.2" fill="#DDE3EA" ${S(.6)}/>`);
    if (hals.t === 'medalje') { const bd = bak ? kjB : `M${c - 3.2} -57L${c} -47.6L${c + 3.2} -57`; kr += `<path d="${bd}" fill="none" stroke="${B}" stroke-width="3.8" stroke-linejoin="round"/><path d="${bd}" fill="none" stroke="${F.bla}" stroke-width="2" stroke-linejoin="round"/>` + (bak ? '' : `<circle cx="${c}" cy="-45" r="3.3" fill="${F.gull}" ${S(1)}/><path d="M${c} -47l.7 1.4 1.5 .2 -1.1 1 .3 1.5 -1.4 -.8 -1.4 .8 .3 -1.5 -1.1 -1 1.5 -.2z" fill="#fff"/>`); }
    if (hals.t === 'lei') kr += (bak ? [[-3.2, -57], [0, -55.8], [3.2, -57]] : [[-4, -55.4], [-3.8, -51.4], [-2.2, -48], [0, -46.6], [2.2, -48], [3.8, -51.4], [4, -55.4]]).map(([x, y], i) => `<circle cx="${c + x}" cy="${y}" r="2.3" fill="${[F.rosa, F.gul, '#fff', F.rust][i % 4]}" ${S(.8)}/>`).join('');
    if (!bak && hals.t === 'sloyfe') kr += `<path d="M${c} -53.5l-5.5 -3v6zM${c} -53.5l5.5 -3v6z" fill="${hfg}" ${S(1.4)}/><circle cx="${c}" cy="-53.5" r="1.6" fill="${mork(hfg, .8)}" ${S(.9)}/>`;
    if (!bak && hals.t === 'slips') kr += `<path d="M${c - 1.4} -55.6h2.8l1.3 9.6 -2.7 3.2 -2.7 -3.2z" fill="${hfg}" ${S(1.2)}/><path d="M${c - 1.7} -52.8h3.4" ${S(.9)}/>`;
  }
  let halsOver = '';   // hijab: tette ting rundt halsen ligger under stoffet, lange smykker oppå
  if (hij && hals) { const hs = kr.slice(krFor.length); kr = krFor; if (!bak && { kjede: 1, perler: 1, medalje: 1, lei: 1 }[hals.t]) halsOver = `<g transform="translate(0 ${hopp * .6})">${hs}</g>`; }
  u += `<g transform="translate(0 ${hopp * .6})">${kr}</g>`;
  const haandS = pose && pose.ting ? haandTing(pose.ting, (bak ? 10 : 11) - 22 * Math.sin((PH || 0) * Math.PI / 180), -53 + 22 * Math.cos((PH || 0) * Math.PI / 180) + hopp * .6) : '';
  if (bak) u += haandS;
  const HAAND = bak ? '' : haandS;
  let hode = '';
  const kinn = 'M-14 -70v-6h3q-.6 3.6 -3 6zM14 -70v-6h-3q.6 3.6 3 6z';
  const skV2 = tone('M-13.3 -71V-78Q-13.3 -85 -7.5 -87Q-11 -82 -11.2 -71z');
  const stram = 'M-14.2 -70V-78Q-14.2 -88 0 -88Q14.2 -88 14.2 -78V-74Q13 -79 7 -81.5Q-2 -84 -9.5 -79Q-10.6 -75 -10.8 -70z';
  const skillT = 'M3 -88.6Q-14.6 -89 -14.6 -76V-68Q-13 -70 -10.6 -71Q-9.5 -78 3 -82.5Q10.5 -79 11.4 -73Q13 -72 14.6 -70V-76Q14.6 -89 3 -88.6z';
  const knute = p('M-6 -88q-2.5 -6.5 3 -8.5q3 -2.6 6.5 0q5 2.5 2.5 8.5z', hf) + strek('M-2.5 -92q3 -3.4 6 -.4');
  const pigger = 'M-14.5 -70V-79L-13 -86L-10 -83.5L-7.5 -91L-4 -86L-.5 -93L3 -86.5L6.5 -92L9 -85.5L13 -88L14.5 -79V-73';
  const flett = (x, y0) => [3, 2, 1, 0].map((i) => { const w = 3.7 - i * .35, y = y0 + i * 5; return `<path d="M${x - w} ${y}q${w} -2.6 ${2 * w} 0q-.3 4.2 -${w} 5.8q-${(w - .3).toFixed(2)} -1.6 -${w} -5.8z" fill="${hf}" ${S(1.5)}/>`; }).join('') + `<path d="M${x - 1.7} ${y0 + 21.4}l1.7 4.6 1.7 -4.6z" fill="${hf}" ${S(1.3)}/><rect x="${x - 2.3}" y="${y0 + 19.6}" width="4.6" height="2.6" rx="1.2" fill="${F.rod}" ${S(1)}/>`;
  const topp = () => {
    if (!h) return '';
    if (tett) return ht === 'mohawk' ? '' : ht === 'lang' || ht === 'langlugg' || ht === 'bolger' ? p('M-15 -76V-52q2.5 2 5 0V-76zM11.2 -76V-52q2 2 3.8 0V-76z', hf) : ht === 'bob' ? p('M-15 -76V-62q2.2 2 4.4 0V-76zM11 -76V-62q2 2 4 0V-76z', hf) : p(kinn, hf);
    return ({
      kort: () => p('M-14.5 -69V-78Q-14.5 -88.5 -2 -88.5l3 -2.2l.6 2.3Q14.5 -88 14.5 -78V-73Q13 -76 11.5 -78.5L8 -77.6L6 -80.6L2.5 -77.8L0 -81L-3.5 -78L-6 -81L-9 -78Q-10.5 -74 -10.8 -70z', hf) + skV2 + strek('M-5 -86.5q3.6 1.6 4.6 5.5M5 -87q3 2.4 3.4 5.6'),
      pigg: () => p(pigger + 'Q13 -76.5 11.5 -78.5L7 -77.5L3 -79.5L-2 -77.5L-6.5 -79.5L-10 -77Q-10.6 -73.5 -10.8 -70z', hf) + skV2,
      sleik: () => p('M-14.5 -69V-78Q-15 -87 -6 -90Q4 -93.5 12 -89Q16.5 -85 14.5 -77V-73Q13.4 -77 11 -79.5Q2 -82.5 -9.5 -78Q-10.6 -74 -10.8 -70z', hf) + skV2 + strek('M-9 -80.5q6 -8 18 -7M-3 -82q6 -4.6 14 -3.4'),
      gardin: () => p('M-14.5 -69V-78Q-14.5 -88.5 3 -88.5Q14.5 -88.5 14.5 -78V-72Q13.6 -74 12 -74.5Q10 -80 3.2 -83.5Q-6 -81 -9 -73.5Q-10.4 -72 -10.8 -69z', hf) + skV2 + strek('M3.2 -88.2v4.6'),
      bolle: () => p(stram, hf) + skV2 + strek('M-6 -81.6q2 -4 5 -5.6M3.4 -82.6q0 -3 -1 -5'),
      hestehale: () => p(stram, hf) + skV2 + strek('M-6 -81.6q-3 -3 -6 -3.4M3.4 -82.6q-5 -4 -12 -3.4'),
      fletter: () => p(skillT, hf) + skV2 + strek('M3 -88.3v5.6'),
      lang: () => p('M3 -88.6Q-15 -89 -15 -76V-52q2.5 2 5 0V-70Q-9.5 -78 3 -82.5Q10.5 -79 11.2 -71V-52q2 2 3.8 0V-76Q15 -89 3 -88.6z', hf) + tone('M-13.8 -76V-53.4h2.2V-72Q-11.4 -80 -8 -84.6Q-13.8 -84 -13.8 -76z') + strek('M3 -88.3v5.6'),
      bolger: () => p('M-2 -89Q-16 -89.5 -16 -77q-2.5 5 0 9q2.6 5 -.4 10q3 3.4 6.6 1q1.6 -4 -.6 -8q-1.6 -4 .6 -8Q-8 -79 -2 -83Q9 -81 11.4 -72q1.6 4 0 8q-1 4 .8 7q2.6 2 4.6 -1q-2 -5 0 -9q2 -5 -.6 -10Q16 -90 -2 -89z', hf) + tone('M-14.6 -77q-2.4 5 .1 9q2.6 5 0 9.4l2 .6q1.4 -5 -.8 -9.6q-1.4 -4 .7 -8.4Q-11.6 -82 -8.6 -85.4Q-14 -84 -14.6 -77z') + strek('M-2 -88.6q-1 3 0 5.4'),
      bob: () => p('M-15 -62V-77Q-15 -89 0 -89Q15 -89 15 -77V-62q-2 2.2 -4 .4V-74Q11 -77.5 9 -77.5L-9.5 -77.5Q-10.6 -77 -10.6 -74V-62q-2.2 2 -4.4 0z', hf) + tone('M-13.8 -63V-77Q-13.8 -84.5 -8 -87Q-11.6 -82 -11.6 -77V-63z') + strek('M-3 -85q-.8 3.6 -.4 7M5 -85.4q.8 3.6 .4 7.4', .35),
      krus: () => { const k = sky([[14.5, -73], [10.5, -78], [5.5, -79.6], [.5, -80], [-4.5, -79], [-8.5, -76.5], [-10.8, -72], [-13.6, -69]], 3.1); return `<path d="${k}L-14.5 -70V-80Q-14.5 -88 0 -88Q14.5 -88 14.5 -80z" fill="${hf}"/><path d="${k}" fill="none" ${S()}/>` + strek('M-6 -84a3 3 0 0 1 5 -1M5 -85a3 3 0 0 1 4.6 1.4'); },
      langlugg: () => p('M-15 -52V-77Q-15 -89 0 -89Q15 -89 15 -77V-52q-2 2 -3.8 0V-74Q11 -77.5 9 -77.5L-9.5 -77.5Q-10.6 -77 -10.6 -74V-52q-2.4 2 -4.4 0z', hf) + tone('M-13.8 -53.4V-77Q-13.8 -84.5 -8 -87Q-11.6 -82 -11.6 -77V-53.4z') + strek('M-3 -85q-.8 3.6 -.4 7M5 -85.4q.8 3.6 .4 7.4', .35),
      side: () => p('M-14.5 -66V-78Q-14.5 -88.5 0 -88.5Q14.5 -88.5 14.5 -78V-71Q12.5 -73 11.8 -77Q5 -79.6 -2 -76.6Q-7.5 -74 -10.6 -66z', hf) + skV2 + strek('M9.6 -86q-10 1 -17 10M11 -82.6q-8 0 -14 5.4'),
      krans: () => p('M-14.3 -68V-77q2.6 -1.6 4 -3q-1.6 5 -.6 10.5zM14.3 -70V-77q-1.6 -1 -2.4 -2.4q.6 3.6 .2 6.4z', hf),
      kortkrus: () => p(sky(ring(0, -76, 15.5, 13, 200, -20, 9), 3.8) + sky([[14.6, -71.6], [11, -77.5], [6, -79.4], [1, -80], [-4, -79.2], [-8.4, -76.6], [-10.8, -72], [-14.6, -71.6]], 3.1).replace(/^M[^A]*/, '') + 'Z', hf) + skV2 + strek('M-6 -84.6a3 3 0 0 1 5 -1M4 -85.4a3 3 0 0 1 4.6 1.4M-1 -88a2.6 2.6 0 0 1 4 .4'),
      mohawk: () => `<path d="M-13 -72v-5q0-9.4 13-9.4t13 9.4v5q-4-7-13-7t-13 7z" fill="${hf}" opacity=".3"/>` + p('M-5.5 -80L-6 -88L-3.5 -86L-3 -93L0 -89.5L2 -95.5L4 -89.5L7 -92L7 -80z', hf),
    }[ht] || (() => p(stram, hf)))();
  };
  if (bak) {
    const lange = ht === 'lang' || ht === 'langlugg' || ht === 'bolger' || ht === 'bob', sky2 = ht === 'krus' && !tett;
    if (ht === 'bolle' && !lav) hode += knute;
    if (ht === 'pigg' && !tett) hode += p('M-13 -80L-12.5 -87L-10 -84L-7.5 -91L-4 -86L-.5 -93L3 -86.5L6.5 -92L9 -85.5L12.5 -88L13 -80z', hf);
    if (ht === 'sleik' && !tett) hode += p('M-12.5 -80Q-14 -90.5 0 -91.5Q14 -90.5 12.5 -80z', hf);
    if (ht === 'krus') hode += tett ? puff() : p(sky(ring(0, -75.5, 19, 17, 360, 0, 13), 5.2) + 'Z', hf) + tone('M4 -91.5Q17.5 -88 17.5 -75.5Q17.5 -63 4 -59.6Q12 -66 12 -75.5Q12 -85 4 -91.5z', .15) + krusM(0) + krusM(17);
    if (ht === 'kort' && !tett) hode += p('M-4.4 -84l2.6 -4.8 1.7 2.7 2.7 -2.3 .8 4.4z', hf);
    if (ht === 'kortkrus' && !tett) hode += p(sky(ring(0, -74, 15, 13.5, 200, -20, 9), 3.8) + 'Z', hf);
    if (ht === 'gardin' || ht === 'side') hode += p('M-13 -70q-3.4 6 -1.6 11.4q3.6 -1.4 4.6 -5zM13 -70q3.4 6 1.6 11.4q-3.6 -1.4 -4.6 -5z', hf);
    if (!sky2) hode += r(-13, -85, 26, 26, h && ht !== 'mohawk' && ht !== 'krans' ? hf : o.hud, 9) + skH(-13, -85, 26, 26, 6);
    if (ht === 'mohawk') hode += `<rect x="-11.8" y="-83.8" width="23.6" height="20" rx="8" fill="${hf}" opacity=".3"/>` + (tett ? '' : p('M-3.5 -74V-88L-2 -93L0 -89.5L2 -94L3.5 -88V-74L0 -65z', hf));
    if (ht === 'krans') hode += p('M-13 -75Q-7 -78 0 -78Q7 -78 13 -75V-68Q13 -59.8 4 -59.8H-4Q-13 -59.8 -13 -68z', hf);
    if (ht === 'kortkrus') hode += strek('M-7 -79a3 3 0 0 1 5 -1M3 -74a3 3 0 0 1 5 .6M-8 -69a3 3 0 0 1 4 -2M4 -82a3 3 0 0 1 4 1');
    if (h && !lange && !sky2 && ht !== 'mohawk' && ht !== 'gardin' && ht !== 'side') hode += `<path d="${ht === 'kort' || ht === 'pigg' ? 'M-8 -60.6l2.7 1.6 2.6 -2 2.7 2 2.7 -2 2.6 2 2.7 -1.6' : 'M-8 -60.2q8 3.4 16 0'}" fill="none" stroke="${o.hud}" stroke-width="3" stroke-linecap="round"/>`;
    if (ht === 'lang' || ht === 'langlugg') hode += p((tett ? 'M-15 -77H15' : 'M-15 -78Q-15 -89 0 -89Q15 -89 15 -78') + 'V-52q-3.75 2.6 -7.5 0q-3.75 2.6 -7.5 0q-3.75 2.6 -7.5 0q-3.75 2.6 -7.5 0z', hf) + skH(-15, -86, 30, 33, 6) + strek('M-5 -82q-2 14 -1 27M5 -82q2 14 1 27', .3);
    if (ht === 'bolger') hode += p((tett ? 'M-16 -78H16' : 'M-16 -78Q-16 -90 0 -90Q16 -90 16 -78') + 'q2 5 0 10q-2 5 .6 11q-4.15 3.2 -8.3 0q-4.15 3.2 -8.3 0q-4.15 3.2 -8.3 0q-4.15 3.2 -8.3 0q2.6 -6 .6 -11q-2 -5 0 -10z', hf) + skH(-15, -86, 30, 28, 6) + strek('M-6 -81q-3 6 0 11t0 11M5 -81q3 6 0 11t0 11', .35);
    if (ht === 'bob') hode += p((tett ? 'M-15 -77H15' : 'M-15 -78Q-15 -89 0 -89Q15 -89 15 -78') + 'V-62q0 3 -3 3h-24q-3 0 -3 -3z', hf) + skH(-15, -86, 30, 26, 6) + strek('M-5 -82q-1 10 -.4 20M5 -82q1 10 .4 20', .3);
    if (ht === 'fletter') hode += strek('M0 -84.6v16') + flett(-9, -68) + flett(9, -68);
    if (ht === 'gardin') hode += strek('M0 -84.6v13');
    if (ht === 'side') hode += strek('M5 -84.6q-6 4 -8 12');
    if (ht === 'kort' || ht === 'sleik') hode += strek('M-4 -66q1.4 2 .6 4M3.4 -66.4q1.4 2 .6 4.2', .35);
    if (ht === 'bolle' && lav) hode += p('M-5.5 -61.6q-2 -6 3 -7.6q2.6 -1.2 5.2 0q5 1.8 2.8 7.6q-5.5 2.6 -11 0z', hf) + strek('M-2.4 -65.6q2.6 -2.4 5 0');
    if (ht === 'hestehale') hode += `<g transform="translate(0 ${tett ? 6 : 0})">${p('M-4.5 -80q-2.5 12 -.5 22q1.5 5 5 8q3.5 -3 5 -8q2 -10 -.5 -22z', hf)}<path d="M-4.4 -77h8.8" ${S(1.6)}/>${strek('M0 -74q-1 9 0 18', .35)}</g>`;
    if (o.briller === 'ski') hode += `<path d="M-13 -72h26" stroke="${B}" stroke-width="5"/><path d="M-12 -72h24" stroke="${F.rust}" stroke-width="2.6"/>`;
    if (o.briller === 'lapp') hode += `<path d="M-13 -76L13 -76" ${S(1.6)}/>`;
  } else {
    const d = 2.6, e1 = -3.5 + d, e2 = 7.5 + d;
    const sg = o.skjegg === 1 || o.skjegg === true ? 'full' : o.skjegg || (o.bart ? 'bart' : ''), sf = hf || B;
    const inne = 'Q12 -69.4 10.6 -67.4Q7.6 -66 4.6 -66.6Q1 -67 -3 -66.2Q-8 -66 -11 -70.5z';
    hode += r(-13, -85, 26, 26, o.hud, 9) + skV(-13, -85, 26, 26, 6);
    hode += `<circle cx="${-6 + d}" cy="-66" r="2.6" fill="${F.rust}" opacity=".35"/><circle cx="10.5" cy="-66" r="2.2" fill="${F.rust}" opacity=".35"/>`;
    if (o.fregner) hode += [[-5, -67.5], [-3, -66], [-1.4, -68], [9, -67.5], [10.8, -66.2]].map(([x, y]) => `<circle cx="${x + (x < 0 ? d : 0)}" cy="${y}" r=".7" fill="${mork(o.hud, .62)}"/>`).join('');
    if (ht === 'bolle' && !lav) hode += knute;
    hode += topp();
    if (sg === 'stubb') hode += `<path d="M-11.8 -71V-68Q-11.8 -60.3 -4 -60.3H4Q11.8 -60.3 11.8 -68V-71Q10.5 -67.4 8.5 -66.6Q4.6 -67.8 0 -66.6Q-6 -66 -10 -68z" fill="${mork(sf === B ? '#3A2A20' : sf, .75)}" opacity=".45"/>`;
    if (sg === 'full') hode += p('M-13.4 -73L-13.7 -66Q-13.2 -57.8 -4.4 -57.3q2.2 1.5 4.5 .2q2.3 1.4 4.5 -.2Q13.2 -57.8 13.7 -66L13.4 -73' + inne, sf) + tone('M-12.5 -71L-12.7 -66Q-12.3 -59.6 -6 -58.5Q-9.6 -62 -10 -69z');
    if (sg === 'langt') hode += p('M-13.4 -73L-13.7 -66Q-13.6 -58 -9 -54.5q1.6 3.4 4.6 3.2q1.4 3.6 5 3.6q3.4 0 4.6 -3.6q3 .2 4.6 -3.2Q13.6 -58 13.7 -66L13.4 -73' + inne, sf) + tone('M-12.5 -71L-12.7 -66Q-12.6 -59 -8.4 -55.6Q-9.8 -62 -10 -69z') + strek('M-3 -58.5q1 4 2.4 7M6 -58.5q-.6 4 -2.2 7', .4);
    if (sg === 'fipp') hode += p('M-.6 -66.6q5.2 -1.7 10.4 0l1 5.6q-.6 4.2 -6.2 4.6q-5.6 -.4 -6.2 -4.6z', sf);
    if (sg === 'kinn') hode += p('M-13.4 -73L-13.7 -66Q-13.4 -61 -9 -59.4Q-5.6 -61 -5 -64.6Q-8.6 -66 -11 -70.5z', sf) + p('M13 -73L13 -66Q12.6 -62.4 10.6 -61Q9.4 -63.6 10.4 -67.4Q11.6 -69.6 13 -73z', sf);
    if (sg === 'hake') hode += p('M-13.4 -71L-13.7 -66Q-13.2 -57.8 -4.4 -57.3q2.2 1.5 4.5 .2q2.3 1.4 4.5 -.2Q13.2 -57.8 13.7 -66L13.4 -71Q12.6 -66 10.4 -62.4Q7 -60.4 4.6 -60.6Q-2 -60 -7 -61.6Q-10.6 -64 -11.4 -69z', sf);
    if (sg === 'full' || sg === 'langt' || sg === 'fipp') hode += `<ellipse cx="${2 + d}" cy="-63.5" rx="3.2" ry="1.6" fill="${o.hud}"/>`;
    hode += pose && pose.lukk ? `<path d="M${e1 - 3.2} -70.4q3.2 2.8 6.4 0M${e2 - 2.5} -70.4q2.5 2.8 5 0" fill="none" ${S(1.6)}/><path d="M${e2 - 3.6} -68.2q1.7 .9 .2 2.2" fill="none" ${S(1.2)}/>` : (LAG ? '<g class="oyne"><g class="oyne-v">' : '') + `<ellipse cx="${e1}" cy="-71" rx="3.2" ry="3.8" fill="#fff" ${S(1.4)}/><ellipse cx="${e2}" cy="-71" rx="2.5" ry="3.8" fill="#fff" ${S(1.4)}/>` + (LAG ? '<g class="pupiller">' : '') + `<circle cx="${e1 + 1}" cy="-70.6" r="1.9" fill="${B}"/><circle cx="${e2 + .5}" cy="-70.6" r="1.7" fill="${B}"/><circle cx="${e1 + 1.6}" cy="-71.4" r=".7" fill="#fff"/><circle cx="${e2 + 1}" cy="-71.4" r=".6" fill="#fff"/>` + (LAG ? '</g></g></g>' : '') + `<path d="M${e2 - 3.6} -68.2q1.7 .9 .2 2.2" fill="none" ${S(1.2)}/>`;
    if (UT === 'oi') hode += `<ellipse cx="${e1}" cy="-71.3" rx="3.4" ry="4.7" fill="#fff" ${S(1.4)}/><ellipse cx="${e2}" cy="-71.3" rx="2.7" ry="4.7" fill="#fff" ${S(1.4)}/><circle cx="${e1 + .6}" cy="-71" r="1.25" fill="${B}"/><circle cx="${e2 + .4}" cy="-71" r="1.15" fill="${B}"/><path d="M${e1 - 3} -78.2q3 -2.2 6 -.6M${e2 - 2.4} -78.6q2.4 -1.8 5 -.2" fill="none" ${S(1.3)}/><path d="M-10 -82.5q2.4 3.2 0 5q-2.4 -1.8 0 -5z" fill="#7CC6FE" ${S(1)}/>`;
    if (o.vipper) hode += `<path d="M${e1 - 2.4} -74l-2-1.6M${e1 - .4} -75l-.7-2.2M${e2 + 2.2} -74l1.8-1.6M${e2 + .4} -75l.7-2.2" fill="none" ${S(1.1)}/>`;
    if (o.briller === 'briller') hode += `<rect x="${e1 - 4.8}" y="-75.5" width="9.5" height="9" rx="3" fill="#fff" fill-opacity=".25" ${S(1.5)}/><rect x="${e2 - 3.7}" y="-75.5" width="7.3" height="9" rx="3" fill="#fff" fill-opacity=".25" ${S(1.5)}/><path d="M${e1 - 4.8} -72h-5.5" ${S(1.3)}/>`;
    if (o.briller === 'runde') hode += `<circle cx="${e1}" cy="-71" r="5" fill="#fff" fill-opacity=".2" stroke="${F.gull}" stroke-width="1.5"/><circle cx="${e2}" cy="-71" r="4.3" fill="#fff" fill-opacity=".2" stroke="${F.gull}" stroke-width="1.5"/><path d="M${e1 + 5} -71.5h${e2 - e1 - 9.3}M${e1 - 5} -71.5h-5.4" stroke="${F.gull}" stroke-width="1.3"/>`;
    if (o.briller === 'sol') hode += `<rect x="${e1 - 5}" y="-75" width="9.8" height="7.5" rx="2.5" fill="${B}" ${S(1.3)}/><rect x="${e2 - 3.9}" y="-75" width="7.6" height="7.5" rx="2.5" fill="${B}" ${S(1.3)}/><path d="M${e1 - 5} -72h-5.3" ${S(1.3)}/><path d="M${e1 - 3} -73l3 -1" stroke="#fff" stroke-width="1" stroke-linecap="round" opacity=".7"/>`;
    if (o.briller === 'ski') hode += `<path d="M-13.4 -72h27" stroke="${B}" stroke-width="5.4"/><path d="M-12.6 -72h25.4" stroke="${F.rust}" stroke-width="3"/><rect x="${e1 - 6}" y="-76.5" width="${e2 - e1 + 10.5}" height="10.5" rx="4" fill="${F.gul}" ${S(1.6)}/><path d="M${e1 - 3} -74l5 -1" stroke="#fff" stroke-width="1.3" stroke-linecap="round" opacity=".8"/>`;
    if (o.briller === 'hjerte') hode += [[e1, 5], [e2, 4.2]].map(([x, w]) => `<path d="M${x} -67.2q-${w} -3.4 -${w} -6.6q0 -2.6 ${w / 2} -2.6q${w / 2} 0 ${w / 2} 1.6q0 -1.6 ${w / 2} -1.6q${w / 2} 0 ${w / 2} 2.6q0 3.2 -${w} 6.6z" fill="${F.rosa}" ${S(1.3)}/>`).join('') + `<path d="M${e1 - 5} -72.4h-5.3" ${S(1.3)}/>`;
    if (o.briller === 'lapp') hode += `<path d="M-13 -80L13.4 -72" ${S(1.6)}/><path d="M${e2 - 4} -74.6h8q0 8 -4 8t-4 -8z" fill="${B}" ${S(1.2)}/>`;
    if (o.briller === 'monokkel') hode += `<circle cx="${e2}" cy="-71" r="4.6" fill="#fff" fill-opacity=".25" stroke="${F.gull}" stroke-width="1.6"/><path d="M${e2 + 3.6} -68q3 6 1 13" fill="none" stroke="${F.gull}" stroke-width="1"/>`;
    if (sg === 'bart') hode += p('M4.6 -66.8q-2.6 -1.2 -5 .5q-1.6 1.2 -3.2 .3q1 3 4.6 2.2q2.2 -.5 3.6 -1.6q1.4 1.1 3.2 1.5q3 .7 3.8 -2.1q-1.4 .8 -2.6 -.3q-2 -1.7 -4.4 -.5z', sf, 1.3);
    if (sg === 'snurr') { const sn = 'M4.6 -65.8q-3.6 2.2 -7 -.2q-1.4 -1 -2 -1.6M4.6 -65.8q3 2.2 5.6 -.2q1.2 -1 1.6 -1.8'; hode += `<path d="${sn}" fill="none" stroke="${B}" stroke-width="3.8" stroke-linecap="round" stroke-linejoin="round"/><path d="${sn}" fill="none" stroke="${sf}" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>`; }
    const my = sg === 'bart' || sg === 'snurr' ? 62.9 : sg === 'full' || sg === 'langt' || sg === 'fipp' ? 64.2 : 64.5;
    hode += UT === 'oi' ? `<ellipse cx="${2 + d}" cy="${-my + 1}" rx="2.1" ry="2.4" fill="${B}"/>` : UT === 'flat' ? `<path d="M${-1 + d} ${-my + 1.2}h6" fill="none" ${S(1.8)}/>` : (LAG ? '<g class="munn-s">' : '') + `<path d="M${-1 + d} -${my}q3 2.6 6 0" fill="none" ${S(1.8)}/>` + (LAG ? '</g>' : '');
    if (LAG && pose.lag.ansikt) hode += pose.lag.ansikt;
    if (o.leppe) hode += `<path d="M${-1 + d} -64.3q1.6 -1.6 3 -.6q1.4 -1 3 .6q-3 3.6 -6 0z" fill="${F.rod}" ${S(.9)}/>`;
    if (o.skygge) hode += `<path d="M${e1 - 3} -73q3 -4.6 6 0" fill="none" stroke="${F.bla}" stroke-width="2" stroke-linecap="round" opacity=".85"/><path d="M${e2 - 2.4} -73q2.4 -4.6 4.8 0" fill="none" stroke="${F.bla}" stroke-width="2" stroke-linecap="round" opacity=".85"/>`;
    if (o.ore && !(hatt && hatt.t === 'hijab')) hode += `<circle cx="-12.2" cy="-64.4" r="2.3" fill="none" stroke="${B}" stroke-width="2.8"/><circle cx="-12.2" cy="-64.4" r="2.3" fill="none" stroke="${F.gull}" stroke-width="1.3"/>`;
    if (o.hoere && !(hatt && hatt.t === 'hijab')) hode += `<path d="M-13.4 -73.4q-3 0 -3 3.6v3.2q1.8 1 3 0z" fill="#D9B48F" ${S(1.2)}/><path d="M-14.6 -66.4q.2 2.6 2.4 3" fill="none" ${S(1)}/>`;
    if (o.arr) hode += `<path d="M${e2 - 1} -77.6l2.6 12" ${S(1)} opacity=".6"/><path d="M${e2 - .6} -66.6l2.4 -.6M${e2 - 1.2} -76.6l2.4 -.6" ${S(.8)} opacity=".6"/>`;
    if (ht === 'fletter') hode += flett(-14.5, -68) + flett(13.4, -68);
  }
  /* Hijab: følger hodet, stoffet faller over hals og skuldre. Ansiktsåpningen er tegnet MOT klokka (ytterkanten med):
     appen (SvgListe) kjenner ikke fill-rule og fyller da likevel ikke igjen ansiktet. */
  const hijab = (hfg) => {
    const n = parseInt(hfg.slice(1), 16), mk = ((n >> 16) * .3 + ((n >> 8) & 255) * .59 + (n & 255) * .11) < 90; /* mørkt stoff: lyse foldestreker, ellers synes de ikke */
    const fold = (d, op = .42) => (mk ? `<path d="${d}" fill="none" stroke="${HVIT}" stroke-width="1.15" stroke-linecap="round" opacity=".3"/>` : strek(d, op));
    const skygge = (d) => (mk ? '' : tone(d, .15));
    if (bak) {
      const ytre = 'M-14.6 -72Q-14.6 -88.6 0 -88.6Q14.6 -88.6 14.6 -72V-66Q14.6 -61.4 13.2 -59Q15.4 -54 14 -49.4Q9 -45.4 4.4 -45Q2 -42.6 0 -42.2Q-2 -42.6 -4.4 -45Q-9 -45.4 -14 -49.4Q-15.4 -54 -13.2 -59Q-14.6 -61.4 -14.6 -66z';
      return p(ytre, hfg)
        + skygge('M6.4 -86.4Q13.4 -83 13.4 -72V-66Q13.4 -61.6 11.8 -59Q14 -54 12.8 -50Q10 -47.6 7.4 -46.8Q10 -52 8.6 -58.6Q10.4 -63 10.4 -72Q10.4 -81 6.4 -86.4z')
        + fold('M-9.4 -60.4Q0 -56 9.4 -60.4', .4)
        + (fold('M-5 -56.4Q-5.6 -50.6 -2.4 -45.6M5 -56.4Q5.6 -50.6 2.4 -45.6', .34));
    }
    const ytre = 'M-14.6 -72Q-14.6 -88.6 0 -88.6Q14.6 -88.6 14.6 -72V-66Q14.6 -61.4 12.6 -59Q13.8 -54 12.4 -49.4Q9 -46.2 5.4 -46.8Q1.6 -43.4 -3 -44.6Q-8 -42.4 -13.2 -45.6Q-17 -51 -14.2 -59Q-14.6 -61.4 -14.6 -66z';
    const aapning = 'M-9 -70Q-9 -60.2 1 -60.2H4Q13 -60.2 13 -69.6V-73Q13 -81.6 4 -81.6H2Q-9 -81.6 -9 -73z';
    return `<path d="${ytre}${aapning}" fill="${hfg}" ${S()}/>`
      + skygge('M-13.2 -66V-72Q-13.2 -84.4 -6.6 -86.8Q-10.8 -81 -10.8 -72V-68Q-10.8 -62 -8 -59.4Q-11.4 -56.6 -10.6 -52.6' + ('Q-11.4 -48.6 -9.4 -45.4Q-12.4 -46 -13.4 -48.4Q-15 -53 -13 -59') + 'Q-13.2 -61.4 -13.2 -66z')
      + (`<path d="M-8.6 -74.4Q-8.2 -81.2 2 -81.2H4Q12.6 -81.2 12.6 -75.4Q11 -78.8 4 -78.8H2Q-6.2 -78.8 -8.6 -74.4z" fill="${mork(hfg, mk ? 1.9 : .8)}"/>`)
      + fold('M11.8 -61Q4 -55.6 -9.6 -53.2', .45)
      + (fold('M6.4 -55Q7.4 -51.4 6.6 -48.6M-9 -50.6Q-9.6 -48.4 -8.8 -46.4', .36));
  };
  if (hatt) {
    const hfg = hatt.f, apen = (x) => `<g transform="translate(0 ${-loft})">${x}</g>`;
    /* Idas krans: en flettet grein med mintblader og store blomster med kronblad. Bakfra: sløyfe med to bånd nedover */
    const idakrans = () => {
      const MB = mork(F.mint, .62), Q = (u) => [-14.2 * (1 - u) * (1 - u) + 14.2 * u * u, -79.8 * ((1 - u) * (1 - u) + u * u) - 182 * u * (1 - u)], T = (v) => (+v).toFixed(1);
      const grein = 'M-14.2 -79.8Q0 -91 14.2 -79.8';
      const blad = (u, v, l0 = 6.4) => { const [x, y] = Q(u), l = l0 * .82; return `<path transform="translate(${T(x)} ${T(y)}) rotate(${v})" d="M0 .6Q-2.7 -${T(l * .4)} 0 -${l}Q2.7 -${T(l * .4)} 0 .6z" fill="${F.mint}" ${S(.9)}/><path transform="translate(${T(x)} ${T(y)}) rotate(${v})" d="M0 -.6V-${T(l * .62)}" stroke="${MB}" stroke-width=".7" stroke-linecap="round"/>`; };
      const blomst = (u, r0, far, midt, dy = 0) => { const [x, y0] = Q(u), y = y0 + dy, r = r0 * .82; return [0, 1, 2, 3, 4].map((k) => { const a = (k * 72 - 90) * Math.PI / 180; return `<circle cx="${T(x + Math.cos(a) * r * .6)}" cy="${T(y + Math.sin(a) * r * .6)}" r="${T(r * .5)}" fill="${far}" ${S(.9)}/>`; }).join('') + `<circle cx="${T(x)}" cy="${T(y)}" r="${T(r * .56)}" fill="${far}"/><circle cx="${T(x)}" cy="${T(y)}" r="${T(r * .34)}" fill="${midt}" ${S(.7)}/>`; };
      const knopp = (u, far, dy = 0) => { const [x, y] = Q(u); return `<circle cx="${T(x)}" cy="${T(y + dy)}" r="1.3" fill="${far}" ${S(.8)}/>`; };
      const g = `<path d="${grein}" fill="none" stroke="${B}" stroke-width="4.4" stroke-linecap="round"/><path d="${grein}" fill="none" stroke="${MB}" stroke-width="2.4" stroke-linecap="round"/>`;
      if (bak) return `<path d="M-1.2 -83.6q-4.6 7 -3.8 17.4l2.4 -2 1.8 2.6q-1.2 -9 1.6 -17z" fill="${F.rosa}" ${S(1.1)}/><path d="M1.2 -83.6q4.2 6 3.2 14.4l-2.2 -1.8 -1.8 2.4q1 -7.4 -1.2 -14z" fill="${mork(F.rosa, .86)}" ${S(1.1)}/>`
        + g + blad(.04, -118, 5.6) + blad(.14, -38) + blad(.2, 150, 4.6) + blad(.3, -22) + blad(.7, 22) + blad(.8, -150, 4.6) + blad(.86, 38) + blad(.96, 118, 5.6)
        + blomst(.1, 2.8, '#fff', F.rust) + blomst(.25, 3.3, F.rosa, F.gul) + blomst(.75, 3.3, F.rosa, F.gul) + blomst(.9, 2.8, '#fff', F.rust) + knopp(.36, F.gul, -.6) + knopp(.64, F.gul, -.6)
        + `<path d="M0 -85.2l-5.4 -3.2v6.4zM0 -85.2l5.4 -3.2v6.4z" fill="${F.rosa}" ${S(1.1)}/><circle cx="0" cy="-85.2" r="1.7" fill="${mork(F.rosa, .82)}" ${S(.9)}/>`;
      return g + blad(.03, -120, 5.6) + blad(.13, -46) + blad(.3, -26) + blad(.47, -8, 7) + blad(.66, 14) + blad(.82, 36) + blad(.97, 120, 5.6) + blad(.22, 160, 4.4) + blad(.76, -160, 4.4)
        + knopp(.06, F.gul, .4) + blomst(.18, 3.2, '#fff', F.rust) + blomst(.38, 3.7, F.rosa, F.gul) + blomst(.74, 3.5, '#fff', F.rust) + blomst(.9, 3, F.rosa, F.gul) + knopp(.98, F.gul, .6) + blomst(.57, 4.6, F.rosa, F.gul, -.4) + knopp(.47, F.rust, 2.2);
    };
    hode += ({
      caps: p('M-14.5 -76v-2q0-11 14.5-11t14.5 11v2z', hfg) + (bak ? `<path d="M-5 -76q5 -5 10 0" fill="none" ${S(1.4)}/>` : p('M4 -78.6h13q2.5 0 2.5 2t-2.5 2h-13z', mork(hfg, .8))),
      lue: `<circle cx="0" cy="-93.5" r="4.5" fill="${HVIT}" ${S()}/>` + p('M-14.5 -77v-3q0-12 14.5-12t14.5 12v3z', hfg) + r(-15, -81.5, 30, 6.5, mork(hfg, .82), 3),
      botte: p('M-12 -79v-4q0-8 12-8t12 8v4z', hfg) + p('M-13.5 -80.5h27l4.5 6q.6 1.2 -1 1.2h-34q-1.6 0 -1 -1.2z', mork(hfg, .85)),
      cowboy: p('M-22 -78q5 5.5 22 5.5t22 -5.5q-2.5 -4.5 -7 -2h-30q-4.5 -2.5 -7 2z', '#8A5A33') + p('M-9.5 -79.5v-9q0-4.5 4.7-3q4.8 2.2 9.6 0q4.7-1.5 4.7 3v9z', '#A06A3C') + `<path d="M-9.5 -82.5h19" stroke="${B}" stroke-width="3.4"/><path d="M-9 -82.5h18" stroke="${hfg}" stroke-width="1.8"/>`,
      solhatt: `<ellipse cx="0" cy="-77.5" rx="23" ry="5" fill="#E8CF8E" ${S()}/>` + p('M-10.5 -78v-5q0-8 10.5-8t10.5 8v5z', '#F1DDA4') + `<path d="M-10.5 -80.5h21" stroke="${B}" stroke-width="3.6"/><path d="M-10 -80.5h20" stroke="${hfg}" stroke-width="2"/>`,
      floss: `<rect x="-10.5" y="-102" width="21" height="22" rx="2" fill="${F.sort}" ${S()}/><rect x="-10.5" y="-86" width="21" height="4" fill="${F.gull}"/><rect x="-17" y="-82" width="34" height="5" rx="2.5" fill="${F.sort}" ${S()}/>`,
      krone: apen(`<path d="M-12 -80v-11l6 5 6-8 6 8 6-5v11z" fill="${F.gull}" ${S()}/><circle cx="0" cy="-83.5" r="1.6" fill="${F.rod}"/><circle cx="-7" cy="-83.5" r="1.2" fill="${F.bla}"/><circle cx="7" cy="-83.5" r="1.2" fill="${F.bla}"/>` + kroneGlitter()),
      pannebaand: r(-13.6, -82.5, 27.2, 4.6, hfg, 2.2) + (bak ? `<path d="M-2 -78l-3 6M2 -78l3 6" ${S(1.6)}/>` : ''),
      hodetlf: `<path d="M-14 -72q0 ${-19 - loft} 14 ${-19 - loft}t14 ${19 + loft}" fill="none" stroke="${B}" stroke-width="5.4"/><path d="M-14 -72q0 ${-19 - loft} 14 ${-19 - loft}t14 ${19 + loft}" fill="none" stroke="${hfg}" stroke-width="2.8"/>` + r(-18, -77, 6, 11, hfg, 2.6) + r(12, -77, 6, 11, hfg, 2.6),
      hijab: hijab(hfg),
      turban: p(bak ? 'M-15 -76Q-16 -92.5 0 -93.5Q16 -92.5 15 -76z' : 'M-15 -77Q-16 -92.5 0 -93.5Q16 -92.5 15 -77Q8 -81.5 2 -79.6Q-6 -81 -15 -77z', hfg) + strek(bak ? 'M-13 -80Q0 -93 13 -80M-14 -77Q0 -85 14 -77' : 'M-13 -80Q0 -92 13 -82M-9 -79Q2 -88 14 -79.6M2 -79.6Q0 -86 -6 -90', .5) + (bak ? '' : `<circle cx="2" cy="-83.4" r="1.8" fill="${F.gull}" ${S(.9)}/>`),
      russelue: p('M-14.5 -77v-3q0-10.5 14.5-10.5t14.5 10.5v3z', hfg) + (bak ? '' : p('M2 -78.8h12.4q2.4 0 2.4 1.9t-2.4 1.9h-12.4z', F.sort)) + `<path d="M-9 -87q-9 6 -8 21" fill="none" stroke="${B}" stroke-width="3.4" stroke-linecap="round"/><path d="M-9 -87q-9 6 -8 21" fill="none" stroke="${HVIT}" stroke-width="1.6" stroke-linecap="round"/><path d="M-18.6 -66h3.4l.6 6h-4.6z" fill="${hfg}" ${S(1.1)}/><circle cx="-13.6" cy="-80" r="1.3" fill="${F.gull}"/>`,
      nisselue: p('M-14.5 -78Q-14 -93 1 -93.6Q13 -93 18.6 -80L14.5 -78z', hfg) + r(-15.5, -81.5, 31, 6.5, HVIT, 3.2) + `<circle cx="${bak ? -19 : 19}" cy="-78.6" r="3.8" fill="${HVIT}" ${S()}/>`,
      viking: p('M-13 -84q-9 -2 -9.6 -13q5 4.4 10.6 5.6z', '#F1E3C4') + p('M13 -84q9 -2 9.6 -13q-5 4.4 -10.6 5.6z', '#F1E3C4') + p('M-14.5 -77v-2q0-12.5 14.5-12.5t14.5 12.5v2z', '#AEB6C2') + `<path d="M0 -91.4v13" ${S(1.6)}/>` + r(-15, -80.6, 30, 4.6, '#8B939E', 2) + [-10, -3.4, 3.4, 10].map((x) => `<circle cx="${x}" cy="-78.3" r="1" fill="${F.gull}"/>`).join('') + (bak ? '' : r(1.2, -78, 3.4, 8.4, '#8B939E', 1.4)),
      krans: apen([[-11.4, -80.4, F.rosa], [-6, -83.6, F.gul], [0, -84.8, '#fff'], [6, -83.6, F.rosa], [11.4, -80.4, F.gul]].map(([x, y, f]) => `<path d="M${x - 4} ${y + 1.6}q2 -3 4 -1.4q2 -1.6 4 1.4z" fill="${F.gronn}" ${S(.9)}/><circle cx="${x}" cy="${y}" r="2.7" fill="${f}" ${S(1)}/><circle cx="${x}" cy="${y}" r="1" fill="${F.rust}"/>`).join('')),
      idakrans: apen(idakrans()),
      grunnl: apen(`<path d="M-10.6 -87q10.6 -15 21.2 0z" fill="${F.rod}" ${S(1.2)}/><path d="M-13.4 -87v-11.6l4.6 5 4.2 -8.6 4.6 7.2 4.6 -7.2 4.2 8.6 4.6 -5v11.6z" fill="${F.gull}" ${S()}/><path d="M-11.4 -88.6v-5.6M11.4 -88.6v-5.6" stroke="#FFE89A" stroke-width="1.4" stroke-linecap="round"/><circle cx="-13.4" cy="-99.4" r="1.8" fill="#FFE89A" ${S(1)}/><circle cx="-4.6" cy="-103" r="1.9" fill="#FFE89A" ${S(1)}/><circle cx="4.6" cy="-103" r="1.9" fill="#FFE89A" ${S(1)}/><circle cx="13.4" cy="-99.4" r="1.8" fill="#FFE89A" ${S(1)}/><circle cx="0" cy="-91.4" r="1.5" fill="${F.rod}" ${S(.8)}/><rect x="-14" y="-88" width="28" height="9.6" rx="1.6" fill="#FFE89A" ${S()}/><path d="M-13 -86.2h26M-13 -80.2h26" stroke="${F.gull}" stroke-width="1"/><text x="0" y="-80.7" font-size="6.6" font-weight="900" text-anchor="middle" fill="${B}">MV</text><circle cx="-10" cy="-83.2" r="1.3" fill="${F.rod}" ${S(.7)}/><circle cx="10" cy="-83.2" r="1.3" fill="${F.rod}" ${S(.7)}/>`),
      partyhatt: apen(p('M-7.5 -83l7.5 -20 7.5 20z', hfg) + `<path d="M-5 -89.5l9.4 -2.6M-2.6 -96l5 -1.4" stroke="${HVIT}" stroke-width="1.8"/><circle cx="0" cy="-104" r="2.8" fill="${F.gul}" ${S(1.3)}/>`),
    })[hatt.t] || '';
  }
  u += hd(hode) + halsOver + HAAND + (LAG && pose.lag.foran ? pose.lag.foran : '');
  if (sitt) u = `<g transform="translate(0 ${(13 * sitt).toFixed(1)})">${u}</g>`;
  if (SD > .1) u = `<g transform="translate(0 ${SD.toFixed(2)})">${u}</g>`;
  return snu ? `<g transform="scale(-1 1)">${u}</g>` : u;
}

/* ================= GARDEROBEN ================= */
const meg0 = FOLK.emil; let speilRetn = 0, speilGaar = false, gfane = 'haar';
Object.assign(meg0, { hals: { t: 'ingen', f: F.rod } });
const HUD = ['#F7D7BD', '#F2C6A0', '#E9B58E', '#C68E62', '#8A5A3A', '#5A3A26'];
const HAARF = ['#1C1B1F', '#7A4A2A', '#B5651D', '#E8B84A', '#D9D9D9', '#FF9CC2', '#5A8DEE'];
const KLF = [HVIT, '#1C1B1F', F.rust, F.rod, F.gul, F.mint, F.gronn, F.bla, F.marine, F.rosa, F.beige, F.brun];
const GT = (id, navn, pris = 0, sj = 0) => ({ id, navn, pris, sj });
const HODE = '-30 -124 60 76', KROPP = '-26 -100 52 86', BEIN = '-24 -46 48 52', HEL = '-36 -128 72 140';
const GARD = {
  haar: { navn: 'Hår', vb: HODE, les: () => meg0.haar.t, sett: (o, v) => o.haar.t = v, farger: [HAARF, () => meg0.haar.f, (v) => meg0.haar.f = v],
    ting: [GT('ingen', 'Uten hår'), GT('kort', 'Kort'), GT('gardin', 'Midtskill'), GT('pigg', 'Piggsveis'), GT('sleik', 'Sleik', 60), GT('side', 'Sidelugg'), GT('lang', 'Langt'), GT('langlugg', 'Langt med lugg'), GT('bolger', 'Bølger', 60), GT('bob', 'Bob'), GT('bolle', 'Knute'), GT('hestehale', 'Hestehale'), GT('krus', 'Krøller'), GT('kortkrus', 'Korte krøller'), GT('krans', 'Måne'), GT('fletter', 'Fletter', 80), GT('mohawk', 'Hanekam', 150, 1)] },
  skjegg: { navn: 'Skjegg', vb: HODE, les: () => (meg0.skjegg === 1 || meg0.skjegg === true ? 'full' : meg0.skjegg || 'ingen'), sett: (o, v) => { o.skjegg = v === 'ingen' ? '' : v; o.bart = 0; },
    ting: [GT('ingen', 'Glattbarbert'), GT('stubb', 'Skjeggstubb'), GT('bart', 'Bart'), GT('fipp', 'Fippskjegg'), GT('kinn', 'Kinnskjegg'), GT('hake', 'Hakeskjegg'), GT('full', 'Helskjegg'), GT('snurr', 'Snurrebart', 80), GT('langt', 'Langt skjegg', 200, 1)] },
  ansikt: { navn: 'Ansikt', vb: HODE, bryter: 1, les: (id) => !!meg0[id], sett: (o, v) => o[v] = !meg0[v], farger: [HUD, () => meg0.hud, (v) => meg0.hud = v], fargenavn: 'Hud',
    ting: [GT('vipper', 'Vipper'), GT('fregner', 'Fregner'), GT('leppe', 'Leppestift'), GT('skygge', 'Øyenskygge'), GT('ore', 'Ørering'), GT('hoere', 'Høreapparat'), GT('arr', 'Arr')] },
  hatt: { navn: 'På hodet', vb: HODE, les: () => meg0.hatt.t, sett: (o, v) => o.hatt.t = v, farger: [KLF.slice(1), () => meg0.hatt.f, (v) => meg0.hatt.f = v], ufarget: { ingen: 1, floss: 1, krone: 1, viking: 1, krans: 1, idakrans: 1, grunnl: 1 },
    ting: [GT('ingen', 'Ingenting'), GT('caps', 'Caps', 60), GT('lue', 'Lue', 60), GT('pannebaand', 'Pannebånd', 50), GT('grunnl', 'Grunnleggerkronen', 0, 2), GT('idakrans', 'Idas blomsterkrans', 0, 2), GT('partyhatt', 'Partyhatt', 40), GT('botte', 'Bøttehatt', 90), GT('solhatt', 'Solhatt', 120), GT('hodetlf', 'Hodetelefoner', 180), GT('hijab', 'Hijab'), GT('turban', 'Turban'), GT('krans', 'Blomsterkrans', 70), GT('russelue', 'Russelue', 120), GT('nisselue', 'Nisselue', 60), GT('cowboy', 'Cowboyhatt', 250, 1), GT('viking', 'Vikinghjelm', 350, 1), GT('floss', 'Flosshatt', 400, 1), GT('krone', 'Krone', 0, 2)] },
  briller: { navn: 'Briller', vb: HODE, les: () => meg0.briller || 'ingen', sett: (o, v) => o.briller = v === 'ingen' ? '' : v,
    ting: [GT('ingen', 'Ingen'), GT('briller', 'Briller', 50), GT('runde', 'Runde briller', 120), GT('sol', 'Solbriller', 90), GT('ski', 'Skibriller', 160), GT('hjerte', 'Hjertebriller', 110), GT('lapp', 'Øyelapp', 90), GT('monokkel', 'Monokkel', 300, 1)] },
  hals: { navn: 'Rundt halsen', vb: KROPP, les: () => meg0.hals.t, sett: (o, v) => o.hals.t = v, farger: [KLF.slice(1), () => meg0.hals.f, (v) => meg0.hals.f = v], ufarget: { ingen: 1, kjede: 1, perler: 1, medalje: 1, lei: 1 },
    ting: [GT('ingen', 'Ingenting'), GT('skjerf', 'Skjerf', 70), GT('sloyfe', 'Sløyfe', 90), GT('slips', 'Slips', 90), GT('choker', 'Choker', 60), GT('lei', 'Blomsterkrans', 80), GT('medalje', 'Gullmedalje', 0, 2), GT('kjede', 'Gullkjede', 300, 1), GT('perler', 'Perlekjede', 350, 1)] },
  over: { navn: 'Overdel', vb: KROPP, les: () => meg0.over.t, sett: (o, v) => o.over.t = v, farger: [KLF, () => meg0.over.f, (v) => meg0.over.f = v],
    ting: [GT('tee', 'T-skjorte'), GT('topp', 'Topp'), GT('skjorte', 'Skjorte', 100), GT('singlet', 'Basketsinglet', 70), GT('fotball', 'Fotballdrakt', 90), GT('band', 'Bandskjorte', 90), GT('batikk', 'Batikkskjorte', 90), GT('regnbue', 'Regnbuegenser', 90), GT('polo', 'Pique', 110), GT('trening', 'Treningsjakke', 130), GT('allvaer', 'Allværsjakke', 180), GT('paljett', 'Paljettopp', 160), GT('russ', 'Russejakke', 200), GT('bunad', 'Bunadsvest', 400, 1), GT('hette', 'Hettegenser', 120), GT('hawaii', 'Hawaiiskjorte', 130), GT('kjole', 'Kjole', 140), GT('strikk', 'Strikkegenser', 150), GT('boble', 'Boblejakke', 200), GT('jakke', 'Skinnjakke', 220), GT('blazer', 'Blazer', 350, 1), GT('dress', 'Dress', 500, 1)] },
  under: { navn: 'Underdel', vb: BEIN, les: () => meg0.under.t, sett: (o, v) => o.under.t = v, farger: [KLF, () => meg0.under.f, (v) => meg0.under.f = v],
    ting: [GT('shorts', 'Shorts'), GT('bukse', 'Bukse', 60), GT('jogge', 'Joggebukse', 70), GT('russ', 'Russebukse', 150), GT('bade', 'Badeshorts', 70), GT('skjort', 'Skjørt', 80)] },
  sko: { navn: 'Sko', vb: BEIN, les: () => meg0.sko.t, sett: (o, v) => o.sko.t = v, farger: [KLF, () => meg0.sko.f, (v) => meg0.sko.f = v], ufarget: { barbeint: 1 },
    ting: [GT('sko', 'Joggesko'), GT('barbeint', 'Barbeint'), GT('sandaler', 'Sandaler', 50), GT('stovler', 'Støvler', 120), GT('hael', 'Høye hæler', 140), GT('loafers', 'Loafers', 250, 1)] },
};
const SETT = [
  ['Grunnfigur', { over: { t: 'tee', f: HVIT }, under: { t: 'shorts', f: F.graa }, sko: { t: 'sko', f: HVIT }, hatt: { t: 'ingen', f: F.rust }, briller: '', hals: { t: 'ingen', f: F.rod } }],
  ['Russ', { over: { t: 'russ', f: F.rod }, under: { t: 'russ', f: F.rod }, sko: { t: 'sko', f: HVIT }, hatt: { t: 'russelue', f: F.rod }, briller: 'sol', hals: { t: 'ingen', f: F.rod } }],
  ['Sporty', { over: { t: 'fotball', f: F.bla }, under: { t: 'shorts', f: F.sort }, sko: { t: 'sko', f: F.gul }, hatt: { t: 'pannebaand', f: F.rod }, briller: '', hals: { t: 'medalje', f: F.rod } }],
  ['Rocker', { over: { t: 'band', f: F.sort }, under: { t: 'bukse', f: F.sort }, sko: { t: 'stovler', f: F.sort }, hatt: { t: 'ingen', f: F.rust }, briller: 'sol', hals: { t: 'choker', f: F.sort } }],
  ['Festival', { over: { t: 'batikk', f: F.rust }, under: { t: 'shorts', f: F.jeans }, sko: { t: 'sandaler', f: F.brun }, hatt: { t: 'krans', f: F.rust }, briller: 'hjerte', hals: { t: 'lei', f: F.rod } }],
  ['Friluft', { over: { t: 'allvaer', f: F.gronn }, under: { t: 'bukse', f: F.graa }, sko: { t: 'stovler', f: F.brun }, hatt: { t: 'lue', f: F.rust }, briller: '', hals: { t: 'skjerf', f: F.gul } }],
  ['17. mai', { over: { t: 'bunad', f: F.rod }, under: { t: 'skjort', f: F.sort }, sko: { t: 'loafers', f: F.sort }, hatt: { t: 'ingen', f: F.rust }, briller: '', hals: { t: 'ingen', f: F.rod } }],
  ['Glam', { over: { t: 'paljett', f: F.rosa }, under: { t: 'skjort', f: F.sort }, sko: { t: 'hael', f: F.rod }, hatt: { t: 'ingen', f: F.rust }, briller: '', hals: { t: 'perler', f: F.rod } }],
  ['Vors', { over: { t: 'hette', f: F.mint }, under: { t: 'bukse', f: F.jeans }, sko: { t: 'sko', f: HVIT }, hatt: { t: 'caps', f: F.rust }, briller: '', hals: { t: 'ingen', f: F.rod } }],
  ['Hytte', { over: { t: 'strikk', f: F.rod }, under: { t: 'bukse', f: F.marine }, sko: { t: 'stovler', f: F.brun }, hatt: { t: 'lue', f: F.rod }, briller: 'ski', hals: { t: 'skjerf', f: F.marine } }],
  ['Rikmann', { over: { t: 'dress', f: F.sort }, under: { t: 'bukse', f: F.sort }, sko: { t: 'loafers', f: F.sort }, hatt: { t: 'floss', f: F.sort }, briller: 'sol', hals: { t: 'kjede', f: F.rod } }],
  ['Old money', { over: { t: 'blazer', f: F.marine }, under: { t: 'bukse', f: F.beige }, sko: { t: 'loafers', f: F.brun }, hatt: { t: 'ingen', f: F.rust }, briller: 'runde', hals: { t: 'sloyfe', f: F.rod } }],
  ['Basseng', { over: { t: 'hawaii', f: F.rust }, under: { t: 'bade', f: F.bla }, sko: { t: 'sandaler', f: F.brun }, hatt: { t: 'solhatt', f: F.rust }, briller: 'sol', hals: { t: 'ingen', f: F.rod } }],
];
/* <FIGUR-STANDARD> Deles med nettsiden (scripts/bygg-etasje.mjs lager src/lib/figur-ny.js av figuren og denne blokka). */
const FIGUR_GRUNN = { over: { t: 'tee', f: HVIT }, under: { t: 'shorts', f: F.graa }, sko: { t: 'sko', f: HVIT } };
const FIGUR_FRIHAAR = ['kort', 'gardin', 'pigg', 'side', 'lang', 'langlugg', 'bob', 'bolle', 'hestehale', 'krus', 'kortkrus', 'krans'];
/* Det gjester (uten konto) kan velge selv: frisyre, skjegg og farger. Lagres som pynt { haar, skjegg, fh, fhud, ftopp }. */
const FIGUR_VALG = { haar: ['kort', 'side', 'gardin', 'sleik', 'pigg', 'mohawk', 'kortkrus', 'krus', 'bob', 'lang', 'langlugg', 'bolger', 'bolle', 'hestehale', 'fletter', 'krans', 'ingen'],
  skjegg: ['ingen', 'stubb', 'bart', 'snurr', 'fipp', 'kinn', 'hake', 'full', 'langt'], fh: HAARF, fhud: HUD, ftopp: KLF };
const figurFarge = (v) => (typeof v === 'string' && /^#[0-9a-f]{6}$/i.test(v) ? v : null);
/* En spiller uten lagret figur: fast utseende ut fra nøkkelen (likt på alle skjermer), med gjestens egne valg oppå */
function standardFig(nokkel, pynt) {
  let h = 2166136261; for (const c of String(nokkel || 'x')) h = Math.imul(h ^ c.charCodeAt(0), 16777619) >>> 0;
  const o = { hud: HUD[h % HUD.length], haar: { t: FIGUR_FRIHAAR[(h >>> 4) % FIGUR_FRIHAAR.length], f: HAARF[(h >>> 9) % 5] }, over: { t: 'tee', f: KLF[(h >>> 13) % KLF.length] } };
  if (pynt && typeof pynt === 'object') {
    if (figurFarge(pynt.fhud)) o.hud = pynt.fhud;
    if (figurFarge(pynt.fh)) o.haar.f = pynt.fh;
    if (figurFarge(pynt.ftopp)) o.over.f = pynt.ftopp;
    if (FIGUR_VALG.haar.includes(pynt.haar)) o.haar.t = pynt.haar;
    if (FIGUR_VALG.skjegg.includes(pynt.skjegg) && pynt.skjegg !== 'ingen') o.skjegg = pynt.skjegg;
  }
  return o;
}
/* Figuren som skal tegnes: den lagrede (fra leiligheten) hvis den finnes, ellers den faste */
function portrettFig(o, nokkel, pynt) {
  const ok = o && typeof o === 'object' && figurFarge(o.hud) && o.over && typeof o.over === 'object';
  return Object.assign(JSON.parse(JSON.stringify(FIGUR_GRUNN)), ok ? o : standardFig(nokkel, pynt));
}
/* </FIGUR-STANDARD> */
const eier = new Set(['hatt:grunnl']);
const klon = () => JSON.parse(JSON.stringify(meg0));
const KUN_EIER = { idakrans: 1 };   // laget for én konto: vises bare i garderoben til den som har den
const harTing = (slot, t) => (t.pris === 0 && t.sj < 2) || eier.has(slot + ':' + t.id);
const iBruk = () => Object.entries(GARD).flatMap(([slot, g]) => g.bryter ? [] : g.ting.filter((t) => t.id === g.les()).map((t) => [slot, t]));
function tegnValg() {
  document.getElementById('gfaner').innerHTML = [...Object.entries(GARD).map(([id, g]) => [id, g.navn]), ['sett', 'Hele antrekk']].map(([id, n]) => `<button class="modus${gfane === id ? ' pa' : ''}" data-gf="${id}">${n}</button>`).join('');
  const g = GARD[gfane], fEl = document.getElementById('gfarger'), kEl = document.getElementById('gkort');
  const kort = (o, vb, navn, under, kl, data) => `<button class="vare${kl}" ${data}><svg viewBox="${vb}">${fig(o, 0, 0, false, 0)}</svg>${navn}<span>${under}</span></button>`;
  if (!g) {
    fEl.innerHTML = '<p class="gnote">Et helt antrekk bytter klær, sko, hatt, briller og halspynt på én gang. Håret og ansiktet beholder du.</p>';
    kEl.innerHTML = SETT.map(([n, sett], i) => kort(Object.assign(klon(), JSON.parse(JSON.stringify(sett))), HEL, n, 'Prøv på', '', `data-sett="${i}"`)).join('');
  } else {
    let f = '';
    if (gfane === 'under' && meg0.over.t === 'kjole') f += '<p class="gnote">Kjolen dekker underdelen. Bytt overdel for å se den.</p>';
    if (g.farger && !(g.ufarget && g.ufarget[g.les()])) f += `<div class="chips gfarge"><b>${g.fargenavn || 'Farge'}</b>${g.farger[0].map((c) => `<button class="farge${g.farger[1]() === c ? ' pa' : ''}" style="background:${c}" data-gc="${c}" aria-label="Farge ${c}"></button>`).join('')}</div>`;
    fEl.innerHTML = f;
    kEl.innerHTML = g.ting.filter((t) => !KUN_EIER[t.id] || eier.has(gfane + ':' + t.id)).map((t) => { const o = klon(); if (g.bryter) o[t.id] = true; else g.sett(o, t.id); const paa = g.bryter ? g.les(t.id) : g.les() === t.id;
      return kort(o, g.vb, t.navn, g.bryter ? (paa ? 'På' : 'Av') : harTing(gfane, t) ? 'Har' : t.sj === 2 ? 'Spesialutgave' : `${t.pris} vorskroner`, (t.sj === 2 ? ' leg' : t.sj === 1 ? ' sj' : '') + (paa ? ' pa' : ''), `data-gt="${t.id}"`); }).join('');
  }
  document.getElementById('gpaa').innerHTML = iBruk().map(([slot, t]) => `<button data-gf="${slot}" class="${gfane === slot ? 'pa' : ''}"><small>${GARD[slot].navn}</small>${t.navn}</button>`).join('');
  const mangler = iBruk().filter(([slot, t]) => !harTing(slot, t)), kjop = mangler.filter(([, t]) => t.sj < 2), sum = kjop.reduce((a, [, t]) => a + t.pris, 0), laast = mangler.filter(([, t]) => t.sj === 2), bar = document.getElementById('gkjop');
  bar.hidden = !mangler.length;
  bar.innerHTML = (kjop.length ? `<span>Du prøver ${kjop.map(([, t]) => t.navn).join(', ')}.</span><button id="gkjopKn">Kjøp for ${sum} vorskroner</button>` : '') + (laast.length ? `<span>${laast.map(([, t]) => t.navn).join(', ')} kan ikke kjøpes, bare vinnes eller byttes.</span>` : '');
}
document.getElementById('skap').addEventListener('click', (e) => {
  const k = e.target.closest('button'); if (!k) return; const g = GARD[gfane];
  if (k.dataset.gf) gfane = k.dataset.gf;
  else if (k.dataset.sett) Object.assign(meg0, JSON.parse(JSON.stringify(SETT[+k.dataset.sett][1])));
  else if (k.dataset.gt) g.sett(meg0, k.dataset.gt);
  else if (k.dataset.gc) g.farger[2](k.dataset.gc);
  else if (k.id === 'gkjopKn') { const kjop = iBruk().filter(([slot, t]) => !harTing(slot, t) && t.sj < 2), sum = kjop.reduce((a, [, t]) => a + t.pris, 0); if (saldo < sum) { document.getElementById('gkjop').insertAdjacentHTML('beforeend', '<span>Du har ikke nok vorskroner.</span>'); return; } saldo -= sum; lyd('kjop'); kjop.forEach(([slot, t]) => eier.add(slot + ':' + t.id)); visSaldo(); }
  tegnValg();
});
document.getElementById('gpaa').addEventListener('click', (e) => { const k = e.target.closest('button'); if (k) { gfane = k.dataset.gf; tegnValg(); } });
document.getElementById('gTilf').addEventListener('click', () => {
  const velg = (a) => a[Math.floor(Math.random() * a.length)];
  for (const [slot, g] of Object.entries(GARD)) { if (g.bryter) continue; g.sett(meg0, velg(g.ting.filter((t) => t.sj < 2)).id); if (slot === 'skjegg' && Math.random() < .6) g.sett(meg0, 'ingen'); if (g.farger && slot !== 'haar') g.farger[2](velg(g.farger[0])); }
  tegnValg();
});
document.getElementById('speil').addEventListener('click', () => speilRetn = (speilRetn + 1) % 4);
document.getElementById('snuKn').addEventListener('click', () => speilRetn = (speilRetn + 1) % 4);
document.getElementById('gaaKn').addEventListener('click', (e) => { speilGaar = !speilGaar; e.target.classList.toggle('pa', speilGaar); });

/* ================= ROMMET ================= */
const H = 118, svg = document.getElementById('rom');
let naa, ox, oy, folk = [], meg, sperret, vannet, seter, kiosker, flisPaa = {}, mot = null, vilDor = false, megFri = true, FEST = null, innred = false, valgtVare = null, valgtTing = -1, fane = 'ny', saldo = 2500;
let sokT = '', valgtVegg = -1, valgtFraSekk = false, bytte = null, bTid = 0;
const sekk = { vinnerpokal: 1, gullskal: 1, gstatue: 1, gullbong: 1, gullflaske: 1, gteppe: 1, gneon: 1, gplakett: 1, lava: 1, krakk: 2, kule: 1, tatami: 3, pokal: 1 }, NPCSEKK = { ida: { jukeboks: 1, neon: 1, lava: 1 }, sara: { flamingo: 1, svane: 1, parasoll: 1 }, marius: { krone: 1, slot: 1, kiste: 1 } };
const P = (x, y, z = 0) => [ox + (x - y) * 32, oy + (x + y) * 16 - z];
const pk = (a) => a.map((q) => q.map((n) => +n.toFixed(1)).join(',')).join(' ');
const polyg = (a, f, w = 2, x = '') => `<polygon points="${pk(a)}" fill="${f}" ${st(w)} ${x}/>`;
const boksP = (Pf, x, y, z, w, d, h, f) => polyg([Pf(x, y, z + h), Pf(x + w, y, z + h), Pf(x + w, y + d, z + h), Pf(x, y + d, z + h)], f) + polyg([Pf(x, y + d, z + h), Pf(x + w, y + d, z + h), Pf(x + w, y + d, z), Pf(x, y + d, z)], mork(f, .9)) + polyg([Pf(x + w, y, z + h), Pf(x + w, y + d, z + h), Pf(x + w, y + d, z), Pf(x + w, y, z)], mork(f, .76));
/* Lokalt tegnebrett for ett møbel: u langs bredden, v innover (fronten er på høy v), z opp */
function lok(Pf, m) {
  const k = kat[m.k] || {}, sw = (m.rot || 0) % 2, bak = (m.rot || 0) > 1, W = k.w || 1, D = k.d || 1;
  const M = bak ? (t, x0, y0, x1, y1, z) => '\x01' + [x0, y0, x1, y1, z].join(',') + '\x03' + t + '\x02' : (t) => t;
  const p0 = (u, v, z = 0) => sw ? Pf(m.x + v, m.y + u, z) : Pf(m.x + u, m.y + v, z);
  const p = bak ? (u, v, z = 0) => p0(W - u, D - v, z) : p0;
  /* Q: delen får boksen sin i rommet (x0 y0 x1 y1 z0 z1), så den kan legges foran eller bak en figur som sitter i møbelet */
  const Q = (t, u0, v0, u1, v1, z0, z1) => !DELMERK ? t : '\x04' + (sw ? [m.x + v0, m.y + u0, m.x + v1, m.y + u1] : [m.x + u0, m.y + v0, m.x + u1, m.y + v1]).concat([z0, z1]).map((n) => +n.toFixed(3)).join(',') + '\x05' + t + '\x06';
  return { p, t: tid, rot: sw, bak, m,
    /* En del tegnet for hånd som skal ligge over den som sitter (kanten på egget, køya) */
    foran: (t) => !DELMERK ? t : '\x04F\x05' + t + '\x06',
    b: (u, v, z, w, d, h, f) => { if (bak) { u = W - u - w; v = D - v - d; } return M(Q(sw ? boksP(Pf, m.x + v, m.y + u, z, d, w, h, f) : boksP(Pf, m.x + u, m.y + v, z, w, d, h, f), u, v, u + w, v + d, z, z + h), u, v, u + w, v + d, z); },
    f: (u, v, z, inn) => bak ? '' : `<g transform="matrix(${sw ? -1 : 1} .5 0 1 ${p(u, v, z).join(' ')})">${inn}</g>`,
    g: (u, v, z, inn) => { const [a, b] = p(u, v, z), mt = sw ? [-32, 16, 32, 16] : [32, 16, -32, 16]; return M(`<g transform="matrix(${(bak ? mt.map((n) => -n) : mt).join(' ')} ${a} ${b})">${inn}</g>`, 0, 0, W, D, z - .5); },
    fl: (pts, f, w = 2, x = '') => { const q = bak ? pts.map(([u, v, z]) => [W - u, D - v, z || 0]) : pts; const x0 = Math.min(...q.map((t) => t[0])), y0 = Math.min(...q.map((t) => t[1])), x1 = Math.max(...q.map((t) => t[0])), y1 = Math.max(...q.map((t) => t[1])), zs = q.map((t) => t[2] || 0); return M(Q(polyg(pts.map(([u, v, z]) => p(u, v, z || 0)), f, w, x), x0, y0, x1, y1, Math.min(...zs), Math.max(...zs)), Math.min(...q.map((t) => t[0])), Math.min(...q.map((t) => t[1])), Math.max(...q.map((t) => t[0])), Math.max(...q.map((t) => t[1])), Math.min(...q.map((t) => t[2] || 0))); },
    syl: (u, v, z, r, h, f, sw2 = 2) => { const [a, b] = p(u, v, z), uu = bak ? W - u : u, vv = bak ? D - v : v, e = r / 45; return M(Q(`<path d="M${a - r} ${b - h}v${h}a${r} ${r * .5} 0 0 0 ${2 * r} 0v${-h}z" fill="${mork(f, .86)}" ${st(sw2)}/><ellipse cx="${a}" cy="${b - h}" rx="${r}" ry="${r * .5}" fill="${f}" ${st(sw2)}/>`, uu - e, vv - e, uu + e, vv + e, z, z + h), uu - e, vv - e, uu + e, vv + e, z); },
  };
}
/* Et møbel sett bakfra: delene tegnes på nytt i riktig rekkefølge (bakerst først, lavest først) */
function bakSort(t) {
  if (t.indexOf('\x01') < 0) return t;
  const del = []; let i = 0, forst = '';
  while (i < t.length) {
    const a = t.indexOf('\x01', i), raa = t.slice(i, a < 0 ? t.length : a);
    if (del.length) del[del.length - 1].s += raa; else forst += raa;
    if (a < 0) break;
    const m3 = t.indexOf('\x03', a), e = t.indexOf('\x02', m3), [x0, y0, x1, y1, z] = t.slice(a + 1, m3).split(',').map(Number);
    del.push({ x0, y0, x1, y1, z, i: del.length, s: t.slice(m3 + 1, e) }); i = e + 1;
  }
  const E = .02, ovl = (p, q) => p.x0 < q.x1 - E && q.x0 < p.x1 - E && p.y0 < q.y1 - E && q.y0 < p.y1 - E;
  const bak = (p, q) => { if (ovl(p, q)) return p.z !== q.z ? p.z < q.z : p.i < q.i; const pf = p.x1 <= q.x0 + E || p.y1 <= q.y0 + E, qf = q.x1 <= p.x0 + E || q.y1 <= p.y0 + E; return pf !== qf ? pf : false; };
  const ut = [], rem = del.slice();
  while (rem.length) { let j = rem.findIndex((q, qi) => !rem.some((p, pi) => pi !== qi && bak(p, q))); if (j < 0) j = 0; ut.push(rem.splice(j, 1)[0].s); }
  return (forst + ut.join('')).replace(/[\x01\x02\x03]/g, '');
}
/* Habbo-prinsippet: når noen sitter eller ligger i et møbel, deles det i det som er bak kroppen og det som er foran.
   En del ligger foran hvis den står nærmere oss enn figuren (større x eller y) og rekker høyere enn setet,
   eller er merket med L.foran. Alt annet (setet, ryggen, beina på stolen) ligger bak. Tekst uten merke følger delen før. */
let DELMERK = false;
/* Setet figuren sitter i, eller hopper inn i eller ut av. Som i Habbo: figuren har sittestillingen hele hoppet,
   så møbelet deles fra første bilde og det finnes ingen halvveis stilling som kanten kan kutte */
const seteAv = (f) => { if (!f.ov) return f.sete; const s = f.ov.ned ? f.sete : f.ov.s0;
  /* Køyer og senger: figuren bytter fra stående foran til liggende i senga midt i hoppet */
  return s && s.ligg != null && (f.ov.t < .5) === f.ov.ned ? null : s; };
function delOpp(t, opp, andre = []) {
  const bakD = [], foranD = []; let i = 0, sist = bakD;
  while (i < t.length) {
    const a = t.indexOf('\x04', i); sist.push(t.slice(i, a < 0 ? t.length : a)); if (a < 0) break;
    const m5 = t.indexOf('\x05', a), e = t.indexOf('\x06', m5), hode = t.slice(a + 1, m5), inn = t.slice(m5 + 1, e);
    let foran = hode === 'F';
    if (!foran) { const [x0, y0, x1, y1, , z1] = hode.split(',').map(Number), E2 = .02;
      /* Deler som hører til et annet sete i samme møbel (puta ved siden av og armlenet ytterst), ligger bak den som sitter.
         Midten avgjør, så puta og armlenet i samme ende havner i samme lag og beholder rekkefølgen seg imellom */
      const mx = (x0 + x1) / 2, my = (y0 + y1) / 2;
      foran = !andre.some((s) => mx >= s.rute[0] - E2 && mx <= s.rute[0] + 1 + E2 && my >= s.rute[1] - E2 && my <= s.rute[1] + 1 + E2 && (x1 - x0 < 1.2 && y1 - y0 < 1.2)) && opp.every((f) => { const s = seteAv(f), [cx, cy] = s.midt || [s.fx + .5, s.fy + .5], R = .12, E = .02, zs = s.loft;
        return z1 > zs + 6 && (x0 >= cx + R - E || y0 >= cy + R - E) && !(x1 <= cx - R + E || y1 <= cy - R + E); }); }
    sist = foran ? foranD : bakD; sist.push(inn); i = e + 1;
  }
  return [bakD.join(''), foranD.join('')];
}
const kat = {};
const K = (id, navn, tema, pris, sj, w, d, tegn, x = {}) => kat[id] = { id, navn, tema, pris, sj, w, d, tegn, ...x };
const sofa = (L, n, f, pute, knapper) => { const cw = (n - .44) / n, i3 = Array.from({ length: n }, (_, i) => i);
  return L.b(.05, .08, 0, n - .1, .26, 38, f) + (knapper ? L.f(.05, .34, 38, Array.from({ length: n * 3 }, (_, i) => `<circle cx="${8 + i * 10.2}" cy="${8 + (i % 2) * 6}" r="1.3" fill="${F.gull}"/>`).join('')) : '')
    + L.b(.05, .34, 0, .17, .62, 26, f) + L.b(.22, .34, 0, n - .44, .62, 11, mork(f, .82))
    + (knapper ? '' : i3.map((i) => L.b(.22 + i * cw + .03, .34, 17, cw - .06, .1, 15, mork(f, 1.06))).join(''))
    + i3.map((i) => L.b(.22 + i * cw + .01, .34, 11, cw - .02, .62, 6, mork(f, 1.12))).join('')
    + (pute ? L.b(.3, .46, 17, .3, .2, 12, pute) : '') + L.b(n - .22, .34, 0, .17, .62, 26, f); };
const bordben = (L, w, d, h, f) => [[.08, .08], [w - .22, .08], [.08, d - .22], [w - .22, d - .22]].map(([a, b]) => L.b(a, b, 0, .14, .14, h, f)).join('');
const blad = (a, b, f) => [[-9, -24, 9], [9, -26, 10], [0, -38, 11], [-6, -32, 7]].map(([dx, dy, r]) => `<circle cx="${a + dx}" cy="${b + dy}" r="${r}" fill="${f}" ${st()}/>`).join('');
const ring = (n, cu, cv, ru, rv) => Array.from({ length: n }, (_, i) => [cu + Math.cos(i / n * 6.2832) * ru, cv + Math.sin(i / n * 6.2832) * rv]);
// --- Vors ---
K('sofa', 'Sofa', 'vors', 120, 0, 3, 1, (L) => sofa(L, 3, F.rust, F.gul), { sete: [[0, 0, .15], [1, 0], [2, 0, -.15]] });
K('stol', 'Lenestol', 'vors', 60, 0, 1, 1, (L) => sofa(L, 1, F.bla), { sete: [[0, 0]] });
K('bord', 'Bord', 'vors', 60, 0, 1, 1, (L) => bordben(L, 1, 1, 15, F.brun) + L.b(.03, .03, 15, .94, .94, 5, '#C98B52') + L.b(.18, .2, 20, .15, .15, 9, F.rust) + L.b(.6, .15, 20, .15, .15, 9, F.mint) + L.b(.22, .62, 20, .15, .15, 9, F.bla) + L.b(.64, .58, 20, .13, .13, 18, F.gronn));
K('olbong', 'Bongbord', 'vors', 90, 0, 2, 1, (L) => bordben(L, 2, 1, 20, F.graa) + L.b(.04, .12, 20, 1.92, .76, 4, HVIT) + [[.15, .42], [.3, .3], [.3, .54], [1.72, .42], [1.57, .3], [1.57, .54]].map(([a, b]) => L.b(a, b, 24, .12, .12, 8, F.rod)).join('') + L.syl(1, .5, 24, 3, 3, F.gul));
K('plante', 'Plante', 'vors', 25, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5); return L.b(.28, .28, 0, .44, .44, 15, F.rust) + blad(a, b, F.gronn); });
K('hoyttaler', 'Høyttaler', 'vors', 90, 0, 1, 1, (L) => L.b(.17, .2, 0, .66, .6, 50, F.sort) + L.f(.5, .8, 0, `<circle cy="-16" r="7.5" fill="${F.graa}" ${st(1.6)}/><circle cy="-16" r="2.4" fill="${B}"/><circle cy="-36" r="4.5" fill="${F.graa}" ${st(1.6)}/>`));
K('lampe', 'Gulvlampe', 'vors', 40, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5); return `<circle cx="${a}" cy="${b - 70}" r="30" fill="${F.gul}" opacity=".28"/><ellipse cx="${a}" cy="${b}" rx="9" ry="4.5" fill="${F.sort}" ${st()}/><path d="M${a} ${b}v-62" ${st(3)}/><path d="M${a - 9} ${b - 82}h18l5 22h-28z" fill="${F.gul}" ${st()}/>`; });
K('sekk', 'Saccosekk', 'vors', 70, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5); return `<path d="M${a - 22} ${b - 2}q-3-19 11-23q11-5 22 0q14 4 11 23q-2 9-22 9t-22-9z" fill="${F.bla}" ${st()}/><path d="M${a + 9} ${b - 23}q12 5 10 20q-2 7-11 8q6-13 1-28z" fill="${B}" opacity=".15"/><path d="M${a - 11} ${b - 16}q11 6 22 0" fill="none" ${st(1.5)}/>`; }, { sete: [[0, 0]], fri: 1, loft: 9 });
K('kjoleskap', 'Kjøleskap', 'vors', 150, 0, 1, 1, (L) => L.b(.08, .15, 0, .84, .65, 66, F.mint) + L.f(.08, .8, 0, `<path d="M1 -38h25" ${st(1.6)}/><path d="M5 -52v9M5 -32v12" ${st(2.4)}/>`));
K('stripe', 'Stripete teppe', 'vors', 35, 0, 2, 2, (L) => L.fl([[0, 0], [2, 0], [2, 2], [0, 2]], F.rosa) + [.4, .8, 1.2, 1.6].map((u) => L.fl([[u, .06], [u + .16, .06], [u + .16, 1.94], [u, 1.94]], HVIT, 0)).join(''), { flat: 1 });
K('rundt', 'Rundt teppe', 'vors', 45, 0, 2, 2, (L) => L.fl(ring(22, 1, 1, .95, .95), F.mint) + L.fl(ring(22, 1, 1, .62, .62), 'none', 1.4, 'stroke-dasharray="5 4"'), { flat: 1 });
// --- Hytte ---
K('peis', 'Peis', 'hytte', 220, 0, 2, 1, (L) => L.b(.1, .1, 0, 1.8, .6, 50, F.stein) + L.b(.04, .05, 50, 1.92, .72, 5, F.brun) + L.b(.6, .15, 55, .8, .5, 34, mork(F.stein, .9)) + L.f(.55, .7, 0, `<path d="M0 0v-24q14 -9 29 0v24z" fill="${F.sort}" ${st(1.6)}/><path d="M5 0q-2 -${(9 + Math.sin(L.t * 9) * 3).toFixed(1)} 5 -${(15 + Math.sin(L.t * 7) * 3).toFixed(1)}q1 6 5 3q0 -${(8 + Math.cos(L.t * 8) * 3).toFixed(1)} 5 -${(10 + Math.cos(L.t * 6) * 2).toFixed(1)}q5 8 4 22z" fill="${F.rust}"/><path d="M10 0q0 -${(6 + Math.sin(L.t * 11) * 2).toFixed(1)} 4 -${(8 + Math.sin(L.t * 8) * 2).toFixed(1)}q5 4 4 8z" fill="${F.gul}"/>`));
K('tommer', 'Tømmersofa', 'hytte', 140, 0, 2, 1, (L) => L.b(.05, .08, 0, 1.9, .26, 34, F.brun) + L.b(.05, .34, 0, .22, .62, 24, F.brun) + L.b(.27, .34, 0, 1.46, .62, 11, F.brun) + L.b(.27, .34, 11, 1.46, .62, 6, F.rod) + L.b(1.73, .34, 0, .22, .62, 24, F.brun), { sete: [[0, 0], [1, 0]] });
K('ved', 'Vedstabel', 'hytte', 30, 0, 1, 1, (L) => L.b(.12, .25, 0, .76, .55, 28, F.brun) + L.f(.12, .8, 0, [[5, -6], [12.5, -6], [20, -6], [8.5, -14], [16, -14], [12.5, -22]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="3.6" fill="#E2B988" ${st(1.3)}/><circle cx="${x}" cy="${y}" r="1" fill="${F.brun}"/>`).join('')));
K('kubbe', 'Kubbestol', 'hytte', 20, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 13); return L.syl(.5, .5, 0, 11, 13, '#E2B988') + `<ellipse cx="${a}" cy="${b}" rx="6" ry="3" fill="none" ${st(1)}/><ellipse cx="${a}" cy="${b}" rx="2.4" ry="1.2" fill="none" ${st(1)}/>`; }, { sete: [[0, 0]], fri: 1, loft: 4 });
K('bjorn', 'Utstoppet bjørn', 'hytte', 600, 1, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 8), f = '#6B4226'; return L.b(.14, .14, 0, .72, .72, 8, F.brun) + `<ellipse cx="${a - 7}" cy="${b - 3}" rx="6" ry="4" fill="${f}" ${st()}/><ellipse cx="${a + 7}" cy="${b - 3}" rx="6" ry="4" fill="${f}" ${st()}/><ellipse cx="${a}" cy="${b - 24}" rx="14" ry="21" fill="${f}" ${st()}/><ellipse cx="${a}" cy="${b - 20}" rx="7.5" ry="12" fill="#8A5A3A"/><path d="M${a - 13} ${b - 34}q-9 -4 -10 -14M${a + 13} ${b - 34}q9 -4 10 -14" fill="none" stroke="${B}" stroke-width="9" stroke-linecap="round"/><path d="M${a - 13} ${b - 34}q-9 -4 -10 -14M${a + 13} ${b - 34}q9 -4 10 -14" fill="none" stroke="${f}" stroke-width="5" stroke-linecap="round"/><circle cx="${a - 8}" cy="${b - 60}" r="4" fill="${f}" ${st()}/><circle cx="${a + 8}" cy="${b - 60}" r="4" fill="${f}" ${st()}/><circle cx="${a}" cy="${b - 52}" r="10.5" fill="${f}" ${st()}/><ellipse cx="${a}" cy="${b - 49}" rx="5" ry="4" fill="#C9A27A" ${st(1.3)}/><circle cx="${a}" cy="${b - 50.5}" r="1.5" fill="${B}"/><circle cx="${a - 4.5}" cy="${b - 55}" r="1.3" fill="${B}"/><circle cx="${a + 4.5}" cy="${b - 55}" r="1.3" fill="${B}"/><path d="M${a - 3} ${b - 46.5}h6l-1 2.5h-4z" fill="#fff" ${st(.8)}/>`; });
K('skinn', 'Reinskinn', 'hytte', 80, 0, 2, 1, (L) => { const pts = Array.from({ length: 14 }, (_, i) => { const v = i / 14 * Math.PI * 2, r = 1 + (i % 2 ? .12 : -.1) + (i % 7 === 0 ? .2 : 0); return [1 + Math.cos(v) * .92 * r, .5 + Math.sin(v) * .4 * r]; }); return L.fl(pts, '#EFE8DC') + L.fl(pts.map(([u, v]) => [1 + (u - 1) * .5, .5 + (v - .5) * .5]), '#CFC3B0', 0); }, { flat: 1 });
K('filler', 'Fillerye', 'hytte', 30, 0, 1, 3, (L) => L.fl([[.08, 0], [.92, 0], [.92, 3], [.08, 3]], F.beige) + [.3, .8, 1.3, 1.8, 2.3, 2.8].map((v, i) => L.fl([[.1, v - .1], [.9, v - .1], [.9, v + .06], [.1, v + .06]], [F.rod, F.marine, F.gronn][i % 3], 0)).join(''), { flat: 1 });
// --- Rikmann ---
K('trone', 'Gulltrone', 'rik', 1200, 1, 1, 1, (L) => L.b(.12, .08, 0, .76, .22, 62, F.gull) + L.f(.12, .3, 62, `<path d="M5 8h14.5v24h-14.5z" fill="${F.rod}" ${st(1.3)}/><circle cx="12.2" cy="3.5" r="2.2" fill="${F.rod}" ${st(1)}/>`) + L.b(.12, .3, 0, .16, .62, 28, F.gull) + L.b(.28, .3, 0, .44, .62, 13, F.gull) + L.b(.28, .3, 13, .44, .62, 5, F.rod) + L.b(.72, .3, 0, .16, .62, 28, F.gull), { sete: [[0, 0]], loft: 4 });
K('champ', 'Champagnetårn', 'rik', 300, 0, 1, 1, (L) => bordben(L, 1, 1, 18, F.gull) + L.b(.05, .05, 18, .9, .9, 3, HVIT) + [[.16, .16], [.56, .16], [.16, .56], [.56, .56]].map(([a, b]) => L.b(a, b, 21, .26, .26, 9, '#F7E7A8')).join('') + L.b(.26, .26, 30, .22, .22, 9, '#F7E7A8') + L.b(.46, .46, 30, .22, .22, 9, '#F7E7A8') + L.b(.36, .36, 39, .22, .22, 10, '#F7E7A8'));
K('safe', 'Pengeskap', 'rik', 400, 0, 1, 1, (L) => L.b(.12, .18, 0, .76, .62, 44, '#6F7680') + L.f(.12, .8, 0, `<rect x="3" y="-40" width="18.5" height="36" rx="1.5" fill="#8B939E" ${st(1.4)}/><circle cx="12" cy="-25" r="5" fill="${F.gull}" ${st(1.3)}/><path d="M12 -25l3 -3" ${st(1.3)}/><path d="M17 -14v6" ${st(2)}/>`));
K('gullbar', 'Gullbarrer', 'rik', 800, 1, 1, 1, (L) => [[.15, .2, 0], [.15, .55, 0], [.5, .2, 0], [.5, .55, 0], [.32, .25, 8], [.32, .52, 8], [.33, .38, 16]].map(([u, v, z]) => L.b(u, v, z, .32, .22, 8, F.gull)).join(''));
K('loper', 'Rød løper', 'rik', 120, 0, 1, 3, (L) => L.fl([[.1, 0], [.9, 0], [.9, 3], [.1, 3]], F.rod) + L.fl([[.1, 0], [.2, 0], [.2, 3], [.1, 3]], F.gull, 0) + L.fl([[.8, 0], [.9, 0], [.9, 3], [.8, 3]], F.gull, 0), { flat: 1 });
// --- Old money ---
K('chester', 'Chesterfield', 'old', 450, 0, 3, 1, (L) => sofa(L, 3, F.flaske, null, 1), { sete: [[0, 0, .15], [1, 0], [2, 0, -.15]] });
K('skinnstol', 'Ørelappstol', 'old', 260, 0, 1, 1, (L) => sofa(L, 1, '#7A3B2E', null, 1), { sete: [[0, 0]] });
K('eikebord', 'Eikebord med gull', 'old', 380, 0, 2, 1, (L) => bordben(L, 2, 1, 17, mork(F.eik, .8)) + L.b(.03, .08, 17, 1.94, .84, 2, F.gull) + L.b(.03, .08, 19, 1.94, .84, 3, F.eik) + L.b(.3, .35, 22, .4, .28, 4, F.rod) + L.syl(1.4, .5, 22, 3, 12, F.gull) + L.syl(1.4, .5, 34, 1.6, 6, HVIT));
K('globus', 'Globusbar', 'old', 350, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 22); return L.syl(.5, .5, 0, 9, 4, mork(F.eik, .8)) + L.syl(.5, .5, 4, 2.5, 12, mork(F.eik, .8)) + `<circle cx="${a}" cy="${b - 10}" r="15" fill="${F.bla}" ${st()}/><path d="M${a - 9} ${b - 18}q5 -5 9 0q3 5 -2 8q-6 1 -7 -8zM${a + 3} ${b - 6}q6 -2 7 4q-4 5 -8 2z" fill="${F.gronn}"/><ellipse cx="${a}" cy="${b - 10}" rx="17" ry="5" fill="none" stroke="${F.gull}" stroke-width="2.2" transform="rotate(-18 ${a} ${b - 10})"/>`; });
K('bokhylle', 'Bokhylle', 'old', 300, 0, 2, 1, (L) => L.b(.04, .1, 0, 1.92, .5, 74, mork(F.eik, .85)) + L.f(.04, .6, 0, [-68, -46, -24].map((y, r) => `<rect x="3" y="${y}" width="55.5" height="19" fill="${mork(F.eik, .5)}"/>` + Array.from({ length: 11 }, (_, i) => `<rect x="${4.5 + i * 4.9}" y="${y + 3 + ((i + r) % 3)}" width="4" height="${16 - ((i + r) % 3)}" fill="${[F.rod, F.flaske, F.marine, F.gull, F.beige][(i * 2 + r) % 5]}" stroke="${B}" stroke-width=".7"/>`).join('')).join('')));
K('perser', 'Persisk teppe', 'old', 500, 1, 3, 2, (L) => L.fl([[0, 0], [3, 0], [3, 2], [0, 2]], '#8E2430') + L.fl([[.18, .18], [2.82, .18], [2.82, 1.82], [.18, 1.82]], F.gull, 1.2) + L.fl([[.3, .3], [2.7, .3], [2.7, 1.7], [.3, 1.7]], F.marine, 1.2) + L.fl([[1.5, .42], [2.45, 1], [1.5, 1.58], [.55, 1]], F.gull, 1.2) + L.fl([[1.5, .72], [1.95, 1], [1.5, 1.28], [1.05, 1]], '#8E2430', 1), { flat: 1 });
K('gulvur', 'Gulvur', 'old', 420, 0, 1, 1, (L) => L.b(.22, .25, 0, .56, .42, 84, mork(F.eik, .7)) + L.f(.22, .67, 0, `<circle cx="9" cy="-70" r="6.5" fill="${HVIT}" ${st(1.4)}/><path d="M9 -70v-4M9 -70l3 1.5" ${st(1.2)}/><rect x="4.5" y="-56" width="9" height="42" rx="1.5" fill="${mork(F.eik, .4)}" ${st(1.2)}/><g transform="rotate(${(Math.sin(L.t * 3) * 14).toFixed(1)} 9 -54)"><path d="M9 -54v26" stroke="${F.gull}" stroke-width="1.4"/><circle cx="9" cy="-26" r="3.4" fill="${F.gull}" ${st(1)}/></g>`));
K('sjakk', 'Sjakkbord', 'old', 200, 0, 1, 1, (L) => bordben(L, 1, 1, 18, mork(F.eik, .7)) + L.b(.06, .06, 18, .88, .88, 4, F.eik) + L.g(.14, .14, 22, Array.from({ length: 16 }, (_, i) => `<rect x="${(i % 4) * .18}" y="${Math.floor(i / 4) * .18}" width=".18" height=".18" fill="${(i + Math.floor(i / 4)) % 2 ? B : HVIT}"/>`).join('')) + L.syl(.3, .3, 22, 2, 7, HVIT, 1.3) + L.syl(.66, .62, 22, 2, 9, F.sort, 1.3));
// --- Basseng ---
K('basseng', 'Basseng', 'basseng', 900, 1, 3, 2, (L) => { const b = Math.sin(L.t * 2); return L.fl([[0, 0], [3, 0], [3, 2], [0, 2]], HVIT) + L.fl([[.14, .14], [2.86, .14], [2.86, 1.86], [.14, 1.86]], mork(F.vann, .65), 1.6) + L.fl([[.32, .32], [2.86, .32], [2.86, 1.86], [.32, 1.86]], F.vann, 0) + L.g(0, 0, 0, [[.6, .7], [1.7, .9], [1.1, 1.4], [2.3, 1.5], [2.2, .6]].map(([x, y], i) => `<rect x="${(x + (i % 2 ? b : -b) * .1).toFixed(3)}" y="${y}" width=".34" height=".05" rx=".02" fill="#fff" opacity=".75"/>`).join('')); }, { flat: 1, vann: 1 });
K('solseng', 'Solseng', 'basseng', 110, 0, 1, 2, (L) => [[.12, .12], [.76, .12], [.12, 1.76], [.76, 1.76]].map(([a, b]) => L.b(a, b, 0, .12, .12, 8, HVIT)).join('') + L.b(.1, .08, 8, .8, 1.84, 4, HVIT) + L.b(.1, .08, 12, .8, .2, 16, HVIT) + L.b(.16, .3, 12, .68, 1.55, 2, F.gul), { sete: [[0, 1]], loft: 0 });
K('parasoll', 'Parasoll', 'basseng', 80, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5); return `<ellipse cx="${a}" cy="${b}" rx="7" ry="3.5" fill="${F.graa}" ${st()}/><path d="M${a} ${b}v-74" ${st(3)}/><path d="M${a - 36} ${b - 66}q36 -38 72 0q-9 -6 -18 0q-9 -6 -18 0q-9 -6 -18 0q-9 -6 -18 0z" fill="${F.rust}" ${st()}/><path d="M${a - 18} ${b - 66}q5 -22 18 -19q-2 9 0 19q-9 -6 -18 0zM${a + 18} ${b - 66}q9 -6 18 0q-12 -16 -30 -18q10 6 12 18z" fill="${HVIT}"/><path d="M${a - 36} ${b - 66}q36 -38 72 0" fill="none" ${st()}/>`; });
K('palme', 'Palme', 'basseng', 160, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5); return L.b(.3, .3, 0, .4, .4, 10, F.beige) + `<path d="M${a - 3} ${b - 10}q-5 -28 3 -52h7q-6 26 -1 52z" fill="${F.eik}" ${st()}/><path d="M${a - 2} ${b - 24}h8M${a - 3} ${b - 38}h8M${a - 1} ${b - 50}h8" ${st(1.2)}/>` + [[-30, 6, -16, -14], [30, 6, 16, -14], [-22, -22, -10, -24], [24, -20, 12, -22], [0, -30, 0, -20]].map(([x, y, cx, cy]) => `<path d="M${a + 4} ${b - 62}q${cx} ${cy} ${x} ${y}q${-cx * .5} -6 ${-x} ${-y}z" fill="${F.gronn}" ${st()}/>`).join(''); });
K('flamingo', 'Flamingoring', 'basseng', 350, 1, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 2), v = Math.sin(L.t * 2) * 1.5; return `<g transform="translate(0 ${v.toFixed(1)})"><ellipse cx="${a}" cy="${b - 5}" rx="19" ry="10" fill="${F.rosa}" ${st()}/><ellipse cx="${a}" cy="${b - 7}" rx="8" ry="4" fill="${mork(F.rosa, .7)}" ${st(1.4)}/><path d="M${a - 14} ${b - 9}q-4 -20 4 -27q7 -5 9 2" fill="none" stroke="${B}" stroke-width="9" stroke-linecap="round"/><path d="M${a - 14} ${b - 9}q-4 -20 4 -27q7 -5 9 2" fill="none" stroke="${F.rosa}" stroke-width="5" stroke-linecap="round"/><path d="M${a - 2} ${b - 35}l7 3 -6 3z" fill="${F.gul}" ${st(1.2)}/><circle cx="${a - 6}" cy="${b - 37}" r="1.2" fill="${B}"/></g>`; }, { flyt: 1 });
K('tiki', 'Tikibar', 'basseng', 400, 0, 2, 1, (L) => L.b(.06, .2, 0, 1.88, .6, 30, '#D8B26A') + L.f(.06, .8, 0, Array.from({ length: 9 }, (_, i) => `<path d="M${4 + i * 6.5} -28v26" ${st(1.1)}/>`).join('')) + L.b(.02, .14, 30, 1.96, .72, 4, F.eik) + L.syl(.5, .5, 34, 3.5, 8, F.rust, 1.4) + L.syl(1.3, .45, 34, 3.5, 8, F.mint, 1.4) + L.syl(.9, .6, 34, 2.5, 13, F.gul, 1.4));
K('badeball', 'Badeball', 'basseng', 30, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 0), v = Math.abs(Math.sin(L.t * 2.5)) * 3; return `<ellipse cx="${a}" cy="${b}" rx="9" ry="3.5" fill="${B}" opacity=".18"/><g transform="translate(0 ${(-v).toFixed(1)})"><circle cx="${a}" cy="${b - 11}" r="11" fill="${HVIT}" ${st()}/><path d="M${a} ${b - 22}q-9 11 0 22q9 -11 0 -22z" fill="${F.rust}"/><path d="M${a - 11} ${b - 11}q5 -8 11 -11q-7 11 0 22q-8 -3 -11 -11z" fill="${F.bla}"/><circle cx="${a}" cy="${b - 11}" r="11" fill="none" ${st()}/></g>`; }, { flyt: 1 });
// --- Spesial ---
K('arkade', 'Arkademaskin', 'fest', 500, 0, 1, 1, (L) => L.b(.15, .2, 0, .7, .6, 66, F.bla) + L.f(.15, .8, 0, `<rect x="3" y="-60" width="16.5" height="16" rx="1.5" fill="${['#FF5B1F', '#63E2A8', '#FFD23F', '#FF9CC2'][Math.floor(L.t * 2) % 4]}" ${st(1.4)}/><rect x="6" y="-56" width="4" height="4" fill="${B}"/><rect x="12" y="-51" width="4" height="4" fill="${B}"/><rect x="2" y="-40" width="18.5" height="7" fill="${F.sort}" ${st(1.2)}/><circle cx="7" cy="-36.5" r="1.8" fill="${F.rod}"/><circle cx="13" cy="-36.5" r="1.8" fill="${F.gul}"/><rect x="7" y="-22" width="8" height="10" rx="1" fill="${F.sort}"/>`));
K('dj', 'DJ-bord', 'fest', 450, 0, 2, 1, (L) => { const plate = (u, fl) => { const [a, b] = L.p(u, .5, 35), v = L.t * 3; return L.syl(u, .5, 33, 9.5, 2, F.graa, 1.4) + `<ellipse cx="${a}" cy="${b}" rx="7.6" ry="3.8" fill="${F.sort}" stroke="${B}" stroke-width="1"/><ellipse cx="${a}" cy="${b}" rx="5" ry="2.5" fill="none" stroke="#555" stroke-width=".6"/><ellipse cx="${a}" cy="${b}" rx="2.6" ry="1.3" fill="${fl}"/><path d="M${a} ${b}l${(Math.cos(v) * 7).toFixed(1)} ${(Math.sin(v) * 3.5).toFixed(1)}" stroke="#fff" stroke-width="1" opacity=".5"/><path d="M${a + 10} ${b - 6}l-5 5" stroke="${B}" stroke-width="2.6" stroke-linecap="round"/><path d="M${a + 10} ${b - 6}l-5 5" stroke="${HVIT}" stroke-width="1.2" stroke-linecap="round"/>`; };
  return L.b(.05, .2, 0, 1.9, .6, 30, F.sort) + L.f(.05, .8, 0, `<circle cx="6.5" cy="-15" r="4.4" fill="${F.graa}" ${st(1.2)}/><circle cx="6.5" cy="-15" r="1.5" fill="${B}"/><circle cx="54.3" cy="-15" r="4.4" fill="${F.graa}" ${st(1.2)}/><circle cx="54.3" cy="-15" r="1.5" fill="${B}"/><rect x="13" y="-26" width="34.8" height="21" rx="2" fill="#1B1A22" ${st(1.3)}/>` + Array.from({ length: 7 }, (_, i) => { const n = 1 + Math.round(Math.abs(Math.sin(L.t * 6 + i * 1.3)) * 4); return Array.from({ length: n }, (_, j) => `<rect x="${15.4 + i * 4.5}" y="${-9.5 - j * 3.4}" width="3.4" height="2.4" fill="${j > 3 ? F.rust : j > 1 ? F.gul : F.mint}"/>`).join(''); }).join(''))
    + L.b(.02, .17, 30, 1.96, .66, 3, '#34313C') + plate(.42, F.rust) + L.b(.8, .3, 33, .4, .42, 3, F.graa) + L.syl(.9, .42, 36, 1.4, 2, F.rust, 1) + L.syl(1.1, .42, 36, 1.4, 2, F.gul, 1) + L.b(.86, .58, 36, .28, .05, 1.5, HVIT) + plate(1.58, F.mint); });
const kopp = (x, y, sk) => `<g transform="translate(${x} ${y}) scale(${sk})" fill="${F.gull}" stroke="${B}" stroke-width=".8"><path d="M-3 -8.5q-2.6 0 -2 2.4t2.6 1.4M3 -8.5q2.6 0 2 2.4t-2.6 1.4" fill="none"/><path d="M-3 -10h6v3q0 3.6 -3 3.6t-3 -3.6z"/><rect x="-.8" y="-3.5" width="1.6" height="2"/><rect x="-2.6" y="-1.7" width="5.2" height="1.7"/></g>`;
K('pokalskap', 'Pokalskap', 'fest', 250, 0, 1, 1, (L) => { const tre = mork(F.eik, .72); return L.b(.08, .18, 0, .84, .62, 6, tre) + L.b(.12, .22, 6, .76, .54, 50, tre) + L.f(.12, .76, 6, `<rect x="2" y="-48" width="20.3" height="46" fill="#D8EEF5" ${st(1.2)}/><path d="M2 -33.5h20.3M2 -18h20.3" stroke="${tre}" stroke-width="2.2"/><path d="M2 -34.6h20.3M2 -19.1h20.3" ${st(.7)}/>` + kopp(12.2, -35, 1.15) + kopp(7.5, -19.5, .85) + kopp(16.8, -19.5, .85) + kopp(7, -2.5, .8) + `<circle cx="16.8" cy="-8" r="3.6" fill="${F.gull}" ${st(.9)}/><circle cx="16.8" cy="-8" r="1.5" fill="${F.rod}"/><path d="M5 -46l5 0 -6 12zM17 -31l3 0 -5 10z" fill="#fff" opacity=".55"/><path d="M12.2 -48v46" ${st(.8)} opacity=".5"/>`) + L.b(.08, .18, 56, .84, .62, 5, F.eik) + L.b(.3, .34, 61, .4, .3, 3, F.gull); });

// --- Nytt: retro rikdom, Japan, fest, gulv og skille ---
const gnist = (a, b, t) => { const bl = .5 + .5 * Math.sin(t * 5); return `<path d="M${a + 12} ${b - 14}l1.6 4 4 1.6 -4 1.6 -1.6 4 -1.6 -4 -4 -1.6 4 -1.6z" fill="#fff" opacity="${bl.toFixed(2)}"/><path d="M${a - 13} ${b - 4}l1 2.6 2.6 1 -2.6 1 -1 2.6 -1 -2.6 -2.6 -1 2.6 -1z" fill="#fff" opacity="${(1 - bl).toFixed(2)}"/>`; };
K('kiste', 'Skattekiste', 'rik', 1500, 1, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 20); return L.b(.12, .1, 0, .76, .2, 42, mork(F.eik, .7)) + L.f(.12, .3, 42, `<rect x="2.5" y="0" width="3" height="22" fill="${F.gull}" ${st(.9)}/><rect x="18.8" y="0" width="3" height="22" fill="${F.gull}" ${st(.9)}/>`) + L.b(.12, .3, 0, .76, .5, 20, F.eik) + L.f(.12, .8, 0, `<rect x="2.5" y="-20" width="3" height="20" fill="${F.gull}" ${st(.9)}/><rect x="18.8" y="-20" width="3" height="20" fill="${F.gull}" ${st(.9)}/><rect x="9.5" y="-14" width="5.5" height="7" rx="1" fill="${F.gull}" ${st(1)}/><circle cx="12.2" cy="-10" r="1" fill="${B}"/>`) + [[.3, .42, 0], [.52, .4, 0], [.68, .46, 0], [.4, .6, 0], [.62, .62, 0], [.5, .5, 4], [.36, .5, 3]].map(([u, v, z]) => L.syl(u, v, 20 + z, 5, 3, F.gull, 1.2)).join('') + gnist(a, b, L.t); });
K('kassa', 'Kassaapparat', 'rik', 350, 0, 1, 1, (L) => L.b(.08, .15, 0, .84, .7, 26, mork(F.eik, .8)) + L.b(.2, .28, 26, .6, .5, 11, '#C9A227') + L.f(.2, .78, 26, Array.from({ length: 8 }, (_, i) => `<circle cx="${4 + (i % 4) * 3.8}" cy="${-8 + Math.floor(i / 4) * 4}" r="1.3" fill="${HVIT}" stroke="${B}" stroke-width=".7"/>`).join('')) + L.b(.2, .28, 37, .6, .26, 12, '#C9A227') + L.f(.2, .54, 37, `<rect x="3" y="-10" width="13" height="7" fill="${F.sort}" ${st(1)}/><path d="M5 -6.5h9" stroke="${F.mint}" stroke-width="1.6"/>`) + L.b(.38, .34, 49, .24, .08, 9, HVIT) + L.b(.12, .8, 14, .5, .14, 5, mork(F.eik, .6)));
K('gris', 'Gullgris', 'rik', 900, 1, 1, 1, (L) => { const [a, b] = L.p(.5, .5), g = F.gull, m = mork(g, .8); return [-11, -3, 6, 13].map((x) => `<rect x="${a + x - 2.5}" y="${b - 8}" width="5.5" height="9" rx="2" fill="${m}" ${st(1.6)}/>`).join('') + `<path d="M${a - 19} ${b - 20}q-7 -3 -5 -8q3 -3 5 1" fill="none" ${st(2)}/><ellipse cx="${a}" cy="${b - 19}" rx="20" ry="14.5" fill="${g}" ${st()}/><path d="M${a + 6} ${b - 31}l3 -8 6 6z" fill="${m}" ${st(1.6)}/><ellipse cx="${a + 18}" cy="${b - 18}" rx="5" ry="6.5" fill="${m}" ${st(1.6)}/><circle cx="${a + 17}" cy="${b - 20}" r="1" fill="${B}"/><circle cx="${a + 19.5}" cy="${b - 16.5}" r="1" fill="${B}"/><circle cx="${a + 9}" cy="${b - 23}" r="1.5" fill="${B}"/><rect x="${a - 6}" y="${b - 33}" width="9" height="2.6" rx="1.3" fill="${B}"/>` + gnist(a - 4, b - 22, L.t); });
K('tau', 'Rød tausperre', 'rik', 60, 0, 1, 1, (L) => { const [a1, b1] = L.p(.1, .5, 24), [a2, b2] = L.p(.9, .5, 24), d = `M${a1} ${b1}Q${(a1 + a2) / 2} ${(b1 + b2) / 2 + 13} ${a2} ${b2}`; return L.syl(.1, .5, 0, 4.5, 2, F.gull, 1.4) + L.syl(.1, .5, 2, 2, 24, F.gull, 1.4) + `<path d="${d}" fill="none" stroke="${B}" stroke-width="6.5" stroke-linecap="round"/><path d="${d}" fill="none" stroke="${F.rod}" stroke-width="3.5" stroke-linecap="round"/>` + L.syl(.9, .5, 0, 4.5, 2, F.gull, 1.4) + L.syl(.9, .5, 2, 2, 24, F.gull, 1.4); });
// Japan
K('drage', 'Dragestatue', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 13), jade = '#2FA36B', kropp = 'M11 -3q-22 -2 -19 -13q3 -9 17 -11q13 -3 9 -13q-5 -9 -20 -6q-11 4 -6 -12q4 -9 15 -9', gl = .55 + .45 * Math.sin(L.t * 3);
  return L.b(.08, .08, 0, .84, .84, 8, F.sort) + L.b(.14, .14, 8, .72, .72, 5, F.rod) + `<g transform="translate(${a} ${b})"><path d="${kropp}" fill="none" stroke="${B}" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"/><path d="${kropp}" fill="none" stroke="${jade}" stroke-width="8.6" stroke-linecap="round" stroke-linejoin="round"/><path d="${kropp}" fill="none" stroke="${F.gull}" stroke-width="2.4" stroke-dasharray="1.6 3.4" stroke-linecap="round"/><path d="M11 -3l6 -3 1 5 -5 2z" fill="${F.gull}" ${st(1.3)}/><path d="M-6 -19l-6 4M-6 -19l-7 -1M-6 -19l-5 -5" ${st(1.5)}/><path d="M12 -32l6 3M12 -32l7 -1M12 -32l5 -5" ${st(1.5)}/><circle cx="-16" cy="-17" r="9" fill="${F.gul}" opacity="${(gl * .45).toFixed(2)}"/><circle cx="-16" cy="-17" r="5.5" fill="#fff" ${st(1.5)}/><g transform="translate(7 -67)"><path d="M-3 -5l-5 -10 1 9zM2 -6l-1 -11 5 9z" fill="${F.gull}" ${st(1.3)}/><path d="M-8 -4q-7 2 -8 9q5 -4 9 -2zM-7 3q-5 5 -3 10q3 -6 7 -6z" fill="${F.gull}" ${st(1.2)}/><path d="M-7 -6q7 -5 15 -2q9 2 11 7q1 5 -5 6h-12q-9 0 -9 -11z" fill="${jade}" ${st()}/><path d="M4 6h13q-2 5 -8 5q-5 0 -5 -5z" fill="${mork(jade, .8)}" ${st(1.4)}/><circle cx="4" cy="-2" r="2.2" fill="${F.gul}" ${st(1)}/><circle cx="4.5" cy="-2" r=".9" fill="${B}"/><circle cx="16.5" cy="1.5" r=".9" fill="${B}"/><path d="M17 3q9 0 11 9M16 -1q8 -7 14 -3" fill="none" stroke="${B}" stroke-width="2.6" stroke-linecap="round"/><path d="M17 3q9 0 11 9M16 -1q8 -7 14 -3" fill="none" stroke="${F.gull}" stroke-width="1.2" stroke-linecap="round"/><path d="M7 11q0 6 -4 8q1 -4 -2 -8z" fill="${F.gull}" ${st(1.1)}/></g></g>`; });
K('lykt', 'Steinlykt', 'japan', 180, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5), lys = (.6 + .3 * Math.sin(L.t * 4)).toFixed(2); return L.syl(.5, .5, 0, 10, 4, F.stein) + L.syl(.5, .5, 4, 4, 22, F.stein) + L.b(.3, .3, 26, .4, .4, 14, mork(F.stein, 1.1)) + L.f(.3, .7, 26, `<rect x="3.4" y="-11" width="6" height="8" fill="${F.gul}" opacity="${lys}" ${st(1)}/>`) + `<path d="M${a - 21} ${b - 39}q21 5 42 0l-13 -13h-16z" fill="${mork(F.stein, .85)}" ${st()}/><circle cx="${a}" cy="${b - 55}" r="3.5" fill="${F.stein}" ${st(1.4)}/>`; });
K('bonsai', 'Bonsai', 'japan', 220, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 10), d = `M${a} ${b}q-9 -9 2 -16q9 -6 -3 -15`; return L.b(.2, .25, 0, .6, .5, 10, F.marine) + `<path d="${d}" fill="none" stroke="${B}" stroke-width="7.5" stroke-linecap="round"/><path d="${d}" fill="none" stroke="${F.brun}" stroke-width="3.6" stroke-linecap="round"/>` + [[-13, -31, 12, 6], [11, -22, 10, 5.5], [1, -41, 9, 5]].map(([dx, dy, rx, ry]) => `<ellipse cx="${a + dx}" cy="${b + dy}" rx="${rx}" ry="${ry}" fill="${F.gronn}" ${st()}/>`).join(''); });
K('tebord', 'Tebord', 'japan', 160, 0, 1, 1, (L) => L.syl(.5, .5, 0, 5, 7, mork(F.eik, .6)) + L.syl(.5, .5, 7, 15, 3, mork(F.eik, .75)) + L.syl(.42, .45, 10, 4, 5, HVIT, 1.3) + L.syl(.66, .6, 10, 2, 3, F.gronn, 1.2) + L.syl(.6, .32, 10, 2, 3, F.gronn, 1.2));
K('pute', 'Sittepute', 'japan', 25, 0, 1, 1, (L) => L.b(.18, .18, 0, .64, .64, 5, F.rod) + L.g(.42, .42, 5, `<rect width=".16" height=".16" fill="${F.gull}"/>`), { sete: [[0, 0]], fri: 1, loft: 1 });
K('koi', 'Koidam', 'japan', 650, 1, 2, 2, (L) => { const v = L.t * .8, [la, lb] = L.p(1.35, .62); return L.fl(ring(18, 1, 1, .95, .95), F.stein) + L.fl(ring(18, 1, 1, .78, .78), F.vann, 1.4) + [0, 3.1416].map((o, i) => { const [a, b] = L.p(1 + Math.cos(v + o) * .45, 1 + Math.sin(v + o) * .45); return `<ellipse cx="${a.toFixed(1)}" cy="${b.toFixed(1)}" rx="6" ry="3" fill="${i ? HVIT : F.rust}" ${st(1.1)}/>`; }).join('') + `<ellipse cx="${la}" cy="${lb}" rx="6" ry="3" fill="${F.gronn}" ${st(1.1)}/>`; });
K('katt', 'Lykkekatt', 'japan', 500, 1, 1, 1, (L) => { const [a, b] = L.p(.5, .5), v = (Math.sin(L.t * 4) * 20 - 8).toFixed(1); return `<ellipse cx="${a}" cy="${b - 3}" rx="14" ry="5" fill="${F.rod}" ${st(1.5)}/><ellipse cx="${a}" cy="${b - 14}" rx="13" ry="13" fill="${HVIT}" ${st()}/><path d="M${a - 10} ${b - 38}l1 -10 8 5zM${a + 10} ${b - 38}l-1 -10 -8 5z" fill="${HVIT}" ${st()}/><circle cx="${a}" cy="${b - 33}" r="11.5" fill="${HVIT}" ${st()}/><path d="M${a - 6} ${b - 35}q2 -2.5 4 0M${a + 2} ${b - 35}q2 -2.5 4 0" fill="none" ${st(1.4)}/><path d="M${a - 2} ${b - 30}q2 2 4 0" fill="none" ${st(1.3)}/><circle cx="${a - 7}" cy="${b - 31}" r="1.8" fill="${F.rosa}"/><circle cx="${a + 7}" cy="${b - 31}" r="1.8" fill="${F.rosa}"/><path d="M${a - 9} ${b - 23}q9 4 18 0" fill="none" stroke="${F.rod}" stroke-width="3.2" stroke-linecap="round"/><circle cx="${a}" cy="${b - 20}" r="2.6" fill="${F.gull}" ${st(1)}/><ellipse cx="${a - 7}" cy="${b - 10}" rx="5" ry="6.5" fill="${F.gull}" ${st(1.2)}/><g transform="rotate(${v} ${a + 11} ${b - 24})"><rect x="${a + 8}" y="${b - 42}" width="7" height="19" rx="3.5" fill="${HVIT}" ${st()}/></g>`; });
// Fest
const kioskT = (kf) => (L) => { const paa = L.m && L.m.lys > L.t, glass = paa ? F.gul : '#CFE8F2', [a, b] = L.p(.5, .5, 40); return (paa ? `<circle cx="${a}" cy="${b}" r="40" fill="${F.gul}" opacity=".25"/>` : '') + L.b(.14, .14, 0, .72, .72, 70, kf) + L.b(.1, .1, 70, .8, .8, 5, mork(kf, .85)) + L.f(.14, .86, 0, `<rect x="3" y="-66" width="17" height="8" fill="${HVIT}" ${st(1.1)}/><rect x="5.5" y="-63.6" width="12" height="3.2" fill="${B}"/>` + [0, 1, 2].map((ra) => [0, 1].map((ci) => `<rect x="${3.4 + ci * 8.6}" y="${-55 + ra * 15}" width="7.6" height="13" fill="${glass}" ${st(1.1)}/>`).join('')).join('') + `<rect x="3" y="-9.5" width="17" height="7.5" fill="${mork(kf, .8)}" ${st(1.1)}/><circle cx="18" cy="-30" r="1.3" fill="${F.gull}"/>`); };
K('kiosk', 'Telefonkiosk', 'fest', 700, 1, 1, 1, kioskT(F.rod), { tele: 1 });
const ekstr = (L, u, v0, v1, z, d, f) => { const vs = []; for (let v = v0; v <= v1 + .001; v += .03) vs.push(v); return vs.map((v) => L.f(u, v, z, `<path d="${d}" fill="${B}" stroke="${B}" stroke-width="4" stroke-linejoin="round"/>`)).join('') + vs.map((v) => L.f(u, v, z, `<path d="${d}" fill="${mork(f, .76)}"/>`)).join('') + L.f(u, v1, z, `<path d="${d}" fill="${f}" ${st(1.8)}/>`); };
K('jukeboks', 'Jukeboks', 'fest', 400, 0, 1, 1, (L) => { const ror = [F.gul, F.rust, F.rosa, F.mint], n = Math.floor(L.t * 10 / Math.PI), tre = '#A8622E';
  return L.b(.1, .16, 0, .8, .68, 4, mork(tre, .7)) + ekstr(L, .15, .2, .8, 4, 'M0 0v-34q0 -17 11.2 -17t11.2 17v34z', tre) + L.f(.15, .8, 4, `<path d="M2.6 -1v-33q0 -14.4 8.6 -14.4t8.6 14.4v33" fill="none" stroke="${B}" stroke-width="3.6"/><path d="M2.6 -1v-33q0 -14.4 8.6 -14.4t8.6 14.4v33" fill="none" stroke="${ror[n % 4]}" stroke-width="2.2"/><path d="M6 -34q0 -10.5 5.2 -10.5t5.2 10.5z" fill="${ror[(n + 2) % 4]}" ${st(1)}/><rect x="6" y="-32.5" width="10.4" height="8.5" rx="1" fill="${F.sort}" ${st(1)}/><ellipse cx="11.2" cy="-28.2" rx="4" ry="3" fill="#333" stroke="${F.graa}" stroke-width=".7"/><circle cx="11.2" cy="-28.2" r="1.1" fill="${F.rod}"/><rect x="6" y="-22" width="10.4" height="19" rx="1.5" fill="${F.gull}" ${st(1)}/><path d="M8.6 -21v17M11.2 -21v17M13.8 -21v17" ${st(.9)}/><circle cx="11.2" cy="-12.5" r="2.6" fill="${F.rod}" ${st(.9)}/>`); });
K('pokal', 'Pokal på sokkel', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 26); return L.b(.18, .18, 0, .64, .64, 4, F.gull) + L.b(.24, .24, 4, .52, .52, 18, mork(F.gull, 1.08)) + L.b(.18, .18, 22, .64, .64, 4, F.gull) + `<path d="M${a - 9} ${b - 26}h18v6q0 10 -9 10t-9 -10z" fill="${F.gul}" ${st()}/><path d="M${a - 9} ${b - 23}q-7 0 -6 6t7 4M${a + 9} ${b - 23}q7 0 6 6t-7 4" fill="none" ${st(1.6)}/><rect x="${a - 2}" y="${b - 10}" width="4" height="6" fill="${F.gul}" ${st(1.4)}/><rect x="${a - 6}" y="${b - 5}" width="12" height="4" rx="1" fill="${F.gul}" ${st(1.4)}/>` + gnist(a, b - 14, L.t); });
// Basseng-tillegg
K('koye', 'Hengekøye', 'basseng', 180, 0, 2, 1, (L) => { const [a1, b1] = L.p(.07, .5, 32), [a2, b2] = L.p(1.93, .5, 32), [am, bm] = L.p(1, .5, 0); return L.b(.02, .42, 0, .1, .16, 34, F.eik) + `<path d="M${a1} ${b1}Q${am} ${bm + 2} ${a2} ${b2}Q${am} ${bm - 22} ${a1} ${b1}z" fill="${F.gul}" ${st()}/>` + L.foran(`<path d="M${a1} ${b1}Q${am} ${bm + 2} ${a2} ${b2}Q${am} ${bm - 8} ${a1} ${b1}z" fill="${F.gul}" ${st()}/><path d="M${a1} ${b1}Q${am} ${bm - 8} ${a2} ${b2}" fill="none" stroke="${HVIT}" stroke-width="2" stroke-dasharray="5 5"/>`) + L.b(1.88, .42, 0, .1, .16, 34, F.eik); }, { sete: [[1, 0]], loft: 5 });
K('fakkel', 'Fakkel', 'basseng', 50, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 46), h = 9 + Math.sin(L.t * 9) * 2.5; return L.syl(.5, .5, 0, 2, 40, F.eik, 1.4) + L.syl(.5, .5, 40, 5, 6, '#D8B26A', 1.4) + `<path d="M${a - 4.5} ${b}q-2 -${h.toFixed(1)} 4.5 -${(h + 6).toFixed(1)}q6 ${(h * .6).toFixed(1)} 4.5 ${(h + 6).toFixed(1)}z" fill="${F.rust}" ${st(1.3)}/><path d="M${a - 2} ${b}q0 -5 2 -7q3 3 2 7z" fill="${F.gul}"/>`; });
// Skille
K('hekk', 'Hekk', 'skille', 40, 0, 1, 1, (L) => L.b(0, .22, 0, 1, .56, 24, F.gronn) + L.f(0, .78, 0, [[6, -16], [15, -8], [24, -18], [10, -4], [27, -6]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="2" fill="${mork(F.gronn, 1.25)}"/>`).join('')));
K('gjerde', 'Stakitt', 'skille', 30, 0, 1, 1, (L) => L.b(0, .4, 0, .12, .2, 27, HVIT) + L.b(.12, .46, 7, .76, .08, 4, HVIT) + L.b(.12, .46, 17, .76, .08, 4, HVIT) + L.b(.88, .4, 0, .12, .2, 27, HVIT));
K('shoji', 'Shoji-skjerm', 'skille', 140, 0, 1, 1, (L) => L.b(0, .44, 0, 1, .1, 58, mork(F.eik, .6)) + L.f(0, .54, 0, `<rect x="2" y="-55" width="28" height="52" fill="#F7EFD9" ${st(1.1)}/><path d="M11.3 -55v52M20.6 -55v52M2 -42h28M2 -29h28M2 -16h28" ${st(.8)}/>`));
// --- Runde 3: flere møbler og en egen hylle for sjeldne ting ---
const rett = (L, w, inn) => L.rot ? `<g transform="translate(${w} 0) scale(-1 1)">${inn}</g>` : inn;
K('tv', 'Retro-TV', 'vors', 180, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 44), y = (-25 + (L.t * 42.5 / Math.PI % 17)).toFixed(1), tre = '#A8622E';
  return [[.14, .3], [.76, .3], [.14, .6], [.76, .6]].map(([u, v]) => L.b(u, v, 0, .1, .1, 14, mork(tre, .6))).join('') + L.b(.1, .25, 14, .8, .5, 30, tre) + L.f(.1, .75, 14, `<rect x="2.5" y="-27" width="15.5" height="21" rx="3" fill="#BFE6F5" ${st(1.3)}/>` + [F.gul, F.mint, F.rosa, F.rust, F.bla].map((f, i) => `<rect x="${4 + i * 2.5}" y="-25" width="2.5" height="17" fill="${f}"/>`).join('') + `<rect x="3.2" y="${y}" width="14" height="2" fill="#fff" opacity=".55"/><circle cx="21.8" cy="-22" r="1.7" fill="${F.gull}" ${st(.8)}/><circle cx="21.8" cy="-16" r="1.7" fill="${F.gull}" ${st(.8)}/><path d="M20 -10h3.6M20 -7.5h3.6M20 -5h3.6" ${st(.8)}/>`)
    + `<path d="M${a} ${b}l-9 -16M${a} ${b}l8 -17" ${st(1.6)}/><circle cx="${a - 9}" cy="${b - 16}" r="1.7" fill="${B}"/><circle cx="${a + 8}" cy="${b - 17}" r="1.7" fill="${B}"/>`; });
K('lava', 'Lavalampe', 'vors', 90, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 10); return `<circle cx="${a}" cy="${b - 18}" r="26" fill="${F.rust}" opacity=".14"/>` + L.syl(.5, .5, 0, 7, 10, F.graa, 1.6) + `<path d="M${a - 6} ${b}q-1 -20 2.5 -36h7q3.5 16 2.5 36z" fill="${F.rust}" ${st(1.6)}/>` + [0, 1, 2].map((i) => `<ellipse cx="${a + [-1.5, 1.5, 0][i]}" cy="${(b - 4 - (L.t * 13 / Math.PI + i * 9) % 26).toFixed(1)}" rx="2.4" ry="${(2.6 + Math.sin(L.t * 2 + i) * .8).toFixed(1)}" fill="${F.gul}"/>`).join('') + `<path d="M${a - 3.5} ${b - 36}l1 -6h5l1 6z" fill="${F.graa}" ${st(1.4)}/>`; });
K('plate', 'Grammofon', 'vors', 160, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 26), v = L.t * 3, tre = mork(F.eik, .85);
  return L.b(.1, .2, 0, .8, .6, 20, tre) + L.f(.1, .8, 0, `<rect x="2.5" y="-17" width="9.5" height="14" fill="${mork(tre, 1.15)}" ${st(1)}/><rect x="13.6" y="-17" width="9.5" height="14" fill="${mork(tre, 1.15)}" ${st(1)}/><circle cx="10.4" cy="-10" r=".9" fill="${F.gull}"/><circle cx="15.2" cy="-10" r=".9" fill="${F.gull}"/>`) + L.b(.16, .26, 20, .68, .48, 5, F.sort)
    + `<ellipse cx="${a}" cy="${b}" rx="8" ry="4" fill="#2A2730" stroke="${B}" stroke-width="1"/><ellipse cx="${a}" cy="${b}" rx="2.6" ry="1.3" fill="${F.rod}"/><path d="M${a} ${b}l${(Math.cos(v) * 7.4).toFixed(1)} ${(Math.sin(v) * 3.7).toFixed(1)}" stroke="#fff" stroke-width="1" opacity=".5"/><path d="M${a + 6} ${b - 2}q5 -9 0 -17" fill="none" stroke="${B}" stroke-width="4.6" stroke-linecap="round"/><path d="M${a + 6} ${b - 2}q5 -9 0 -17" fill="none" stroke="${F.gull}" stroke-width="2.2" stroke-linecap="round"/><path d="M${a + 6} ${b - 18}l-14 -9q3 -14 17 -13q10 6 7 18z" fill="${F.gull}" ${st(1.6)}/><path d="M${a - 5} ${b - 27}q3 -9 13 -9q6 4 5 12z" fill="${mork(F.gull, .68)}"/>`; });
K('krakk', 'Barkrakk', 'fest', 45, 0, 1, 1, (L) => L.syl(.5, .5, 0, 7, 2, F.graa, 1.4) + L.syl(.5, .5, 2, 1.8, 20, F.graa, 1.4) + L.syl(.5, .5, 11, 5, 1.2, F.graa, 1.2) + L.syl(.5, .5, 22, 9, 4, F.rod), { sete: [[0, 0]], fri: 1, loft: 18 });
K('bar', 'Bardisk', 'fest', 320, 0, 2, 1, (L) => { const tre = mork(F.eik, .8);
  return L.b(.02, .3, 0, 1.96, .5, 30, tre) + L.f(.02, .8, 0, [0, 1, 2].map((i) => `<rect x="${3 + i * 19.6}" y="-26" width="17" height="18" fill="${mork(tre, 1.15)}" ${st(1)}/>`).join('') + `<path d="M1 -4h60.7" stroke="${B}" stroke-width="3.6"/><path d="M1 -4h60.7" stroke="${F.gull}" stroke-width="1.8"/>`) + L.b(0, .26, 30, 2, .58, 3, F.eik)
    + L.syl(.25, .45, 33, 2.2, 11, F.gronn, 1.2) + L.syl(.25, .45, 44, .9, 4, F.gronn, 1) + L.syl(.45, .52, 33, 2.2, 9, F.rust, 1.2) + L.syl(.45, .52, 42, .9, 3, F.rust, 1) + L.syl(.8, .62, 33, 1.9, 5, '#DDF3F0', 1) + L.syl(1.05, .6, 33, 1.9, 5, F.gul, 1) + L.b(1.4, .42, 33, .22, .2, 9, F.graa) + L.syl(1.51, .56, 42, 1.2, 7, F.gull, 1) + L.syl(1.8, .55, 33, 4.5, 3, F.rosa, 1.2); });
K('biljard', 'Biljardbord', 'old', 600, 0, 2, 1, (L) => { const tre = mork(F.eik, .7), ball = (u, v, f) => { const [a, b] = L.p(u, v, 25.5); return `<circle cx="${a}" cy="${b}" r="2.3" fill="${f}" ${st(.9)}/>`; }, hull = ([u, v]) => { const [a, b] = L.p(u, v, 23); return `<ellipse cx="${a}" cy="${b}" rx="2.8" ry="1.5" fill="${B}"/>`; }, k1 = L.p(.3, .78, 27), k2 = L.p(1.3, .36, 27), ko = `M${k1.join(' ')}L${k2.join(' ')}`;
  return [[.06, .08], [1.8, .08], [.06, .78], [1.8, .78]].map(([u, v]) => L.b(u, v, 0, .14, .14, 16, tre)).join('') + L.b(.02, .04, 16, 1.96, .92, 7, tre) + L.fl([[.12, .14, 23], [1.88, .14, 23], [1.88, .86, 23], [.12, .86, 23]], F.flaske, 1.4) + [[.14, .17], [1, .15], [1.86, .17], [.14, .83], [1, .85], [1.86, .83]].map(hull).join('') + ball(1.5, .5, F.rod) + ball(1.6, .42, F.gul) + ball(1.6, .58, F.bla) + ball(1.7, .5, F.sort) + ball(.6, .5, HVIT) + `<path d="${ko}" stroke="${B}" stroke-width="3.2" stroke-linecap="round"/><path d="${ko}" stroke="#E2B988" stroke-width="1.5" stroke-linecap="round"/>`; });
K('popcorn', 'Popcornmaskin', 'fest', 280, 0, 1, 1, (L) => L.b(.15, .2, 0, .7, .6, 24, F.rod) + L.f(.15, .8, 0, rett(L, 22.4, `<rect x="3" y="-20" width="16.4" height="13" rx="2" fill="${F.gul}" ${st(1)}/><text x="11.2" y="-10.6" text-anchor="middle" font-size="7.5" font-weight="900" fill="${F.rod}">POP</text>`)) + L.b(.18, .23, 24, .64, .54, 26, '#E8F6F8') + L.f(.18, .77, 24, `<rect x="7.5" y="-24" width="5.5" height="5" fill="${F.graa}" ${st(.9)}/><path d="M1.5 -1.2q1 -8 5 -5.5q2 -5 5 -2q3 -4 5 1q3.5 -.5 2.5 6.5z" fill="#FFF3B0" ${st(1)}/>` + [0, 1, 2].map((i) => `<circle cx="${6 + i * 4}" cy="${(-8 - (L.t * 44 / Math.PI + i * 5) % 11).toFixed(1)}" r="1.3" fill="#FFF3B0" stroke="${B}" stroke-width=".5"/>`).join('')) + L.b(.12, .17, 50, .76, .66, 5, F.rod) + L.f(.12, .83, 50, [0, 1, 2, 3].map((i) => `<rect x="${1.5 + i * 6.2}" y="-5" width="3.1" height="5" fill="${HVIT}"/>`).join('')));
K('slot', 'Enarmet banditt', 'rik', 800, 1, 1, 1, (L) => { const sym = [F.rod, F.gul, F.mint, F.bla], n = Math.floor(L.t * 12 / Math.PI), [a, b] = L.p(.9, .5, 24);
  return L.b(.15, .22, 0, .7, .56, 50, F.rod) + L.f(.15, .78, 0, `<rect x="2.5" y="-45" width="17.4" height="14" rx="1.5" fill="${HVIT}" ${st(1.2)}/>` + [0, 1, 2].map((i) => `<circle cx="${5.6 + i * 5.6}" cy="-38" r="2.1" fill="${sym[(n * (i + 1) + i) % 4]}" stroke="${B}" stroke-width=".7"/>`).join('') + `<path d="M8.4 -45v14M14 -45v14" ${st(.8)}/><rect x="2.5" y="-28" width="17.4" height="6" fill="${F.gull}" ${st(1)}/><rect x="5" y="-15" width="12.4" height="7" rx="1" fill="${F.sort}" ${st(1)}/><circle cx="9" cy="-10.5" r="1.7" fill="${F.gull}"/><circle cx="13.2" cy="-10.5" r="1.7" fill="${F.gull}"/>`) + L.b(.2, .27, 50, .6, .46, 8, F.gull) + `<path d="M${a} ${b}l5 -3v-17" fill="none" ${st(2.4)}/><circle cx="${a + 5}" cy="${b - 22}" r="3.6" fill="${F.rod}" ${st(1.3)}/>`; });
// Sjeldne: kan ikke kjøpes, bare vinnes eller byttes. Hver har et nummer i et lite opplag.
K('kule', 'Speilkule', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 54), rr = 15, id = 'kk' + (klN = (klN + 1) % 1000000), ph = L.t, fz = [F.rosa, F.gul, F.mint, F.bla, '#fff'];
  return [0, 1, 2, 3, 4, 5].map((i) => { const v = L.t + i * 1.05; return `<circle cx="${(a + Math.cos(v) * 34).toFixed(1)}" cy="${(b + 30 + Math.sin(v) * 15).toFixed(1)}" r="2.6" fill="${fz[i % 5]}" opacity=".75"/>`; }).join('') + L.syl(.5, .5, 0, 9, 4, F.sort) + L.syl(.5, .5, 4, 2, 35, F.graa, 1.4)
    + `<clipPath id="${id}"><circle cx="${a}" cy="${b}" r="${rr}"/></clipPath><g clip-path="url(#${id})"><circle cx="${a}" cy="${b}" r="${rr}" fill="#CBD4DE"/><path d="M${a - 16} ${b - 16}h14l-14 20z" fill="#fff" opacity=".5"/>` + [-2, -1, 0, 1, 2].map((j) => `<path d="M${a - rr} ${b + j * 5.5}q${rr} 4 ${2 * rr} 0" fill="none" stroke="#7F8B99" stroke-width=".8"/>`).join('') + [0, 1, 2, 3, 4, 5].map((i) => `<ellipse cx="${a}" cy="${b}" rx="${Math.abs(rr * Math.cos(ph + i * .5236)).toFixed(1)}" ry="${rr}" fill="none" stroke="#7F8B99" stroke-width=".8"/>`).join('') + [[-7, -6], [5, -9], [8, 3], [-4, 6], [1, -1]].map(([dx, dy], i) => `<rect x="${a + dx}" y="${b + dy}" width="4" height="4" fill="${fz[i]}" opacity="${(.5 + .5 * Math.sin(L.t * 4 + i * 1.7)).toFixed(2)}"/>`).join('') + `</g><circle cx="${a}" cy="${b}" r="${rr}" fill="none" ${st()}/>`; }, { opplag: 25, nr: 4 });
K('neon', 'Neonskilt', 'rar', 0, 2, 1, 1, (L) => { const pa = Math.sin(L.t * 2.2) > -.85 ? 1 : .5, tx = (w, o) => `<text x="14.4" y="-19" text-anchor="middle" font-size="8" font-weight="900" fill="none" stroke="${F.rosa}" stroke-width="${w}" opacity="${o}">VORS</text>`;
  return L.b(.05, .44, 0, .08, .12, 50, F.sort) + L.b(.05, .47, 14, .9, .06, 36, '#1B1A22') + L.f(.05, .53, 14, rett(L, 28.8, `<g opacity="${pa}">${tx(3.4, .35)}${tx(1.1, 1)}<path d="M8.5 -13.5h11l-5.5 6zM14 -7.5v5M11 -2.5h6" fill="none" stroke="${F.mint}" stroke-width="1.3" stroke-linejoin="round" stroke-linecap="round"/><circle cx="20.5" cy="-14.5" r="1.5" fill="none" stroke="${F.gul}" stroke-width="1"/></g>`)) + L.b(.87, .44, 0, .08, .12, 50, F.sort); }, { opplag: 100, nr: 37 });
K('gullsofa', 'Gullsofa', 'rar', 0, 2, 3, 1, (L) => sofa(L, 3, F.gull, F.rod), { sete: [[0, 0, .15], [1, 0], [2, 0, -.15]], opplag: 10, nr: 3 });
K('svane', 'Isskulptur', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 9), is = '#DDF3FA';
  return L.b(.14, .14, 0, .72, .72, 9, '#A9DDF0') + `<path d="M${a - 15} ${b - 3}q-2 -14 12 -14q16 0 17 10q0 7 -10 7h-12q-6 0 -7 -3z" fill="${is}" ${st()}/><path d="M${a - 11} ${b - 13}q-10 -7 -6 -18q4 -9 11 -5q4 3 2 7l7 2 -8 2q-2 -4 -5 -1q-2 5 6 11z" fill="${is}" ${st()}/><path d="M${a - 3} ${b - 14}q9 -9 17 2q-8 6 -15 2z" fill="#fff" ${st(1.4)}/><circle cx="${a - 9.5}" cy="${b - 31}" r="1" fill="${B}"/><path d="M${a - 8} ${b - 7}l5 -4M${a + 3} ${b - 5}l6 -3" stroke="#fff" stroke-width="1.4" stroke-linecap="round"/>` + gnist(a, b - 22, L.t); }, { opplag: 50, nr: 12 });
K('krone', 'Kongekrone', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 33);
  return L.b(.2, .2, 0, .6, .6, 4, '#E4DED4') + L.b(.25, .25, 4, .5, .5, 20, '#F6F3EE') + L.b(.2, .2, 24, .6, .6, 4, '#E4DED4') + L.b(.24, .24, 28, .52, .52, 5, F.rod) + `<path d="M${a - 10} ${b - 3}l-2 -13 6 5 6 -9 6 9 6 -5 -2 13z" fill="${F.gull}" ${st()}/><rect x="${a - 10}" y="${b - 5}" width="20" height="4.5" rx="1" fill="${mork(F.gull, .85)}" ${st(1.4)}/><circle cx="${a - 12}" cy="${b - 16}" r="1.9" fill="${F.rod}" ${st(.8)}/><circle cx="${a}" cy="${b - 20}" r="1.9" fill="${F.bla}" ${st(.8)}/><circle cx="${a + 12}" cy="${b - 16}" r="1.9" fill="${F.rod}" ${st(.8)}/><circle cx="${a}" cy="${b - 2.8}" r="1.4" fill="${F.mint}"/>` + gnist(a, b - 12, L.t); }, { opplag: 5, nr: 1 });
K('gullkiosk', 'Gullkiosk', 'rar', 0, 2, 1, 1, kioskT(F.gull), { tele: 1, opplag: 10, nr: 7 });
// --- Runde 4: ting på veggen, jungel ---
/* Tegnebrett for en veggting: u går fra venstre mot høyre slik du ser veggen, z opp, ut er hvor langt den stikker ut i rommet */
function vlok(Pf, w) {
  const y = w.v === 'y', p = (u, z, ut = 0) => y ? Pf(w.a + u, ut, z) : Pf(ut, w.b - u, z);
  const q = (u0, u1, z0, z1) => [p(u0, z1), p(u1, z1), p(u1, z0), p(u0, z0)];
  return { p, q, y, n: w.b - w.a,
    f: (u, z, inn) => `<g transform="matrix(1 ${y ? .5 : -.5} 0 1 ${p(u, z).join(' ')})">${inn}</g>`,
    s: (u, z, ut, inn) => `<g transform="translate(${p(u, z, ut).join(' ')}) scale(${y ? 1 : -1} 1)">${inn}</g>`,
    boks: (u0, u1, t0, t1, z0, z1, f) => polyg([p(u0, z1, t0), p(u1, z1, t0), p(u1, z1, t1), p(u0, z1, t1)], f) + polyg([p(u0, z1, t1), p(u1, z1, t1), p(u1, z0, t1), p(u0, z0, t1)], mork(f, y ? .9 : .76)) + polyg(y ? [p(u1, z1, t0), p(u1, z1, t1), p(u1, z0, t1), p(u1, z0, t0)] : [p(u0, z1, t0), p(u0, z1, t1), p(u0, z0, t1), p(u0, z0, t0)], mork(f, y ? .76 : .9)) };
}
const vkat = {}, VNAVN = { vindu: 'Vindu', tv: 'Vegg-TV', plakat: 'Plakat', hylle: 'Pokalhylle' };
const VK = (id, navn, tema, pris, sj, w, tegn, x = {}) => vkat[id] = { id, navn, tema, pris, sj, w, tegn, vegg: 1, ...x };
const V = (k, v, a) => ({ t: 'v', k, v, a, b: a + vkat[k].w });
const lov = (x, y, rot, sc, f) => `<g transform="translate(${x} ${y}) rotate(${rot}) scale(${sc})"><path d="M0 0q-10 -12 0 -30q10 18 0 30z" fill="${f}" ${st(1.5)}/><path d="M0 -2v-21" stroke="${B}" stroke-width=".9" opacity=".45"/></g>`;
const G3 = ['#3E9E62', '#2F7D4C', '#5DBB63'];
VK('blader', 'Jungelblader', 'jungel', 60, 0, 1, (W) => W.s(.3, 94, .04, [-150, -100, -60].map((v, i) => lov(0, 0, v, .8, G3[i % 3])).join('')) + W.s(.55, 64, .06, [-160, -125, -90, -55, -20, 15, 50].map((v, i) => lov(0, 0, v, 1.05, G3[i % 3])).join('')) + W.s(.8, 34, .04, [-130, -80, -30, 20].map((v, i) => lov(0, 0, v, .75, G3[(i + 1) % 3])).join('')));
VK('liane', 'Lianer', 'jungel', 40, 0, 1, (W) => [0, 1, 2].map((i) => { const u = .2 + .3 * i, bunn = [50, 30, 62][i], pts = []; for (let z = H - 2; z >= bunn; z -= 6) pts.push(W.p(u + .07 * Math.sin(z / 9 + i * 2), z, .03)); const d = pts.map((q, j) => (j ? 'L' : 'M') + q.map((n) => n.toFixed(1)).join(' ')).join('');
  return `<path d="${d}" fill="none" stroke="${B}" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round"/><path d="${d}" fill="none" stroke="#6E8B3D" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>` + pts.filter((_, j) => j % 3 === 1).map((q, j) => lov(q[0], q[1], j % 2 ? 115 : -115, .5, G3[(i + j) % 3])).join(''); }).join(''));
VK('foss', 'Fossefall', 'jungel', 500, 1, 1, (W) => { const str = (u) => `<path d="M${W.p(u, 80, .31).join(' ')}L${W.p(u, 16, .31).join(' ')}" stroke="#fff" stroke-width="1.6" stroke-linecap="round" stroke-dasharray="9 7" stroke-dashoffset="${(-(tid * 104 / Math.PI) % 16).toFixed(1)}" opacity=".8"/>`, [fa, fb] = W.p(.5, 10, .3);
  return W.boks(.06, .94, 0, .52, 0, 10, F.stein) + polyg([W.p(.14, 10, .06), W.p(.86, 10, .06), W.p(.86, 10, .46), W.p(.14, 10, .46)], F.vann, 1.4) + polyg([W.p(.26, 84, .31), W.p(.74, 84, .31), W.p(.74, 10, .31), W.p(.26, 10, .31)], '#8FDCF7', 1.4) + str(.36) + str(.5) + str(.64) + `<ellipse cx="${fa}" cy="${fb + 1}" rx="11" ry="4" fill="#fff" opacity=".85"/>` + W.boks(.14, .86, 0, .32, 84, 93, mork(F.stein, .9)) + W.s(.2, 93, .2, lov(0, 0, -70, .6, G3[0]) + lov(0, 0, -20, .6, G3[2])) + W.s(.82, 93, .12, lov(0, 0, 30, .6, G3[1]) + lov(0, 0, -15, .55, G3[0])); });
VK('elg', 'Elghode', 'hytte', 300, 0, 1, (W) => W.f(.2, 50, `<path d="M0 -2v-26q9.6 -8 19.2 0v26q-9.6 8 -19.2 0z" fill="${F.eik}" ${st(1.6)}/>`) + W.s(.5, 70, .1, `<path d="M-3 -9q-5 -13 -18 -15q2 5 6 6q-6 0 -10 -3q1 8 10 9q5 0 8 5z" fill="${F.beige}" ${st(1.5)}/><path d="M7 -9q5 -11 16 -11q-2 4 -6 5q5 1 9 -1q-2 6 -9 7q-4 0 -7 3z" fill="${F.beige}" ${st(1.5)}/><path d="M10 -8q-6 -6 -14 -2l-6 6q-5 9 -4 17q0 6 6 7h5q6 -1 7 -8l2 -8q5 -3 4 -12z" fill="${F.brun}" ${st()}/><path d="M-14 19q0 6 6 7h5q5 -1 6.5 -6q-9 -4 -17.5 -1z" fill="${mork(F.brun, .7)}" ${st(1.4)}/><path d="M-6 -7l-7 -3 3 7zM9 -7l7 -2 -4 6z" fill="${F.brun}" ${st(1.4)}/><circle cx="-5" cy="3" r="1.5" fill="${B}"/><circle cx="5" cy="2" r="1.5" fill="${B}"/><circle cx="-8" cy="21.5" r="1" fill="${B}"/><circle cx="-3" cy="22" r="1" fill="${B}"/>`));
VK('maleri', 'Maleri i gullramme', 'old', 350, 0, 1.5, (W) => W.f(.14, 50, `<rect x="0" y="-42" width="39" height="42" fill="${F.gull}" ${st(1.8)}/><rect x="4.5" y="-37.5" width="30" height="33" fill="#9BD3F0" ${st(1.1)}/><circle cx="27" cy="-29" r="4" fill="${F.gul}"/><path d="M4.5 -15q8 -11 15 -3q6 -8 15 0v13.5h-30z" fill="${F.gronn}"/><path d="M4.5 -9q10 -5 30 -1v5.5h-30z" fill="${mork(F.gronn, .8)}"/><rect x="4.5" y="-37.5" width="30" height="33" fill="none" ${st(1.1)}/>`));
VK('klokke', 'Veggklokke', 'vors', 60, 0, 1, (W) => W.f(.5, 72, `<circle r="12.5" fill="${F.eik}" ${st(1.8)}/><circle r="9.5" fill="${HVIT}" ${st(1.1)}/><path d="M0 -7.5v-1.5M0 7.5v1.5M7.5 0h1.5M-7.5 0h-1.5" ${st(1)}/><path d="M0 0v-6.5M0 0l4.5 2.5" ${st(1.6)}/><circle r="1.2" fill="${F.rod}"/>`));
VK('dart', 'Dartskive', 'fest', 120, 0, 1, (W) => W.f(.5, 70, `<circle r="14" fill="${F.sort}" ${st(1.8)}/><circle r="11" fill="${F.beige}" ${st(.9)}/><circle r="7.5" fill="${F.rod}" ${st(.8)}/><circle r="4.2" fill="${F.gronn}" ${st(.8)}/><circle r="1.6" fill="${F.rod}" ${st(.6)}/><path d="M-11 0h22M0 -11v22M-7.8 -7.8l15.6 15.6M7.8 -7.8l-15.6 15.6" stroke="${B}" stroke-width=".6" opacity=".5"/>`) + W.s(.5, 70, 0, [[2, -3, F.gul], [-4, 4, F.bla]].map(([x, y, f]) => `<path d="M${x} ${y}l-10 5" stroke="${B}" stroke-width="2.6" stroke-linecap="round"/><path d="M${x} ${y}l-10 5" stroke="${F.graa}" stroke-width="1.2" stroke-linecap="round"/><path d="M${x - 10} ${y + 5}l-4 -2 1 5z" fill="${f}" ${st(.9)}/>`).join('')));
VK('sverdfisk', 'Sverdfisk', 'basseng', 260, 0, 2, (W) => W.f(.2, 54, `<ellipse cx="25" cy="-14" rx="25" ry="11" fill="${F.eik}" ${st(1.6)}/><path d="M14 -22q8 -12 18 -3z" fill="${F.marine}" ${st(1.3)}/><path d="M8 -15q14 -12 30 -3l8 -7v17l-8 -6q-16 9 -30 -1z" fill="${F.bla}" ${st()}/><path d="M12 -12q12 5 24 -1" fill="none" stroke="#fff" stroke-width="1.6" opacity=".7"/><path d="M8 -15l-13 -1" ${st(2.2)}/><circle cx="14" cy="-16" r="1.3" fill="${B}"/>`));
VK('gullplate', 'Gullplate', 'rar', 0, 2, 1, (W) => W.f(.14, 48, `<rect x="0" y="-36" width="23" height="36" fill="${F.sort}" ${st(1.8)}/><circle cx="11.5" cy="-22" r="9" fill="${F.gull}" ${st(1.2)}/><circle cx="11.5" cy="-22" r="5.6" fill="none" stroke="${mork(F.gull, .7)}" stroke-width=".9"/><circle cx="11.5" cy="-22" r="2.6" fill="${F.rod}" ${st(.7)}/><rect x="5" y="-8" width="13" height="4.5" fill="${F.gull}" ${st(.7)}/><path d="M4 -33l5 0 -6 9z" fill="#fff" opacity=".5"/>`), { opplag: 20, nr: 9 });
VK('drageh', 'Drage gjennom veggen', 'rar', 0, 2, 1.5, (W) => { const jade = '#2FA36B', hals = 'M8 -2q-8 -10 -20 -2';
  return W.s(.75, 64, 0, `<path d="M-18 -4l6 -10 7 3 6 -9 8 7 9 -2 -2 10 7 6 -9 6 -1 9 -10 -3 -7 7 -5 -9 -10 -2 4 -9z" fill="${B}"/><path d="M-24 -12l4 2M20 -14l-3 3M22 12l-4 -1M-22 14l5 -2" ${st(1.4)}/>`) + W.s(.75, 64, .22, `<g transform="scale(1.3)"><path d="${hals}" fill="none" stroke="${B}" stroke-width="14" stroke-linecap="round"/><path d="${hals}" fill="none" stroke="${jade}" stroke-width="9.6" stroke-linecap="round"/><path d="${hals}" fill="none" stroke="${F.gull}" stroke-width="2.4" stroke-dasharray="1.6 3.4"/><g transform="translate(-16 0) scale(-1 1)"><path d="M-3 -5l-5 -10 1 9zM2 -6l-1 -11 5 9z" fill="${F.gull}" ${st(1.3)}/><path d="M-8 -4q-7 2 -8 9q5 -4 9 -2zM-7 3q-5 5 -3 10q3 -6 7 -6z" fill="${F.gull}" ${st(1.2)}/><path d="M-7 -6q7 -5 15 -2q9 2 11 7q1 5 -5 6h-12q-9 0 -9 -11z" fill="${jade}" ${st()}/><path d="M4 6h13q-2 5 -8 5q-5 0 -5 -5z" fill="${mork(jade, .8)}" ${st(1.4)}/><circle cx="4" cy="-2" r="2.2" fill="${F.gul}" ${st(1)}/><circle cx="4.5" cy="-2" r=".9" fill="${B}"/><circle cx="16.5" cy="1.5" r=".9" fill="${B}"/><path d="M17 3q9 0 11 9M16 -1q8 -7 14 -3" fill="none" stroke="${B}" stroke-width="2.6" stroke-linecap="round"/><path d="M17 3q9 0 11 9M16 -1q8 -7 14 -3" fill="none" stroke="${F.gull}" stroke-width="1.2" stroke-linecap="round"/><path d="M7 11q0 6 -4 8q1 -4 -2 -8z" fill="${F.gull}" ${st(1.1)}/></g></g>`); }, { opplag: 15, nr: 2 });
// Jungel på gulvet
K('bregne', 'Bregne', 'jungel', 30, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 9); return L.syl(.5, .5, 0, 7, 9, '#B06A3A') + [-21, -14, -7, 0, 7, 14, 21].map((dx, i) => { const d = `M${a} ${b}q${dx * .4} ${-24 + Math.abs(dx) * .3} ${dx} ${-15 + Math.abs(dx) * .5}`; return `<path d="${d}" fill="none" stroke="${B}" stroke-width="5.6" stroke-linecap="round"/><path d="${d}" fill="none" stroke="${G3[i % 3]}" stroke-width="3.2" stroke-linecap="round"/>`; }).join(''); });
K('banan', 'Bananplante', 'jungel', 120, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 34); return L.syl(.5, .5, 0, 4.5, 34, '#8FAF4E') + [-75, 75, -38, 38, 0].map((v, i) => lov(a, b, v, 1.45, G3[i % 3])).join('') + `<path d="M${a + 3} ${b + 4}q7 3 6 11M${a + 1} ${b + 5}q4 5 2 12M${a - 1} ${b + 5}q0 6 -3 11" fill="none" stroke="${B}" stroke-width="4.6" stroke-linecap="round"/><path d="M${a + 3} ${b + 4}q7 3 6 11M${a + 1} ${b + 5}q4 5 2 12M${a - 1} ${b + 5}q0 6 -3 11" fill="none" stroke="${F.gul}" stroke-width="2.6" stroke-linecap="round"/>`; });
K('papegoye', 'Papegøye', 'jungel', 400, 1, 1, 1, (L) => { const [a, b0] = L.p(.5, .5, 46), b = b0 + Math.sin(L.t * 3) * 1.2, v = (Math.sin(L.t * 2) * 6).toFixed(1); return L.syl(.5, .5, 0, 8, 3, F.eik) + L.syl(.5, .5, 3, 1.8, 43, F.eik, 1.4) + `<path d="M${a - 11} ${b0}h22" stroke="${B}" stroke-width="5" stroke-linecap="round"/><path d="M${a - 11} ${b0}h22" stroke="${F.eik}" stroke-width="2.6" stroke-linecap="round"/><path d="M${a - 2} ${b - 2}l-3 15M${a + 1} ${b - 2}l0 16M${a + 3} ${b - 2}l4 14" stroke="${B}" stroke-width="4" stroke-linecap="round"/><path d="M${a - 2} ${b - 2}l-3 15" stroke="${F.bla}" stroke-width="2"/><path d="M${a + 1} ${b - 2}l0 16" stroke="${F.gul}" stroke-width="2"/><path d="M${a + 3} ${b - 2}l4 14" stroke="${F.rod}" stroke-width="2"/><ellipse cx="${a}" cy="${b - 11}" rx="6.5" ry="9.5" fill="${F.rod}" ${st()}/><path d="M${a + 1} ${b - 16}q7 5 3 13q-5 -3 -3 -13z" fill="${F.bla}" ${st(1.3)}/><g transform="rotate(${v} ${a} ${b - 20})"><circle cx="${a - 1}" cy="${b - 22}" r="5.5" fill="${F.rod}" ${st()}/><path d="M${a - 6} ${b - 23}q-5 1 -4 6q4 -1 5 -3z" fill="${F.gul}" ${st(1.2)}/><circle cx="${a - 2.5}" cy="${b - 23.5}" r="1.9" fill="#fff" ${st(.8)}/><circle cx="${a - 3}" cy="${b - 23.5}" r=".8" fill="${B}"/></g>`; });
K('soyle', 'Steinsøyle', 'jungel', 150, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 42); return L.b(.18, .18, 0, .64, .64, 6, F.stein) + L.syl(.5, .5, 6, 9, 36, mork(F.stein, 1.12)) + `<path d="M${a - 9} ${b}l4 -6 4 4 4 -7 6 9z" fill="${mork(F.stein, 1.12)}" ${st(1.6)}/><path d="M${a - 4} ${b + 8}v22M${a + 3} ${b + 6}v26" stroke="${B}" stroke-width=".9" opacity=".4"/><ellipse cx="${a - 6}" cy="${b + 26}" rx="5" ry="3" fill="${G3[0]}" ${st(1.1)}/><ellipse cx="${a + 6}" cy="${b + 10}" rx="4" ry="2.6" fill="${G3[2]}" ${st(1.1)}/>` + lov(a + 7, b + 34, 60, .5, G3[1]); });
// Gulvfliser: legges rute for rute, og henger sammen med naboer av samme slag

// --- Flere veggting. ut = hvor langt tingen stikker ut i rommet, hoyt = henger over møbler ---
Object.assign(vkat.blader, { ut: .3, hoyt: 1 }); Object.assign(vkat.elg, { ut: .35, hoyt: 1 }); Object.assign(vkat.drageh, { ut: .5, hoyt: 1 }); Object.assign(vkat.foss, { ut: .55 });
const pokalS = `<path d="M-5 -15h10v4q0 6-5 6t-5-6z" fill="${F.gul}" ${st(1.6)}/><rect x="-3.5" y="-5" width="7" height="5" fill="${F.gul}" ${st(1.6)}/>`;
const flamme = (t) => `<g data-lys="1"><path d="M-5 0q-3 -${(9 + Math.sin(t * 9) * 2).toFixed(1)} 2 -${(15 + Math.sin(t * 7) * 3).toFixed(1)}q1 5 4 2q3 4 2 13z" fill="${F.rust}" ${st(1.2)}/><path d="M-2 0q0 -${(6 + Math.sin(t * 11) * 2).toFixed(1)} 2.6 -${(8 + Math.sin(t * 8) * 2).toFixed(1)}q2.4 3 1.6 8z" fill="${F.gul}"/></g>`;
VK('hylle', 'Pokalhylle', 'fest', 150, 0, 2, (W) => W.boks(.1, 1.9, 0, .3, 60, 64, F.brun) + [.45, 1, 1.55].map((u) => W.s(u, 64, .15, pokalS)).join(''), { ut: .32, hoyt: 1 });
VK('bokv', 'Vegghylle med bøker', 'old', 160, 0, 1.5, (W) => W.boks(.08, 1.42, 0, .24, 58, 61, F.eik) + [0, 1, 2, 3, 4, 5, 6].map((i) => W.boks(.16 + i * .15, .28 + i * .15, .03, .2, 61, 73 + (i * 5) % 7, [F.rod, F.flaske, F.marine, F.gull, F.beige][i % 5])).join('') + W.s(1.32, 61, .12, `<path d="M-3 0l1 -9h4l1 9z" fill="${F.gull}" ${st(1.2)}/>`), { ut: .28, hoyt: 1 });
VK('basket', 'Basketkurv', 'vors', 140, 0, 1, (W) => W.f(.18, 62, `<rect x="0" y="-30" width="20.5" height="30" fill="${HVIT}" ${st(1.8)}/><rect x="6" y="-16" width="8.5" height="9" fill="none" stroke="${F.rod}" stroke-width="1.6"/>`) + W.s(.5, 66, .3, `<path d="M-8 0l3 13h10l3 -13M-3 2l1 11M3 2l-1 11M-6.6 6h13.2" fill="none" stroke="${B}" stroke-width="2.6"/><path d="M-8 0l3 13h10l3 -13M-3 2l1 11M3 2l-1 11M-6.6 6h13.2" fill="none" stroke="#fff" stroke-width="1.2"/><ellipse rx="9" ry="4.2" fill="none" stroke="${B}" stroke-width="4.4"/><ellipse rx="9" ry="4.2" fill="none" stroke="${F.rust}" stroke-width="2.2"/>`), { ut: .5, hoyt: 1 });
VK('gjokur', 'Gjøkur', 'hytte', 180, 0, 1, (W) => W.s(.5, 58, .04, `<g transform="rotate(${(Math.sin(tid * 4) * 14).toFixed(1)})"><path d="M0 0v15" ${st(1.6)}/><circle cy="17" r="3.2" fill="${F.gull}" ${st(1.2)}/></g>`) + W.s(.5, 60, .06, `<path d="M-10 0v-19l10 -9 10 9v19z" fill="${F.eik}" ${st(1.8)}/><path d="M-13 -17l13 -12 13 12" fill="none" stroke="${B}" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/><path d="M-13 -17l13 -12 13 12" fill="none" stroke="${F.rod}" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/><circle cy="-9" r="6" fill="${HVIT}" ${st(1.2)}/><path d="M0 -9v-4M0 -9l3 1.6" ${st(1.3)}/><rect x="-2.6" y="-21.5" width="5.2" height="5" rx="1" fill="${F.brun}" ${st(1)}/>`), { ut: .14, hoyt: 1 });
VK('fakkelv', 'Veggfakkel', 'old', 90, 0, 1, (W) => W.s(.5, 62, .16, `<path d="M-3.4 8l1.4 -18h4l1.4 18z" fill="${F.brun}" ${st(1.5)}/><path d="M-5 -9h10" ${st(3)}/><g transform="translate(1 -10)">${flamme(tid)}</g>`), { ut: .2, hoyt: 1 });
VK('speil', 'Speil i gullramme', 'rik', 200, 0, 1, (W) => W.f(.2, 44, `<rect x="0" y="-50" width="19.5" height="50" rx="9.5" fill="${F.gull}" ${st(1.8)}/><rect x="2.8" y="-47" width="14" height="44" rx="7" fill="#CFEAF5" ${st(1.1)}/><path d="M6 -40l6 -3M6 -34l9 -5" stroke="#fff" stroke-width="1.6" stroke-linecap="round"/>`));
VK('neonv', 'Neonskilt «SKÅL»', 'fest', 220, 0, 1.5, (W) => W.f(.08, 62, `<rect x="0" y="-19" width="43" height="19" rx="4" fill="${F.sort}" ${st(1.8)}/><text x="21.5" y="-5.4" font-size="11" font-weight="900" text-anchor="middle" fill="${F.rosa}">SKÅL</text><path d="M5 -3.4h33" stroke="${F.mint}" stroke-width="1.4" stroke-linecap="round"/>`));

// --- Flere møbler ---
const skyR = (a, b, rx, ry, n, rr) => { const q = ring(n, a, b, rx, ry).map(([x, y]) => x.toFixed(1) + ' ' + y.toFixed(1)); return 'M' + q[0] + q.slice(1).concat(q[0]).map((t) => `A${rr} ${rr} 0 0 1 ${t}`).join('') + 'Z'; };
K('seng', 'Dobbeltseng', 'vors', 260, 0, 2, 2, (L) => L.b(.05, .04, 0, 1.9, .16, 36, F.eik) + L.b(.05, .2, 0, 1.9, 1.74, 9, F.eik) + L.b(.1, .2, 9, 1.8, 1.7, 8, HVIT) + L.b(.2, .28, 17, .65, .4, 5, '#ffffff') + L.b(1.15, .28, 17, .65, .4, 5, '#ffffff') + L.b(.08, .8, 17, 1.84, 1.12, 3, F.bla) + L.fl([[.08, .8, 20.2], [1.92, .8, 20.2], [1.92, 1.02, 20.2], [.08, 1.02, 20.2]], HVIT, 1.4));
K('gaming', 'Gamingpult', 'vors', 340, 0, 2, 1, (L) => bordben(L, 2, 1, 20, F.sort) + L.b(.03, .1, 20, 1.94, .8, 3, '#3A3A44') + L.b(.92, .24, 23, .16, .1, 6, F.graa) + L.b(.5, .22, 29, 1, .07, 22, F.sort) + L.f(.5, .29, 29, `<rect x="1.6" y="-20.4" width="28.8" height="18.4" fill="${F.marine}" ${st(1)}/><path d="M5 -7l5 -7 4 4 5 -7 7 7" fill="none" stroke="${F.mint}" stroke-width="1.6" stroke-linejoin="round"/>`) + L.b(.6, .58, 23, .7, .2, 1.5, F.graa) + L.b(1.62, .2, 23, .26, .5, 20, F.sort) + L.f(1.62, .7, 23, `<rect x="2" y="-17" width="4.4" height="14" rx="1" fill="${[F.rosa, F.mint, F.bla][Math.floor(L.t * 6 / Math.PI) % 3]}"/>`));
K('gamestol', 'Gamingstol', 'vors', 180, 0, 1, 1, (L) => L.syl(.5, .55, 0, 9, 3, F.sort) + L.syl(.5, .55, 3, 2, 8, F.graa, 1.4) + L.b(.22, .14, 11, .56, .16, 44, F.sort) + L.f(.22, .3, 17, `<path d="M4.5 -36v30M13.5 -36v30" stroke="${F.rod}" stroke-width="2.4" stroke-linecap="round"/>`) + L.b(.14, .36, 17, .1, .4, 8, F.sort) + L.b(.22, .3, 11, .56, .52, 6, F.rod) + L.b(.76, .36, 17, .1, .4, 8, F.sort), { sete: [[0, 0]], loft: 6 });
K('kjokken', 'Kjøkkenbenk', 'vors', 280, 0, 2, 1, (L) => L.b(.04, .1, 0, 1.92, .62, 30, HVIT) + L.f(.04, .72, 0, `<path d="M20.5 -27v25M41 -27v25" ${st(1.2)}/><path d="M16 -21v7M25 -21v7M45.5 -21v7" ${st(2.2)}/>`) + L.b(.02, .08, 30, 1.96, .68, 3, F.stein) + L.fl([[.2, .24, 33.2], [.8, .24, 33.2], [.8, .62, 33.2], [.2, .62, 33.2]], '#DDE6EA', 1.4) + L.syl(.5, .2, 33, 1.6, 9, F.graa, 1.4) + L.fl(ring(12, 1.4, .43, .22, .22).map(([u, v]) => [u, v, 33.2]), F.sort, 1.3) + L.fl(ring(12, 1.4, .43, .1, .1).map(([u, v]) => [u, v, 33.2]), F.rod, 0));
K('akvarium', 'Akvarium', 'rik', 500, 0, 2, 1, (L) => L.b(.05, .15, 0, 1.9, .7, 16, F.sort) + L.b(.08, .18, 16, 1.84, .64, 30, '#8FDCF7') + L.f(.08, .82, 16, `<rect x="1" y="-5" width="57" height="4" fill="#E8CF8E"/><path d="M9 -5q-3 -9 1 -15M13 -5q3 -7 0 -12M47 -5q-3 -8 1 -13" fill="none" stroke="${F.gronn}" stroke-width="2.2" stroke-linecap="round"/>` + [[F.rust, 0, -20], [F.gul, 21, -12], [F.rosa, 40, -23]].map(([f, x0, y]) => { const x = 4 + (L.t * 24 / Math.PI + x0) % 48; return `<path d="M${x.toFixed(1)} ${y}q4 -3.4 8 0q-4 3.4 -8 0zl-3 -2.6v5.2z" fill="${f}" ${st(.9)}/>`; }).join('') + [0, 1, 2].map((i) => { const t = (L.t * 2 / Math.PI + i / 3) % 1; return `<circle cx="${30 + i * 3}" cy="${(-6 - t * 20).toFixed(1)}" r="1.2" fill="none" stroke="#fff" stroke-width=".9" opacity="${(1 - t).toFixed(2)}"/>`; }).join('')) + L.b(.05, .15, 46, 1.9, .7, 3, F.sort));
K('hems', 'Køyeseng', 'hytte', 240, 0, 2, 1, (L) => { const stolpe = (a, b) => L.b(a, b, 0, .12, .12, 62, F.brun), seng = (z, f) => L.b(.1, .12, z, 1.8, .78, 5, F.brun) + L.b(.12, .14, z + 5, 1.76, .74, 5, f) + L.b(.2, .22, z + 10, .4, .5, 4, HVIT);
  return stolpe(.04, .06) + stolpe(1.84, .06) + seng(10, F.rod) + seng(40, F.marine) + stolpe(.04, .82) + stolpe(1.84, .82) + L.f(1.28, .94, 0, `<path d="M3 0v-48M13 0v-48M3 -10h10M3 -22h10M3 -34h10" ${st(2.2)}/>`); });
K('ski', 'Ski og staver', 'hytte', 70, 0, 1, 1, (L) => { const [a, b] = L.p(.4, .3); return `<path d="M${a - 6} ${b}l4 -70q2 -5 4 0l-2 70z" fill="${F.rod}" ${st(1.6)}/><path d="M${a + 4} ${b + 3}l4 -70q2 -5 4 0l-2 70z" fill="${F.bla}" ${st(1.6)}/><path d="M${a - 4.6} ${b - 30}h5.4M${a + 5.6} ${b - 27}h5.4" ${st(1.4)}/><path d="M${a + 19} ${b + 7}l-4 -56" ${st(2)}/><circle cx="${a + 18.6}" cy="${b + 1}" r="3.2" fill="none" ${st(1.4)}/><path d="M${a + 15} ${b - 49}l-2 -5" stroke="${F.sort}" stroke-width="4" stroke-linecap="round"/>`; });
K('flygel', 'Flygel', 'old', 900, 1, 2, 2, (L) => { const [x1, y1] = L.p(1.5, .8, 30), [x2, y2] = L.p(1.18, .8, 62);
  return [[.15, .3], [1.7, .3], [.9, 1.3]].map(([a, b]) => L.b(a, b, 0, .12, .12, 18, F.sort)).join('') + L.b(.1, .2, 18, 1.8, 1.25, 12, F.sort) + L.fl([[.1, .2, 30], [.1, 1.45, 30], [1.2, 1.45, 64], [1.2, .2, 64]], '#34333A') + `<path d="M${x1} ${y1}L${x2} ${y2}" ${st(1.8)}/>` + L.b(.1, 1.45, 18, 1.8, .3, 7, F.sort) + L.fl([[.16, 1.5, 25.2], [1.84, 1.5, 25.2], [1.84, 1.7, 25.2], [.16, 1.7, 25.2]], '#ffffff', 1.2) + Array.from({ length: 11 }, (_, i) => L.fl([[.22 + i * .15, 1.5, 25.4], [.29 + i * .15, 1.5, 25.4], [.29 + i * .15, 1.62, 25.4], [.22 + i * .15, 1.62, 25.4]], F.sort, 0)).join('') + L.b(.75, 1.8, 0, .5, .18, 12, F.rod); });
K('rustning', 'Rustning', 'old', 700, 1, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 6), jern = '#AEB6C2', m = mork(jern, .8); return L.b(.2, .2, 0, .6, .6, 6, F.brun) + `<path d="M${a + 15} ${b - 2}v-50" ${st(2.2)}/><path d="M${a + 15} ${b - 52}l-4 -6 4 -10 4 10z" fill="${jern}" ${st(1.4)}/><rect x="${a - 8}" y="${b - 22}" width="6.6" height="22" rx="2" fill="${jern}" ${st(1.8)}/><rect x="${a + 1.4}" y="${b - 22}" width="6.6" height="22" rx="2" fill="${m}" ${st(1.8)}/><rect x="${a - 15}" y="${b - 46}" width="5.6" height="20" rx="2.6" fill="${jern}" ${st(1.8)}/><rect x="${a + 9.4}" y="${b - 46}" width="5.6" height="20" rx="2.6" fill="${m}" ${st(1.8)}/><path d="M${a - 11} ${b - 47}h22l-2.4 26h-17.2z" fill="${jern}" ${st()}/><path d="M${a + 3} ${b - 46}h7l-2.2 24h-6z" fill="${B}" opacity=".16"/><path d="M${a - 9.6} ${b - 30}h19.2" ${st(1.3)}/><path d="M${a} ${b - 60}q9 -9 11 2q-6 -3 -11 3z" fill="${F.rod}" ${st(1.3)}/><path d="M${a - 7.4} ${b - 48}v-10q7.4 -8.4 14.8 0v10z" fill="${jern}" ${st()}/><path d="M${a - 5} ${b - 55}h10" ${st(2.4)}/><path d="M${a} ${b - 54}v5" ${st(1.2)}/>`; });
K('grill', 'Kulegrill', 'basseng', 110, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 22); return `<path d="M${a - 8} ${b + 22}l5 -20M${a + 8} ${b + 22}l-5 -20M${a} ${b + 25}v-22" ${st(2.4)}/><path d="M${a - 13} ${b}q0 11 13 11t13 -11z" fill="${F.sort}" ${st()}/><ellipse cx="${a}" cy="${b}" rx="13" ry="5" fill="#5A5A62" ${st()}/><path d="M${a - 8} ${b - 1.4}h7M${a + 1} ${b + 1}h7" stroke="${B}" stroke-width="4.4" stroke-linecap="round"/><path d="M${a - 8} ${b - 1.4}h7M${a + 1} ${b + 1}h7" stroke="${F.rust}" stroke-width="2.4" stroke-linecap="round"/>` + [0, 1, 2].map((i) => { const t = (L.t * 1.5 / Math.PI + i / 3) % 1; return `<circle cx="${(a + Math.sin(t * 6 + i) * 3).toFixed(1)}" cy="${(b - 8 - t * 26).toFixed(1)}" r="${(3 + t * 3).toFixed(1)}" fill="#fff" opacity="${(.5 * (1 - t)).toFixed(2)}"/>`; }).join(''); });
K('boblebad', 'Boblebad', 'basseng', 700, 1, 2, 2, (L) => L.b(.05, .05, 0, 1.9, 1.9, 20, F.eik) + L.fl([[.2, .2, 20.2], [1.8, .2, 20.2], [1.8, 1.8, 20.2], [.2, 1.8, 20.2]], F.vann, 1.6) + [[.5, .6], [1.3, .5], [.9, 1], [.5, 1.4], [1.4, 1.4], [1.1, .7], [.7, 1.2]].map(([u, v], i) => { const [x, y] = L.p(u, v, 20.5), t = (L.t * 4 / Math.PI + i * .37) % 1; return `<ellipse cx="${x}" cy="${y}" rx="${(1.5 + t * 4).toFixed(1)}" ry="${(.8 + t * 2).toFixed(1)}" fill="none" stroke="#fff" stroke-width="1.2" opacity="${(1 - t).toFixed(2)}"/>`; }).join('') + L.b(.05, 1.75, 0, .5, .2, 8, F.eik));
K('fotball', 'Fotballspill', 'fest', 240, 0, 2, 1, (L) => bordben(L, 2, 1, 16, F.sort) + L.b(.05, .12, 16, 1.9, .76, 9, F.eik) + L.fl([[.12, .19, 25.2], [1.88, .19, 25.2], [1.88, .81, 25.2], [.12, .81, 25.2]], F.gronn, 1.4) + [.4, .8, 1.2, 1.6].map((u, i) => { const [x1, y1] = L.p(u, -.06, 29), [x2, y2] = L.p(u, 1.06, 29), d = `M${x1} ${y1}L${x2} ${y2}`; return `<path d="${d}" stroke="${B}" stroke-width="3.2" stroke-linecap="round"/><path d="${d}" stroke="${F.graa}" stroke-width="1.4" stroke-linecap="round"/>` + [.3, .5, .7].map((v) => { const [x, y] = L.p(u, v, 27); return `<rect x="${x - 2.2}" y="${y - 6}" width="4.4" height="7.4" rx="1.4" fill="${i % 2 ? F.rod : F.bla}" ${st(1)}/>`; }).join(''); }).join(''));
K('mikrofon', 'Mikrofonstativ', 'fest', 80, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5); return `<ellipse cx="${a}" cy="${b}" rx="9" ry="4.5" fill="${F.sort}" ${st()}/><path d="M${a} ${b}v-54" ${st(2.6)}/><g transform="rotate(-24 ${a} ${b - 54})"><rect x="${a - 2.6}" y="${b - 62}" width="5.2" height="10" rx="2" fill="${F.sort}" ${st(1.4)}/><circle cx="${a}" cy="${b - 65}" r="4.6" fill="${F.graa}" ${st(1.6)}/><path d="M${a - 3.4} ${b - 65}h6.8" ${st(.9)}/></g>`; });
K('ballong', 'Ballonger', 'fest', 50, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5); return L.b(.4, .4, 0, .2, .2, 5, F.gull) + [[-10, -56, F.rod], [9, -64, F.gul], [0, -76, F.bla]].map(([dx, dy, f], i) => { const x = a + dx + Math.sin(L.t * 2 + i) * 2, y = b + dy; return `<path d="M${a} ${b - 5}Q${a + dx * .2} ${b - 30} ${x.toFixed(1)} ${y + 12}" fill="none" ${st(1)}/><ellipse cx="${x.toFixed(1)}" cy="${y}" rx="8.5" ry="10.5" fill="${f}" ${st()}/><path d="M${(x - 1.6).toFixed(1)} ${y + 10.5}h3.2l-1.6 2.6z" fill="${f}" ${st(1)}/><path d="M${(x + 3).toFixed(1)} ${y - 7}q3.6 3 3.4 8" fill="none" stroke="${B}" stroke-width="3" opacity=".15" stroke-linecap="round"/>`; }).join(''); });
K('sakura', 'Kirsebærtre', 'japan', 320, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5); return `<path d="M${a - 4} ${b}q3 -18 -2 -32l6 -2q1 16 6 34z" fill="#6B4226" ${st()}/><path d="M${a + 2} ${b - 22}q8 -6 12 -14" fill="none" stroke="${B}" stroke-width="5.6" stroke-linecap="round"/><path d="M${a + 2} ${b - 22}q8 -6 12 -14" fill="none" stroke="#6B4226" stroke-width="3" stroke-linecap="round"/><path d="${skyR(a, b - 54, 25, 18, 11, 7.4)}" fill="#FFB7D0" ${st()}/><path d="${skyR(a - 8, b - 48, 11, 8, 7, 5.4)}" fill="${B}" opacity=".1"/>` + [[-12, -60], [6, -64], [14, -52], [-2, -50], [-16, -48]].map(([x, y]) => `<circle cx="${a + x}" cy="${b + y}" r="2" fill="#fff"/><circle cx="${a + x}" cy="${b + y}" r=".8" fill="${F.rod}"/>`).join('') + [0, 1, 2].map((i) => { const t = (L.t / (2 * Math.PI) + i / 3) % 1; return `<ellipse cx="${(a - 14 + i * 13 + Math.sin(t * 9 + i) * 4).toFixed(1)}" cy="${(b - 36 + t * 34).toFixed(1)}" rx="2.2" ry="1.3" fill="${F.rosa}" opacity="${(1 - t).toFixed(2)}"/>`; }).join(''); });
K('gong', 'Gong', 'japan', 260, 0, 1, 1, (L) => L.b(.1, .42, 0, .1, .16, 52, F.rod) + L.f(.5, .5, 0, `<path d="M-6 -52l3 11M6 -52l-3 11" ${st(1.2)}/><circle cy="-28" r="13" fill="${F.gull}" ${st()}/><circle cy="-28" r="8.4" fill="none" stroke="${mork(F.gull, .7)}" stroke-width="1.2"/><circle cy="-28" r="2.8" fill="${mork(F.gull, .7)}"/>`) + L.b(.8, .42, 0, .1, .16, 52, F.rod) + L.b(.02, .38, 52, .96, .24, 5, F.rod));
K('totem', 'Totempæl', 'jungel', 380, 1, 1, 1, (L) => [F.rod, F.gul, F.flaske, F.bla].map((f, i) => L.b(.25, .25, i * 17, .5, .5, 17, f) + L.f(.25, .75, i * 17, `<circle cx="4.6" cy="-11" r="2.3" fill="#fff" ${st(1)}/><circle cx="11.4" cy="-11" r="2.3" fill="#fff" ${st(1)}/><circle cx="4.6" cy="-11" r=".9" fill="${B}"/><circle cx="11.4" cy="-11" r=".9" fill="${B}"/><path d="${['M4 -4.4h8', 'M4 -5q4 3 8 0', 'M4 -3.6l2 -2 2 2 2 -2 2 2', 'M5 -5h6v2.4h-6z'][i]}" fill="${i === 3 ? '#fff' : 'none'}" ${st(1.3)}/>`)).join('') + L.f(.25, .75, 68, `<path d="M3 0l5 -9 5 9z" fill="${F.rust}" ${st(1.4)}/>`));
K('gulltoalett', 'Gulltoalett', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .62, 15); return L.b(.24, .1, 0, .52, .2, 40, F.gull) + L.f(.24, .3, 40, `<circle cx="8.3" cy="-5" r="1.8" fill="#fff" ${st(.9)}/>`) + L.syl(.5, .62, 0, 6.5, 6, F.gull) + L.syl(.5, .62, 6, 10, 9, F.gull) + `<ellipse cx="${a}" cy="${b}" rx="6.4" ry="3.2" fill="${F.vann}" ${st(1.3)}/>` + gnist(a - 12, b - 22, L.t) + gnist(a + 13, b - 6, L.t + 1); }, { sete: [[0, 0]], loft: 6, opplag: 30, nr: 7 });

// --- Tegnet på nytt med flere detaljer ---
K('plante', 'Plante', 'vors', 25, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 17); return L.syl(.5, .5, 0, 7.5, 14, F.rust) + L.syl(.5, .5, 14, 9, 3, mork(F.rust, 1.12)) + `<ellipse cx="${a}" cy="${b}" rx="7" ry="3.2" fill="#5A3A26" ${st(1.2)}/>` + [-70, 70, -35, 35, -105, 105, 0].map((v, i) => lov(a, b + 1, v, [1, 1, 1.2, 1.2, .8, .8, 1.3][i], G3[i % 3])).join(''); });
K('krakk', 'Barkrakk', 'fest', 45, 0, 1, 1, (L) => L.syl(.5, .5, 0, 9, 2.4, F.graa, 1.4) + L.syl(.5, .5, 2.4, 2, 20, F.graa, 1.4) + L.syl(.5, .5, 10, 7, 1.4, F.graa, 1.2) + L.syl(.5, .5, 22, 12, 5, F.rod), { sete: [[0, 0]], fri: 1, loft: 18 });
K('ved', 'Vedstabel', 'hytte', 30, 0, 1, 1, (L) => { const [a, b] = L.p(.78, .5, 31);
  return L.b(.08, .26, 0, .84, .56, 4, F.brun) + L.b(.08, .28, 4, .07, .52, 30, F.brun) + L.b(.16, .3, 4, .68, .48, 24, '#8A5A33')
    + L.fl([[.16, .3, 28.2], [.84, .3, 28.2], [.84, .78, 28.2], [.16, .78, 28.2]], '#9C6B3F', 1.2) + [.33, .5, .67].map((u) => L.fl([[u, .31, 28.4], [u + .012, .31, 28.4], [u + .012, .77, 28.4], [u, .77, 28.4]], B, 0, 'opacity=".4"')).join('')
    + L.f(.16, .78, 4, [[3.4, -4], [8.4, -4], [13.4, -4], [18.4, -4], [5.9, -11.4], [10.9, -11.4], [15.9, -11.4], [3.4, -18.8], [8.4, -18.8], [13.4, -18.8], [18.4, -18.8]].map(([x, y], i) => `<circle cx="${x}" cy="${y}" r="3.5" fill="${i % 4 === 1 ? '#F4EFE6' : '#6B4226'}" ${st(1.2)}/><circle cx="${x}" cy="${y}" r="2.5" fill="#E8C898"/><circle cx="${x}" cy="${y}" r="1.1" fill="none" stroke="${F.brun}" stroke-width=".7"/><path d="M${x} ${y}l1.8 -1.4" stroke="${F.brun}" stroke-width=".6"/>`).join(''))
    + L.b(.85, .28, 4, .07, .52, 30, F.brun)
    + `<path d="M${a - 1} ${b + 2}l-9 -17" ${st(3.6)}/><path d="M${a - 1} ${b + 2}l-9 -17" stroke="${F.eik}" stroke-width="1.8" stroke-linecap="round"/><path d="M${a - 4} ${b + 6}l8 -5 3 6 -7 4z" fill="#AEB6C2" ${st(1.4)}/>`; });
K('peis', 'Peis', 'hytte', 220, 0, 2, 1, (L) => { const fuge = `stroke="${B}" stroke-width=".9" opacity=".4"`, [ka, kb] = L.p(.3, .4, 63);
  return L.b(.1, .08, 0, 1.8, .56, 50, F.stein)
    + L.f(.1, .64, 0, `<path d="M0 -12.5h57.6M0 -25h57.6M0 -37.5h57.6M7 0v-12.5M51 0v-12.5M3.6 -12.5v-12.5M54 -12.5v-12.5M9 -25v-12.5M48.6 -25v-12.5M5 -37.5v-12.5M18 -37.5v-12.5M30 -37.5v-12.5M42 -37.5v-12.5M52.6 -37.5v-12.5" fill="none" ${fuge}/><path d="M11 0v-24q17.8 -15 35.6 0v24z" fill="${mork(F.stein, 1.18)}" ${st(1.6)}/><path d="M14.6 0v-22.4q14.2 -11.6 28.4 0v22.4z" fill="#241410" ${st(1.4)}/><path d="M28.8 -31.6v-5" ${st(1)}/><ellipse cx="28.8" cy="-1.4" rx="11" ry="2" fill="${F.rust}" opacity="${(.45 + .2 * Math.sin(L.t * 5)).toFixed(2)}"/><rect x="19" y="-6" width="20" height="5" rx="2.5" fill="${F.brun}" ${st(1.2)}/><rect x="21.6" y="-10.4" width="16" height="4.6" rx="2.3" fill="#8A5A33" ${st(1.2)} transform="rotate(-10 29.6 -8)"/><g transform="translate(27 -8) scale(1.5)">${flamme(L.t)}</g><g transform="translate(34.6 -6.4) scale(.9)">${flamme(L.t + 2)}</g>`)
    + L.b(.04, .04, 50, 1.92, .66, 5, F.brun)
    + L.b(.5, .1, 55, 1, .5, 36, mork(F.stein, .93)) + L.f(.5, .6, 55, `<path d="M0 -12h32M0 -24h32M6 0v-12M24 0v-12M14 -12v-12M9 -24v-12M22 -24v-12" fill="none" ${fuge}/>`)
    + L.syl(.3, .4, 55, 1.7, 8, HVIT, 1.2) + `<path d="M${ka} ${kb}q-2.4 -3.6 0 -7q2.4 3.4 0 7z" fill="${F.gul}" ${st(.9)}/>`
    + L.b(1.62, .36, 55, .22, .06, 12, F.gull) + L.f(1.62, .42, 55, `<rect x="1.4" y="-10.4" width="4.2" height="8.6" fill="#9BD3F0" ${st(.7)}/>`)
    + L.b(.02, .7, 0, 1.96, .28, 3, mork(F.stein, .78))
    + L.syl(1.86, .84, 3, 1.4, 20, F.sort, 1.2) + L.syl(1.76, .86, 3, 1.4, 17, F.sort, 1.2); });
K('flygel', 'Flygel', 'old', 900, 1, 2, 2, (L) => { const sv = '#2A2930', topp = [[.1, 1.45], [1.9, 1.45], [1.9, .9], [1.8, .55], [1.5, .3], [1.1, .2], [.1, .2]], lokk = topp.map(([u, v]) => [.1 + (u - .1) * .62, v, 30 + (u - .1) * 26]), [x1, y1] = L.p(1.55, .8, 30), [x2, y2] = L.p(.1 + 1.25 * .62, .8, 30 + 1.25 * 26);
  const ben = (u, v) => L.b(u, v, 0, .12, .12, 16, F.sort) + L.b(u + .01, v + .01, 0, .1, .1, 2, F.gull);
  return ben(.16, .3) + ben(1.66, .62) + L.fl([[1.9, .9, 18], [1.8, .55, 18], [1.8, .55, 30], [1.9, .9, 30]], mork(sv, .7)) + L.fl([[1.9, 1.45, 18], [1.9, .9, 18], [1.9, .9, 30], [1.9, 1.45, 30]], mork(sv, .76))
    + L.fl([[.1, 1.45, 18], [1.9, 1.45, 18], [1.9, 1.45, 30], [.1, 1.45, 30]], mork(sv, .9))
    + L.fl(topp.map(([u, v]) => [u, v, 30]), sv) + L.fl([[.22, 1.3], [1.78, 1.3], [1.78, .92], [1.7, .62], [1.45, .42], [1.1, .32], [.22, .32]].map(([u, v]) => [u, v, 30.2]), '#B98F3A', 1.2) + [.5, .7, .9, 1.1, 1.3, 1.5].map((u) => { const [p1, q1] = L.p(u, .4 + Math.max(0, u - 1.1) * .5, 30.4), [p2, q2] = L.p(u, 1.28, 30.4); return `<path d="M${p1} ${q1}L${p2} ${q2}" stroke="${B}" stroke-width=".7" opacity=".55"/>`; }).join('')
    + L.fl(lokk, '#34333A') + `<path d="M${x1} ${y1}L${x2} ${y2}" ${st(1.8)}/>`
    + L.b(.92, 1.34, 0, .16, .1, 18, F.sort) + [.9, .97, 1.04].map((u) => L.b(u, 1.46, 0, .045, .12, 1.6, F.gull)).join('')
    + L.b(.1, 1.45, 18, 1.8, .32, 7, F.sort) + L.fl([[.16, 1.5, 25.2], [1.84, 1.5, 25.2], [1.84, 1.72, 25.2], [.16, 1.72, 25.2]], '#ffffff', 1.2) + Array.from({ length: 22 }, (_, i) => i % 7 === 2 || i % 7 === 6 ? '' : L.fl([[.2 + i * .075, 1.5, 25.4], [.245 + i * .075, 1.5, 25.4], [.245 + i * .075, 1.63, 25.4], [.2 + i * .075, 1.63, 25.4]], F.sort, 0)).join('')
    + L.b(.1, 1.45, 25, .07, .32, 4, F.sort) + L.b(1.83, 1.45, 25, .07, .32, 4, F.sort)
    + L.fl([[.62, 1.44, 30.4], [1.38, 1.44, 30.4], [1.38, 1.36, 45], [.62, 1.36, 45]], sv) + L.fl([[.76, 1.445, 33], [1.24, 1.445, 33], [1.24, 1.375, 43.4], [.76, 1.375, 43.4]], '#ffffff', 1)
    + L.b(.62, 1.82, 0, .08, .14, 9, F.sort) + L.b(1.3, 1.82, 0, .08, .14, 9, F.sort) + L.b(.56, 1.8, 9, .88, .19, 4, '#7A1E24'); });
K('globus', 'Globusbar', 'old', 350, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5), y = b - 32, kart = '#D9BC84', land = '#9C7A45', tre = mork(F.eik, .75), bein = `M${a - 9} ${b - 3}q-1 -12 -8 -19M${a + 9} ${b - 3}q1 -12 8 -19M${a} ${b - 1}v-14`;
  return L.syl(.5, .5, 0, 11, 3, tre) + `<path d="${bein}" fill="none" stroke="${B}" stroke-width="5.4" stroke-linecap="round"/><path d="${bein}" fill="none" stroke="${tre}" stroke-width="2.8" stroke-linecap="round"/>`
    + `<g transform="rotate(-52 ${a - 16.5} ${y})"><path d="M${a - 16.5} ${y}a16.5 16.5 0 0 1 33 0z" fill="${kart}" ${st()}/><path d="M${a - 9} ${y - 3}q3 -8 9 -7q4 3 1 7zM${a + 5} ${y - 4}q4 -5 8 0q-3 3 -8 3z" fill="${land}"/><path d="M${a - 16} ${y}q16.5 -7 33 0" fill="none" stroke="${B}" stroke-width=".8" opacity=".45"/><circle cx="${a}" cy="${y - 17.6}" r="2" fill="${F.gull}" ${st(1)}/></g>`
    + `<path d="M${a - 16.5} ${y}a16.5 16.5 0 0 0 33 0z" fill="${kart}" ${st()}/><path d="M${a - 11} ${y + 3}q4 -3 8 1q2 6 -2 9q-6 -2 -6 -10zM${a + 2} ${y + 4}q6 -4 10 0q-2 7 -7 8z" fill="${land}"/><path d="M${a - 15} ${y + 6}q15 6 30 0M${a} ${y}v16.5" fill="none" stroke="${B}" stroke-width=".8" opacity=".4"/><path d="M${a + 6} ${y + 1}q6 8 3 13q5 -5 6 -13z" fill="${B}" opacity=".14"/>`
    + `<ellipse cx="${a}" cy="${y}" rx="16.5" ry="5" fill="#3A2A20" ${st(1.4)}/><rect x="${a - 8}" y="${y - 13}" width="5" height="13" rx="1.6" fill="${F.flaske}" ${st(1.2)}/><rect x="${a - 6.6}" y="${y - 18}" width="2.2" height="6" fill="${F.flaske}" ${st(1)}/><rect x="${a - 7.4}" y="${y - 8}" width="3.8" height="4" fill="${HVIT}"/><rect x="${a - 1}" y="${y - 10}" width="4.6" height="10.6" rx="1.6" fill="#B5651D" ${st(1.2)}/><rect x="${a + .2}" y="${y - 14}" width="2.2" height="5" fill="#B5651D" ${st(1)}/><path d="M${a + 6} ${y - 7}h5l-1 7.4h-3z" fill="#DDF1F7" ${st(1)}/>`
    + `<path d="M${a - 16.5} ${y}a16.5 5 0 0 0 33 0" fill="none" stroke="${B}" stroke-width="4.4"/><path d="M${a - 16.5} ${y}a16.5 5 0 0 0 33 0" fill="none" stroke="${F.gull}" stroke-width="2.2"/>`; });
K('gulvur', 'Gulvur', 'old', 420, 0, 1, 1, (L) => { const tre = mork(F.eik, .7), sv = (Math.sin(L.t * 3) * 13).toFixed(1), [a, b] = L.p(.5, .47, 84);
  return L.b(.2, .24, 0, .6, .46, 10, mork(tre, .85)) + L.f(.2, .7, 0, `<rect x="3" y="-8" width="13.2" height="6" fill="none" ${st(.9)} opacity=".6"/>`)
    + L.b(.25, .27, 10, .5, .4, 48, tre) + L.f(.25, .67, 10, `<path d="M3 -3v-36q5 -6 10 0v36z" fill="#2A1C12" ${st(1.2)}/><path d="M5.6 -40v20M10.4 -40v15" stroke="${F.gull}" stroke-width=".7"/><rect x="4.4" y="-21" width="2.4" height="6" rx="1" fill="${F.gull}" ${st(.7)}/><rect x="9.2" y="-26" width="2.4" height="6" rx="1" fill="${F.gull}" ${st(.7)}/><g transform="rotate(${sv} 8 -40)"><path d="M8 -40v29" stroke="${F.gull}" stroke-width="1.2"/><circle cx="8" cy="-10" r="3.2" fill="${F.gull}" ${st(1)}/></g><path d="M4.4 -36q3.6 -3 7.2 0" fill="none" stroke="#fff" stroke-width=".8" opacity=".35"/>`)
    + L.b(.2, .24, 58, .6, .46, 22, tre) + L.f(.2, .7, 58, `<rect x="2" y="-20" width="15.2" height="18" fill="${mork(tre, .7)}" ${st(.9)}/><circle cx="9.6" cy="-11" r="7" fill="${HVIT}" ${st(1.3)}/>` + Array.from({ length: 12 }, (_, i) => { const v = i * Math.PI / 6; return `<path d="M${(9.6 + Math.sin(v) * 5).toFixed(1)} ${(-11 - Math.cos(v) * 5).toFixed(1)}L${(9.6 + Math.sin(v) * 6.2).toFixed(1)} ${(-11 - Math.cos(v) * 6.2).toFixed(1)}" stroke="${B}" stroke-width="${i % 3 ? .6 : 1.1}"/>`; }).join('') + `<path d="M9.6 -11v-4.6M9.6 -11l3 1.8" ${st(1.1)}/><circle cx="9.6" cy="-11" r=".9" fill="${F.gull}"/>`)
    + L.b(.16, .2, 80, .68, .54, 4, mork(tre, .85)) + `<path d="M${a - 9} ${b + 1}q9 -11 18 0z" fill="${tre}" ${st(1.6)}/><circle cx="${a}" cy="${b - 7}" r="2.4" fill="${F.gull}" ${st(1)}/>`; });
K('fakkel', 'Fakkel', 'basseng', 50, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5), d = `M${a} ${b - 2}v-46`;
  return `<circle cx="${a}" cy="${b - 60}" r="${(19 + Math.sin(L.t * 7) * 2).toFixed(1)}" fill="${F.gul}" opacity=".2"/>` + L.syl(.5, .5, 0, 6.5, 4, '#D8B26A') + `<path d="${d}" stroke="${B}" stroke-width="5.6" stroke-linecap="round"/><path d="${d}" stroke="#C9A24B" stroke-width="3.2" stroke-linecap="round"/><path d="M${a - 1.8} ${b - 14}h3.6M${a - 1.8} ${b - 26}h3.6M${a - 1.8} ${b - 38}h3.6" stroke="${B}" stroke-width="1" opacity=".6"/><path d="M${a - 6.4} ${b - 54}l1.8 9h9.2l1.8 -9z" fill="${F.eik}" ${st(1.6)}/><path d="M${a - 5.6} ${b - 51}h11.2M${a - 5} ${b - 48}h10M${a - 2.4} ${b - 54}l1 9M${a + 2.4} ${b - 54}l-1 9" stroke="${B}" stroke-width=".8" opacity=".55"/><ellipse cx="${a}" cy="${b - 54}" rx="6.6" ry="2.4" fill="#3A2A20" ${st(1.3)}/><g transform="translate(${a + .6} ${b - 54}) scale(1.25)">${flamme(L.t)}</g>`; });
K('bonsai', 'Bonsai', 'japan', 220, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 16), gr = '#3E9E62', pute = (x, y, rx, ry, n, rr) => `<path d="${skyR(x, y, rx, ry, n, rr)}" fill="${gr}" ${st()}/><path d="${skyR(x - rx * .2, y + ry * .25, rx * .55, ry * .5, 6, rr * .7)}" fill="${B}" opacity=".12"/><circle cx="${x + rx * .3}" cy="${y - ry * .3}" r="1.2" fill="#5DBB63"/><circle cx="${x - rx * .1}" cy="${y - ry * .5}" r="1" fill="#5DBB63"/>`;
  return L.b(.1, .18, 0, .8, .64, 3, mork(F.eik, .7)) + L.b(.2, .28, 3, .6, .44, 9, F.marine) + L.f(.2, .72, 3, `<path d="M3 -4.6h13.2" stroke="${F.gull}" stroke-width="1.1"/>`) + L.b(.17, .25, 12, .66, .5, 2.6, mork(F.marine, 1.3)) + L.fl([[.21, .29, 14.8], [.79, .29, 14.8], [.79, .71, 14.8], [.21, .71, 14.8]], '#5A3A26', 1.2) + L.fl(ring(10, .36, .56, .12, .1).map(([u, v]) => [u, v, 15]), '#5DBB63', 1)
    + `<path d="M${a - 4.5} ${b}q-6 -1 -8 2M${a + 4} ${b}q5 -1 7 2" fill="none" ${st(2.4)}/><path d="M${a - 4.6} ${b}q0 -6 -5 -10q-6 -6 0 -13q5 -5 3 -11l4.6 -1.4q3 8 -3 13.4q-4 5 2 9q5.6 5 5 13z" fill="${F.brun}" ${st()}/><path d="M${a - 2} ${b - 3}q0 -5 -4 -9M${a - 5} ${b - 22}q4 -4 3 -9" fill="none" stroke="${B}" stroke-width=".9" opacity=".45"/><path d="M${a - 2} ${b - 19}q8 0 12 -5" fill="none" stroke="${B}" stroke-width="5.4" stroke-linecap="round"/><path d="M${a - 2} ${b - 19}q8 0 12 -5" fill="none" stroke="${F.brun}" stroke-width="2.8" stroke-linecap="round"/>`
    + pute(a - 12, b - 36, 12, 6.5, 9, 4.4) + pute(a + 12, b - 27, 10.5, 5.6, 8, 4.2) + pute(a + 1, b - 46, 10, 5.6, 8, 4) + pute(a - 15, b - 20, 6.5, 3.8, 6, 3.4); });
K('koi', 'Koidam', 'japan', 650, 1, 2, 2, (L) => { const fisk = (fase, rad, f, flekk, fart) => { const v = L.t * fart + fase, pos = (w) => L.p(1 + Math.cos(w) * rad, 1.02 + Math.sin(w) * rad * .9), [x, y] = pos(v), [x2, y2] = pos(v + .12 * Math.sign(fart)), ang = Math.atan2(y2 - y, x2 - x) * 180 / Math.PI, hale = (Math.sin(L.t * 7 + fase) * 14).toFixed(1);
    return `<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)}) rotate(${ang.toFixed(1)}) scale(1 .72)"><path d="M-6 0l-6 -4q1.6 4 0 8z" fill="${f}" ${st(1)} transform="rotate(${hale} -6 0)"/><path d="M-7 0q4 -4.6 9 -2.6q4 1.4 5.4 2.6q-1.4 1.2 -5.4 2.6q-5 2 -9 -2.6z" fill="${f}" ${st(1.1)}/><path d="M-3 -2q2 -1 4 0l-1 3q-2 1 -3 -3z" fill="${flekk}"/><circle cx="4.6" cy="-.8" r=".7" fill="${B}"/></g>`; };
  const blad = (u, v, rot) => { const [x, y] = L.p(u, v); return `<g transform="translate(${x} ${y}) scale(1 .55) rotate(${rot})"><path d="M0 0L7 -2A7.3 7.3 0 1 0 7 2z" fill="#3E9E62" ${st(1.3)}/><path d="M0 0l-6 0M0 0l-3 -5M0 0l-3 5" stroke="${B}" stroke-width=".7" opacity=".4"/></g>`; };
  const [ra, rb] = L.p(.3, .34, 26), [da, db] = L.p(.52, .56), [sa, sb] = L.p(1.72, .46), [la, lb] = L.p(1.42, .66), dr = (L.t * 4.5 / Math.PI) % 1;
  return L.fl(ring(22, 1, 1, .84, .84), F.vann, 1.6) + L.fl(ring(22, 1.04, 1.04, .62, .62), mork(F.vann, .86), 0)
    + [0, 1].map((i) => { const t = (L.t * 1.5 / Math.PI + i * .5) % 1, [x, y] = L.p(.52 + i * .7, .56 + i * .6); return `<ellipse cx="${x}" cy="${y}" rx="${(3 + t * 9).toFixed(1)}" ry="${(1.5 + t * 4.5).toFixed(1)}" fill="none" stroke="#fff" stroke-width="1" opacity="${(.7 * (1 - t)).toFixed(2)}"/>`; }).join('')
    + fisk(0, .46, F.rust, '#fff', 1) + fisk(2.2, .3, '#ffffff', F.rust, -1) + fisk(4.3, .52, F.gull, F.rust, 1)
    + blad(1.42, .66, 20) + blad(1.2, 1.5, 140) + blad(.62, 1.36, 250) + `<path d="M${la - 3} ${lb - 1}q-3 -5 0 -7q1 3 3 4q0 -4 2 -6q2 2 2 6q2 -1 3 -4q3 2 0 7z" fill="${F.rosa}" ${st(1)}/><circle cx="${la + 2}" cy="${lb - 2}" r="1.2" fill="${F.gul}"/>`
    + ring(15, 1, 1, .93, .93).map(([u, v], i) => { const [x, y] = L.p(u, v, 2); return `<ellipse cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" rx="${7 + (i % 3)}" ry="${4.2 + (i % 2) * .8}" fill="${mork(F.stein, [1, 1.14, .88][i % 3])}" ${st(1.6)}/>`; }).join('')
    + L.syl(.3, .34, 0, 2.6, 26, '#8FAF4E', 1.4) + `<path d="M${ra - 2.6} ${rb + 9}h5.2M${ra - 2.6} ${rb + 18}h5.2" stroke="${B}" stroke-width=".9" opacity=".6"/><path d="M${ra - 3} ${rb - 4}L${ra + 13} ${rb + 5}" stroke="${B}" stroke-width="6" stroke-linecap="round"/><path d="M${ra - 3} ${rb - 4}L${ra + 13} ${rb + 5}" stroke="#A9C45F" stroke-width="3.4" stroke-linecap="round"/><path d="M${ra + 13} ${rb + 6}L${da} ${db}" stroke="#fff" stroke-width="1.6" stroke-dasharray="4 4" stroke-dashoffset="${(-dr * 8).toFixed(1)}" opacity=".85"/>`
    + [0, 1, 2].map((i) => `<path d="M${sa + i * 3 - 3} ${sb}q${i - 1} -14 ${i * 2 - 2} -${22 + i * 3}" fill="none" stroke="${B}" stroke-width="3" stroke-linecap="round"/><path d="M${sa + i * 3 - 3} ${sb}q${i - 1} -14 ${i * 2 - 2} -${22 + i * 3}" fill="none" stroke="#5DBB63" stroke-width="1.5" stroke-linecap="round"/><rect x="${sa + i * 5 - 6.4}" y="${sb - 30 - i * 3}" width="2.8" height="7" rx="1.4" fill="${F.brun}" ${st(.9)}/>`).join(''); });
VK('fakkelv', 'Veggfakkel', 'old', 90, 0, 1, (W) => { const [x1, y1] = W.p(.5, 58, 0), [x2, y2] = W.p(.5, 55, .2), arm = `M${x1} ${y1}L${x2} ${y2}`;
  return W.f(.5, 62, `<rect x="-3.6" y="-9" width="7.2" height="13" rx="1.6" fill="#3A3A44" ${st(1.3)}/><circle cy="-6" r="1" fill="${F.graa}"/><circle cy="1" r="1" fill="${F.graa}"/>`) + `<path d="${arm}" stroke="${B}" stroke-width="5" stroke-linecap="round"/><path d="${arm}" stroke="#3A3A44" stroke-width="2.6" stroke-linecap="round"/>`
    + W.s(.5, 56, .2, `<path d="M-2.4 11l.8 -19h3.2l.8 19z" fill="${F.brun}" ${st(1.4)}/><path d="M-3.6 0h7.2" stroke="${B}" stroke-width="3.4"/><path d="M-3.2 0h6.4" stroke="#8B939E" stroke-width="1.6"/><rect x="-4.4" y="-14" width="8.8" height="6.6" rx="2" fill="#D8B26A" ${st(1.3)}/><path d="M-3.6 -12l7.2 3M3.6 -12l-7.2 3" stroke="${B}" stroke-width=".8" opacity=".5"/><g transform="translate(.6 -14) scale(1.1)">${flamme(tid)}</g>`); }, { ut: .22, hoyt: 1 });
VK('gjokur', 'Gjøkur', 'hytte', 180, 0, 1, (W) => { const sv = (Math.sin(tid * 4) * 14).toFixed(1), t = tid % (2 * Math.PI), ute = t < 1.6 ? Math.sin(t / 1.6 * Math.PI) : 0, tre = '#8A5A33', mk = mork(tre, .72), kongle = (x, len) => `<path d="M${x} 0v${len}" stroke="${F.gull}" stroke-width=".9" stroke-dasharray="1.4 1"/><path d="M${x - 2.4} ${len}q2.4 -3 4.8 0q.6 5 -2.4 8q-3 -3 -2.4 -8z" fill="${mk}" ${st(1)}/><path d="M${x - 2} ${len + 2.4}h4M${x - 1.6} ${len + 4.6}h3.2" stroke="${B}" stroke-width=".6" opacity=".6"/>`;
  return W.s(.5, 62, .05, kongle(-5, 15) + kongle(5, 21) + `<g transform="rotate(${sv})"><path d="M0 0v13" ${st(1.3)}/><path d="M0 12q-4 4 0 9q4 -5 0 -9z" fill="${F.gronn}" ${st(1)}/></g>`)
    + W.s(.5, 62, .08, `<path d="M-11 0v-20l11 -10 11 10v20z" fill="${tre}" ${st(1.8)}/><path d="M-11 -6.6h22M-11 -13.2h22" stroke="${B}" stroke-width=".7" opacity=".35"/><path d="M-14.6 -17.4l14.6 -13.4 14.6 13.4" fill="none" stroke="${B}" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/><path d="M-14.6 -17.4l14.6 -13.4 14.6 13.4" fill="none" stroke="${F.rod}" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/><path d="M-10.6 -21l2 1.6M-6.6 -24.6l2 1.6M6.6 -24.6l-2 1.6M10.6 -21l-2 1.6" stroke="${B}" stroke-width=".8" opacity=".5"/><path d="M0 -36l-3 4h6z" fill="${F.gull}" ${st(1)}/>`
      + `<rect x="-3" y="-25.4" width="6" height="6" rx="1" fill="#2A1C12" ${st(1)}/><g transform="translate(${(ute * 1.5).toFixed(1)} ${(ute * 2.4).toFixed(1)})" opacity="${ute > .05 ? 1 : 0}"><ellipse cx="0" cy="-22.2" rx="2.6" ry="2.2" fill="${F.bla}" ${st(.9)}/><path d="M2.2 -22.6l2.6 .8 -2.6 .8z" fill="${F.gul}" ${st(.6)}/><circle cx=".8" cy="-23" r=".5" fill="${B}"/></g>`
      + `<circle cy="-9.6" r="6.6" fill="${HVIT}" ${st(1.3)}/>` + Array.from({ length: 12 }, (_, i) => { const v = i * Math.PI / 6; return `<circle cx="${(Math.sin(v) * 5).toFixed(1)}" cy="${(-9.6 - Math.cos(v) * 5).toFixed(1)}" r="${i % 3 ? .4 : .75}" fill="${B}"/>`; }).join('') + `<path d="M0 -9.6v-4M0 -9.6l2.8 1.6" ${st(1.1)}/><circle cy="-9.6" r=".8" fill="${F.rod}"/><path d="M-9.4 -1.4q2.4 -3 4.6 0q2.4 -3 4.8 0q2.4 -3 4.8 0q2.2 -3 4.6 0" fill="none" stroke="${F.gronn}" stroke-width="1.6" stroke-linecap="round"/>`); }, { ut: .16, hoyt: 1 });
VK('elg', 'Elghode', 'hytte', 300, 0, 1, (W) => { const horn = '#E3CFA4', pels = '#7A4A2A', gevir = 'M-3 -7q-4 -4 -9 -5q-10 0 -15 -7q-2 -5 -1 -10q2 1 3 5q0 -7 2 -11q2 3 3 9q1 -7 4 -11q2 4 2 10q2 -5 5 -8q1 5 0 10q6 2 9 8z';
  return W.f(.16, 48, `<path d="M0 -3v-30q10.9 -9 21.8 0v30q-10.9 9 -21.8 0z" fill="${F.eik}" ${st(1.8)}/><path d="M2.6 -5v-26q8.3 -6.4 16.6 0v26q-8.3 6.4 -16.6 0z" fill="none" stroke="${B}" stroke-width=".9" opacity=".4"/>`)
    + W.s(.5, 76, .12, `<path d="M-9 6q-5 -8 -1 -16h20q4 8 -1 16z" fill="${mork(pels, .8)}" ${st()}/><path d="${gevir}" fill="${horn}" ${st(1.5)}/><g transform="scale(-1 1) translate(-2 0)"><path d="${gevir}" fill="${horn}" ${st(1.5)}/></g><path d="M-8 -6l-9 -4 4 9zM10 -6l9 -4 -4 9z" fill="${pels}" ${st(1.4)}/><path d="M-13.6 -6.4l2.6 3.6M15.6 -6.4l-2.6 3.6" stroke="${F.rosa}" stroke-width="1.4" stroke-linecap="round"/><path d="M10 -9q-9 -5 -18 0l-3 9q-4 9 -3 17q0 7 6 8h9q6 -1 7 -8q1 -8 0 -15z" fill="${pels}" ${st()}/><path d="M6 -6q3 8 2 15l-1 9q2 -3 2.6 -9q.6 -8 -.6 -15z" fill="${B}" opacity=".16"/><path d="M-12 20q0 6 6 7h9q5 -1 6 -7q-10 -5 -21 0z" fill="#C9A27A" ${st(1.4)}/><ellipse cx="-6" cy="22.6" rx="1.5" ry="1.1" fill="${B}"/><ellipse cx="2" cy="22.8" rx="1.5" ry="1.1" fill="${B}"/><path d="M-5 26q3 1.6 6 0" fill="none" ${st(1)}/><circle cx="-6" cy="3" r="2" fill="#fff" ${st(.9)}/><circle cx="6" cy="2" r="2" fill="#fff" ${st(.9)}/><circle cx="-5.6" cy="3.2" r="1" fill="${B}"/><circle cx="6.4" cy="2.2" r="1" fill="${B}"/>`); }, { ut: .35, hoyt: 1 });


// --- Runde 11: flere detaljer på de enkleste møblene ---
K('hoyttaler', 'Høyttaler', 'vors', 90, 0, 1, 1, (L) => { const p = (5 + Math.sin(L.t * 9) * .6).toFixed(1);
  return [[.2, .24], [.7, .24], [.2, .66], [.7, .66]].map(([a, b]) => L.b(a, b, 0, .1, .1, 3, F.graa)).join('') + L.b(.17, .2, 3, .66, .6, 52, F.sort)
    + L.f(.17, .8, 3, `<rect x="2" y="-49" width="17" height="45" rx="2" fill="#2E2D35" ${st(1.2)}/><circle cx="10.5" cy="-40" r="4.4" fill="#4A4954" ${st(1.2)}/><circle cx="10.5" cy="-40" r="1.8" fill="${F.graa}"/><circle cx="10.5" cy="-22" r="7.8" fill="#4A4954" ${st(1.4)}/><circle cx="10.5" cy="-22" r="${p}" fill="${F.graa}" ${st(1)}/><circle cx="10.5" cy="-22" r="2" fill="${B}"/><ellipse cx="10.5" cy="-8.5" rx="4" ry="1.8" fill="${B}"/>` + [[3.6, -47.4], [17.4, -47.4], [3.6, -5.6], [17.4, -5.6]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r=".8" fill="${F.graa}"/>`).join('') + `<circle cx="17" cy="-33" r="1" fill="${F.mint}"/>`)
    + L.syl(.36, .42, 55, 3.4, 2, F.graa, 1.2) + L.syl(.62, .42, 55, 3.4, 2, F.rust, 1.2); });
K('lampe', 'Gulvlampe', 'vors', 40, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5);
  return `<circle cx="${a}" cy="${b - 70}" r="30" fill="${F.gul}" opacity=".28"/><ellipse cx="${a}" cy="${b}" rx="10" ry="5" fill="${F.sort}" ${st()}/><ellipse cx="${a}" cy="${b - 2.4}" rx="6" ry="3" fill="#3A3A44" ${st(1.4)}/><path d="M${a} ${b - 3}v-58" stroke="${B}" stroke-width="4.6" stroke-linecap="round"/><path d="M${a} ${b - 3}v-58" stroke="${F.gull}" stroke-width="2.2" stroke-linecap="round"/><rect x="${a - 2.8}" y="${b - 36}" width="5.6" height="4" rx="1" fill="${F.gull}" ${st(1)}/>`
    + `<path d="M${a - 9} ${b - 84}h18l6 24h-30z" fill="${F.gul}" ${st()}/><path d="M${a - 14.2} ${b - 64}h28.4M${a - 10.2} ${b - 80}h20.4" stroke="${F.rust}" stroke-width="2"/>` + [0, 1, 2, 3, 4, 5, 6].map((i) => `<path d="M${a - 12.9 + i * 4.3} ${b - 60}v3.4" ${st(1.2)}/>`).join('') + `<path d="M${a + 6} ${b - 60}v10" ${st(1)}/><circle cx="${a + 6}" cy="${b - 49}" r="1.5" fill="${F.gull}" ${st(.8)}/>`; });
K('sekk', 'Saccosekk', 'vors', 70, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5);
  return `<path d="M${a - 22} ${b - 2}q-3-19 11-23q11-5 22 0q14 4 11 23q-2 9-22 9t-22-9z" fill="${F.bla}" ${st()}/><path d="M${a + 9} ${b - 23}q12 5 10 20q-2 7-11 8q6-13 1-28z" fill="${B}" opacity=".15"/><path d="M${a - 11} ${b - 16}q11 6 22 0" fill="none" ${st(1.5)}/>`
    + `<path d="M${a} ${b - 27}q-2 14 -1 33M${a - 19} ${b - 7}q19 9 38 0" fill="none" stroke="${B}" stroke-width="1" opacity=".32"/><path d="M${a - 15} ${b - 13}q2 -7 8 -9" fill="none" stroke="#fff" stroke-width="2.4" stroke-linecap="round" opacity=".5"/><path d="M${a - 3} ${b - 26.4}q3 -5 6 0z" fill="${mork(F.bla, .8)}" ${st(1.3)}/><rect x="${a + 12}" y="${b - 1}" width="5" height="4" fill="${HVIT}" ${st(.9)}/>`; }, { sete: [[0, 0]], fri: 1, loft: 9 });
K('kjoleskap', 'Kjøleskap', 'vors', 150, 0, 1, 1, (L) => [[.12, .2], [.76, .2], [.12, .66], [.76, .66]].map(([a, b]) => L.b(a, b, 0, .1, .1, 2, F.sort)).join('') + L.b(.08, .15, 2, .84, .65, 66, F.mint)
  + L.f(.08, .8, 2, `<path d="M0 -44h26.9" ${st(1.6)}/><rect x="2" y="-64" width="22.9" height="18" rx="2" fill="none" stroke="${B}" stroke-width=".8" opacity=".35"/><rect x="2" y="-42" width="22.9" height="39" rx="2" fill="none" stroke="${B}" stroke-width=".8" opacity=".35"/><rect x="3.6" y="-58" width="2.6" height="10" rx="1.3" fill="#E9E4DC" ${st(1)}/><rect x="3.6" y="-39" width="2.6" height="14" rx="1.3" fill="#E9E4DC" ${st(1)}/><rect x="14.6" y="-61.4" width="8" height="3" rx="1.5" fill="${F.gull}" ${st(.7)}/><rect x="12" y="-34" width="8" height="9.4" fill="#fff" ${st(.8)} transform="rotate(-6 16 -29)"/><path d="M13.6 -31h5M13.6 -29h5M13.6 -27h3" stroke="${B}" stroke-width=".6"/><circle cx="16" cy="-35" r="1.5" fill="${F.rod}" ${st(.7)}/><circle cx="20.4" cy="-17" r="1.6" fill="${F.gul}" ${st(.7)}/><rect x="10.6" y="-15" width="3.4" height="3.4" fill="${F.bla}" ${st(.7)}/>`)
  + L.b(.56, .26, 68, .28, .34, 5, F.eik) + L.syl(.28, .42, 68, 3.2, 7.4, F.rod, 1.2) + L.syl(.42, .58, 68, 3.2, 7.4, F.gul, 1.2));
K('kubbe', 'Kubbestol', 'hytte', 20, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 13);
  return L.syl(.5, .5, 0, 11, 13, '#8A5A33') + `<path d="M${a - 7} ${b + 4.6}v8M${a - 2} ${b + 6}v8M${a + 4} ${b + 6}v7M${a + 8} ${b + 4.4}v6" stroke="${B}" stroke-width="1" opacity=".4"/><ellipse cx="${a}" cy="${b}" rx="11" ry="5.5" fill="#E2B988" ${st()}/><ellipse cx="${a}" cy="${b}" rx="7.6" ry="3.8" fill="none" stroke="${F.brun}" stroke-width=".9"/><ellipse cx="${a}" cy="${b}" rx="4.6" ry="2.3" fill="none" stroke="${F.brun}" stroke-width=".9"/><ellipse cx="${a}" cy="${b}" rx="1.8" ry=".9" fill="${F.brun}"/><path d="M${a + 2} ${b + .6}l7 2.6" stroke="${F.brun}" stroke-width="1"/><path d="M${a + 9} ${b + 12}v-4" ${st(1.8)}/><path d="M${a + 5.4} ${b + 8}q3.6 -5.4 7.2 0z" fill="${F.rod}" ${st(1)}/><circle cx="${a + 8}" cy="${b + 6.4}" r=".7" fill="#fff"/>`; }, { sete: [[0, 0]], fri: 1, loft: 4 });
K('safe', 'Pengeskap', 'rik', 400, 0, 1, 1, (L) => [[.16, .22], [.74, .22], [.16, .66], [.74, .66]].map(([a, b]) => L.b(a, b, 0, .1, .1, 2, F.sort)).join('') + L.b(.12, .18, 2, .76, .62, 44, '#6F7680')
  + L.f(.12, .8, 2, `<rect x="2.4" y="-41" width="19.5" height="38" rx="1.5" fill="#8B939E" ${st(1.4)}/><rect x="4.4" y="-39" width="15.5" height="34" rx="1" fill="none" stroke="${B}" stroke-width=".7" opacity=".4"/><rect x=".8" y="-36" width="2.6" height="6" fill="#565C66" ${st(.8)}/><rect x=".8" y="-15" width="2.6" height="6" fill="#565C66" ${st(.8)}/><circle cx="9.6" cy="-28.6" r="5" fill="${F.gull}" ${st(1.2)}/>` + Array.from({ length: 8 }, (_, i) => { const v = i * Math.PI / 4; return `<path d="M${(9.6 + Math.sin(v) * 3.4).toFixed(1)} ${(-28.6 - Math.cos(v) * 3.4).toFixed(1)}L${(9.6 + Math.sin(v) * 4.6).toFixed(1)} ${(-28.6 - Math.cos(v) * 4.6).toFixed(1)}" stroke="${B}" stroke-width=".7"/>`; }).join('') + `<path d="M9.6 -28.6l2.4 -2.4" ${st(1.2)}/><circle cx="15.4" cy="-13.6" r="4.2" fill="none" stroke="${B}" stroke-width="2.8"/><circle cx="15.4" cy="-13.6" r="4.2" fill="none" stroke="#D9D9D9" stroke-width="1.2"/><path d="M11.2 -13.6h8.4M15.4 -17.8v8.4" ${st(1.1)}/><rect x="5.4" y="-9" width="5.6" height="2.6" fill="${F.gull}" ${st(.6)}/>` + [[5.6, -37.6], [18.6, -37.6], [18.6, -6.4]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r=".8" fill="#565C66"/>`).join(''))
  + L.b(.2, .3, 46, .3, .22, 4, '#7BC47F') + L.b(.31, .3, 46, .07, .22, 4.2, HVIT) + L.b(.58, .34, 46, .24, .13, 4, F.gull));
K('parasoll', 'Parasoll', 'basseng', 80, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5);
  return L.syl(.5, .5, 0, 9, 5, F.graa) + `<path d="M${a} ${b - 5}v-72" stroke="${B}" stroke-width="4.4" stroke-linecap="round"/><path d="M${a} ${b - 5}v-72" stroke="#fff" stroke-width="2" stroke-linecap="round"/><ellipse cx="${a}" cy="${b - 28}" rx="13" ry="5.6" fill="${HVIT}" ${st(1.6)}/><path d="M${a + 4.6} ${b - 37}h5.4l-1 7.4h-3.4z" fill="${F.rust}" ${st(1)}/><path d="M${a + 8} ${b - 37}l2.4 -5" ${st(.9)}/><rect x="${a - 1}" y="${b - 52}" width="5.4" height="3" fill="${F.graa}" ${st(.9)}/>`
    + `<path d="M${a - 36} ${b - 66}q36 -38 72 0q-9 -6 -18 0q-9 -6 -18 0q-9 -6 -18 0q-9 -6 -18 0z" fill="${F.rust}" ${st()}/><path d="M${a - 18} ${b - 66}q5 -22 18 -19q-2 9 0 19q-9 -6 -18 0zM${a + 18} ${b - 66}q9 -6 18 0q-12 -16 -30 -18q10 6 12 18z" fill="${HVIT}"/><path d="M${a} ${b - 85}L${a - 18} ${b - 66}M${a} ${b - 85}V${b - 66}M${a} ${b - 85}L${a + 18} ${b - 66}" stroke="${B}" stroke-width="1" opacity=".4"/><path d="M${a - 36} ${b - 66}q36 -38 72 0q-9 -6 -18 0q-9 -6 -18 0q-9 -6 -18 0q-9 -6 -18 0z" fill="none" ${st()}/><circle cx="${a}" cy="${b - 87}" r="2.4" fill="${F.gull}" ${st(1.2)}/>`; });
K('arkade', 'Arkademaskin', 'fest', 500, 0, 1, 1, (L) => { const bl = Math.floor(L.t * 9 / Math.PI) % 2, [ja, jb] = L.p(.34, .87, 34), sx = (10 + Math.sin(L.t * 2) * 4.6).toFixed(1);
  return L.b(.15, .2, 0, .7, .6, 66, F.bla)
    + L.f(.15, .8, 0, `<rect x="1.6" y="-64.6" width="19.2" height="7.4" rx="1" fill="${F.gul}" ${st(1.2)}/>` + rett(L, 22.4, `<text x="11.2" y="-58.8" text-anchor="middle" font-size="5.4" font-weight="900" fill="${B}">SPILL</text>`) + `<rect x="2.6" y="-55" width="17.2" height="17" rx="1.5" fill="#10202E" ${st(1.4)}/>` + [0, 1, 2].map((i) => `<rect x="${5 + i * 4.2 + bl}" y="-52" width="2.6" height="2" fill="${F.mint}"/><rect x="${6 + i * 4.2 - bl}" y="-48.4" width="2.6" height="2" fill="${F.rust}"/>`).join('') + `<path d="M${sx} -40.4l1.6 -2.6 1.6 2.6z" fill="${F.gul}"/><rect x="${(+sx + 1.3).toFixed(1)}" y="${(-46 + ((L.t * 18 / Math.PI) % 3)).toFixed(1)}" width=".7" height="1.8" fill="#fff"/><rect x="7" y="-23" width="8.4" height="13" rx="1" fill="${F.sort}" ${st(1)}/><rect x="9" y="-20" width="1.4" height="4" fill="${F.gul}"/><rect x="12" y="-20" width="1.4" height="4" fill="${F.gul}"/><path d="M1.6 -5h19.2M1.6 -27h19.2" stroke="${F.gul}" stroke-width="1.4"/>`)
    + L.b(.15, .8, 30, .7, .13, 4, F.sort) + `<path d="M${ja} ${jb}v-6" ${st(1.8)}/><circle cx="${ja}" cy="${jb - 7}" r="2.4" fill="${F.rod}" ${st(1)}/>` + L.syl(.56, .87, 34, 1.7, 1, F.gul, .8) + L.syl(.7, .87, 34, 1.7, 1, F.mint, .8); });
K('hekk', 'Hekk', 'skille', 40, 0, 1, 1, (L) => { const lys = mork(F.gronn, 1.25), mk = mork(F.gronn, .8);
  return L.b(0, .22, 0, 1, .56, 24, F.gronn)
    + L.f(0, .78, 0, [[3, -18], [9, -12], [14, -20], [20, -14], [26, -19], [5, -6], [12, -5], [18, -8], [24, -5], [29, -11], [8, -17], [22, -21]].map(([x, y], i) => `<path d="M${x} ${y}q2 -3.4 4 0q-2 3.4 -4 0z" fill="${i % 3 ? lys : mk}"/>`).join('') + [[16, -14], [28, -4], [4, -12]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="2" fill="${F.rosa}" ${st(.7)}/><circle cx="${x}" cy="${y}" r=".7" fill="${F.gul}"/>`).join(''))
    + [[.15, .36], [.42, .5], [.68, .36], [.86, .62], [.3, .68], [.6, .66]].map(([u, v], i) => { const [x, y] = L.p(u, v, 24.4); return `<ellipse cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" rx="4.4" ry="2.2" fill="${i % 2 ? lys : mk}"/>`; }).join('')
    + (() => { const [x, y] = L.p(.5, .5, 24.4); return `<circle cx="${x}" cy="${y}" r="2.2" fill="${F.rosa}" ${st(.7)}/><circle cx="${x}" cy="${y}" r=".8" fill="${F.gul}"/>`; })(); });
K('gjerde', 'Stakitt', 'skille', 30, 0, 1, 1, (L) => { const [a, b] = L.p(.3, .8);
  return L.b(0, .4, 0, .12, .2, 30, HVIT) + L.b(-.01, .39, 30, .14, .22, 2.4, mork(HVIT, .88)) + L.b(.12, .46, 7, .76, .08, 4, HVIT) + L.b(.12, .46, 18, .76, .08, 4, HVIT)
    + [.19, .44, .69].map((u, i) => L.b(u, .52, 0, .14, .1, i % 2 ? 27 : 24, HVIT)).join('') + L.b(.88, .4, 0, .12, .2, 30, HVIT) + L.b(.87, .39, 30, .14, .22, 2.4, mork(HVIT, .88))
    + `<path d="M${a} ${b}v-8" stroke="${F.gronn}" stroke-width="1.6" stroke-linecap="round"/><path d="M${a} ${b - 4}q-4 -1 -4 -4" fill="none" stroke="${F.gronn}" stroke-width="1.4" stroke-linecap="round"/><circle cx="${a}" cy="${b - 9.4}" r="2.6" fill="${F.rod}" ${st(.9)}/><circle cx="${a}" cy="${b - 9.4}" r=".9" fill="${F.gul}"/>`; });
K('solseng', 'Solseng', 'basseng', 110, 0, 1, 2, (L) => [[.12, .12], [.76, .12], [.12, 1.76], [.76, 1.76]].map(([a, b]) => L.b(a, b, 0, .12, .12, 8, HVIT)).join('') + L.b(.1, .08, 8, .8, 1.84, 4, HVIT) + L.b(.1, .08, 12, .8, .2, 18, HVIT)
  + L.f(.1, .28, 12, `<path d="M3 -3v-13M8 -3v-13M13 -3v-13M18 -3v-13M23 -3v-13" stroke="${B}" stroke-width=".8" opacity=".35"/>`) + L.b(.16, .3, 12, .68, 1.55, 2, F.gul)
  + [.72, 1, 1.28].map((v) => L.fl([[.16, v, 14.2], [.84, v, 14.2], [.84, v + .1, 14.2], [.16, v + .1, 14.2]], '#fff', 0)).join('') + L.b(.22, .32, 14, .56, .22, 4, HVIT) + L.b(.2, 1.58, 14, .6, .18, 5, F.bla) + L.f(.2, 1.76, 14, `<path d="M4 -5v5M9 -5v5M14 -5v5" stroke="#fff" stroke-width="1.2"/>`)
  + L.f(.1, 1.92, 0, `<circle cx="4.4" cy="-4" r="3.6" fill="${F.graa}" ${st(1.2)}/><circle cx="4.4" cy="-4" r="1" fill="${B}"/><circle cx="21.2" cy="-4" r="3.6" fill="${F.graa}" ${st(1.2)}/><circle cx="21.2" cy="-4" r="1" fill="${B}"/>`), { sete: [[0, 1]], loft: 0 });


// --- Runde 12: rundt femti nye ting ---
const skuff = (xs, w) => xs.map((y) => `<rect x="2" y="${y}" width="${w}" height="7.4" rx="1" fill="none" ${st(.9)}/><circle cx="${2 + w / 2}" cy="${y + 3.7}" r="1.1" fill="${F.gull}" ${st(.6)}/>`).join('');
const VIN = '#7A1E24', GLASS = '#BFE6F2';
// Sofaer og stoler
K('kontorstol', 'Kontorstol', 'vors', 90, 0, 1, 1, (L) => [[.2, .5], [.8, .5], [.5, .24], [.5, .8]].map(([u, v]) => L.syl(u, v, 0, 2.2, 2, F.sort, 1)).join('') + L.syl(.5, .5, 2, 6, 1.6, F.graa, 1.2) + L.syl(.5, .5, 3, 2, 10, F.graa, 1.2)
  + L.b(.22, .2, 18, .56, .1, 28, F.sort) + L.f(.22, .3, 18, `<rect x="2.4" y="-25" width="13" height="20" rx="2" fill="#3A3A44" stroke="${B}" stroke-width=".8"/><path d="M4 -20h10M4 -15h10M4 -10h10" stroke="${B}" stroke-width=".6" opacity=".5"/>`)
  + L.b(.16, .36, 18, .07, .36, 7, F.graa) + L.b(.22, .28, 13, .56, .52, 5, F.bla) + L.b(.77, .36, 18, .07, .36, 7, F.graa), { sete: [[0, 0]], loft: 6 });
K('gyngestol', 'Gyngestol', 'hytte', 130, 0, 1, 1, (L) => { const g = Math.sin(L.t * 2) * 1.2;
  return L.b(.18, .06, 0, .08, .9, 3, F.brun) + L.b(.74, .06, 0, .08, .9, 3, F.brun) + [[.2, .26], [.72, .26], [.2, .74], [.72, .74]].map(([u, v]) => L.b(u, v, 3, .08, .08, 10 + g, F.eik)).join('')
    + L.b(.2, .22, 13, .6, .08, 34, F.eik) + L.f(.2, .3, 17, `<path d="M4.8 -3v-25M9.6 -3v-25M14.4 -3v-25" stroke="${B}" stroke-width="1.2" opacity=".5"/><path d="M1 -28q8.6 -5 17.2 0" fill="none" ${st(1.2)}/>`)
    + L.b(.16, .34, 20, .08, .46, 3, F.eik) + L.b(.2, .3, 13, .6, .5, 4, F.eik) + L.b(.24, .34, 17, .52, .42, 3, F.rod) + L.f(.24, .76, 17, `<path d="M3 -1.5h10.6" stroke="#fff" stroke-width=".9" stroke-dasharray="1.6 1.6"/>`) + L.b(.76, .34, 20, .08, .46, 3, F.eik); }, { sete: [[0, 0]], loft: 5, svai: (t) => [0, -Math.sin(t * 2) * 1.2] });
K('benk', 'Parkbenk', 'basseng', 100, 0, 2, 1, (L) => L.b(.12, .22, 12, .1, .08, 24, F.sort) + L.b(1.78, .22, 12, .1, .08, 24, F.sort) + L.b(.06, .22, 22, 1.88, .06, 5, F.eik) + L.b(.06, .22, 30, 1.88, .06, 5, F.eik)
  + L.b(.12, .3, 0, .1, .52, 12, F.sort) + [0, 1, 2].map((i) => L.b(.06, .3 + i * .18, 12, 1.88, .14, 3, F.eik)).join('') + L.b(1.78, .3, 0, .1, .52, 12, F.sort)
  + L.f(.06, .84, 12, `<circle cx="4" cy="-1.5" r=".8" fill="${B}"/><circle cx="56" cy="-1.5" r=".8" fill="${B}"/>`), { sete: [[0, 0], [1, 0]], loft: 2 });
K('kinostol', 'Kinoseter', 'fest', 220, 0, 2, 1, (L) => { const arm = (u) => L.b(u, .3, 8, .09, .52, 13, F.sort), stol = (i) => L.b(.08 + i, .2, 0, .84, .6, 8, F.sort) + L.b(.14 + i, .2, 8, .72, .16, 34, F.rod) + L.f(.14 + i, .36, 15, `<path d="M5.6 -4v-20M11.5 -4v-20M17.4 -4v-20" stroke="${B}" stroke-width=".9" opacity=".35"/><rect x="8" y="-30" width="7" height="3.4" rx="1" fill="${F.gull}" ${st(.6)}/>`) + L.b(.14 + i, .36, 8, .72, .46, 7, mork(F.rod, 1.1));
  return arm(.03) + stol(0) + arm(.955) + L.syl(1, .72, 21, 2.6, 5, HVIT, 1) + L.syl(1, .72, 26, 2.8, 1, F.rod, .8) + stol(1) + arm(1.88) + L.syl(1.925, .72, 21, 2.4, 4, F.gul, 1); }, { sete: [[0, 0], [1, 0]], loft: 3 });
K('eggstol', 'Hengende eggstol', 'rik', 380, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5), s = Math.sin(L.t) * 1.5, g = (x) => `<g transform="translate(${s.toFixed(1)} 0)">${x}</g>`;
  /* Egget henger i stativet. Forfra vender åpningen samme vei som den som sitter (o), og den nederste kanten ligger over beina.
     Bakfra ser du skallet, og det ligger over den som sitter. */
  const stativ = `<ellipse cx="${a}" cy="${b}" rx="19" ry="8.5" fill="${F.sort}" ${st()}/><path d="M${a - 18} ${b - 2}q-12 -96 21 -104" fill="none" stroke="${B}" stroke-width="5.4" stroke-linecap="round"/><path d="M${a - 18} ${b - 2}q-12 -96 21 -104" fill="none" stroke="${F.graa}" stroke-width="2.8" stroke-linecap="round"/>`;
  const X = a + 2, Y = b - 52, flett = `<path d="M${X - 19} ${Y - 14}q21 -9 42 0M${X - 22} ${Y}q24 -9 46 0M${X - 19} ${Y + 14}q21 -9 42 0M${X} ${Y - 37}v74M${X - 12} ${Y - 32}q-8 32 0 64M${X + 12} ${Y - 32}q8 32 0 64" fill="none" stroke="${B}" stroke-width=".8" opacity=".35"/>`;
  const skall = `<path d="M${X} ${Y - 52}v14" ${st(1.4)} stroke-dasharray="2 1.4"/><ellipse cx="${X}" cy="${Y}" rx="25" ry="39" fill="${F.beige}" ${st()}/>` + flett;
  if (L.bak) return stativ + L.foran(g(skall + `<path d="M${X - 25} ${Y}q25 12 50 0" fill="none" ${st(1.2)} opacity=".5"/>`));
  const o = L.rot ? 4 : -4, apen = `<ellipse cx="${X + o}" cy="${Y + 2}" rx="18" ry="31" fill="#5A3A26" ${st(1.4)}/><path d="M${X + o - 12} ${b - 26}q12 10 24 0q-2 -14 -12 -14t-12 14z" fill="${F.rosa}" ${st(1.3)}/>`;
  return stativ + g(skall + apen) + L.foran(g(`<path d="M${X - 23} ${Y + 12}A25 39 0 0 0 ${X + 23} ${Y + 12}L${X + o + 16} ${Y + 14}A18 31 0 0 1 ${X + o - 16} ${Y + 14}z" fill="${F.beige}" ${st()}/><path d="M${X - 13} ${Y + 27}q13 6 26 0" fill="none" stroke="${B}" stroke-width=".8" opacity=".35"/>`)); }, { sete: [[0, 0]], fri: 1, loft: 24, svai: (t) => [Math.sin(t) * 1.5, 0] });
K('sjeselong', 'Sjeselong', 'old', 340, 0, 2, 1, (L) => bordben(L, 2, 1, 6, F.gull) + L.b(.05, .18, 6, 1.9, .68, 8, VIN) + L.b(.05, .18, 14, 1.05, .14, 20, VIN) + L.f(.05, .32, 14, [0, 1, 2, 3, 4, 5].map((i) => `<circle cx="${5 + i * 5.2}" cy="${-7 - (i % 2) * 6}" r="1.2" fill="${F.gull}"/>`).join(''))
  + L.b(.05, .32, 14, .2, .54, 15, VIN) + L.b(.25, .32, 14, 1.68, .54, 4, mork(VIN, 1.25)) + L.b(.3, .42, 18, .32, .3, 7, F.gull) + L.f(.3, .72, 18, `<path d="M2 -3.5h6.4" stroke="${B}" stroke-width=".7" opacity=".5"/>`) + L.f(.05, .86, 6, `<path d="M1 -1h58.8" stroke="${F.gull}" stroke-width="1.4"/>`), { sete: [[0, 0], [1, 0]], loft: 2 });
// Bord
K('spisebord', 'Spisebord', 'vors', 160, 0, 2, 1, (L) => { const tall = (u, v) => { const [x, y] = L.p(u, v, 21.3); return `<ellipse cx="${x}" cy="${y}" rx="8" ry="4" fill="#fff" ${st(1)}/><ellipse cx="${x}" cy="${y}" rx="5" ry="2.5" fill="none" stroke="${B}" stroke-width=".6" opacity=".4"/><ellipse cx="${x - .6}" cy="${y - .6}" rx="3" ry="1.6" fill="${F.rust}"/><circle cx="${x + 2}" cy="${y + .4}" r="1.2" fill="${F.gronn}"/>`; }, [ca, cb] = L.p(1, .5, 31);
  return bordben(L, 2, 1, 17, F.eik) + L.b(.02, .04, 17, 1.96, .92, 4, F.eik) + L.fl([[.06, .38, 21.1], [1.94, .38, 21.1], [1.94, .62, 21.1], [.06, .62, 21.1]], F.rod, 1) + tall(.42, .5) + tall(1.58, .5)
    + L.syl(.74, .3, 21, 1.8, 5, '#DDF1F7', .9) + L.syl(1.3, .74, 21, 1.8, 5, '#DDF1F7', .9) + L.syl(1, .5, 21, 2.4, 2, F.gull, 1) + L.syl(1, .5, 23, 1.4, 8, HVIT, 1) + `<g transform="translate(${ca} ${cb}) scale(.5)">${flamme(L.t)}</g>`; });
K('skrivepult', 'Skrivepult', 'old', 240, 0, 2, 1, (L) => { const [la, lb] = L.p(.3, .36, 27.5), [qa, qb] = L.p(1.62, .42, 29), tre = mork(F.eik, .85);
  return L.b(.05, .1, 0, .5, .8, 22, tre) + L.f(.05, .9, 0, skuff([-19.6, -10], 12)) + L.b(1.45, .1, 0, .5, .8, 22, tre) + L.f(1.45, .9, 0, skuff([-19.6, -10], 12)) + L.b(0, .06, 22, 2, .88, 4, mork(F.eik, .7))
    + L.fl([[.6, .28, 26.2], [1.4, .28, 26.2], [1.4, .84, 26.2], [.6, .84, 26.2]], F.flaske, 1) + L.fl([[.8, .4, 26.4], [1.12, .4, 26.4], [1.12, .74, 26.4], [.8, .74, 26.4]], '#fff', .9) + L.fl([[.86, .46, 26.5], [1.06, .46, 26.5], [1.06, .48, 26.5], [.86, .48, 26.5]], B, 0, 'opacity=".5"') + L.fl([[.86, .54, 26.5], [1.06, .54, 26.5], [1.06, .56, 26.5], [.86, .56, 26.5]], B, 0, 'opacity=".5"')
    + L.syl(.3, .36, 26, 3.2, 1.5, F.gull, 1) + `<path d="M${la} ${lb}v-9" ${st(1.8)}/><path d="M${la - 8} ${lb - 9}q8 -8 16 0z" fill="${F.gronn}" ${st(1.3)}/><path d="M${la - 6} ${lb - 9}h12" stroke="${F.gul}" stroke-width="1.4"/>`
    + L.syl(1.62, .42, 26, 2.2, 3, F.sort, 1) + `<path d="M${qa} ${qb}q4 -9 9 -13q-1 8 -7 14z" fill="#fff" ${st(.9)}/>`; });
K('glassbord', 'Glassbord', 'rik', 200, 0, 1, 1, (L) => bordben(L, 1, 1, 13, F.graa) + L.fl([[.1, .1, 6], [.9, .1, 6], [.9, .9, 6], [.1, .9, 6]], '#D9D9D9', 1.2) + L.fl([[.03, .03, 14], [.97, .03, 14], [.97, .97, 14], [.03, .97, 14]], GLASS, 2, 'fill-opacity=".62"')
  + L.fl([[.12, .1, 14.2], [.3, .1, 14.2], [.14, .5, 14.2], [.06, .44, 14.2]], '#fff', 0, 'opacity=".6"') + L.fl([[.5, .3, 14.4], [.84, .3, 14.4], [.84, .7, 14.4], [.5, .7, 14.4]], F.rosa, 1) + L.fl([[.56, .36, 14.5], [.78, .36, 14.5], [.78, .5, 14.5], [.56, .5, 14.5]], F.gul, 0) + L.syl(.26, .68, 14, 2.6, 4, HVIT, 1));
K('pokerbord', 'Pokerbord', 'fest', 450, 0, 2, 1, (L) => { const kort = (u, v, f = '#fff') => L.fl([[u, v, 20.4], [u + .12, v, 20.4], [u + .12, v + .18, 20.4], [u, v + .18, 20.4]], f, .8);
  return bordben(L, 2, 1, 15, F.brun) + L.b(0, .02, 15, 2, .96, 5, F.brun) + L.fl([[.1, .1, 20.2], [1.9, .1, 20.2], [1.9, .9, 20.2], [.1, .9, 20.2]], F.flaske, 1.4) + L.fl([[.7, .3, 20.3], [1.3, .3, 20.3], [1.3, .7, 20.3], [.7, .7, 20.3]], 'none', 1, `stroke="${F.gull}" stroke-opacity=".7"`)
    + [.78, .92, 1.06].map((u) => kort(u, .42)).join('') + kort(1.2, .42, F.rod) + kort(.3, .2) + kort(.36, .26) + kort(1.52, .6) + kort(1.58, .66)
    + L.syl(.34, .66, 20, 2.4, 4.5, F.rod, .9) + L.syl(.5, .72, 20, 2.4, 3, F.bla, .9) + L.syl(.42, .84, 20, 2.4, 1.5, HVIT, .9) + L.syl(1.6, .3, 20, 2.4, 6, F.sort, .9) + L.syl(1.76, .36, 20, 2.4, 3, F.gul, .9) + L.syl(1, .8, 20, 1.8, 1, F.gull, .8); });
// Senger
K('nattbord', 'Nattbord', 'vors', 50, 0, 1, 1, (L) => { const [a, b] = L.p(.36, .58, 20), [la, lb] = L.p(.66, .4, 27);
  return L.b(.2, .24, 0, .6, .56, 20, F.eik) + L.f(.2, .8, 0, skuff([-18, -9.4], 15.2)) + L.syl(.66, .4, 20, 2.4, 7, F.graa, 1) + `<path d="M${la - 6} ${lb}l2 -9h8l2 9z" fill="${F.gul}" ${st(1.1)}/>`
    + `<circle cx="${a - 3}" cy="${b - 9.4}" r="1.5" fill="${F.gull}" ${st(.7)}/><circle cx="${a + 3}" cy="${b - 9.4}" r="1.5" fill="${F.gull}" ${st(.7)}/><circle cx="${a}" cy="${b - 5}" r="4.8" fill="${F.rod}" ${st(1.1)}/><circle cx="${a}" cy="${b - 5}" r="3.2" fill="#fff"/><path d="M${a} ${b - 5}v-2.4M${a} ${b - 5}l1.8 1" ${st(.8)}/>`; });
K('enkeltseng', 'Enkeltseng', 'vors', 150, 0, 1, 2, (L) => L.b(.05, .04, 0, .9, .12, 30, F.eik) + L.f(.05, .16, 9, `<rect x="3" y="-18" width="22.8" height="14" rx="1.5" fill="none" stroke="${B}" stroke-width=".8" opacity=".4"/>`) + L.b(.05, .16, 0, .9, 1.8, 9, F.eik) + L.b(.09, .16, 9, .82, 1.76, 7, HVIT)
  + L.b(.2, .22, 16, .6, .34, 4, '#fff') + L.b(.07, .7, 16, .86, 1.22, 3, F.gronn) + L.fl([[.07, .7, 19.2], [.93, .7, 19.2], [.93, .9, 19.2], [.07, .9, 19.2]], HVIT, 1.2) + [1.1, 1.4, 1.7].map((v) => L.fl([[.07, v, 19.2], [.93, v, 19.2], [.93, v + .06, 19.2], [.07, v + .06, 19.2]], mork(F.gronn, 1.25), 0)).join(''));
K('himmelseng', 'Himmelseng', 'rik', 900, 1, 2, 2, (L) => { const tre = '#5A3A26', stolpe = (u, v) => L.b(u, v, 0, .12, .12, 74, tre);
  return stolpe(.04, .04) + L.fl([[.1, .1, 14], [1.9, .1, 14], [1.9, .1, 74], [.1, .1, 74]], VIN, 1.4, 'fill-opacity=".55"') + L.fl([[.1, .1, 14], [.1, 1.9, 14], [.1, 1.9, 74], [.1, .1, 74]], VIN, 1.4, 'fill-opacity=".35"') + L.b(.06, .06, 0, 1.88, 1.88, 10, tre) + L.b(.14, .14, 10, 1.72, 1.72, 6, HVIT)
    + L.b(.24, .22, 16, .66, .38, 5, '#fff') + L.b(1.1, .22, 16, .66, .38, 5, '#fff') + L.b(.14, .72, 16, 1.72, 1.14, 3, VIN) + L.fl([[.14, .72, 19.2], [1.86, .72, 19.2], [1.86, .9, 19.2], [.14, .9, 19.2]], F.gull, 1.2) + L.b(.8, 1.3, 19, .4, .3, 5, F.gull)
    + stolpe(.04, 1.84) + stolpe(1.84, .04) + stolpe(1.84, 1.84) + L.b(0, 0, 74, 2, 2, 5, VIN) + L.f(0, 2, 74, `<path d="M0 0${'q5.33 8 10.67 0'.repeat(6)}z" fill="${F.gull}" ${st(1.2)}/>`) + L.syl(.1, 1.9, 79, 2.4, 3, F.gull, 1) + L.syl(1.9, 1.9, 79, 2.4, 3, F.gull, 1) + L.syl(1.9, .1, 79, 2.4, 3, F.gull, 1); });
K('futon', 'Futon', 'japan', 140, 0, 1, 2, (L) => L.b(.03, .03, 0, .94, 1.94, 3, mork(F.eik, .8)) + L.b(.08, .08, 3, .84, 1.84, 4, HVIT) + L.b(.2, .16, 7, .6, .3, 3, '#fff') + L.fl([[.2, .28, 10.2], [.8, .28, 10.2], [.8, .34, 10.2], [.2, .34, 10.2]], F.rod, 0)
  + L.b(.08, .66, 7, .84, 1.26, 2.6, F.marine) + L.fl([[.08, .66, 9.8], [.92, .66, 9.8], [.92, .82, 9.8], [.08, .82, 9.8]], HVIT, 1.2) + ring(5, .5, 1.36, .22, .36).map(([u, v]) => { const [x, y] = L.p(u, v, 9.9); return `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="2.4" fill="none" stroke="${F.gull}" stroke-width="1"/>`; }).join(''));
// Hyller og skap
K('kommode', 'Kommode', 'vors', 110, 0, 1, 1, (L) => { const [a, b] = L.p(.34, .5, 32), tre = '#C98B52';
  return [[.14, .22], [.76, .22], [.14, .7], [.76, .7]].map(([u, v]) => L.b(u, v, 0, .1, .1, 3, F.brun)).join('') + L.b(.12, .2, 3, .76, .6, 29, tre) + L.f(.12, .8, 3, skuff([-27, -18, -9], 20.3)) + L.b(.1, .18, 32, .8, .64, 2, mork(tre, .8))
    + `<path d="M${a} ${b - 8}q-5 -8 -6 -14M${a} ${b - 8}v-16M${a} ${b - 8}q5 -8 7 -12" fill="none" stroke="${F.gronn}" stroke-width="1.4"/><circle cx="${a - 6}" cy="${b - 23}" r="2.6" fill="${F.rosa}" ${st(.8)}/><circle cx="${a}" cy="${b - 26}" r="2.6" fill="${F.gul}" ${st(.8)}/><circle cx="${a + 7}" cy="${b - 21}" r="2.6" fill="${F.rust}" ${st(.8)}/><path d="M${a - 3} ${b}q-3 -5 0 -9h6q3 4 0 9z" fill="${F.bla}" ${st(1.2)}/>`
    + L.b(.58, .4, 34, .22, .05, 10, F.gull) + L.f(.58, .45, 34, `<rect x="1.2" y="-8.6" width="4.6" height="7" fill="#9BD3F0" ${st(.6)}/>`); });
K('klesskap', 'Klesskap', 'old', 260, 0, 1, 1, (L) => { const tre = mork(F.eik, .8);
  return L.b(.1, .2, 0, .8, .6, 68, tre) + L.f(.1, .8, 0, `<path d="M12.8 -3v-62" ${st(1.2)}/><rect x="2" y="-64" width="9.4" height="58" fill="none" stroke="${B}" stroke-width=".8" opacity=".4"/><rect x="3.6" y="-60" width="6.2" height="24" fill="none" stroke="${B}" stroke-width=".7" opacity=".35"/><rect x="3.6" y="-32" width="6.2" height="24" fill="none" stroke="${B}" stroke-width=".7" opacity=".35"/><rect x="14.6" y="-61" width="8.8" height="48" rx="1" fill="#CDEBF5" ${st(1)}/><path d="M16.4 -24l4.6 -30" stroke="#fff" stroke-width="1.4" opacity=".7"/><circle cx="10.6" cy="-34" r="1.1" fill="${F.gull}" ${st(.6)}/><circle cx="14.4" cy="-9" r="1.1" fill="${F.gull}" ${st(.6)}/>`)
    + L.b(.07, .17, 68, .86, .66, 3, mork(F.eik, .62)) + L.syl(.38, .5, 71, 6.4, 5, F.rosa, 1.2) + L.syl(.38, .5, 76, 6.8, 1.4, HVIT, 1) + L.b(.62, .36, 71, .22, .26, 4, F.brun); });
K('vinreol', 'Vinreol', 'rik', 350, 0, 1, 1, (L) => L.b(.14, .22, 0, .72, .56, 56, F.brun) + L.f(.14, .78, 0, `<rect x="2" y="-53" width="19" height="50" fill="#2A1C12" ${st(1.1)}/>` + [0, 1, 2, 3].map((r) => `<path d="M2 ${-5 - r * 12.4}h19" ${st(1)}/>` + [0, 1, 2].map((c) => (r + c) % 4 === 3 ? '' : `<circle cx="${5.4 + c * 6.2}" cy="${-9.6 - r * 12.4}" r="2.7" fill="${F.flaske}" ${st(.8)}/><circle cx="${5.4 + c * 6.2}" cy="${-9.6 - r * 12.4}" r="1.2" fill="${r % 2 ? F.gull : VIN}"/>`).join('')).join(''))
  + L.syl(.36, .5, 56, 2.8, 11, F.flaske, 1.1) + L.syl(.36, .5, 67, 1.1, 5, F.flaske, .9) + L.syl(.6, .42, 56, 1.4, 5, '#DDF1F7', .8) + L.syl(.6, .42, 61, 2.6, 3.4, VIN, .9) + L.syl(.7, .64, 56, 1.4, 5, '#DDF1F7', .8) + L.syl(.7, .64, 61, 2.6, 3.4, '#DDF1F7', .9));
// Lys og varme
K('kandelaber', 'Kandelaber', 'old', 220, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5), lys = (x, y, i) => `<rect x="${x - 1.8}" y="${y - 10}" width="3.6" height="10" fill="${HVIT}" ${st(1)}/><ellipse cx="${x}" cy="${y}" rx="3.4" ry="1.4" fill="${F.gull}" ${st(.9)}/><g transform="translate(${x + .4} ${y - 10}) scale(.55)">${flamme(L.t + i * 1.7)}</g>`;
  return `<circle cx="${a}" cy="${b - 62}" r="26" fill="${F.gul}" opacity="${(.16 + .04 * Math.sin(L.t * 6)).toFixed(2)}"/>` + L.syl(.5, .5, 0, 9, 3, F.gull) + L.syl(.5, .5, 3, 5, 2, F.gull, 1.4) + `<path d="M${a} ${b - 5}v-44" stroke="${B}" stroke-width="5" stroke-linecap="round"/><path d="M${a} ${b - 5}v-44" stroke="${F.gull}" stroke-width="2.6" stroke-linecap="round"/><ellipse cx="${a}" cy="${b - 22}" rx="4" ry="2.6" fill="${F.gull}" ${st(1.1)}/>`
    + `<path d="M${a} ${b - 40}q-14 4 -14 -8M${a} ${b - 40}q14 4 14 -8" fill="none" stroke="${B}" stroke-width="4.6" stroke-linecap="round"/><path d="M${a} ${b - 40}q-14 4 -14 -8M${a} ${b - 40}q14 4 14 -8" fill="none" stroke="${F.gull}" stroke-width="2.2" stroke-linecap="round"/>` + lys(a - 14, b - 48, 0) + lys(a, b - 51, 1) + lys(a + 14, b - 48, 2); });
K('papirlykt', 'Papirlykt', 'japan', 90, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5), gl = (.5 + .15 * Math.sin(L.t * 2)).toFixed(2);
  return `<circle cx="${a}" cy="${b - 32}" r="30" fill="${F.gul}" opacity=".18"/>` + [[.28, .32], [.66, .32], [.28, .66], [.66, .66]].map(([u, v]) => L.b(u, v, 0, .06, .06, 8, F.sort)).join('') + L.b(.26, .3, 8, .48, .44, 44, '#FFF3D6')
    + L.f(.26, .74, 8, `<rect x="1.4" y="-42" width="12.6" height="40" fill="${F.gul}" opacity="${gl}"/><path d="M0 -11h15.4M0 -22h15.4M0 -33h15.4M7.7 0v-44" stroke="${B}" stroke-width=".9" opacity=".55"/><circle cx="7.7" cy="-22" r="4.4" fill="${F.rod}" opacity=".85"/>`) + L.b(.22, .26, 52, .56, .52, 3, F.sort) + L.syl(.5, .52, 55, 2, 2.4, F.sort, 1); });
K('balpanne', 'Bålpanne', 'hytte', 160, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5);
  return `<circle cx="${a}" cy="${b - 28}" r="${(24 + Math.sin(L.t * 7) * 2).toFixed(1)}" fill="${F.rust}" opacity=".16"/><path d="M${a - 12} ${b - 10}l-5 12M${a + 12} ${b - 10}l5 12M${a} ${b - 8}v14" ${st(2.6)}/><path d="M${a - 19} ${b - 18}q2 14 19 14t19 -14z" fill="#3A3A44" ${st()}/><ellipse cx="${a}" cy="${b - 18}" rx="19" ry="8" fill="#241410" ${st()}/><ellipse cx="${a}" cy="${b - 17}" rx="12" ry="4.4" fill="${F.rust}" opacity="${(.5 + .2 * Math.sin(L.t * 5)).toFixed(2)}"/>`
    + `<rect x="${a - 11}" y="${b - 23}" width="20" height="5" rx="2.5" fill="${F.brun}" ${st(1.2)} transform="rotate(12 ${a} ${b - 20})"/><rect x="${a - 8}" y="${b - 25}" width="19" height="5" rx="2.5" fill="#8A5A33" ${st(1.2)} transform="rotate(-14 ${a} ${b - 22})"/><g transform="translate(${a - 4} ${b - 22}) scale(1.3)">${flamme(L.t)}</g><g transform="translate(${a + 5} ${b - 21}) scale(1)">${flamme(L.t + 2)}</g><g transform="translate(${a - 1} ${b - 19}) scale(.8)">${flamme(L.t + 4)}</g>`; });
// Planter
K('kaktus', 'Kaktus', 'vors', 40, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 16), g = '#3E9E62';
  return L.syl(.5, .5, 0, 8, 13, F.rust) + L.syl(.5, .5, 13, 9.4, 3, mork(F.rust, 1.12)) + `<ellipse cx="${a}" cy="${b}" rx="7.4" ry="3.4" fill="#5A3A26" ${st(1.2)}/><path d="M${a - 5} ${b - 14}h-4q-5 0 -5 -6v-7q0 -3 3 -3t3 3v6h3zM${a + 5} ${b - 20}h5q5 0 5 -6v-4q0 -3 -3 -3t-3 3v4h-4z" fill="${g}" ${st(1.6)}/><path d="M${a - 6} ${b}v-34q0 -6.4 6 -6.4t6 6.4v34z" fill="${g}" ${st()}/><path d="M${a - 2} ${b - 3}v-32M${a + 2.4} ${b - 3}v-32" stroke="${B}" stroke-width=".8" opacity=".35"/>`
    + [[-6, -10], [6, -16], [-6, -26], [6, -30], [-14, -22], [15, -27]].map(([x, y]) => `<path d="M${a + x - 1.6} ${b + y}h3.2" stroke="#fff" stroke-width="1"/>`).join('') + `<circle cx="${a + 1}" cy="${b - 41}" r="3" fill="${F.rosa}" ${st(.9)}/><circle cx="${a + 1}" cy="${b - 41}" r="1" fill="${F.gul}"/>`; });
K('monstera', 'Monstera', 'jungel', 90, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 18), bl = (x, y, rot, sc, f) => `<g transform="translate(${x} ${y}) rotate(${rot}) scale(${sc})"><path d="M0 0q-13 -6 -12 -20q2 -11 12 -14q10 3 12 14q1 14 -12 20z" fill="${f}" ${st(1.5)}/><path d="M0 -2v-28M0 -12l-8 -5M0 -12l8 -5M0 -21l-6 -4M0 -21l6 -4" stroke="${B}" stroke-width=".8" opacity=".4"/><path d="M-12 -18l5 1M12 -18l-5 1M-10 -27l4 2M10 -27l-4 2" stroke="${HVIT}" stroke-width="1.6" stroke-linecap="round"/></g>`;
  return L.syl(.5, .5, 0, 8.6, 15, HVIT) + L.syl(.5, .5, 15, 9.4, 3, '#fff') + `<ellipse cx="${a}" cy="${b}" rx="7.6" ry="3.4" fill="#5A3A26" ${st(1.2)}/><path d="M${a} ${b}q-10 -12 -16 -18M${a} ${b}q9 -14 17 -18M${a} ${b}v-26" fill="none" stroke="${G3[1]}" stroke-width="1.8"/>` + bl(a - 15, b - 16, -62, .9, G3[1]) + bl(a + 16, b - 16, 58, .9, G3[0]) + bl(a - 7, b - 24, -22, 1, G3[0]) + bl(a + 8, b - 26, 24, 1, G3[2]) + bl(a, b - 30, 0, 1.1, G3[1]); });
K('bambus', 'Bambus', 'japan', 70, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 10), stilk = (x, h, i) => { const sv = Math.sin(L.t + i) * 1.4, d = `M${a + x} ${b}q${sv} -${h / 2} ${sv * 1.6} -${h}`; return `<path d="${d}" fill="none" stroke="${B}" stroke-width="5" stroke-linecap="round"/><path d="${d}" fill="none" stroke="#8FAF4E" stroke-width="2.8" stroke-linecap="round"/>` + [.25, .5, .75].map((t) => `<path d="M${a + x - 2} ${b - h * t}h4" stroke="${B}" stroke-width="1" opacity=".6"/>`).join('') + lov(a + x + sv * 1.6, b - h + 4, 40 + i * 30, .5, G3[i % 3]) + lov(a + x + sv, b - h * .6, -50 - i * 10, .45, G3[(i + 1) % 3]); };
  return L.b(.18, .28, 0, .64, .44, 10, F.sort) + L.fl([[.22, .32, 10.2], [.78, .32, 10.2], [.78, .68, 10.2], [.22, .68, 10.2]], '#D8D2C6', 1) + stilk(-10, 62, 0) + stilk(-2, 74, 1) + stilk(6, 56, 2) + stilk(12, 68, 3); });
K('juletre', 'Juletre', 'hytte', 250, 1, 1, 1, (L) => { const [a, b] = L.p(.5, .5), g = '#2F7D4C', far = [F.rod, F.gul, F.bla, F.rosa, HVIT], lag = (y, w, h, f) => `<path d="M${a} ${b - y - h}l${w} ${h}l-${w * .28} -2l-${w * .24} 4l-${w * .24} -4l-${w * .24} 4l-${w * .24} -4l-${w * .24} 4l-${w * .24} -4l-${w * .28} 2z" fill="${f}" ${st()}/>`;
  return L.b(.62, .62, 0, .26, .22, 9, F.rod) + L.f(.62, .84, 0, `<path d="M4.2 0v-9" stroke="${F.gul}" stroke-width="1.6"/>`) + L.syl(.5, .5, 0, 3, 10, F.brun, 1.4) + lag(8, 24, 26, g) + lag(26, 19, 24, mork(g, 1.12)) + lag(44, 14, 22, mork(g, 1.24))
    + [[-14, -14], [-4, -19], [8, -13], [15, -17], [-9, -33], [3, -36], [10, -31], [-5, -50], [5, -53], [0, -24], [-1, -42]].map(([x, y], i) => `<circle cx="${a + x}" cy="${b + y}" r="2.2" fill="${far[i % 5]}" ${st(.8)} opacity="${Math.floor(L.t * 6 / Math.PI + i) % 3 ? 1 : .35}"/>`).join('')
    + `<path d="M${a} ${b - 78}l2.6 5.4 6 .8 -4.4 4 1.2 5.8 -5.4 -3 -5.4 3 1.2 -5.8 -4.4 -4 6 -.8z" fill="${F.gul}" ${st(1.2)}/>` + L.b(.12, .66, 0, .3, .26, 8, F.bla) + L.f(.12, .92, 0, `<path d="M4.8 0v-8" stroke="#fff" stroke-width="1.6"/>`); });
// Tepper
K('rutete', 'Rutete teppe', 'fest', 60, 0, 2, 2, (L) => L.fl([[0, 0], [2, 0], [2, 2], [0, 2]], F.sort) + [0, 1, 2, 3].flatMap((i) => [0, 1, 2, 3].map((j) => (i + j) % 2 ? '' : L.fl([[.08 + i * .46, .08 + j * .46], [.54 + i * .46, .08 + j * .46], [.54 + i * .46, .54 + j * .46], [.08 + i * .46, .54 + j * .46]], HVIT, 0))).join('') + L.fl([[.04, .04], [1.96, .04], [1.96, 1.96], [.04, 1.96]], 'none', 1.2, `stroke="${F.gull}"`), { flat: 1 });
K('dormatte', 'Dørmatte «SKÅL»', 'vors', 20, 0, 1, 1, (L) => L.fl([[.12, .26], [.88, .26], [.88, .74], [.12, .74]], '#C9A27A', 1.6) + L.fl([[.17, .31], [.83, .31], [.83, .69], [.17, .69]], 'none', .8, `stroke="${F.brun}" stroke-dasharray="2 2"`) + L.g(0, 0, 0, `<text x=".5" y=".58" font-size=".2" font-weight="900" text-anchor="middle" fill="${F.brun}">SKÅL</text>`), { flat: 1 });
// Spill og musikk
K('bordtennis', 'Bordtennisbord', 'fest', 500, 0, 2, 1, (L) => { const s = Math.sin(L.t * 3), [x, y] = L.p(1 + s * .7, .5, 22 + Math.abs(Math.cos(L.t * 3)) * 12);
  return bordben(L, 2, 1, 16, F.sort) + L.b(0, .02, 16, 2, .96, 3, F.bla) + L.fl([[.03, .05, 19.1], [1.97, .05, 19.1], [1.97, .95, 19.1], [.03, .95, 19.1]], 'none', 1, 'stroke="#fff"') + L.fl([[.03, .49, 19.1], [1.97, .49, 19.1], [1.97, .51, 19.1], [.03, .51, 19.1]], '#fff', 0)
    + L.syl(.36, .74, 19, 3.6, 1, F.rod, .9) + L.b(.4, .8, 19, .05, .14, 1, F.eik) + L.b(.99, 0, 19, .02, 1, 6, '#fff') + L.f(.99, 1, 19, '') + L.syl(1.62, .26, 19, 3.6, 1, F.sort, .9) + `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="2" fill="${F.rust}" ${st(.8)}/>`; });
K('trommer', 'Trommesett', 'fest', 600, 0, 1, 1, (L) => { const [ka, kb] = L.p(.52, .72, 13), [ca, cb] = L.p(.16, .3, 42), [ha, hb] = L.p(.9, .62, 30), sl = Math.sin(L.t * 8) * 1.2;
  return L.syl(.5, .12, 0, 1.2, 15, F.graa, 1) + L.syl(.5, .12, 15, 6.4, 4, HVIT, 1.4) + L.syl(.86, .22, 0, 5, 12, F.sort) + `<path d="M${ca} ${cb}v40" ${st(1.8)}/><ellipse cx="${ca}" cy="${cb}" rx="10" ry="${(3.6 + sl * .3).toFixed(1)}" fill="${F.gull}" ${st(1.3)}/><circle cx="${ca}" cy="${cb}" r="1.2" fill="${B}"/>` + L.syl(.72, .36, 22, 6, 6, F.rod) + L.syl(.3, .4, 22, 5.4, 6, F.rod)
    + `<ellipse cx="${ka - 3}" cy="${kb}" rx="12" ry="13" fill="${mork(F.rod, .8)}" ${st()}/><ellipse cx="${ka}" cy="${kb}" rx="12" ry="13" fill="${HVIT}" ${st()}/><ellipse cx="${ka}" cy="${kb}" rx="9.4" ry="10.4" fill="none" stroke="${F.rod}" stroke-width="1.6"/><path d="M${ka - 3.4} ${kb + 2}l3.4 -7 3.4 7zM${ka - 1.6} ${kb}h3.2" fill="none" ${st(1.1)}/><path d="M${ka - 10} ${kb + 11}l-3 4M${ka + 9} ${kb + 11}l3 4" ${st(1.8)}/>`
    + `<path d="M${ha} ${hb}v30" ${st(1.6)}/><ellipse cx="${ha}" cy="${hb}" rx="7.4" ry="2.6" fill="${F.gull}" ${st(1.2)}/><ellipse cx="${ha}" cy="${hb + 2.4}" rx="7.4" ry="2.6" fill="${F.gull}" ${st(1.2)}/>`; });
K('gitar', 'Gitar på stativ', 'fest', 180, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5);
  return `<path d="M${a - 11} ${b + 3}l11 -22l11 22M${a} ${b - 19}v20" fill="none" ${st(2.2)}/><g transform="rotate(-7 ${a} ${b - 20})"><rect x="${a - 2.2}" y="${b - 68}" width="4.4" height="36" fill="${F.brun}" ${st(1.2)}/><path d="M${a - 3.4} ${b - 77}h6.8l1 9h-8.8z" fill="${F.sort}" ${st(1.2)}/>` + [0, 1, 2].map((i) => `<circle cx="${a - 4.6}" cy="${b - 75 + i * 3}" r="1" fill="${F.graa}"/><circle cx="${a + 4.6}" cy="${b - 75 + i * 3}" r="1" fill="${F.graa}"/>`).join('')
    + `<path d="M${a} ${b - 36}q-9 0 -9 8q0 4 2.4 6q-5 3 -5 10q0 11 11.6 11t11.6 -11q0 -7 -5 -10q2.4 -2 2.4 -6q0 -8 -9 -8z" fill="${F.rust}" ${st()}/><path d="M${a + 4} ${b - 34}q5 2 5 7q0 4 -2.4 6q5 3 5 9q0 6 -4 9q2 -8 -1 -13q-3 -4 -1 -9q2 -5 -1.6 -9z" fill="${B}" opacity=".16"/><circle cx="${a}" cy="${b - 21}" r="3.6" fill="#241410" ${st(1)}/><rect x="${a - 4.4}" y="${b - 10}" width="8.8" height="2.4" fill="${F.sort}"/><path d="M${a - 1.2} ${b - 68}v60M${a + 1.2} ${b - 68}v60" stroke="#fff" stroke-width=".5" opacity=".8"/></g>`; });
K('karaoke', 'Karaokemaskin', 'fest', 420, 0, 1, 1, (L) => { const fr = (L.t / Math.PI) % 1, [na, nb] = L.p(.5, .42, 70 + Math.sin(L.t * 3) * 3), [ma, mb] = L.p(.86, .8, 38);
  return L.b(.2, .24, 0, .6, .52, 40, F.sort) + L.f(.2, .76, 0, `<circle cx="9.6" cy="-13" r="7" fill="#4A4954" ${st(1.2)}/><circle cx="9.6" cy="-13" r="3" fill="${F.graa}"/><rect x="2.6" y="-36" width="14" height="5" rx="1" fill="${F.rosa}" ${st(.8)}/><circle cx="5.4" cy="-26" r="1.4" fill="${F.gul}"/><circle cx="9.6" cy="-26" r="1.4" fill="${F.mint}"/><circle cx="13.8" cy="-26" r="1.4" fill="${F.rod}"/>`)
    + L.b(.14, .3, 40, .72, .3, 24, F.sort) + L.f(.14, .6, 40, `<rect x="1.8" y="-21.6" width="19.4" height="19" rx="1.5" fill="${F.marine}" ${st(1.1)}/><rect x="4" y="-17" width="15" height="2.4" fill="#fff" opacity=".35"/><rect x="4" y="-17" width="${(15 * fr).toFixed(1)}" height="2.4" fill="${F.gul}"/><rect x="4" y="-12" width="11" height="2" fill="#fff" opacity=".35"/><rect x="4" y="-8" width="13" height="2" fill="#fff" opacity=".35"/>`)
    + `<path d="M${na} ${nb}v-9l6 -2v9" fill="none" ${st(1.4)}/><ellipse cx="${na - 2}" cy="${nb}" rx="2.6" ry="2" fill="${F.rosa}" ${st(.8)}/><ellipse cx="${na + 4}" cy="${nb - 2}" rx="2.6" ry="2" fill="${F.rosa}" ${st(.8)}/><path d="M${ma} ${mb}q5 8 0 18" fill="none" ${st(1.2)}/><rect x="${ma - 1.6}" y="${mb - 8}" width="3.2" height="9" rx="1" fill="${F.graa}" ${st(.9)}/><circle cx="${ma}" cy="${mb - 10}" r="3" fill="#4A4954" ${st(1)}/>`; });
K('flipper', 'Flipperspill', 'fest', 700, 0, 1, 1, (L) => { const pa = (i) => Math.floor(L.t * 12 / Math.PI + i) % 3 === 0;
  return [[.2, .1], [.7, .1], [.2, .8], [.7, .8]].map(([u, v]) => L.b(u, v, 0, .08, .08, 16, F.graa)).join('') + L.b(.18, .08, 24, .64, .14, 32, F.rod) + L.f(.18, .22, 24, `<rect x="2" y="-29" width="16.5" height="24" fill="${F.marine}" ${st(1)}/><path d="M10.2 -25l2 4.4 4.6 .6 -3.4 3.2 .8 4.6 -4 -2.2 -4 2.2 .8 -4.6 -3.4 -3.2 4.6 -.6z" fill="${F.gul}" ${st(.8)}/>` + rett(L, 20.5, `<text x="10.2" y="-7" font-size="4.4" font-weight="900" text-anchor="middle" fill="#fff">${String(Math.floor(L.t * 37 / (2 * Math.PI)) % 37 * 25 + 1000)}</text>`))
    + L.b(.18, .22, 16, .64, .7, 8, F.rod) + L.fl([[.23, .26, 24.2], [.77, .26, 24.2], [.77, .88, 24.2], [.23, .88, 24.2]], F.marine, 1.2) + [[.36, .4, F.gul], [.62, .44, F.mint], [.48, .58, F.rosa]].map(([u, v, f], i) => { const [x, y] = L.p(u, v, 24.4); return `<ellipse cx="${x}" cy="${y}" rx="3.6" ry="1.9" fill="${pa(i) ? '#fff' : f}" ${st(.9)}/>`; }).join('')
    + L.fl([[.32, .78, 24.4], [.46, .82, 24.4], [.46, .85, 24.4], [.32, .81, 24.4]], '#fff', .7) + L.fl([[.68, .78, 24.4], [.54, .82, 24.4], [.54, .85, 24.4], [.68, .81, 24.4]], '#fff', .7) + L.f(.18, .92, 16, `<circle cx="3" cy="-4" r="1.4" fill="${F.gul}" ${st(.6)}/><circle cx="17.5" cy="-4" r="1.4" fill="${F.gul}" ${st(.6)}/><rect x="8" y="-6" width="4.6" height="3.4" fill="${F.sort}"/>`); });
// Kjøkken og bar
K('kaffe', 'Kaffebar', 'vors', 150, 0, 1, 1, (L) => { const [a, b] = L.p(.52, .74, 34), d = (L.t * 5 / (2 * Math.PI)) % 1;
  return L.b(.1, .2, 0, .8, .6, 26, HVIT) + L.f(.1, .8, 0, `<path d="M12.8 -2v-22" ${st(1)}/><rect x="2" y="-23" width="9.4" height="20" fill="none" stroke="${B}" stroke-width=".7" opacity=".4"/><rect x="14.2" y="-23" width="9.4" height="20" fill="none" stroke="${B}" stroke-width=".7" opacity=".4"/><path d="M9.6 -15v5M16 -15v5" ${st(1.4)}/>`) + L.b(.07, .17, 26, .86, .66, 3, F.sort)
    + L.b(.3, .26, 29, .42, .38, 22, F.rod) + L.f(.3, .64, 29, `<rect x="2" y="-20" width="9.4" height="5" rx="1" fill="${F.sort}"/><circle cx="4.4" cy="-17.5" r="1" fill="${F.mint}"/><circle cx="7.4" cy="-17.5" r="1" fill="${F.gul}"/><rect x="5" y="-13" width="3.4" height="4" fill="${F.graa}" ${st(.7)}/><rect x="1.4" y="-2.6" width="10.6" height="2.6" fill="${F.graa}" ${st(.7)}/>`) + L.syl(.52, .74, 29, 2.6, 4.4, HVIT, .9)
    + `<path d="M${a - 1} ${b - 2 - d * 6}q-3 -4 0 -7M${a + 2} ${b - 3 - d * 6}q3 -4 0 -7" fill="none" stroke="#fff" stroke-width="1.3" stroke-linecap="round" opacity="${(.8 * (1 - d)).toFixed(2)}"/>` + L.syl(.82, .34, 29, 2.4, 4, F.mint, .9) + L.syl(.82, .34, 33, 2.4, 4, F.gul, .9) + L.syl(.18, .5, 29, 2.8, 9, '#8A5A33', 1); });
K('olkran', 'Fatølanlegg', 'fest', 550, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .46, 0), [ta, tb] = L.p(.5, .46, 42);
  return L.syl(.5, .46, 0, 13, 24, F.graa) + `<path d="M${a - 13} ${b - 8}a13 6.5 0 0 0 26 0M${a - 13} ${b - 16}a13 6.5 0 0 0 26 0" fill="none" stroke="${B}" stroke-width="1.2" opacity=".5"/><rect x="${a - 6}" y="${b - 15}" width="12" height="8" rx="1" fill="${F.gul}" ${st(.9)}/><path d="M${a - 3} ${b - 11}h6" stroke="${B}" stroke-width="1"/>`
    + L.syl(.5, .46, 24, 2.6, 16, F.gull, 1.2) + `<rect x="${ta - 6}" y="${tb - 3}" width="12" height="4.4" rx="2" fill="${F.gull}" ${st(1.1)}/><path d="M${ta - 4} ${tb - 3}l-2 -11M${ta + 4} ${tb - 3}l2 -11" ${st(3.4)}/><path d="M${ta - 4} ${tb - 3}l-2 -11" stroke="${F.rod}" stroke-width="1.6" stroke-linecap="round"/><path d="M${ta + 4} ${tb - 3}l2 -11" stroke="${F.gronn}" stroke-width="1.6" stroke-linecap="round"/><path d="M${ta - 4} ${tb + 1.4}v4M${ta + 4} ${tb + 1.4}v4" ${st(1.6)}/>`
    + L.syl(.24, .7, 24, 3.2, 8, F.gul, 1) + L.syl(.24, .7, 32, 3.4, 2.4, '#fff', .9) + L.syl(.78, .72, 24, 3.2, 8, '#DDF1F7', 1); });
K('pizzaovn', 'Pizzaovn', 'basseng', 480, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 22), m = '#C96F4A';
  return L.b(.1, .16, 0, .8, .7, 20, F.stein) + L.f(.1, .86, 0, `<path d="M6 0v-11q6.8 -6 13.6 0v11z" fill="#241410" ${st(1.1)}/><rect x="8" y="-5" width="10" height="3.4" rx="1.7" fill="${F.brun}" ${st(.8)}/><rect x="9.4" y="-8.4" width="8" height="3.4" rx="1.7" fill="#8A5A33" ${st(.8)}/>`) + L.b(.07, .13, 20, .86, .76, 3, mork(F.stein, .8)) + L.b(.42, .22, 44, .16, .16, 18, F.stein)
    + `<path d="M${a - 23} ${b}q0 -32 23 -32t23 32q-23 12 -46 0z" fill="${m}" ${st()}/><path d="M${a - 20} ${b - 12}q20 8 40 0M${a - 14} ${b - 22}q14 6 28 0M${a - 8} ${b - 6}v-9M${a + 8} ${b - 6}v-9M${a} ${b - 17}v-9" fill="none" stroke="${B}" stroke-width=".8" opacity=".35"/><path d="M${a - 6} ${b + 5}v-9q9 -9 18 0v10q-9 3 -18 -1z" fill="#241410" ${st(1.3)}/><ellipse cx="${a + 3}" cy="${b + 3}" rx="6" ry="2" fill="${F.gul}" ${st(.8)}/><circle cx="${a + 1.6}" cy="${b + 2.6}" r=".9" fill="${F.rod}"/><circle cx="${a + 5}" cy="${b + 3.4}" r=".9" fill="${F.rod}"/><g transform="translate(${a + 7} ${b - 1}) scale(.6)">${flamme(L.t)}</g>`; });
K('brus', 'Brusautomat', 'fest', 380, 0, 1, 1, (L) => { const fl = Math.floor(L.t * 3 / Math.PI) % 6 ? 1 : .7;
  return L.b(.14, .2, 0, .72, .6, 64, F.rod) + L.f(.14, .8, 0, `<path d="M1.6 -61q5 -4 10 0t10 0" fill="none" stroke="#fff" stroke-width="2.4"/><rect x="2" y="-55" width="13" height="34" rx="1" fill="${GLASS}" opacity="${fl}" ${st(1.1)}/>` + [0, 1, 2, 3].map((r) => `<path d="M2 ${-24 - r * 8}h13" ${st(.7)}/>` + [0, 1, 2].map((c) => `<rect x="${3.6 + c * 3.6}" y="${-30.4 - r * 8}" width="2.6" height="6" rx=".8" fill="${[F.rod, F.gul, F.gronn, F.bla, F.rust][(r * 2 + c) % 5]}" ${st(.5)}/>`).join('')).join('')
    + `<rect x="16.8" y="-52" width="4.2" height="6" fill="${F.sort}"/><rect x="17.4" y="-51" width="3" height="2" fill="${F.mint}"/>` + [0, 1, 2].map((i) => `<circle cx="17.8" cy="${-42 + i * 3}" r=".8" fill="#fff"/><circle cx="20.2" cy="${-42 + i * 3}" r=".8" fill="#fff"/>`).join('') + `<rect x="18" y="-31" width="1.4" height="4" fill="${B}"/><rect x="3" y="-16" width="16" height="9" rx="1" fill="${F.sort}" ${st(.9)}/><rect x="9" y="-11" width="3.4" height="3.6" rx=".8" fill="${F.gul}" transform="rotate(24 10.6 -9)"/>`); });
K('isdisk', 'Isvogn', 'basseng', 300, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 26), [pa, pb] = L.p(.2, .3, 26);
  return L.b(.12, .22, 6, .76, .56, 20, HVIT) + L.f(.12, .78, 0, `<circle cx="5" cy="-5" r="5" fill="${F.sort}" ${st(1.1)}/><circle cx="5" cy="-5" r="2" fill="${F.graa}"/><circle cx="19.4" cy="-5" r="5" fill="${F.sort}" ${st(1.1)}/><circle cx="19.4" cy="-5" r="2" fill="${F.graa}"/><rect x="0" y="-20" width="24.3" height="5" fill="${F.rosa}"/><path d="M9.6 -9l2.6 -6 2.6 6z" fill="${F.beige}" ${st(.7)} transform="rotate(180 12.2 -12)"/><circle cx="12.2" cy="-15.4" r="2.6" fill="${F.mint}" ${st(.7)}/>`)
    + L.syl(.4, .5, 26, 4, 3, F.rosa, 1) + L.syl(.62, .42, 26, 4, 3, F.mint, 1) + L.syl(.62, .66, 26, 4, 3, '#F6E3C3', 1) + `<path d="M${pa} ${pb}v-42" stroke="${B}" stroke-width="3.6" stroke-linecap="round"/><path d="M${pa} ${pb}v-42" stroke="#fff" stroke-width="1.6" stroke-linecap="round"/><path d="M${a - 26} ${b - 36}q24 -26 50 0q-6.2 -4 -12.5 0q-6.2 -4 -12.5 0q-6.2 -4 -12.5 0q-6.2 -4 -12.5 0z" fill="${F.mint}" ${st()}/><path d="M${a - 13.5} ${b - 36}q3 -15 11.5 -13q-1 6 1 13q-6.2 -4 -12.5 0zM${a + 11.5} ${b - 36}q6.2 -4 12.5 0q-9 -11 -21 -12.5q7 4 8.5 12.5z" fill="#fff"/><path d="M${a - 26} ${b - 36}q24 -26 50 0" fill="none" ${st()}/>`; });
// Ute og basseng
K('stupebrett', 'Stupebrett', 'basseng', 260, 0, 1, 1, (L) => { const [a, b] = L.p(.3, .2, 14), [c, d] = L.p(.7, .2, 14);
  return L.b(.28, .06, 0, .44, .34, 14, F.graa) + L.f(.28, .4, 0, `<path d="M3 -4h8M3 -8h8" stroke="${B}" stroke-width=".8" opacity=".4"/>`) + L.b(.34, .08, 14, .32, 1.1, 2.6, F.bla) + [.5, .64, .78, .92, 1.06].map((v) => L.fl([[.36, v, 16.8], [.64, v, 16.8], [.64, v + .05, 16.8], [.36, v + .05, 16.8]], '#fff', 0)).join('')
    + `<path d="M${a} ${b}v-16q0 -5 5 -3" fill="none" stroke="${B}" stroke-width="3.6" stroke-linecap="round"/><path d="M${a} ${b}v-16q0 -5 5 -3" fill="none" stroke="#D9D9D9" stroke-width="1.6" stroke-linecap="round"/><path d="M${c} ${d}v-16q0 -5 5 -3" fill="none" stroke="${B}" stroke-width="3.6" stroke-linecap="round"/><path d="M${c} ${d}v-16q0 -5 5 -3" fill="none" stroke="#D9D9D9" stroke-width="1.6" stroke-linecap="round"/>`; });
K('fontene', 'Fontene', 'rik', 1100, 1, 2, 2, (L) => { const [a, b] = L.p(1, 1, 26), [ta, tb] = L.p(1, 1, 46), off = (-(L.t * 44 / Math.PI) % 8).toFixed(1), straale = (d, w = 1.8) => `<path d="${d}" fill="none" stroke="#fff" stroke-width="${w}" stroke-dasharray="5 3" stroke-dashoffset="${off}" stroke-linecap="round" opacity=".9"/>`;
  return L.fl(ring(24, 1, 1, .94, .94), mork(F.stein, .82), 2) + L.fl(ring(24, 1, 1, .94, .94).map(([u, v]) => [u, v, 7]), F.stein, 2) + L.fl(ring(24, 1, 1, .78, .78).map(([u, v]) => [u, v, 6]), F.vann, 1.4)
    + [0, 1, 2].map((i) => { const t = (L.t * 1.5 / Math.PI + i / 3) % 1, [x, y] = L.p(1, 1, 6); return `<ellipse cx="${x}" cy="${y}" rx="${(8 + t * 16).toFixed(1)}" ry="${(4 + t * 8).toFixed(1)}" fill="none" stroke="#fff" stroke-width="1" opacity="${(.7 * (1 - t)).toFixed(2)}"/>`; }).join('')
    + L.syl(1, 1, 6, 5, 20, F.stein) + `<path d="M${a - 22} ${b}q4 12 22 12t22 -12z" fill="${mork(F.stein, .86)}" ${st()}/><ellipse cx="${a}" cy="${b}" rx="22" ry="10" fill="${F.stein}" ${st()}/><ellipse cx="${a}" cy="${b}" rx="17" ry="7.4" fill="${F.vann}" ${st(1.2)}/>` + straale(`M${a - 18} ${b + 2}q-6 8 -8 22`) + straale(`M${a + 18} ${b + 2}q6 8 8 22`) + straale(`M${a} ${b + 8}v20`)
    + L.syl(1, 1, 26, 3, 16, F.stein, 1.6) + `<ellipse cx="${ta}" cy="${tb}" rx="9" ry="4.2" fill="${F.stein}" ${st(1.6)}/><ellipse cx="${ta}" cy="${tb}" rx="6" ry="2.6" fill="${F.vann}"/>` + straale(`M${ta} ${tb - 2}q-3 -14 -12 4q-2 6 -2 12`, 1.5) + straale(`M${ta} ${tb - 2}q3 -14 12 4q2 6 2 12`, 1.5) + straale(`M${ta} ${tb}v-12`, 2.2) + `<circle cx="${ta}" cy="${tb - 13}" r="2" fill="#fff" opacity=".9"/>`; });
K('telt', 'Telt', 'hytte', 220, 0, 2, 2, (L) => { const [fa, fb] = L.p(1, 1.8, 46), mk = mork(F.rust, .8);
  return L.fl([[.1, .15], [1.9, .15], [1.9, 1.85], [.1, 1.85]], B, 0, 'opacity=".12"') + L.fl([[1, .2, 46], [.15, .2, 0], [.15, 1.8, 0], [1, 1.8, 46]], mork(F.rust, 1.1)) + L.fl([[1, .2, 46], [1.85, .2, 0], [1.85, 1.8, 0], [1, 1.8, 46]], mk)
    + [.5, .9, 1.3].map((v) => L.fl([[1, v, 46], [1.85, v, 0], [1.85, v + .14, 0], [1, v + .14, 46]], HVIT, 0, 'opacity=".85"')).join('') + L.fl([[1, .2, 46], [1.85, .2, 0], [1.85, 1.8, 0], [1, 1.8, 46]], 'none')
    + L.fl([[.15, 1.8, 0], [1, 1.8, 46], [1.85, 1.8, 0]], F.rust) + L.fl([[.68, 1.8, 0], [1, 1.8, 32], [1.32, 1.8, 0]], '#241410', 1.6) + L.fl([[.68, 1.8, 0], [1, 1.8, 32], [.86, 1.8, 0]], mork(F.rust, 1.1), 1.4) + L.fl([[.84, 1.82, 0], [1.3, 1.82, 0], [1.3, 1.98, 0], [.84, 1.98, 0]], F.bla, 1.2)
    + `<path d="M${fa} ${fb}v-12" ${st(1.6)}/><path d="M${fa} ${fb - 12}l9 3 -9 3z" fill="${F.gul}" ${st(1)}/>` + [[.05, 1.9], [1.95, 1.9], [1.95, .3]].map(([u, v]) => { const [x, y] = L.p(u, v), [x2, y2] = L.p(u < 1 ? .3 : 1.7, v > 1 ? 1.8 : .4, 16); return `<path d="M${x} ${y}L${x2} ${y2}" stroke="${B}" stroke-width="1"/><path d="M${x} ${y}v-5" ${st(2)}/>`; }).join(''); });
// Bad
K('badekar', 'Badekar med skum', 'rik', 420, 0, 1, 2, (L) => { const [ta, tb] = L.p(.5, .16, 30), boble = [[.3, .5, 4], [.6, .4, 5], [.45, .8, 5.4], [.7, 1, 4], [.3, 1.2, 5], [.6, 1.4, 4.4], [.4, 1.62, 4], [.72, 1.7, 3.4], [.25, .86, 3.4]];
  return [[.14, .12], [.76, .12], [.14, 1.76], [.76, 1.76]].map(([u, v]) => L.b(u, v, 0, .1, .1, 4, F.gull)).join('') + L.b(.1, .08, 4, .8, 1.84, 16, HVIT) + L.fl([[.16, .14, 20.2], [.84, .14, 20.2], [.84, 1.86, 20.2], [.16, 1.86, 20.2]], F.vann, 1.4)
    + boble.map(([u, v, r], i) => { const [x, y] = L.p(u, v, 21 + Math.sin(L.t * 2 + i) * .8); return `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="${r}" fill="#fff" ${st(.8)}/>`; }).join('') + L.syl(.5, .16, 20, 1.8, 8, F.gull, 1) + `<path d="M${ta} ${tb}q1 -4 6 0v3" fill="none" stroke="${B}" stroke-width="3.6" stroke-linecap="round"/><path d="M${ta} ${tb}q1 -4 6 0v3" fill="none" stroke="${F.gull}" stroke-width="1.6" stroke-linecap="round"/>`
    + L.f(.1, 1.92, 4, `<path d="M2 -2.4h21.6" stroke="${B}" stroke-width=".8" opacity=".3"/>`); });
K('toalett', 'Toalett', 'vors', 120, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .58, 15), [ra, rb] = L.p(.86, .3, 16);
  return L.b(.24, .12, 0, .52, .22, 36, HVIT) + L.f(.24, .34, 0, `<rect x="6" y="-34" width="4.6" height="2.4" rx="1" fill="${F.graa}" ${st(.6)}/>`) + (L.bak ? '' : `<ellipse cx="${a}" cy="${b - 13}" rx="9" ry="11" fill="${HVIT}" ${st(1.6)}/>`) + L.syl(.5, .58, 0, 5.6, 8, HVIT) + L.syl(.5, .58, 8, 9, 6, HVIT)
    + `<ellipse cx="${a}" cy="${b + 1}" rx="9" ry="4.5" fill="none" stroke="${B}" stroke-width="3.6"/><ellipse cx="${a}" cy="${b + 1}" rx="9" ry="4.5" fill="none" stroke="#fff" stroke-width="1.8"/><ellipse cx="${a}" cy="${b + 1}" rx="5.4" ry="2.4" fill="${F.vann}"/>` + L.syl(.86, .3, 0, 1, 15, F.graa, 1) + `<rect x="${ra - 4}" y="${rb - 5}" width="8" height="6" rx="2" fill="#fff" ${st(1)}/><path d="M${ra + 4} ${rb - 2}v5" stroke="#fff" stroke-width="3"/><path d="M${ra + 2.4} ${rb + 3}h3.2" ${st(.8)}/>`; }, { sete: [[0, 0]], loft: 10 });
K('vask', 'Vask med speil', 'vors', 140, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 26.4), [ta, tb] = L.p(.5, .3, 34);
  return L.b(.2, .16, 36, .6, .05, 32, F.gull) + L.f(.2, .21, 36, `<rect x="1.8" y="-30" width="15.6" height="28" rx="2" fill="#CDEBF5" ${st(1)}/><path d="M4.6 -12l5 -14M8.6 -9l3 -8" stroke="#fff" stroke-width="1.6" stroke-linecap="round" opacity=".8"/>`) + L.b(.14, .2, 0, .72, .5, 22, HVIT) + L.f(.14, .7, 0, `<path d="M11.5 -2v-18" ${st(1)}/><circle cx="9.4" cy="-12" r="1" fill="${F.graa}"/><circle cx="13.6" cy="-12" r="1" fill="${F.graa}"/>`) + L.b(.1, .16, 22, .8, .58, 4, '#E9E4DC')
    + `<ellipse cx="${a}" cy="${b}" rx="13" ry="6.4" fill="#fff" ${st(1.3)}/><ellipse cx="${a}" cy="${b + .6}" rx="8" ry="3.6" fill="${F.vann}"/>` + L.syl(.5, .3, 26, 1.6, 8, F.graa, 1) + `<path d="M${ta} ${tb}q2 -4 5 1v3" fill="none" stroke="${B}" stroke-width="3.4" stroke-linecap="round"/><path d="M${ta} ${tb}q2 -4 5 1v3" fill="none" stroke="#D9D9D9" stroke-width="1.5" stroke-linecap="round"/>`
    + L.syl(.82, .3, 26, 1.8, 5, F.rosa, .9) + L.syl(.82, .3, 31, .7, 3, F.sort, .7) + L.syl(.2, .32, 26, 2, 4.4, F.mint, .9) + L.syl(.2, .32, 30, .5, 5, F.bla, .6); });
K('badeand', 'Badeand', 'basseng', 35, 0, 1, 1, (L) => { const [a, b0] = L.p(.5, .5), b = b0 + Math.sin(L.t * 2) * 1.4, t = (L.t * 3 / (2 * Math.PI)) % 1;
  return `<ellipse cx="${a}" cy="${b0 + 1}" rx="${(10 + t * 8).toFixed(1)}" ry="${(4 + t * 3).toFixed(1)}" fill="none" stroke="#fff" stroke-width="1.2" opacity="${(.7 * (1 - t)).toFixed(2)}"/><path d="M${a - 11} ${b - 6}q-3 -6 2 -8q3 6 9 4q3 -1 6 0q7 3 3 9q-3 4 -11 4q-8 0 -9 -9z" fill="${F.gul}" ${st()}/><path d="M${a - 5} ${b - 5}q5 -3 9 1q-4 4 -9 -1z" fill="${mork(F.gul, .86)}" ${st(.9)}/><circle cx="${a + 7}" cy="${b - 15}" r="6.4" fill="${F.gul}" ${st()}/><path d="M${a + 12} ${b - 15}l6 1.6 -5.6 2.4z" fill="${F.rust}" ${st(1)}/><circle cx="${a + 8.6}" cy="${b - 16.6}" r="1.3" fill="${B}"/><circle cx="${a + 9}" cy="${b - 17}" r=".4" fill="#fff"/>`; }, { flyt: 1 });
// Pynt og statuer
K('gullfisk', 'Gullfiskbolle', 'vors', 120, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .52, 22), s = Math.sin(L.t), x = a + s * 5, ret = Math.cos(L.t) > 0 ? 1 : -1;
  return L.b(.26, .3, 0, .48, .44, 22, F.eik) + L.f(.26, .74, 0, `<rect x="2" y="-19" width="11.4" height="16" fill="none" stroke="${B}" stroke-width=".8" opacity=".4"/>`) + `<circle cx="${a}" cy="${b - 11}" r="12.4" fill="${GLASS}" fill-opacity=".7" ${st()}/><path d="M${a - 11.6} ${b - 14}a11.8 11.8 0 0 0 23.2 0q-11.6 4 -23.2 0z" fill="${F.vann}" opacity=".8"/><path d="M${a - 7} ${b - 2}q7 3 14 0q-3 3.4 -7 3.4t-7 -3.4z" fill="${F.beige}"/><path d="M${a - 5} ${b - 2}q-1 -6 1 -9" fill="none" stroke="${F.gronn}" stroke-width="1.4" stroke-linecap="round"/>`
    + `<g transform="translate(${x.toFixed(1)} ${b - 9}) scale(${ret} 1)"><path d="M-3 0l-4 -2.6v5.2z" fill="${F.rust}" ${st(.7)}/><ellipse rx="3.6" ry="2.2" fill="${F.rust}" ${st(.8)}/><circle cx="1.8" cy="-.5" r=".5" fill="${B}"/></g><ellipse cx="${a}" cy="${b - 22}" rx="7" ry="2.6" fill="none" ${st(1.6)}/><path d="M${a - 8} ${b - 17}q-2 5 0 10" fill="none" stroke="#fff" stroke-width="1.6" stroke-linecap="round" opacity=".8"/>`; });
K('byste', 'Marmorbyste', 'old', 500, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 35), m = '#EDE8DF', sk = mork(m, .86), dyp = mork(m, .72), tynn = (d, o = .45) => `<path d="${d}" fill="none" stroke="${B}" stroke-width=".7" stroke-linecap="round" opacity="${o}"/>`;
  /* Sokkelen: fotplate, riflet søyle med messingskilt, og en profilert topplate */
  const sokkel = L.b(.2, .22, 0, .6, .58, 3, m) + L.b(.27, .29, 3, .46, .44, 27, sk)
    + L.f(.27, .73, 3, `<path d="M2.4 -25v22M5 -25v22M9.8 -25v22M12.4 -25v22" stroke="${B}" stroke-width=".6" opacity=".28"/><rect x="2.6" y="-17" width="9.6" height="6.4" rx=".8" fill="${F.gull}" ${st(.7)}/><path d="M4.2 -15h6.4M4.2 -13.2h4.4" stroke="${B}" stroke-width=".6" opacity=".6"/><circle cx="3.4" cy="-16.2" r=".3" fill="${B}"/><circle cx="11.4" cy="-16.2" r=".3" fill="${B}"/>`)
    + L.b(.24, .26, 30, .52, .5, 2, dyp) + L.b(.2, .22, 32, .6, .58, 3, m);
  /* Skuldrene med drapert kappe, spenne og hals */
  const kropp = `<path d="M${a - 14} ${b + 1}q0 -11 8.4 -13.4l3.2 -1h4.8l3.2 1q8.4 2.4 8.4 13.4q-14 5.4 -28 0z" fill="${m}" ${st()}/><path d="M${a - 5.4} ${b - 13.4}q8 4 16.6 11.6l-1 4.6q-9 -7.4 -19.4 -10.6z" fill="${sk}" ${st(1.1)}/>`
    + tynn(`M${a - 11.6} ${b - 3}q6 2.6 13 3.4M${a - 9} ${b - 8}q5 3 9.4 6M${a + 3} ${b - 10.6}q5 2.4 8 6M${a - 12.6} ${b - 6}q1 3 .4 6`)
    + `<path d="M${a + 8} ${b - 12}q5.4 2.6 6 13q-3 1.2 -5 1.6q1.6 -8 -1 -14.6z" fill="${B}" opacity=".1"/><circle cx="${a + 7.4}" cy="${b - 7.6}" r="2.1" fill="${F.gull}" ${st(.8)}/><circle cx="${a + 7.4}" cy="${b - 7.6}" r=".7" fill="${F.rod}"/>`
    + `<path d="M${a - 3.8} ${b - 12.4}v-6.6h7.6v6.6q-3.8 2.4 -7.6 0z" fill="${sk}" ${st(1.3)}/><path d="M${a - 3.8} ${b - 18}q3.8 2.6 7.6 0v2.2q-3.8 2.4 -7.6 0z" fill="${B}" opacity=".16"/>`;
  /* Hodet: ører, ansikt med bryn, tomme marmorøyne, nese, lepper og hake */
  const hode = `<ellipse cx="${a - 8.2}" cy="${b - 29}" rx="1.7" ry="2.6" fill="${sk}" ${st(1)}/><ellipse cx="${a + 8.2}" cy="${b - 29}" rx="1.7" ry="2.6" fill="${dyp}" ${st(1)}/><path d="M${a - 8} ${b - 34}q0 -9.4 8 -9.4t8 9.4v7.6q0 5 -3 7.6q-2.2 2 -5 2t-5 -2q-3 -2.6 -3 -7.6z" fill="${m}" ${st()}/><path d="M${a + 3.4} ${b - 42}q4.6 2.2 4.6 8v7.6q0 5 -3 7.6q-1.2 1 -2.4 1.5q3.2 -11.6 .8 -24.7z" fill="${B}" opacity=".12"/>`
    + `<path d="M${a - 6} ${b - 31.6}q1.8 -1.5 3.9 -.5M${a + 2.1} ${b - 32.1}q2.1 -1 3.9 .5" fill="none" ${st(1.1)}/><path d="M${a - 5.6} ${b - 29.2}q1.7 -1.5 3.4 0q-1.7 1.3 -3.4 0zM${a + 2.2} ${b - 29.2}q1.7 -1.5 3.4 0q-1.7 1.3 -3.4 0z" fill="#fff" ${st(.8)}/><path d="M${a + .2} ${b - 30}l-1.5 6.2q1.4 1 2.9 0" fill="none" ${st(1)}/><path d="M${a + .4} ${b - 30}l1.4 6l-1 .5z" fill="${B}" opacity=".14"/>`
    + `<path d="M${a - 2.6} ${b - 21}q1.3 -.8 2.6 0q1.3 -.8 2.6 0q-2.6 1.7 -5.2 0z" fill="${sk}" ${st(.8)}/>` + tynn(`M${a - 1.6} ${b - 19}q1.6 .8 3.2 0M${a - .8} ${b - 16.4}q.8 .5 1.6 0M${a - 6.6} ${b - 25}q.6 2 2 3`, .5);
  /* Krøllet hår i lokker, og laurbærkransen med blad på begge sider */
  const haar = `<path d="M${a - 9} ${b - 32.4}q-1.2 -12 9 -12.6q10.2 .6 9 12.6q-1.4 -2.6 -3 -2.2q-.8 -2.6 -3 -1.6q-1.2 -2.2 -3 -1q-1.8 -1.2 -3 1q-2.2 -1 -3 1.6q-1.6 -.4 -3 2.2z" fill="${sk}" ${st(1.2)}/>`
    + tynn(`M${a - 6} ${b - 41}q2 1.4 1 4M${a - 2} ${b - 43.4}q2 1.6 1 4.4M${a + 2.4} ${b - 43.4}q-1.4 2 0 4.4M${a + 6} ${b - 41}q-2 1.4 -.6 4M${a - 7.6} ${b - 37}q1.4 .6 1.2 2.6M${a + 7.4} ${b - 37}q-1.4 .6 -1 2.6`, .55);
  const blad = (x, y, v) => `<path d="M0 0q-2.4 -2.6 0 -6.4q2.4 3.8 0 6.4z" transform="translate(${(a + x).toFixed(1)} ${(b + y).toFixed(1)}) rotate(${v})" fill="${F.gull}" ${st(.7)}/>`;
  const krans = [[-9.6, -33, -24], [-8.6, -36.6, -6], [-6.6, -39.8, 16], [-3.6, -42, 40], [9.6, -33, 24], [8.6, -36.6, 6], [6.6, -39.8, -16], [3.6, -42, -40]].map(([x, y, v]) => blad(x, y, v)).join('') + `<circle cx="${a}" cy="${b - 43.6}" r="1.3" fill="${F.gull}" ${st(.7)}/>`;
  /* Årer i marmoren */
  const aarer = tynn(`M${a - 12} ${b - 1}q3 -2 4 -5M${a + 2} ${b + 1}q2 -1.4 2.4 -3.6M${a - 6.4} ${b - 36}q.8 1.6 .2 3`, .2);
  return sokkel + kropp + hode + haar + krans + aarer; });
K('snomann', 'Snømann', 'hytte', 150, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .5), sn = '#fff', kule = (y, r) => `<circle cx="${a}" cy="${b - y}" r="${r}" fill="${sn}" ${st()}/><path d="M${a + r * .3} ${b - y - r * .9}q${r * .8} ${r * .9} ${-r * .1} ${r * 1.85}q${r * 1.2} -${r * .9} .2 -${r * 1.85}z" fill="${F.bla}" opacity=".16"/>`;
  return `<ellipse cx="${a}" cy="${b}" rx="19" ry="8" fill="${sn}" ${st(1.6)}/>` + kule(12, 14) + `<path d="M${a - 10} ${b - 26}l-13 -8M${a - 19} ${b - 31.6}l-1 -5M${a + 10} ${b - 26}l13 -9M${a + 19} ${b - 32}l5 0" ${st(1.8)}/>` + kule(31, 10.4) + `<circle cx="${a}" cy="${b - 34}" r="1.3" fill="${B}"/><circle cx="${a}" cy="${b - 28}" r="1.3" fill="${B}"/>` + kule(47, 8)
    + `<path d="M${a - 8.4} ${b - 40.4}q8.4 4 16.8 0l.6 3.6q-9 4 -18 0z" fill="${F.rod}" ${st(1.2)}/><path d="M${a + 4} ${b - 37.6}l2 9 4 -1 -2.4 -8.6z" fill="${F.rod}" ${st(1.1)}/><circle cx="${a - 3}" cy="${b - 49}" r="1.2" fill="${B}"/><circle cx="${a + 3}" cy="${b - 49}" r="1.2" fill="${B}"/><path d="M${a} ${b - 46.4}l9 2 -9 1.4z" fill="${F.rust}" ${st(.9)}/><path d="M${a - 3.4} ${b - 43}q3.4 2 6.8 0" fill="none" stroke="${B}" stroke-width="1" stroke-dasharray="1 1.2"/><rect x="${a - 9}" y="${b - 56.6}" width="18" height="3" rx="1" fill="${F.sort}" ${st(1)}/><rect x="${a - 6}" y="${b - 67}" width="12" height="11" fill="${F.sort}" ${st(1.2)}/><path d="M${a - 6} ${b - 59.4}h12" stroke="${F.rod}" stroke-width="2"/>`; });
K('kjegle', 'Trafikkjegle', 'vors', 30, 0, 1, 1, (L) => { const [a, b] = L.p(.5, .52, 3);
  return L.b(.24, .26, 0, .52, .52, 3, F.rust) + `<path d="M${a - 9} ${b}l6.4 -30q2.6 -2.4 5.2 0l6.4 30q-9 4.4 -18 0z" fill="${F.rust}" ${st()}/><path d="M${a - 6.9} ${b - 10}q6.9 3 13.8 0l-1.3 -6q-5.6 2.4 -11.2 0zM${a - 4.6} ${b - 20.6}q4.6 2 9.2 0l-1 -4.6q-3.6 1.4 -7.2 0z" fill="#fff" ${st(1)}/><path d="M${a + 2} ${b - 30}l5.6 27q1.6 -.6 1.4 -3l-5 -23.4z" fill="${B}" opacity=".16"/><ellipse cx="${a}" cy="${b - 30.6}" rx="2.6" ry="1.1" fill="${mork(F.rust, .7)}" ${st(.9)}/>`; });
K('robot', 'Roboten Robert', 'fest', 900, 1, 1, 1, (L) => { const bl = Math.floor(L.t * 6 / Math.PI) % 2, [a, b] = L.p(.5, .5, 48), [ha, hb] = L.p(.2, .5, 24), [hc, hd] = L.p(.8, .5, 24), v = Math.sin(L.t * 2) * 4;
  return L.b(.28, .38, 0, .16, .26, 8, '#565C66') + L.b(.56, .38, 0, .16, .26, 8, '#565C66') + `<path d="M${ha + 3} ${hb - 6}q-8 4 -6 ${(14 + v).toFixed(1)}" fill="none" stroke="${B}" stroke-width="5" stroke-linecap="round"/><path d="M${ha + 3} ${hb - 6}q-8 4 -6 ${(14 + v).toFixed(1)}" fill="none" stroke="${F.graa}" stroke-width="2.6" stroke-linecap="round"/>`
    + L.b(.26, .32, 8, .48, .36, 22, F.graa) + L.f(.26, .68, 8, `<rect x="2" y="-19" width="11.4" height="12" rx="1" fill="${F.marine}" ${st(.9)}/><circle cx="5" cy="-15.4" r="1.4" fill="${bl ? F.rod : '#5A1E1E'}"/><circle cx="9" cy="-15.4" r="1.4" fill="${bl ? '#1E5A3A' : F.mint}"/><path d="M4 -10.6h7.4" stroke="${F.gul}" stroke-width="1.4"/><path d="M3 -4h9.4" stroke="${B}" stroke-width=".8" opacity=".4"/>`)
    + `<path d="M${hc - 3} ${hd - 6}q8 4 6 ${(14 - v).toFixed(1)}" fill="none" stroke="${B}" stroke-width="5" stroke-linecap="round"/><path d="M${hc - 3} ${hd - 6}q8 4 6 ${(14 - v).toFixed(1)}" fill="none" stroke="${F.graa}" stroke-width="2.6" stroke-linecap="round"/><circle cx="${(hc + 3).toFixed(1)}" cy="${(hd + 9 - v).toFixed(1)}" r="2.6" fill="${F.rod}" ${st(1)}/><circle cx="${(ha - 3).toFixed(1)}" cy="${(hb + 9 + v).toFixed(1)}" r="2.6" fill="${F.rod}" ${st(1)}/>`
    + L.syl(.5, .5, 30, 3, 3, '#565C66', 1.2) + L.b(.3, .34, 33, .4, .3, 15, '#D9D9D9') + L.f(.3, .64, 33, `<rect x="1.6" y="-12.6" width="9.6" height="6" rx="1" fill="${F.sort}"/><circle cx="4.2" cy="-9.6" r="1.6" fill="${bl ? F.mint : F.gul}"/><circle cx="8.6" cy="-9.6" r="1.6" fill="${bl ? F.mint : F.gul}"/><path d="M3.4 -3.4h6M4.4 -4.6v2.4M6.4 -4.6v2.4M8.4 -4.6v2.4" stroke="${B}" stroke-width=".7"/>`) + `<path d="M${a} ${b}v-8" ${st(1.4)}/><circle cx="${a}" cy="${b - 9.4}" r="2.4" fill="${bl ? F.rod : '#7A1E24'}" ${st(1)}/>`; });
// På veggen
VK('lyslenke', 'Lyslenke', 'fest', 60, 0, 2, (W) => W.f(0, 98, `<path d="M0 0q16 12 32 0q16 12 32 0" fill="none" ${st(1.2)}/>` + Array.from({ length: 8 }, (_, i) => { const x = 4 + i * 8, s = (x % 32) / 32, y = 24 * s * (1 - s), pa = Math.floor(tid * 6 / Math.PI + i) % 3 > 0; return `<path d="M${x} ${y.toFixed(1)}v2" ${st(1)}/><ellipse cx="${x}" cy="${(y + 4.6).toFixed(1)}" rx="2.4" ry="3" fill="${[F.gul, F.rust, F.mint, F.rosa, F.bla][i % 5]}" ${st(.9)} opacity="${pa ? 1 : .4}"/>`; }).join('')));
VK('plakatv', 'Filmplakat', 'vors', 50, 0, 1, (W) => W.f(.12, 46, `<rect x="0" y="-44" width="24" height="42" fill="${F.marine}" ${st(1.4)}/><circle cx="16.6" cy="-34" r="5" fill="${F.gul}"/><circle cx="5" cy="-38" r=".7" fill="#fff"/><circle cx="9" cy="-30" r=".6" fill="#fff"/><path d="M0 -14l4 -6 3 3 4 -9 4 6 3 -4 6 8v14h-24z" fill="${F.sort}"/><rect x="5.6" y="-17" width="1.4" height="1.6" fill="${F.gul}"/><rect x="12" y="-20" width="1.4" height="1.6" fill="${F.gul}"/><rect x="17" y="-15" width="1.4" height="1.6" fill="${F.gul}"/><rect x="3" y="-9" width="18" height="3" fill="${F.rod}"/><rect x="6" y="-5" width="12" height="1.2" fill="#fff" opacity=".7"/><rect x="-1.4" y="-45.4" width="4.6" height="2.6" fill="${F.beige}" opacity=".9"/><rect x="20.8" y="-45.4" width="4.6" height="2.6" fill="${F.beige}" opacity=".9"/>`));
VK('gitarv', 'Elgitar på veggen', 'fest', 220, 0, 1, (W) => W.f(.5, 44, `<g transform="rotate(14)"><rect x="-2" y="-52" width="4" height="34" fill="${F.brun}" ${st(1.1)}/><path d="M-3 -61h5.4l2 9h-7.4z" fill="${F.sort}" ${st(1.1)}/><circle cx="-4" cy="-58.6" r=".9" fill="${F.graa}"/><circle cx="-4" cy="-55.4" r=".9" fill="${F.graa}"/><circle cx="-4" cy="-52.6" r=".9" fill="${F.graa}"/><path d="M-3 -22q-8 -4 -9 3q0 4 3 6q-4 4 -3 10q2 7 12 7t12 -7q1 -6 -3 -10q4 -4 2 -8q-2 -4 -8 -1z" fill="${F.rod}" ${st(1.8)}/><path d="M-6 -8q0 -5 6 -5h4q3 4 1 9t-8 3q-3 -2 -3 -7z" fill="#fff" ${st(.8)}/><rect x="-3.6" y="-12" width="7.2" height="2" fill="${F.sort}"/><rect x="-3.6" y="-7" width="7.2" height="2" fill="${F.sort}"/><circle cx="6" cy="0" r="1.1" fill="${F.gull}"/><circle cx="3" cy="1.6" r="1.1" fill="${F.gull}"/><path d="M-1 -52v48M1 -52v48" stroke="#fff" stroke-width=".5" opacity=".8"/></g><path d="M-4.6 -20h9.2" ${st(2)}/>`));
VK('tvvegg', 'Flatskjerm', 'rik', 600, 0, 2, (W) => { const bx = 27 + Math.sin(tid) * 17, by = -18 + Math.cos(tid * 2) * 6;
  return W.f(.15, 50, `<rect x="0" y="-36" width="54" height="34" rx="2" fill="${F.sort}" ${st(1.6)}/><rect x="2.4" y="-33.6" width="49.2" height="29.2" fill="${F.gronn}"/><path d="M27 -33.6v29.2M2.4 -26h7v14h-7M51.6 -26h-7v14h7" fill="none" stroke="#fff" stroke-width=".9" opacity=".8"/><circle cx="27" cy="-19" r="5" fill="none" stroke="#fff" stroke-width=".9" opacity=".8"/><circle cx="${bx.toFixed(1)}" cy="${by.toFixed(1)}" r="1.6" fill="#fff" ${st(.6)}/><circle cx="14" cy="-22" r="1.4" fill="${F.rod}"/><circle cx="20" cy="-13" r="1.4" fill="${F.rod}"/><circle cx="36" cy="-24" r="1.4" fill="${F.bla}"/><circle cx="41" cy="-14" r="1.4" fill="${F.bla}"/><rect x="3.6" y="-32.4" width="13" height="4" fill="${F.sort}" opacity=".8"/><circle cx="50" cy="-3" r=".7" fill="${F.rod}"/>`); });
VK('hengeplante', 'Hengeplante', 'jungel', 80, 0, 1, (W) => { const [x1, y1] = W.p(.5, 86, 0), [x2, y2] = W.p(.5, 84, .26), sv = Math.sin(tid) * 1.2;
  return W.f(.5, 88, `<rect x="-3" y="-4" width="6" height="8" rx="1.4" fill="#3A3A44" ${st(1.1)}/>`) + `<path d="M${x1} ${y1}L${x2} ${y2}" stroke="${B}" stroke-width="4.4" stroke-linecap="round"/><path d="M${x1} ${y1}L${x2} ${y2}" stroke="#3A3A44" stroke-width="2.2" stroke-linecap="round"/>`
    + W.s(.5, 84, .26, `<path d="M0 0l-7 13M0 0l7 13M0 0v13" fill="none" stroke="${B}" stroke-width="1"/><path d="M-5 20q${-6 + sv} 9 -4 20M5 20q${7 + sv} 10 3 24M-1 22q${-2 + sv} 12 1 30" fill="none" stroke="${G3[1]}" stroke-width="1.8" stroke-linecap="round"/>` + [[-8, 28], [-9.4, 36], [8.4, 30], [9, 40], [-1.4, 34], [0, 46], [-7, 41], [6.4, 45]].map(([x, y], i) => `<ellipse cx="${x + sv * .6}" cy="${y}" rx="2.6" ry="1.7" fill="${G3[i % 3]}" ${st(.6)}/>`).join('') + `<path d="M-8.4 12h16.8l-2.4 9.6h-12z" fill="${F.rust}" ${st(1.5)}/><path d="M-8.4 12h16.8" ${st(2.4)}/>` + lov(-4, 13, -40, .42, G3[0]) + lov(4, 13, 38, .42, G3[2]) + lov(0, 12, 0, .5, G3[1])); }, { ut: .3, hoyt: 1 });
['kontorstol', 'gyngestol', 'benk', 'kinostol', 'eggstol', 'sjeselong', 'spisebord', 'skrivepult', 'glassbord', 'pokerbord', 'nattbord', 'enkeltseng', 'himmelseng', 'futon', 'kommode', 'klesskap', 'vinreol', 'kandelaber', 'papirlykt', 'balpanne', 'kaktus', 'monstera', 'bambus', 'juletre', 'rutete', 'dormatte', 'bordtennis', 'trommer', 'gitar', 'karaoke', 'flipper', 'kaffe', 'olkran', 'pizzaovn', 'brus', 'isdisk', 'stupebrett', 'fontene', 'telt', 'badekar', 'toalett', 'vask', 'badeand', 'gullfisk', 'byste', 'snomann', 'kjegle', 'robot', 'lyslenke', 'plakatv', 'gitarv', 'tvvegg', 'hengeplante'].forEach((id) => { (kat[id] || vkat[id]).ny = 1; });
/* Innervegger (eier, 16. des 2026): de står på kanten mellom to ruter, ikke på ruta. rot 0 = bakkanten (langs x), rot 1 =
   venstre kant (langs y). Siden vi ser, vender mot ruta selv og får veggen til rommet der (soneStil). Lave, så alle ses. */
const INNH = 48;
function kantTegn(typ) { return (L) => {
  const m = L.m, s = soneStil(ROM[naa], m.x, m.y), lang = !(m.rot % 2), h = typ === 'halv' ? 26 : INNH, f = lang ? s.vegg : mork(s.vegg, .93), cap = mork(s.vegg, .86);
  const kl = (a0, a1, hh) => lang ? boksP(P, m.x + a0, m.y - .07, 0, a1 - a0, .14, hh, f) + polyg([P(m.x + a0, m.y + .07, hh), P(m.x + a1, m.y + .07, hh), P(m.x + a1, m.y + .07, 0), P(m.x + a0, m.y + .07, 0)], f, 2) + boksP(P, m.x + a0 - .02, m.y - .09, hh, a1 - a0 + .04, .18, 2.5, cap)
    : boksP(P, m.x - .07, m.y + a0, 0, .14, a1 - a0, hh, f) + polyg([P(m.x + .07, m.y + a0, hh), P(m.x + .07, m.y + a1, hh), P(m.x + .07, m.y + a1, 0), P(m.x + .07, m.y + a0, 0)], f, 2) + boksP(P, m.x - .09, m.y + a0 - .02, hh, .18, a1 - a0 + .04, 2.5, cap);
  if (typ === 'dor') return kl(0, .16, h) + kl(.84, 1, h);
  /* mønsteret på siden vi ser: lånt fra ytterveggen og klippet til flata */
  let mo = ''; if (s.veggM && s.veggM !== 'ens') { const o = lang ? P(m.x, m.y + .07) : P(m.x + .07, m.y), o0 = P(0, 0), id = `kk${m.x}_${m.y}_${m.rot & 1}`, q = lang ? [P(0, 0, h), P(1, 0, h), P(1, 0, 0), P(0, 0, 0)] : [P(0, 0, h), P(0, 1, h), P(0, 1, 0), P(0, 0, 0)];
    mo = `<g transform="translate(${(o[0] - o0[0]).toFixed(1)} ${(o[1] - o0[1]).toFixed(1)})"><clipPath id="${id}"><polygon points="${pk(q)}"/></clipPath><g clip-path="url(#${id})">${veggMonster({ nx: lang ? 1 : 0, ny: lang ? 0 : 1, vegg: s.vegg }, s.veggM, true)}</g>${polyg(q, 'none', 2)}</g>`; }
  return kl(0, 1, h) + mo;
}; }
K('innv', 'Innervegg', 'vors', 40, 0, 1, 1, kantTegn('hel'), { kant: 1, ny: 1 });
K('innvd', 'Vegg med åpning', 'vors', 60, 0, 1, 1, kantTegn('dor'), { kant: 1, apen: 1, ny: 1 });
K('innvh', 'Halvvegg', 'vors', 30, 0, 1, 1, kantTegn('halv'), { kant: 1, ny: 1 });
// Katalogen sortert etter hva tingen er
const TYPEKART = { sitte: 'sofa stol sekk tommer kubbe trone chester skinnstol pute krakk gullsofa gamestol kontorstol gyngestol benk kinostol eggstol sjeselong', bord: 'bord olbong eikebord tebord gaming spisebord skrivepult glassbord pokerbord', seng: 'seng hems enkeltseng himmelseng futon nattbord koye',
  lager: 'bokhylle safe pokalskap kiste ved kommode klesskap vinreol', lys: 'lampe lava lykt fakkel peis neon kule kandelaber papirlykt balpanne', plante: 'plante palme bonsai bregne banan sakura kaktus monstera bambus juletre', teppe: 'stripe rundt skinn filler loper perser rutete dormatte',
  spill: 'hoyttaler arkade dj jukeboks tv plate biljard slot fotball mikrofon flygel sjakk gong badeball bordtennis trommer gitar karaoke flipper', mat: 'kjoleskap champ tiki bar popcorn kjokken grill globus kassa kaffe olkran pizzaovn brus isdisk', ute: 'basseng parasoll flamingo boblebad koi solseng stupebrett fontene telt',
  bad: 'badekar toalett vask badeand gulltoalett', skille: 'innv innvd innvh hekk gjerde shoji' };
const TYPEAV = {}; Object.entries(TYPEKART).forEach(([t, ids]) => ids.split(' ').forEach((id) => { TYPEAV[id] = t; }));
const typeAv = (k) => k.vegg ? 'vegg' : k.flis ? 'gulv' : TYPEAV[k.id] || 'pynt';
// Priser etter hvor ettertraktet tingen ventes å bli (en vanlig kveld gir rundt 130 vorskroner)
Object.entries({ kiosk: 1500, trone: 2000, basseng: 1800, boblebad: 1400, dj: 800, jukeboks: 700, arkade: 800, flygel: 1600, kiste: 2500, gullbar: 1500, gris: 1200, akvarium: 700, koi: 1100, bjorn: 900, slot: 1200, flamingo: 300, peis: 450, seng: 300, gaming: 450, biljard: 900, rustning: 1000, perser: 600, katt: 700, totem: 600, papegoye: 800, tv: 250, bar: 450, popcorn: 350, chester: 550, sofa: 150, bord: 50, tiki: 500, palme: 200, champ: 350, safe: 500, foss: 900, speil: 250, neonv: 400, elg: 450, basket: 180, sakura: 400 }).forEach(([id, p]) => { const k = kat[id] || vkat[id]; if (k && k.sj < 2) k.pris = p; });
// Skjult fra butikken (eierbordet): tingen kan ikke kjøpes lenger, men den som har den, beholder den. sj 3 = skjult. Står etter prisene, så prisen gjelder også mens tingen er skjult.
[].forEach((id) => { const k = kat[id] || vkat[id]; if (k && k.sj < 2) k.sj = 3; });


// --- Grunnleggerpakken: gull i Mittvors-stil, bare for dem som var med fra starten ---
const GLYS = '#FFE89A', GMK = mork(F.gull, .74), GP = { opplag: 500, grunnl: 1 };
K('gullskal', 'Den gylne skålen', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 24), g = F.gull;
  return `<circle cx="${a}" cy="${b - 30}" r="${(27 + Math.sin(L.t * 3) * 2).toFixed(1)}" fill="${F.gul}" opacity=".2"/>` + L.b(.2, .24, 0, .6, .56, 20, F.sort) + L.f(.2, .8, 0, `<rect x="3" y="-15.6" width="13.2" height="10" fill="${g}" ${st(.8)}/>` + rett(L, 19.2, `<text x="9.6" y="-8" font-size="6.4" font-weight="900" text-anchor="middle" fill="${B}">MV</text>`)) + L.b(.16, .2, 20, .68, .64, 4, g)
    + `<ellipse cx="${a}" cy="${b - 1}" rx="9.4" ry="4.2" fill="${g}" ${st()}/><path d="M${a - 2.4} ${b - 2}q1.4 -8 0 -15h4.8q-1.4 7 0 15z" fill="${GMK}" ${st(1.4)}/><ellipse cx="${a}" cy="${b - 10}" rx="4" ry="2.2" fill="${g}" ${st(1.2)}/>`
    + `<path d="M${a - 15} ${b - 46}q0 29 15 31q15 -2 15 -31z" fill="${g}" ${st()}/><path d="M${a + 6} ${b - 46}q2 21 -4 30q12 -4 13 -30z" fill="${B}" opacity=".14"/><path d="M${a - 11} ${b - 41}q0 14 5 21" fill="none" stroke="${GLYS}" stroke-width="2.6" stroke-linecap="round"/><path d="M${a - 12.6} ${b - 31}q12.6 6 25.2 0M${a - 10.6} ${b - 26}q10.6 5 21.2 0" fill="none" stroke="${GMK}" stroke-width="1.1"/>` + [-8, -3, 2, 7].map((x) => `<path d="M${a + x} ${b - 28.4}q2 -2.6 4 0q-2 2.6 -4 0z" fill="${GMK}"/>`).join('')
    + `<ellipse cx="${a}" cy="${b - 46}" rx="15" ry="5" fill="${GLYS}" ${st()}/><ellipse cx="${a}" cy="${b - 45.4}" rx="11.6" ry="3.4" fill="#FFF6D6"/>` + [0, 1, 2, 3].map((i) => { const t = (L.t * .6 + i / 4) % 1; return `<circle cx="${(a - 6 + i * 4 + Math.sin(L.t * 3 + i) * 1.4).toFixed(1)}" cy="${(b - 47 - t * 16).toFixed(1)}" r="${(1.6 - t).toFixed(1)}" fill="#fff" ${st(.6)} opacity="${(1 - t).toFixed(2)}"/>`; }).join('') + gnist(a, b - 38, L.t); }, GP);
K('gstatue', 'Gullfiguren', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 18), g = F.gull;
  return L.b(.2, .24, 0, .6, .54, 14, F.sort) + L.f(.2, .78, 0, `<rect x="2.6" y="-11" width="14" height="7" fill="${g}" ${st(.8)}/>` + rett(L, 19.2, `<text x="9.6" y="-5.4" font-size="4" font-weight="900" text-anchor="middle" fill="${B}">2026</text>`)) + L.b(.17, .21, 14, .66, .6, 4, g)
    + `<path d="M${a - 6.4} ${b}v-15h5.4v15zM${a + 1} ${b}v-15h5.4v15z" fill="${GMK}" ${st(1.4)}/><rect x="${a - 12.6}" y="${b - 34}" width="5" height="16" rx="2.4" fill="${GMK}" ${st(1.3)}/><rect x="${a - 8}" y="${b - 36}" width="16" height="23" rx="3" fill="${g}" ${st()}/><path d="M${a + 3} ${b - 35}h3q2 0 2 3v18h-4z" fill="${B}" opacity=".14"/><path d="M${a + 8} ${b - 32}l8.4 -15" stroke="${B}" stroke-width="6.6" stroke-linecap="round"/><path d="M${a + 8} ${b - 32}l8.4 -15" stroke="${g}" stroke-width="3.6" stroke-linecap="round"/><path d="M${a + 13} ${b - 57}h8.6l-1.6 9h-5.4z" fill="${GLYS}" ${st(1.2)}/><ellipse cx="${a + 17.3}" cy="${b - 57}" rx="4.3" ry="1.4" fill="#fff" ${st(.8)}/>`
    + `<rect x="${a - 13.4}" y="${b - 65}" width="26.8" height="27" rx="9.4" fill="${g}" ${st()}/><path d="M${a + 5} ${b - 64}q8 1 8 9v9q0 8 -7 8q3 -13 -1 -26z" fill="${B}" opacity=".13"/><path d="M${a - 13.4} ${b - 55}q3 -13 14 -11.6q10 0 12.6 9q-6 -4.6 -12 -2.4q-8 -.6 -14.6 5z" fill="${GMK}" ${st(1.3)}/><circle cx="${a - 1.6}" cy="${b - 50}" r="2.4" fill="${B}"/><circle cx="${a + 8}" cy="${b - 50}" r="2.4" fill="${B}"/><circle cx="${a - 1}" cy="${b - 50.8}" r=".8" fill="${GLYS}"/><circle cx="${a + 8.6}" cy="${b - 50.8}" r=".8" fill="${GLYS}"/><path d="M${a} ${b - 44}q3.6 3 7.4 0" fill="none" ${st(1.4)}/><path d="M${a - 10} ${b - 58}q1 -4 5 -5" fill="none" stroke="${GLYS}" stroke-width="2.2" stroke-linecap="round"/>` + gnist(a, b - 50, L.t + 1); }, GP);
K('gullbong', 'Gullbong', 'rar', 0, 2, 2, 1, (L) => { const g = F.gull, kopper = [[.16, .34], [.16, .5], [.16, .66], [.3, .42], [.3, .58], [.44, .5]], alle = [...kopper, ...kopper.map(([u, v]) => [2 - u, v])].sort((p, q) => p[0] + p[1] - q[0] - q[1]), s = Math.sin(L.t * 2), [x, y] = L.p(1 + s * .6, .5, 22 + (1 - s * s) * 20);
  return bordben(L, 2, 1, 16, g) + L.b(0, .06, 16, 2, .88, 4, HVIT) + L.fl([[.04, .1, 20.1], [1.96, .1, 20.1], [1.96, .9, 20.1], [.04, .9, 20.1]], 'none', 1.4, `stroke="${g}"`) + L.fl([[.99, .1, 20.1], [1.01, .1, 20.1], [1.01, .9, 20.1], [.99, .9, 20.1]], g, 0)
    + L.g(0, 0, 20.2, `<text x="1" y=".6" font-size=".3" font-weight="900" text-anchor="middle" fill="${g}" opacity=".55">MITTVORS</text>`) + alle.map(([u, v]) => L.syl(u, v, 20, 2.6, 4.6, g, .9)).join('') + `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="2.2" fill="#fff" ${st(.9)}/>` + L.f(0, .94, 16, `<path d="M1 -2h62" stroke="${g}" stroke-width="1.6"/>`); }, GP);
K('gullflaske', 'Magnum på is', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 16), g = F.gull;
  return L.syl(.5, .5, 0, 9, 2.4, g) + L.syl(.5, .5, 2.4, 2.4, 13, g, 1.4) + `<g transform="rotate(13 ${a} ${b - 20})"><rect x="${a - 4.6}" y="${b - 50}" width="9.2" height="32" rx="2.4" fill="${F.flaske}" ${st(1.5)}/><rect x="${a - 2.6}" y="${b - 61}" width="5.2" height="12" rx="1" fill="${g}" ${st(1.1)}/><rect x="${a - 4.6}" y="${b - 40}" width="9.2" height="8" fill="${HVIT}"/><path d="M${a - 2.4} ${b - 36}h4.8" stroke="${g}" stroke-width="1.4"/><path d="M${a - 2.6} ${b - 46}v14" stroke="#fff" stroke-width="1.2" opacity=".4"/></g>`
    + `<path d="M${a - 13} ${b - 21}l3 21q10 4.4 20 0l3 -21z" fill="${g}" ${st()}/><path d="M${a + 5} ${b - 20}l-1.6 21.4q4 -.6 6.6 -1.4l3 -20z" fill="${B}" opacity=".14"/><path d="M${a - 9} ${b - 17}l2 15" stroke="${GLYS}" stroke-width="2.4" stroke-linecap="round"/><path d="M${a - 11.4} ${b - 10}q11.4 4 22.8 0" fill="none" stroke="${GMK}" stroke-width="1.1"/><ellipse cx="${a}" cy="${b - 21}" rx="13" ry="4.8" fill="${GLYS}" ${st()}/>` + [[-8, -22, 10], [-2, -20, -14], [5, -22, 22], [9, -21, -8]].map(([x, y, v]) => `<rect x="${a + x - 2.4}" y="${b + y - 2.4}" width="4.8" height="4.8" rx="1" fill="#E8F6FB" ${st(.8)} transform="rotate(${v} ${a + x} ${b + y})"/>`).join('')
    + `<circle cx="${a - 14.6}" cy="${b - 14}" r="2.6" fill="none" ${st(1.6)}/><circle cx="${a + 14.6}" cy="${b - 14}" r="2.6" fill="none" ${st(1.6)}/>` + gnist(a + 2, b - 40, L.t + 2); }, GP);
K('gteppe', 'Grunnleggerteppet', 'rar', 0, 2, 2, 2, (L) => { const g = F.gull;
  return L.fl([[0, 0], [2, 0], [2, 2], [0, 2]], F.rust) + L.fl([[.08, .08], [1.92, .08], [1.92, 1.92], [.08, 1.92]], 'none', 2.4, `stroke="${g}"`) + L.fl([[.18, .18], [1.82, .18], [1.82, 1.82], [.18, 1.82]], 'none', 1, `stroke="${GLYS}"`)
    + ring(18, 1, 1, .62, .62).map(([u, v]) => { const [x, y] = L.p(u, v); return `<ellipse cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" rx="3.4" ry="1.7" fill="${g}" stroke="${B}" stroke-width=".7"/>`; }).join('') + L.g(0, 0, 0, `<text x="1" y="1.24" font-size=".68" font-weight="900" text-anchor="middle" fill="${g}" stroke="${B}" stroke-width=".035">MV</text>`)
    + [[.3, .3], [1.7, .3], [1.7, 1.7], [.3, 1.7]].map(([u, v]) => L.fl([[u, v - .08], [u + .08, v], [u, v + .08], [u - .08, v]], GLYS, .8)).join(''); }, { flat: 1, ...GP });
VK('gneon', 'Gullskiltet «MITTVORS»', 'rar', 0, 2, 2, (W) => { const p = (.82 + .18 * Math.sin(tid * 2)).toFixed(2), g = F.gull;
  return W.f(.1, 54, `<rect x="-1" y="-29" width="62" height="30" rx="4" fill="${g}" ${st(1.8)}/><rect x="1.6" y="-26.4" width="56.8" height="24.8" rx="2.4" fill="${F.sort}"/><rect x="3.6" y="-24.4" width="52.8" height="20.8" rx="1.6" fill="none" stroke="${GLYS}" stroke-width="1.1" opacity="${p}"/><text x="30" y="-9.6" font-size="10.4" font-weight="900" text-anchor="middle" fill="${g}" stroke="${g}" stroke-width="2.2" opacity="${(p * .45).toFixed(2)}">MITTVORS</text><text x="30" y="-9.6" font-size="10.4" font-weight="900" text-anchor="middle" fill="${GLYS}">MITTVORS</text><path d="M30 -23.6l.9 1.9 2.1 .3 -1.5 1.5 .4 2.1 -1.9 -1 -1.9 1 .4 -2.1 -1.5 -1.5 2.1 -.3z" fill="${g}" opacity="${p}"/><path d="M8 -6.4h44" stroke="${g}" stroke-width="1"/>`); }, GP);
VK('gplakett', 'Grunnleggerplaketten', 'rar', 0, 2, 1, (W) => W.f(.5, 40, `<g transform="scale(1.45)"><path d="M-13 -32h26v23q-13 13 -26 0z" fill="${F.gull}" ${st(1.8)}/><path d="M-10.4 -29.4h20.8v19.4q-10.4 10 -20.8 0z" fill="${F.sort}"/><path d="M0 -28l1.3 2.7 3 .4 -2.2 2.1 .5 3 -2.6 -1.4 -2.6 1.4 .5 -3 -2.2 -2.1 3 -.4z" fill="${F.gull}"/><text y="-15.4" font-size="2.7" font-weight="900" text-anchor="middle" fill="${GLYS}">GRUNNLEGGER</text><text y="-8.4" font-size="6.4" font-weight="900" text-anchor="middle" fill="${F.gull}">2026</text><text y="-4.4" font-size="2.4" font-weight="900" text-anchor="middle" fill="${GLYS}">NR. 37</text><path d="M-9.6 -31q-3 -5 0 -8M9.6 -31q3 -5 0 -8" fill="none" ${st(1.2)}/><path d="M-12 -27l3 22" stroke="${GLYS}" stroke-width="1.6" stroke-linecap="round" opacity=".7"/></g>`), GP);
const GPAKKE = ['gullskal', 'gstatue', 'gullbong', 'gullflaske', 'gteppe', 'gneon', 'gplakett'];


// --- Runde 15: finere gullting, og ting som må ligge i vann ---
const gsokkel = (L, h, tekst, fs) => L.b(.12, .16, 0, .76, .72, 4, F.gull) + L.b(.2, .24, 4, .6, .56, h, F.sort) + L.f(.2, .8, 4, `<rect x="2" y="${-(h - 2.4)}" width="15.2" height="${h - 4.8}" rx="1" fill="${F.gull}" ${st(.8)}/><rect x="3.2" y="${-(h - 3.6)}" width="12.8" height="${h - 7.2}" fill="none" stroke="${GMK}" stroke-width=".5"/>` + rett(L, 19.2, `<text x="9.6" y="${-(h / 2 - fs * .36)}" font-size="${fs}" font-weight="900" text-anchor="middle" fill="${B}">${tekst}</text>`)) + L.b(.15, .19, 4 + h, .7, .66, 3, F.gull) + L.b(.22, .26, 7 + h, .56, .52, 2, GLYS);
const hank = (a, b, s) => `<path d="M${a + s * 13.6} ${b - 45}q${s * 11} -3 ${s * 10.4} 7q${-s * .6} 9 ${-s * 11.4} 10" fill="none" stroke="${B}" stroke-width="5.6" stroke-linecap="round"/><path d="M${a + s * 13.6} ${b - 45}q${s * 11} -3 ${s * 10.4} 7q${-s * .6} 9 ${-s * 11.4} 10" fill="none" stroke="${F.gull}" stroke-width="2.6" stroke-linecap="round"/>`;
K('gullskal', 'Den gylne skålen', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 25), g = F.gull;
  return gsokkel(L, 16, 'MV', 7)
    + `<ellipse cx="${a}" cy="${b - 1}" rx="10" ry="4.4" fill="${g}" ${st()}/><ellipse cx="${a}" cy="${b - 3.4}" rx="6.6" ry="2.8" fill="${GLYS}" ${st(1.2)}/><path d="M${a - 2.2} ${b - 4}q1.2 -6 0 -12h4.4q-1.2 6 0 12z" fill="${GMK}" ${st(1.4)}/><ellipse cx="${a}" cy="${b - 10}" rx="4.4" ry="2.8" fill="${g}" ${st(1.3)}/><path d="M${a - 2.6} ${b - 10.6}q2.6 -1.6 5.2 0" fill="none" stroke="${GLYS}" stroke-width="1"/>`
    + hank(a, b, -1) + hank(a, b, 1)
    + `<path d="M${a - 15} ${b - 48}q0 30 15 32q15 -2 15 -32z" fill="${g}" ${st()}/><path d="M${a + 6} ${b - 48}q2 22 -4 31q12 -4 13 -31z" fill="${B}" opacity=".14"/><path d="M${a - 11} ${b - 43}q0 12 4 19" fill="none" stroke="${GLYS}" stroke-width="2.6" stroke-linecap="round"/>`
    + [-9, -5.4, -1.8, 1.8, 5.4, 9].map((x) => `<path d="M${a + x} ${b - 27.6}q${-x * .18} 6 ${-x * .62} 10.4" fill="none" stroke="${GMK}" stroke-width="1"/>`).join('')
    + `<path d="M${a - 14.2} ${b - 36}q14.2 6.8 28.4 0v4.6q-14.2 6.8 -28.4 0z" fill="${GLYS}" ${st(1.1)}/>` + [[-9.4, -30.9, F.bla], [-4.8, -29.5, F.rod], [0, -29.1, F.mint], [4.8, -29.5, F.rod], [9.4, -30.9, F.bla]].map(([x, y, f]) => `<circle cx="${a + x}" cy="${b + y}" r="1.5" fill="${f}" ${st(.7)}/>`).join('')
    + `<path d="M${a} ${b - 44.6}l1.1 2.3 2.5 .3 -1.8 1.8 .4 2.5 -2.2 -1.2 -2.2 1.2 .4 -2.5 -1.8 -1.8 2.5 -.3z" fill="${GMK}"/>`
    + `<ellipse cx="${a}" cy="${b - 48}" rx="15" ry="5" fill="${GLYS}" ${st()}/><ellipse cx="${a}" cy="${b - 47.4}" rx="11.6" ry="3.4" fill="#FFF6D6"/><ellipse cx="${a - 3}" cy="${b - 48}" rx="4" ry="1" fill="#fff"/>` + [0, 1, 2, 3, 4].map((i) => { const t = (L.t * 2 / Math.PI + i / 5) % 1; return `<circle cx="${(a - 7 + i * 3.5 + Math.sin(L.t * 3 + i) * 1.4).toFixed(1)}" cy="${(b - 49 - t * 17).toFixed(1)}" r="${(1.7 - t).toFixed(1)}" fill="#fff" ${st(.6)} opacity="${(1 - t).toFixed(2)}"/>`; }).join('') + gnist(a, b - 40, L.t); }, GP);
K('gstatue', 'Gullfiguren', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 23), g = F.gull, bo = (L.t * 2 / Math.PI) % 1;
  return gsokkel(L, 14, '2026', 4.6)
    + `<rect x="${a - 7.8}" y="${b - 4.6}" width="7" height="4.6" rx="1.8" fill="${GMK}" ${st(1.3)}/><rect x="${a + .8}" y="${b - 4.6}" width="7" height="4.6" rx="1.8" fill="${GMK}" ${st(1.3)}/><path d="M${a - 6.4} ${b - 4}v-13h5.4v13zM${a + 1} ${b - 4}v-13h5.4v13z" fill="${g}" ${st(1.4)}/><path d="M${a - 3.7} ${b - 5}v-10M${a + 3.7} ${b - 5}v-10" stroke="${GMK}" stroke-width=".8"/>`
    + `<rect x="${a - 12.8}" y="${b - 35}" width="5" height="15" rx="2.4" fill="${GMK}" ${st(1.3)}/><circle cx="${a - 10.3}" cy="${b - 19}" r="2.7" fill="${g}" ${st(1.2)}/>`
    + `<rect x="${a - 8}" y="${b - 37}" width="16" height="21.6" rx="3" fill="${g}" ${st()}/><path d="M${a + 3} ${b - 36}h3q2 0 2 3v17h-4z" fill="${B}" opacity=".14"/><path d="M${a - 3.6} ${b - 37}l3.6 8 3.6 -8z" fill="${GLYS}" ${st(1)}/><path d="M${a} ${b - 29}v11.6" stroke="${GMK}" stroke-width=".9"/><circle cx="${a + 1.8}" cy="${b - 25.4}" r=".9" fill="${GMK}"/><circle cx="${a + 1.8}" cy="${b - 21.6}" r=".9" fill="${GMK}"/><path d="M${a - 6} ${b - 28}h3.6" stroke="${GLYS}" stroke-width="1.4"/><path d="M${a - 3.4} ${b - 35.4}l3.4 1.6 -3.4 1.8zM${a + 3.4} ${b - 35.4}l-3.4 1.6 3.4 1.8z" fill="${GMK}" ${st(.8)}/>`
    + `<rect x="${a - 8}" y="${b - 18.6}" width="16" height="3" fill="${GMK}" ${st(1)}/><rect x="${a - 1.8}" y="${b - 19}" width="3.6" height="3.8" fill="${GLYS}" ${st(.8)}/>`
    + `<path d="M${a + 14.2} ${b - 63}h7.6l-1.2 8q-2.6 2.4 -5.2 0z" fill="${GLYS}" ${st(1.2)}/><path d="M${a + 18} ${b - 53.4}v5" ${st(1.4)}/><ellipse cx="${a + 18}" cy="${b - 63}" rx="3.8" ry="1.3" fill="#fff" ${st(.8)}/><circle cx="${(a + 17 + Math.sin(L.t * 4) * 1.2).toFixed(1)}" cy="${(b - 65 - bo * 9).toFixed(1)}" r="${(1.4 - bo * .8).toFixed(1)}" fill="#fff" ${st(.5)} opacity="${(1 - bo).toFixed(2)}"/>`
    + `<path d="M${a + 8} ${b - 33}l9 -14" stroke="${B}" stroke-width="6.6" stroke-linecap="round"/><path d="M${a + 8} ${b - 33}l9 -14" stroke="${g}" stroke-width="3.6" stroke-linecap="round"/><circle cx="${a + 17.6}" cy="${b - 48.4}" r="2.9" fill="${g}" ${st(1.2)}/>`
    + `<circle cx="${a - 13.4}" cy="${b - 51}" r="2.6" fill="${GMK}" ${st(1.2)}/><rect x="${a - 13.4}" y="${b - 66}" width="26.8" height="27" rx="9.4" fill="${g}" ${st()}/><path d="M${a + 5} ${b - 65}q8 1 8 9v9q0 8 -7 8q3 -13 -1 -26z" fill="${B}" opacity="${.13}"/><path d="M${a - 13.4} ${b - 56}q3 -13 14 -11.6q10 0 12.6 9q-6 -4.6 -12 -2.4q-8 -.6 -14.6 5z" fill="${GMK}" ${st(1.3)}/><path d="M${a - 8} ${b - 61}q4 -3.4 9 -3M${a + 3} ${b - 63.6}q4 .6 6.6 3.6" fill="none" stroke="${g}" stroke-width=".9"/>`
    + `<path d="M${a - 4} ${b - 54.6}h4.4M${a + 6} ${b - 54.6}h4.4" stroke="${B}" stroke-width="1.2" stroke-linecap="round"/><circle cx="${a - 1.6}" cy="${b - 50.6}" r="2.4" fill="${B}"/><circle cx="${a + 8}" cy="${b - 50.6}" r="2.4" fill="${B}"/><circle cx="${a - 1}" cy="${b - 51.4}" r=".8" fill="${GLYS}"/><circle cx="${a + 8.6}" cy="${b - 51.4}" r=".8" fill="${GLYS}"/><path d="M${a - .4} ${b - 45}q3.8 3.6 8 0" fill="${GLYS}" ${st(1.3)}/><circle cx="${a - 6.4}" cy="${b - 46.4}" r="1.7" fill="${GLYS}" opacity=".7"/><path d="M${a - 10} ${b - 59}q1 -4 5 -5" fill="none" stroke="${GLYS}" stroke-width="2.2" stroke-linecap="round"/>`
    + `<path d="M${a - 8.4} ${b - 64.6}v-7.4l3.6 3 2.2 -5 2.6 4.4 2.6 -4.4 2.2 5 3.6 -3v7.4z" fill="${GLYS}" ${st(1.3)}/><circle cx="${a}" cy="${b - 67}" r="1.1" fill="${F.rod}"/>` + gnist(a, b - 52, L.t + 1); }, GP);
K('gullflaske', 'Magnum på is', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 19), g = F.gull, isb = (x, y, v, s = 5.4) => `<g transform="rotate(${v} ${a + x} ${b + y})"><rect x="${a + x - s / 2}" y="${b + y - s / 2}" width="${s}" height="${s}" rx="1.1" fill="#DDF3FA" ${st(.8)}/><path d="M${a + x - s / 2 + 1.2} ${b + y - s / 2 + 1.4}h${s - 3}" stroke="#fff" stroke-width="1"/></g>`;
  return L.syl(.5, .5, 0, 10, 2.4, g) + L.syl(.5, .5, 2.4, 6, 1.6, GLYS, 1.2) + L.syl(.5, .5, 4, 2.2, 6, g, 1.3) + `<ellipse cx="${L.p(.5, .5, 11)[0]}" cy="${L.p(.5, .5, 11)[1]}" rx="4" ry="2.6" fill="${GLYS}" ${st(1.2)}/>` + L.syl(.5, .5, 12, 2.2, 5, g, 1.3) + L.syl(.5, .5, 17, 8.6, 2, g, 1.3)
    + `<ellipse cx="${a}" cy="${b - 25}" rx="14.5" ry="5" fill="${GMK}" ${st()}/>`
    + `<g transform="rotate(13 ${a} ${b - 24})"><path d="M${a - 6.2} ${b - 16}v-27q0 -7 3.2 -10.4v-9.6h6v9.6q3.2 3.4 3.2 10.4v27z" fill="${F.flaske}" ${st(1.6)}/><path d="M${a + 2.6} ${b - 16}v-28q0 -6 -1.4 -9.4h1.8q3.2 3.4 3.2 10.4v27z" fill="${B}" opacity=".2"/><path d="M${a - 3.6} ${b - 40}v-4q0 -5 1.6 -7.6" fill="none" stroke="#fff" stroke-width="1.3" opacity=".5" stroke-linecap="round"/><path d="M${a - 3} ${b - 52.6}v-13.6h6v13.6l1.6 4.6h-9.2z" fill="${g}" ${st(1.2)}/><path d="M${a - 4.6} ${b - 48}l1.5 2.2 1.6 -2.2 1.5 2.2 1.5 -2.2 1.6 2.2 1.5 -2.2z" fill="${g}" ${st(.8)}/><rect x="${a - 3.8}" y="${b - 69.4}" width="7.6" height="4" rx="1.6" fill="${GLYS}" ${st(1.1)}/><path d="M${a - 3} ${b - 61}h6" stroke="${GMK}" stroke-width=".8"/><rect x="${a - 6.2}" y="${b - 41}" width="12.4" height="12.4" fill="${HVIT}" ${st(.9)}/><path d="M${a - 5} ${b - 39.4}h10M${a - 5} ${b - 30.2}h10" stroke="${g}" stroke-width="1.1"/><text x="${a}" y="${b - 32.4}" font-size="5.4" font-weight="900" text-anchor="middle" fill="${GMK}">MV</text></g>`
    + isb(-9, -27, 12) + isb(-3.4, -28.6, -16, 6) + isb(7.4, -27.6, 24) + isb(11, -25.6, -8, 4.6) + isb(-6, -24.6, 30, 4.8) + isb(4, -24.4, -20, 5.8)
    + `<path d="M${a - 14.5} ${b - 25}a14.5 5 0 0 0 29 0l-3.6 22.4q-10.9 5.2 -21.8 0z" fill="${g}" ${st()}/><path d="M${a + 5.4} ${b - 20.6}l-1.4 20.4q4 -.6 6.9 -2.4l3.4 -21.6q-4 2.6 -8.9 3.6z" fill="${B}" opacity=".14"/><path d="M${a - 10} ${b - 18.6}l2.2 14" stroke="${GLYS}" stroke-width="2.6" stroke-linecap="round"/>`
    + `<path d="M${a - 13.8} ${b - 20.6}q13.8 8.6 27.6 0" fill="none" stroke="${GLYS}" stroke-width="1.6"/><path d="M${a - 12} ${b - 7.4}q12 6 24 0M${a - 11.6} ${b - 5}q11.6 5.6 23.2 0" fill="none" stroke="${GMK}" stroke-width="1"/>` + [-7, -3.5, 0, 3.5, 7].map((x) => `<path d="M${a + x} ${b - 3.4 + (49 - x * x) * .03}v3" stroke="${GMK}" stroke-width=".9"/>`).join('')
    + `<circle cx="${a - .6}" cy="${b - 11.6}" r="5.2" fill="${GLYS}" ${st(1.1)}/><circle cx="${a - .6}" cy="${b - 11.6}" r="3.9" fill="none" stroke="${GMK}" stroke-width=".6"/><text x="${a - .6}" y="${b - 9.9}" font-size="4.6" font-weight="900" text-anchor="middle" fill="${B}">MV</text>`
    + [-1, 1].map((s) => `<circle cx="${a + s * 14.4}" cy="${b - 17}" r="2" fill="${GMK}" ${st(1)}/><circle cx="${a + s * 15}" cy="${b - 12.6}" r="3" fill="none" stroke="${B}" stroke-width="3"/><circle cx="${a + s * 15}" cy="${b - 12.6}" r="3" fill="none" stroke="${GLYS}" stroke-width="1.2"/>`).join('')
    + `<path d="M${a + 4.6} ${b - 21.6}q4.6 -.6 8.6 -2.8l1.2 10.4q-2.6 -1.4 -4 1.6q-2 -3 -4.6 -.6z" fill="${HVIT}" ${st(1.1)}/><path d="M${a + 7.6} ${b - 21.4}l.6 7.4" stroke="${F.graa}" stroke-width=".7"/>`
    + [[-6.6, -13, 0], [8, -5.6, .4], [-9.4, -6.4, .7]].map(([x, y, f]) => { const t = (L.t / Math.PI + f) % 1; return `<path d="M${a + x} ${(b + y + t * 4).toFixed(1)}q-1.6 2.6 0 3.6q1.6 -1 0 -3.6z" fill="#E8F8FF" opacity="${(.9 - t * .6).toFixed(2)}"/>`; }).join('') + gnist(a + 3, b - 46, L.t + 2); }, GP);
K('pokal', 'Pokal på sokkel', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 26), g = F.gull, ly = '#FFE89A', mk = mork(g, .74), h = (s) => `<path d="M${a + s * 9.6} ${b - 31}q${s * 8.6} -1 ${s * 7.6} 6.4q${-s * .8} 6 ${-s * 8.6} 6.6" fill="none" stroke="${B}" stroke-width="5" stroke-linecap="round"/><path d="M${a + s * 9.6} ${b - 31}q${s * 8.6} -1 ${s * 7.6} 6.4q${-s * .8} 6 ${-s * 8.6} 6.6" fill="none" stroke="${g}" stroke-width="2.2" stroke-linecap="round"/>`;
  return L.b(.16, .16, 0, .68, .68, 4, g) + L.b(.24, .24, 4, .52, .52, 18, mork(g, 1.08)) + L.f(.24, .76, 4, `<rect x="2.4" y="-15.4" width="11.8" height="12.6" rx="1" fill="${F.sort}" ${st(.8)}/>` + rett(L, 16.6, `<text x="8.3" y="-5.8" font-size="9" font-weight="900" text-anchor="middle" fill="${ly}">1</text>`)) + L.b(.18, .18, 22, .64, .64, 4, g)
    + `<ellipse cx="${a}" cy="${b - 1.4}" rx="7.6" ry="3.2" fill="${g}" ${st(1.5)}/><path d="M${a - 1.8} ${b - 2}q1 -4 0 -8h3.6q-1 4 0 8z" fill="${mk}" ${st(1.3)}/><ellipse cx="${a}" cy="${b - 7}" rx="3.4" ry="2" fill="${ly}" ${st(1.1)}/>` + h(-1) + h(1)
    + `<path d="M${a - 10} ${b - 34}q-.6 21 10 23.4q10.6 -2.4 10 -23.4z" fill="${g}" ${st()}/><path d="M${a + 4} ${b - 34}q1.4 16 -2.6 22.6q8.6 -3.6 8.6 -22.6z" fill="${B}" opacity=".14"/><path d="M${a - 7} ${b - 31}q0 9 3 14" fill="none" stroke="${ly}" stroke-width="2.2" stroke-linecap="round"/><path d="M${a - 9.6} ${b - 26}q9.6 4.6 19.2 0M${a - 7.4} ${b - 17}q7.4 3.6 14.8 0" fill="none" stroke="${mk}" stroke-width="1"/><path d="M${a} ${b - 25.4}l1.2 2.5 2.7 .4 -2 1.9 .5 2.7 -2.4 -1.3 -2.4 1.3 .5 -2.7 -2 -1.9 2.7 -.4z" fill="${ly}" ${st(.7)}/>`
    + `<ellipse cx="${a}" cy="${b - 34}" rx="10" ry="3.4" fill="${ly}" ${st(1.6)}/><path d="M${a - 8.4} ${b - 34.6}q8.4 -10.6 16.8 0q-8.4 3 -16.8 0z" fill="${g}" ${st(1.5)}/><path d="M${a - 5} ${b - 36.6}q2 -3.4 5 -3.8" fill="none" stroke="${ly}" stroke-width="1.4" stroke-linecap="round"/><rect x="${a - 1.2}" y="${b - 43}" width="2.4" height="3.6" fill="${mk}" ${st(1)}/><circle cx="${a}" cy="${b - 45}" r="2.6" fill="${ly}" ${st(1.2)}/>` + gnist(a, b - 16, L.t); });
kat.flamingo.kunvann = 1; kat.badeand.kunvann = 1; kat.stupebrett.vedvann = 1;

/* Ligge, bade, sitte i badering, stupe */
Object.assign(kat.seng, { sete: [[0, 1], [1, 1]], ligg: [[.5, 1.84, 'v'], [1.5, 1.84, 'v']], loft: 20 });
Object.assign(kat.himmelseng, { sete: [[0, 1], [1, 1]], ligg: [[.55, 1.8, 'v'], [1.45, 1.8, 'v']], loft: 19 });
Object.assign(kat.enkeltseng, { sete: [[0, 1]], ligg: [[.5, 1.86, 'v']], loft: 16 });
Object.assign(kat.futon, { sete: [[0, 1]], ligg: [[.5, 1.86, 'v']], loft: 7 });
Object.assign(kat.solseng, { sete: [[0, 1]], ligg: [[.5, 1.84, 'v']], loft: 14 });
Object.assign(kat.sjeselong, { sete: [[1, 0]], ligg: [[1.88, .52, 'u']], loft: 14 });
Object.assign(kat.koye, { sete: [[1, 0]], ligg: [[1.7, .5, 'u']], loft: 28 });
Object.assign(kat.badekar, { sete: [[0, 1]], bad: 1, loft: 20 });
Object.assign(kat.boblebad, { sete: [[0, 0], [1, 0], [0, 1], [1, 1]], bad: 1, loft: 20 });
Object.assign(kat.flamingo, { sete: [[0, 0]], bad: 2, loft: 10 });
kat.stupebrett.stup = 1;
const DANS = ['Tråkk', 'Hendene i været', 'Disko', 'Snurr', 'Bølgen', 'Hopp'], YOGA = ['Lotus', 'Treet', 'Krigeren'];
let plask = [];
/* Positur for en figur som står stille: dans på diskogulv, yoga på tatami, zen på sittepute */
function poseAv(f) {
  if (f.stup) return f.stup.t < 1 ? { gaar: 1 } : f.stup.t > 1.7 ? { arm: { h: -172, v: 172 } } : { arm: { h: -150, v: 150 } };
  /* På vei inn i eggstolen: bena i kryss idet kanten legger seg over, så kroppen passer i egget */
  if (f.ov) { const s = seteAv(f); return s && s.m.k === 'eggstol' ? { kryss: 1 } : {}; }
  if (f.sti.length || f.tp) return {};
  if (f.gest && tid < f.gest.til && f.liggV == null) return gestPose(f, tid);
  /* Det som gjentar seg (dans, spilling, pusting) går i appens løkke (APPLOOP), så hvert bilde tegnes bare én gang */
  const t = (typeof APPLOOP === 'function' ? APPLOOP() : tid) + f.x * 1.7 + f.y, pust = `translate(0 0) scale(1 ${(1 + Math.sin(t * 2) * .014).toFixed(4)})`;
  const loop = (p) => { if (typeof APPA !== 'undefined') APPA = 1; return p; };
  if (f.sete && kat[f.sete.m.k].bruk) return loop(brukPose(f, t, kat[f.sete.m.k].bruk));
  if (f.sete) return f.sete.m.k === 'pute' ? loop({ arm: { h: -30, v: 30 }, tf: pust, zen: 1, lukk: 1 }) : f.sete.m.k === 'eggstol' ? { kryss: 1 } : {};
  if (f.bruker) return loop(brukPose(f, t));
  const her = nk(...rute(f)), fl = flisPaa[her];
  if (fl === 'disko') { if (f.dansN == null) f.dansN = f.meg ? 0 : Math.floor(Math.random() * 6); return loop(dansPose(f.meg ? PROF.dans[f.dansN % PROF.dans.length] : f.dansN % 6, t)); }
  if (fl === 'tatami' || yogaP.has(her)) return loop([{ sitt: 1, arm: { h: -30, v: 30 }, tf: pust, zen: 1, lukk: 1 }, { arm: { h: -168, v: 168 }, tf: pust, lukk: 1 }, { gaar: 1, fase: Math.PI / 2, arm: { h: -90, v: 90 }, tf: pust }][(f.yogaN || 0) % 3]);
  return {};
}
function stupStart(f) {
  const m = f.vilStup, [dx, dy] = UT[m.rot || 0]; f.vilStup = null;
  const land = [[m.x + 2 * dx, m.y + 2 * dy], [m.x + dx, m.y + dy]].find(([x, y]) => vannet.has(nk(x, y)) && !sperret.has(nk(x, y)));
  if (!land) { if (f.meg) status('Det er ikke plass i vannet foran stupebrettet.'); return; }
  f.stup = { t: 0, m, fra: [f.x, f.y], brett: [m.x, m.y], tipp: [m.x + dx * .66, m.y + dy * .66], land }; f.retning = [1, 0, 3, 2][m.rot || 0]; f.dyp = 0;
}
function stupSteg(f, dt) {
  const o = f.stup, bl = (p, q, e) => { f.x = p[0] + (q[0] - p[0]) * e; f.y = p[1] + (q[1] - p[1]) * e; }; o.t += dt; f.fase += dt * 11; f.dyp = 0; f.rotv = 0; f.sk = 1;
  if (o.t < .5) { const e = o.t / .5; bl(o.fra, o.brett, e); f.hz = 17 * e + Math.sin(Math.PI * e) * 7; }
  else if (o.t < 1) { bl(o.brett, o.tipp, (o.t - .5) / .5); f.hz = 17; }
  else if (o.t < 1.7) { bl(o.tipp, o.tipp, 0); f.hz = 17 + Math.abs(Math.sin((o.t - 1) / .7 * Math.PI * 2)) * 8; }
  else if (o.t < 2.5) { const e = (o.t - 1.7) / .8; bl(o.tipp, o.land, e); f.hz = 17 + 36 * e - 53 * e * e; f.rotv = 540 * e; }
  else if (o.t < 3.2) { if (!o.plasket) { o.plasket = 1; plask.push({ x: o.land[0], y: o.land[1], t0: tid }); lyd('plask'); } f.x = o.land[0]; f.y = o.land[1]; f.hz = 0; f.sk = 0; }
  else { f.x = o.land[0]; f.y = o.land[1]; f.hz = 0; f.sk = 1; f.rotv = 0; f.dyp = 1; f.stup = null; f.fase = 0; f.vent = 2; if (f.meg) { mot = null; status('Plask! Trykk på stupebrettet for å stupe en gang til.'); } }
}
const brettPlass = (m) => { const [dx, dy] = UT[m.rot || 0]; return [[m.x - dx, m.y - dy], [m.x + dy, m.y + dx], [m.x - dy, m.y - dx]]; };
const gaaTilStup = (f, m) => { for (const q of brettPlass(m)) if (!vannet.has(nk(...q)) && gaaTil(f, q)) { f.vilStup = m; return q; } return null; };

// --- Runde 17: kjæledyr, bruk av møbler, ting i hånda, lyd, yogamatte, dyner ---
K('yogamatte', 'Yogamatte', 'japan', 60, 0, 1, 2, (L) => L.fl([[.14, .06], [.86, .06], [.86, 1.94], [.14, 1.94]], F.mint) + L.fl([[.2, .12], [.8, .12], [.8, 1.88], [.2, 1.88]], 'none', 1, `stroke="${mork(F.mint, .75)}"`) + [.5, .9, 1.3].map((v) => L.fl([[.3, v], [.7, v], [.7, v + .04], [.3, v + .04]], mork(F.mint, .8), 0)).join('') + L.fl([[.12, 1.8], [.88, 1.8], [.88, 1.98], [.12, 1.98]], mork(F.mint, .85), 1.4) + L.fl([[.42, .2], [.58, .2], [.58, .36], [.42, .36]], HVIT, .8), { flat: 1, yoga: 1, ny: 1 });
TYPEAV.yogamatte = 'teppe';
/* Instrumenter med krakk: man setter seg på krakken og spiller (flygelet vendt mot tangentene, trommene bak settet) */
Object.assign(kat.flygel, { sete: [[0, 1, .5, .39, [0, -1]]], loft: 2 }); Object.assign(kat.trommer, { sete: [[0, 0, 0, -.38]], loft: 5 });
kat.badeand.liten = 1; kat.boblebad.vflate = 20; kat.badekar.vflate = 20; if (kat.koi) kat.koi.vflate = 1;
Object.entries({ arkade: 'spill', flipper: 'spill', slot: 'spill', bordtennis: 'sving', biljard: 'sving', fotball: 'sving', trommer: 'trommer', gitar: 'gitar', flygel: 'flygel', karaoke: 'karaoke', dj: 'dj', jukeboks: 'jukeboks',
  kjoleskap: 'drikk:brus', bar: 'drikk:drink', tiki: 'drikk:drink', gullbar: 'drikk:drink', olkran: 'drikk:ol', kaffe: 'drikk:kaffe', brus: 'drikk:brus', vinreol: 'drikk:vin', globus: 'drikk:drink', isdisk: 'drikk:is', champ: 'drikk:vin', popcorn: 'drikk:popcorn' }).forEach(([id, b]) => { if (kat[id]) kat[id].bruk = b; });
const TINGNAVN = { brus: 'en brus', drink: 'en drink', ol: 'en øl', kaffe: 'en kaffe', vin: 'et glass vin', is: 'en is', popcorn: 'popcorn' };
/* Ting figuren holder i hånda, tegnet rundt punktet (x, y) */
function haandTing(t, x, y) {
  const g = (inn) => `<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)})">${inn}</g>`;
  if (t === 'ol') return g(`<rect x="-3.6" y="-9" width="7.2" height="10" rx="1.2" fill="${F.gul}" ${st(1.3)}/><path d="M3.6 -6q3.4 0 3.4 2.6t-3.4 2.6" fill="none" ${st(1.3)}/><path d="M-4.4 -9q0 -3 2.4 -2.6q1.6 -2 3.6 -.4q3 -.4 2.8 3z" fill="#fff" ${st(1.1)}/>`);
  if (t === 'kaffe') return g(`<path d="M-1.4 -9q-1.6 -2 0 -4M1.6 -9q1.6 -2 0 -4" fill="none" stroke="#fff" stroke-width="1.1" opacity=".8"/><path d="M-3.6 -7h7.2l-.8 7h-5.6z" fill="${HVIT}" ${st(1.3)}/><path d="M-3 -4.4h6" stroke="${F.brun}" stroke-width="1.8"/><path d="M3.4 -5.6q2.6 0 2.4 2t-2.8 1.8" fill="none" ${st(1.1)}/>`);
  if (t === 'brus') return g(`<rect x="-3" y="-9" width="6" height="10" rx="1.4" fill="${F.rod}" ${st(1.3)}/><path d="M-3 -6.4h6" stroke="${HVIT}" stroke-width="1.6"/><path d="M1 -9l2 -4" ${st(1.1)}/>`);
  if (t === 'vin') return g(`<path d="M-3.6 -11h7.2q.4 6 -3.6 6.6q-4 -.6 -3.6 -6.6z" fill="#E8F6FB" ${st(1.2)}/><path d="M-3.2 -8.4h6.4q-.4 3.4 -3.2 3.8q-2.8 -.4 -3.2 -3.8z" fill="${VIN}"/><path d="M0 -4.4v5M-2.6 .8h5.2" ${st(1.3)}/>`);
  if (t === 'drink') return g(`<path d="M-4.6 -10h9.2l-4.6 6z" fill="${F.mint}" ${st(1.2)}/><path d="M0 -4v5M-2.6 1h5.2" ${st(1.3)}/><path d="M1.6 -9l2.6 -4.6" stroke="${F.rust}" stroke-width="1.3"/><circle cx="-2.6" cy="-10.4" r="1.7" fill="${F.gul}" ${st(.8)}/>`);
  if (t === 'is') return g(`<path d="M-3.2 -5h6.4l-3.2 8z" fill="#E2B36B" ${st(1.2)}/><circle cx="0" cy="-7" r="4" fill="${F.rosa}" ${st(1.2)}/><circle cx="-1.2" cy="-8.2" r="1" fill="#fff" opacity=".7"/>`);
  if (t === 'popcorn') return g(`<path d="M-4 -7h8l-1 8h-6z" fill="${HVIT}" ${st(1.2)}/><path d="M-1.6 -7l.4 8M1.6 -7l-.4 8" stroke="${F.rod}" stroke-width="1.6"/><circle cx="-2.4" cy="-8.4" r="2" fill="#FFF3C4" ${st(.8)}/><circle cx="1" cy="-9.4" r="2.2" fill="#FFF3C4" ${st(.8)}/><circle cx="3" cy="-7.8" r="1.7" fill="#FFF3C4" ${st(.8)}/>`);
  return '';
}

/* ---------- Kjæledyr ---------- */
const DYRDEF = {
  hund: { navn: 'Corgi', f: '#EBA352', f2: HVIT, f3: '#F7CB8F', ore: 'spiss', hale: 'stump', ben: 5, pris: 900 },
  katt: { navn: 'Katt', f: '#A9A8B6', f2: '#F6F1EA', f3: '#6E6D7B', ore: 'katt', hale: 'lang', ben: 6, striper: 1, pris: 700 },
  kanin: { navn: 'Kanin', f: '#FBF6EE', f2: '#FFFFFF', f3: '#E7C9A4', ore: 'lang', hale: 'dott', ben: 4, pris: 500 },
  rev: { navn: 'Rev', f: '#F2752E', f2: HVIT, f3: '#3A2A20', ore: 'rev', hale: 'busk', ben: 6, pris: 1200 },
  // Unike dyr (unik: 1) kan ikke kjøpes: de deles ut til én konto av gangen, og vises bare i lista til den som har dem
  axolotl: { navn: 'Axolotl', f: '#F8B4CB', f2: '#FDE6EE', f3: '#E8588C', ore: 'gjeller', hale: 'finne', ben: 4, unik: 1 },
  idapanda: { navn: 'Panda', f: '#FBF6EE', f2: '#FFFFFF', f3: '#2A2421', ore: 'rund', hale: 'dott', ben: 5, unik: 1, panda: 1 },
};
/* Kjæledyret: stort hode, blanke øyne, røde kinn og småting som hører arten til (bliss, værhår, halsbånd, sokker).
   Tegnet mot høyre med potene på y = 0. Bare M L H V Q T C A Z i stiene – appen tegner dem selv (SvgListe). */
/* tt er appens løkke (APPLOOP) + et heltall per dyr: alt som gjentar seg (pust, blunk, hale) har hele tall som takt,
   så bildene kommer igjen for hver runde og tegnes bare én gang – som figurene og møblene. */
function dyrTegn(t, bak, fase, gaar, modus, tt, glad) {
  const D = DYRDEF[t], f = D.f, f2 = D.f2, f3 = D.f3, n = D.ben, mk = mork(f, .8), sk = mork(f, .88);
  const s = gaar ? Math.sin(fase) : 0, sov = modus === 'sov', sitt = modus === 'sitt', R = (v) => (+v).toFixed(1);
  const S = (w = 1.8) => st(w), ROSA = '#F29DB0', NESE = t === 'kanin' || t === 'katt' ? '#E9879B' : B;
  const hopp = gaar ? -Math.abs(Math.sin(fase)) * (t === 'kanin' ? 6 : 1.6) : glad ? -Math.abs(Math.sin(tt * 12)) * 7 : 0;
  const kos = glad > .2, lukk = sov || kos, blunk = !lukk && (tt % Math.PI) < .14, pust = Math.sin(tt * (sov ? 2 : 3)) * (sov ? .7 : .35);
  const axo = t === 'axolotl', pa = D.panda || 0, sokk = pa || t === 'rev' ? f3 : axo ? f : f2, benF = pa ? f3 : f, benB = pa ? mork(f3, .74) : mk;
  const OS = pa ? `stroke="${HVIT}" stroke-width="1.5" stroke-linecap="round"` : S(1.6);
  const ben = (x, far, v, foran) => `<g transform="rotate(${R(v * 22)} ${x + 2.7} ${-n - 2})"><rect x="${x}" y="${-n - 3}" width="5.4" height="${n + 3}" rx="2.6" fill="${far}" ${S()}/><path d="M${x} -3.6h5.4v1q0 2.6 -2.7 2.6t-2.7 -2.6z" fill="${foran ? sokk : mork(sokk, .86)}" ${S(1.2)}/>${foran ? `<path d="M${x + 1.9} -2v1.5M${x + 3.5} -2v1.5" stroke="${B}" stroke-width=".7" stroke-linecap="round" opacity=".45"/>` : ''}</g>`;

  // Kroppen: rund og kort, lys mage, mørkere tone bak, og bryst, tegninger og halsbånd etter arten
  const ky = -n - 14, hy = ky + 5;
  let kropp = `<rect x="-15" y="${ky}" width="27" height="15.4" rx="7.6" fill="${f}" ${S()}/>`
    + `<path d="M-14 ${ky + 8}q-.2 -6.6 6.4 -7q-3.6 5.8 -1.8 13.4q-4.4 -.8 -4.6 -6.4z" fill="${sk}"/>`
    + `<path d="M-11.4 ${ky + 10.8}q11.4 4.2 20.2 0q-1.2 4 -6 4h-8.4q-4.6 0 -5.8 -4z" fill="${f2}"/>`;
  /* Kjempepanda: svart bånd over skuldrene, innenfor kroppens strek */
  if (pa) kropp += `<path d="M-2.4 ${ky + .9}H4.4Q11.1 ${ky + .9} 11.1 ${ky + 7.7}Q11.1 ${ky + 14.5} 4.4 ${ky + 14.5}H-3.4Q-5.6 ${ky + 7.7} -2.4 ${ky + .9}z" fill="${f3}"/>`;
  if (D.striper) kropp += `<path d="M-8.4 ${ky + .9}v4.6M-3.8 ${ky + .8}v5.4M.8 ${ky + .9}v4.6" stroke="${f3}" stroke-width="1.7" stroke-linecap="round"/>`;
  if (axo) kropp = `<path d="M-11.6 ${ky + 2}q2.6 -5.4 6 -1.8q2.6 -4.8 6 -1q2.4 -3.6 5 .6z" fill="${f3}" opacity=".75" ${S(1.2)}/>` + kropp + `<circle cx="-9.6" cy="${ky + 4.6}" r="1" fill="${f3}" opacity=".55"/><circle cx="-6.2" cy="${ky + 3}" r=".8" fill="${f3}" opacity=".55"/><circle cx="-5.6" cy="${ky + 6.4}" r=".8" fill="${f3}" opacity=".55"/>`;
  if (t === 'kanin') kropp += `<path d="M-9 ${ky + .9}q4.6 -1 8.4 0q-.6 5.4 -4.4 5.4t-4 -5.4z" fill="${f3}"/>`;
  if (!bak) {
    if (t !== 'kanin' && !pa) kropp += `<path d="M2.6 ${ky + 4}q5 .4 8.6 3.4v1.6q-.2 5 -5.4 5.4q-3.6 -4.4 -3.2 -10.4z" fill="${f2}"/>`;
    kropp += t === 'kanin' ? `<path d="M5.4 ${ky + 10.4}l-5 -3.2v6.4zM5.4 ${ky + 10.4}l5 -3.2v6.4z" fill="${F.rosa}" ${S(1.1)}/><circle cx="5.4" cy="${ky + 10.4}" r="1.6" fill="${F.rosa}" ${S(1)}/>`
      : t === 'rev' ? `<path d="M.4 ${ky + 4.4}q5 3 10.4 .6l-4.8 9.6z" fill="${F.mint}" ${S(1.2)}/><circle cx="4" cy="${ky + 7.4}" r=".7" fill="#fff"/><circle cx="7" cy="${ky + 7.2}" r=".7" fill="#fff"/><circle cx="5.6" cy="${ky + 10}" r=".7" fill="#fff"/>`
      : `<path d="M4.6 ${ky + 2}v11.4" stroke="${B}" stroke-width="4.6"/><path d="M4.6 ${ky + 2.4}v10.6" stroke="${pa ? F.rosa : t === 'katt' ? F.bla : axo ? F.gull : F.rod}" stroke-width="2.6"/><circle cx="6.2" cy="${ky + 14.4}" r="2.3" fill="${F.gull}" ${S(.9)}/>` + (t === 'katt' ? `<path d="M4.4 ${ky + 14.8}h3.6" stroke="${B}" stroke-width=".7"/>` : `<circle cx="5.6" cy="${ky + 13.8}" r=".65" fill="#fff"/>`);
  } else kropp += `<path d="M4.6 ${ky + 2}v11.4" stroke="${B}" stroke-width="4.6"/><path d="M4.6 ${ky + 2.4}v10.6" stroke="${pa ? F.rosa : t === 'katt' ? F.bla : axo ? F.gull : t === 'rev' ? F.mint : t === 'kanin' ? F.rosa : F.rod}" stroke-width="2.6"/>`;

  // Halen logrer rolig, og fort når dyret får kos
  const logr = R(kos ? Math.sin(tt * 22) * 26 : Math.sin(tt * 3) * 9);
  const hale = { stump: `<g transform="rotate(${logr} -13 ${hy})"><path d="M-12.4 ${hy + 3.4}q-5.4 1.8 -6.6 -2.2q-.4 -2 1.4 -2.6q-.8 -2.8 2 -3q1.4 -2.4 3.8 -.6z" fill="${f}" ${S()}/><path d="M-17.6 ${hy - 1}q1 -1.6 2.6 -1.2" fill="none" stroke="${B}" stroke-width=".8" opacity=".35"/></g>`,
    dott: `<g transform="rotate(${R(logr * .4)} -13 ${hy})"><path d="M-12.4 ${hy + 4.4}q-5.6 1.8 -7.2 -2.2q-.6 -2.2 1.4 -3q-.6 -3 2.4 -3.2q1.8 -2.4 4.4 -.4z" fill="#fff" ${S()}/><path d="M-17.8 ${hy - .6}q1 -1.8 2.8 -1.4" fill="none" stroke="${B}" stroke-width=".8" opacity=".3"/></g>`,
    lang: `<g transform="rotate(${logr} -13 ${hy})"><path d="M-13 ${hy + 1}q-9.4 -.4 -8.8 -10.4q.6 -6.4 5 -7.4" fill="none" stroke="${B}" stroke-width="7.8" stroke-linecap="round"/><path d="M-13 ${hy + 1}q-9.4 -.4 -8.8 -10.4q.6 -6.4 5 -7.4" fill="none" stroke="${f}" stroke-width="4.4" stroke-linecap="round"/><path d="M-19.6 ${hy - 15.6}q1.2 -1 2.8 -1.2" fill="none" stroke="${f2}" stroke-width="4.4" stroke-linecap="round"/><path d="M-21.8 ${hy - 4.6}h3.6M-21.8 ${hy - 9.4}l3.4 .8" stroke="${f3}" stroke-width="1.5" stroke-linecap="round"/></g>`,
    finne: `<g transform="rotate(${R(logr * .7)} -12 ${hy})"><path d="M-12.4 ${hy - 5.6}q-9 -6.4 -18 2.4q8.4 -3.4 18 -2.4z" fill="${f3}" opacity=".75" ${S(1.2)}/><path d="M-12 ${hy + 4}q-10 2 -17 -3q-3 -2.4 -1 -4.4q8 -3.6 18 -2.6z" fill="${f}" ${S()}/><path d="M-15 ${hy + 2.4}q-6 1 -11 -2.4" fill="none" stroke="${sk}" stroke-width="2" stroke-linecap="round"/></g>`,
    busk: `<g transform="rotate(${logr} -12 ${hy})"><path d="M-11 ${hy + 3}q-9 3 -15.6 -3.4q-4.4 -5.6 -1 -11.6q2.2 -3 5 -1.6q8.6 3.6 12 10q1.6 3.6 -.4 6.6z" fill="${f}" ${S()}/><path d="M-14 ${hy + 1.6}q-6.6 1.4 -11 -3.4" fill="none" stroke="${sk}" stroke-width="2.2" stroke-linecap="round"/><path d="M-27.6 ${hy - 12}q2.2 -3 5 -1.6q3.4 1.4 5.6 3.4q-1.8 1.6 -3 .4q-.4 2.4 -2.4 1.4q-.8 2.2 -2.8 .8q-2.4 -1.6 -2.4 -4.4z" fill="#fff" ${S(1.2)}/></g>` }[D.hale];

  // Hodet: stort og rundt. hx, hc = midten av hodet
  const hx = 8, hc = ky - 7.5 + pust;
  const vipp = gaar ? s * 5 : Math.sin(tt * 2) * 2.5;
  const spiss = (x, y, h, b, l, v, inn, tupp) => `<g transform="rotate(${R(v)} ${x} ${R(y)})"><path d="M${x - b} ${R(y + 1)}Q${x - b + l * .4} ${R(y - h * .62)} ${x + l} ${R(y - h)}Q${x + b + l * .4} ${R(y - h * .5)} ${x + b} ${R(y + 1)}z" fill="${f}" ${S()}/><path d="M${x - b * .5} ${R(y - .6)}Q${x - b * .5 + l * .5} ${R(y - h * .52)} ${x + l * .8} ${R(y - h * .74)}Q${x + b * .5 + l * .4} ${R(y - h * .42)} ${x + b * .5} ${R(y - .6)}z" fill="${inn}"/>${tupp ? `<path d="M${R(x + l - b * .46)} ${R(y - h * .66)}Q${R(x + l * .8)} ${R(y - h * .9)} ${x + l} ${R(y - h)}Q${R(x + l + b * .3)} ${R(y - h * .84)} ${R(x + l + b * .44)} ${R(y - h * .62)}z" fill="${tupp}" ${S(1.1)}/>` : ''}</g>`;
  const langt = (x, y, v) => `<g transform="rotate(${R(v)} ${x} ${R(y)})"><rect x="${x - 3.3}" y="${R(y - 21)}" width="6.6" height="23" rx="3.3" fill="${f}" ${S()}/>${bak ? '' : `<rect x="${x - 1.5}" y="${R(y - 18.6)}" width="3" height="15" rx="1.5" fill="#F9C9D3"/>`}</g>`;
  const gjelle = (x, y, v, l) => `<g transform="rotate(${R(v)} ${x} ${R(y)})"><rect x="${x - 2.1}" y="${R(y - l)}" width="4.2" height="${l + 2}" rx="2.1" fill="${f3}" ${S(1.4)}/><path d="M${x} ${R(y - l + 2)}v${l - 4}" stroke="${f}" stroke-width="1" stroke-linecap="round" opacity=".7"/></g>`;
  const rund = (x, y, r, v) => `<g transform="rotate(${R(v)} ${x} ${R(y + r)})"><circle cx="${x}" cy="${R(y)}" r="${r}" fill="${f3}" ${S()}/>${bak ? '' : `<circle cx="${x}" cy="${R(y + .9)}" r="${R(r * .52)}" fill="#4C423C"/>`}</g>`;
  const inni = bak ? sk : t === 'rev' ? '#FFE6CF' : '#F9C9D3';   // bakfra ser du baksiden av øret, ikke det rosa
  const orer = { spiss: spiss(hx - 7.6, hc - 8.6, 15, 5.8, -2.4, -9 + vipp, inni) + spiss(hx + 8, hc - 9, 15.4, 5.6, 2.4, 9 - vipp, inni),
    katt: spiss(hx - 7.6, hc - 9, 10.6, 5.4, -1.6, -8 + vipp, inni) + spiss(hx + 8, hc - 9.4, 10.8, 5.2, 1.6, 8 - vipp, inni),
    rev: spiss(hx - 7.6, hc - 8.6, 16.4, 5.6, -2.6, -10 + vipp, inni, f3) + spiss(hx + 8, hc - 9, 16.8, 5.4, 2.6, 10 - vipp, inni, f3),
    rund: rund(hx - 9.6, hc - 9.4, 5.8, -6 + vipp * .6) + rund(hx + 10, hc - 9.8, 5.6, 6 - vipp * .6),
    lang: langt(hx - 4.4, hc - 9, -13 + vipp * 1.6) + langt(hx + 5.4, hc - 9.4, 11 - vipp * 1.6),
    gjeller: gjelle(hx - 10, hc - 6, -38 + vipp, 10) + gjelle(hx - 11.6, hc - 1.4, -72 + vipp * 1.4, 10.6) + gjelle(hx - 11, hc + 3.4, -108 + vipp, 8.6) + gjelle(hx + 10, hc - 6, 38 - vipp, 10) + gjelle(hx + 11.6, hc - 1.4, 72 - vipp * 1.4, 10.6) + gjelle(hx + 11, hc + 3.4, 108 - vipp, 8.6) }[D.ore];
  const kinn = t === 'katt' || t === 'rev' ? `<path d="M${hx - 12.4} ${R(hc + 2.6)}l-4.4 2.2 3.6 1.4 -2.6 3 5.6 -.8z" fill="${t === 'rev' ? f2 : f}" ${S(1.5)}/><path d="M${hx + 12.4} ${R(hc + 2.6)}l4.4 2.2 -3.6 1.4 2.6 3 -5.6 -.8z" fill="${t === 'rev' ? f2 : f}" ${S(1.5)}/>` : '';
  const hrekt = (fyll) => `<rect x="${hx - 13.5}" y="${R(hc - 12)}" width="27" height="23.4" rx="11.2" fill="${fyll}" ${S()}/>`;
  let hode = orer + kinn + hrekt(f);
  if (bak) {
    hode += `<path d="M${hx + 6} ${R(hc - 10.6)}q6.4 2 6.4 9.4v3q0 5.4 -5 7.6q3.4 -9 -1.4 -20z" fill="${sk}"/>`
      + (D.striper ? `<path d="M${hx - 4} ${R(hc - 10.8)}v4.4M${hx} ${R(hc - 11.2)}v5.4M${hx + 4} ${R(hc - 10.8)}v4.4" stroke="${f3}" stroke-width="1.6" stroke-linecap="round"/>` : '')
      + (t === 'kanin' ? `<path d="M${hx - 5} ${R(hc - 11)}q5 -1.4 9.6 0q-.6 5 -4.8 5t-4.8 -5z" fill="${f3}"/>` : '')
      + (axo ? `<circle cx="${hx - 3}" cy="${R(hc - 5)}" r="1" fill="${f3}" opacity=".55"/><circle cx="${hx + 1.6}" cy="${R(hc - 7)}" r=".8" fill="${f3}" opacity=".55"/><circle cx="${hx + 2.4}" cy="${R(hc - 3)}" r=".8" fill="${f3}" opacity=".55"/>`
        : `<path d="M${hx - 3.6} ${R(hc - 11.4)}l2.2 -3.4 2 2.8 2.2 -3.2 1.8 3.8" fill="${f}" ${S(1.4)}/>`
      + (pa   /* pandaen bakfra: de svarte øyeflekkene skimtes rundt kanten på hver side, og den svarte nakken går høyere opp */
        ? `<path d="M${hx - 12.7} ${R(hc - 3.4)}Q${hx - 7.2} ${R(hc + 1.4)} ${hx - 11.3} ${R(hc + 5.4)}Q${hx - 13.5} ${R(hc + 1)} ${hx - 12.7} ${R(hc - 3.4)}z" fill="${f3}"/><path d="M${hx + 12.7} ${R(hc - 3.4)}Q${hx + 7.2} ${R(hc + 1.4)} ${hx + 11.3} ${R(hc + 5.4)}Q${hx + 13.5} ${R(hc + 1)} ${hx + 12.7} ${R(hc - 3.4)}z" fill="${f3}"/>`
          + `<path d="M${hx - 10.6} ${R(hc + 4.4)}q10.6 6.4 21.2 0l-2.6 6.2 -3.4 -1.8 -4.6 2.8 -4.6 -2.8 -3.4 1.8z" fill="${f3}" ${S(1.2)}/>`
        : `<path d="M${hx - 9.4} ${R(hc + 6.4)}q9.4 5.6 18.8 0l-2.2 4.4 -3.2 -1.8 -4 2.8 -4 -2.8 -3.2 1.8z" fill="${f2}" ${S(1.2)}/>`));
  } else {
    const e1 = axo ? hx - 5.4 : hx - 3.6, e2 = axo ? hx + 10 : hx + 8.4, ey = hc + (axo ? 1 : .4), ry = axo ? 2.5 : 3.8, nx = hx + 3.4, ny = hc + 3.4;
    hode += `<path d="M${hx - 12.6} ${R(hc - 3)}q-.8 5.4 1 9.6q2.4 4 6.6 4.6q-4.8 -5.4 -3.8 -17.6q-3 1 -3.8 3.4z" fill="${sk}"/>`;
    if (t === 'hund') hode += `<path d="M${hx + .2} ${R(hc - 11.4)}q-1.8 6.4 .6 11.4h5.2q2.4 -5 .6 -11.4q-3.2 -.8 -6.4 0z" fill="${f2}"/><ellipse cx="${e1 - .4}" cy="${R(ey - 6.4)}" rx="1.7" ry="1.1" fill="${f3}"/><ellipse cx="${e2 + .6}" cy="${R(ey - 6.4)}" rx="1.5" ry="1.1" fill="${f3}"/>`;
    if (t === 'rev') hode += `<path d="M${hx - 12.5} ${R(hc + 2.8)}q5.4 1.4 8.8 -1.4l6.6 4 5.8 -4q3 2.4 4.8 1.6v.4q-.6 7.4 -9.4 7.4h-7.2q-8.6 0 -9.4 -8z" fill="${f2}"/>`;
    if (pa) hode += `<g transform="rotate(20 ${e1} ${R(ey)})"><ellipse cx="${R(e1 - .7)}" cy="${R(ey + .9)}" rx="4.9" ry="6" fill="${f3}"/></g><g transform="rotate(-20 ${e2} ${R(ey)})"><ellipse cx="${R(e2 + .5)}" cy="${R(ey + .9)}" rx="4.2" ry="5.8" fill="${f3}"/></g>`;
    if (t === 'kanin') hode += `<ellipse cx="${e2 + .2}" cy="${R(ey - .4)}" rx="4.6" ry="5.4" fill="${f3}"/>`;
    if (D.striper) hode += `<path d="M${hx - .6} ${R(hc - 11.2)}v3.8M${hx + 3} ${R(hc - 11.4)}v4.8M${hx + 6.6} ${R(hc - 11.2)}v3.8" stroke="${f3}" stroke-width="1.6" stroke-linecap="round"/><path d="M${hx - 12.4} ${R(hc + .6)}h2.8M${hx - 12.6} ${R(hc + 3)}h2.4" stroke="${f3}" stroke-width="1.3" stroke-linecap="round"/>`;
    if (axo) hode += `<path d="M${hx - 11} ${R(hc + 4.6)}q13.6 4 24 0v.6q-1.4 5.4 -9.6 5.4h-5.6q-7.4 0 -8.8 -6z" fill="${f2}"/>`;
    else hode += `<ellipse cx="${nx}" cy="${R(hc + 6.2)}" rx="6.6" ry="4.5" fill="${f2}"/>`;
    // Øynene: blanke og store. Lukket i søvne (buer ned) og når dyret får kos (buer opp)
    const oye = (x, rx) => lukk ? `<path d="M${R(x - rx)} ${R(ey + (kos ? 1.2 : 0))}q${rx} ${kos ? -3.8 : 2.8} ${2 * rx} 0" fill="none" ${OS}/>`
      : blunk ? `<path d="M${R(x - rx)} ${R(ey + .6)}h${2 * rx}" ${OS}/>`
      : `<ellipse cx="${x}" cy="${R(ey)}" rx="${rx}" ry="${ry}" fill="${B}"${pa ? ' stroke="#6B5F58" stroke-width=".6"' : ''}/><circle cx="${R(x + rx * .32)}" cy="${R(ey - ry * .4)}" r="${R(rx * .4)}" fill="#fff"/><circle cx="${R(x - rx * .34)}" cy="${R(ey + ry * .42)}" r="${R(rx * .2)}" fill="#fff" opacity=".85"/>`;
    hode += oye(e1, axo ? 2.2 : 3) + oye(e2, axo ? 2 : 2.6)
      + `<ellipse cx="${hx - 8}" cy="${R(hc + 5.6)}" rx="2.7" ry="1.7" fill="${ROSA}" opacity=".75"/><ellipse cx="${hx + 11.6}" cy="${R(hc + 5.6)}" rx="1.7" ry="1.6" fill="${ROSA}" opacity=".75"/>`
      + (axo ? `<path d="M${hx - 5.4} ${R(hc + 5.6)}q.8 -1 1.6 -.2q6.6 4.4 13.4 0q.8 -.8 1.6 .2" fill="none" ${S(1.3)}/>` + (kos ? `<path d="M${hx + 2.4} ${R(hc + 7.9)}h3.2q-.2 3 -1.6 3t-1.6 -3z" fill="#F07F95" ${S(.8)}/>` : '') : '')
      + (axo ? '' : `<path d="M${R(nx - 2.2)} ${R(ny)}q2.2 -1.3 4.4 0q-.5 2.4 -2.2 2.9q-1.7 -.5 -2.2 -2.9z" fill="${NESE}" stroke="${B}" stroke-width=".8" stroke-linejoin="round"/><circle cx="${R(nx - .6)}" cy="${R(ny + .6)}" r=".5" fill="#fff" opacity=".8"/>`
      + `<path d="M${nx} ${R(ny + 2.9)}v1.1q-1.9 2.2 -3.6 .3M${nx} ${R(ny + 4)}q1.9 2.2 3.6 .3" fill="none" ${S(1.1)}/>`)
      + (!axo && kos || t === 'hund' && !sov ? `<path d="M${R(nx - 1.4)} ${R(ny + 5.3)}h2.8q-.2 3.2 -1.4 3.2t-1.4 -3.2z" fill="#F07F95" ${S(.8)}/>` : '')
      + (t === 'kanin' && !kos ? `<rect x="${R(nx - 1.3)}" y="${R(ny + 4.5)}" width="2.6" height="2.2" rx=".5" fill="#fff" stroke="${B}" stroke-width=".7"/>` : '')
      + (t === 'katt' || t === 'kanin' ? `<path d="M${nx + 5.6} ${R(ny + 2.4)}l5.6 -1.2M${nx + 5.6} ${R(ny + 3.8)}l5.4 .8M${nx - 5.6} ${R(ny + 2.6)}l-5.4 -1M${nx - 5.6} ${R(ny + 4)}l-5 1" stroke="${B}" stroke-width=".7" stroke-linecap="round" opacity=".5"/>` : '');
  }
  // Et lite hjerte når dyret får kos
  const hjerte = kos && !bak ? `<path transform="translate(${hx + 1} ${R(hc - 27 - (1.6 - glad) * 5)})" d="M0 3C-5.4 -1 -2.8 -5 0 -2.2C2.8 -5 5.4 -1 0 3z" fill="${F.rosa}" ${S(1.1)} opacity="${R(Math.min(1, glad * 1.4))}"/>` : '';
  let u = `<ellipse cx="0" cy="0" rx="${sov ? 18 : 15.5}" ry="4" fill="${B}" opacity=".2"/>`;
  const hodeG = (dx, dy) => `<g transform="translate(${dx} ${R(dy + hopp * .5)})">${hode}${hjerte}</g>`;
  if (sov) return u + `<g transform="translate(0 ${n - 1})">${hale}${bak ? hodeG(-1, 9) : ''}${kropp}</g>` + (bak ? '' : `<g transform="translate(0 ${n - 1})">${hodeG(0, 10)}</g>`);
  if (sitt) return u + `<g transform="translate(0 ${R(hopp)})">${bak ? hodeG(-3, 1) : ''}<g transform="rotate(-24 -12 -2) translate(0 ${R(n * .45)})">${hale}${kropp}</g>${ben(4.6, benB, 0)}${ben(8.2, benF, 0, 1)}<ellipse cx="-9" cy="-2.6" rx="6.8" ry="3.7" fill="${pa ? f3 : f}" ${S()}/><path d="M-13.6 -1.2q4.6 2.2 9.2 0" fill="none" stroke="${B}" stroke-width=".8" opacity=".35"/>${bak ? '' : hodeG(-3, 1)}</g>`;
  return u + `<g transform="translate(0 ${R(hopp)})">${ben(-10.4, benB, s)}${ben(4, benB, -s)}${bak ? '' : hale}${bak ? hodeG(1, -3) : ''}${kropp}${ben(-6.8, benF, -s, 1)}${ben(7.4, benF, s, 1)}${bak ? hale : hodeG(0, 0)}</g>`;
}
let dyrene = [];
const nyttDyr = (t, eier, x, y) => ({ t, eier, x, y, retning: 0, fase: 0, sti: [], vent: 1, modus: 'staa', glad: 0 });
/* Appen: gangen tegnes i 24 faste trinn per runde, så bildene av en som går kommer igjen og tegnes bare én gang.
   Sammen med s0/fl under (bildet uten plassen + plassen for seg) kan appen flytte ferdige bilder i stedet for å tegne nye. */
function TRINN(fase) { return typeof APPLOOP === 'function' ? ((Math.round(fase / (Math.PI / 12)) % 24 + 24) % 24) * (Math.PI / 12) : fase; }
function dyrFlytt(d, dt) {
  const c = ROM[naa], e = d.eier, avst = e ? Math.abs(e.x - d.x) + Math.abs(e.y - d.y) : 0; d.glad = Math.max(0, d.glad - dt);
  if (d.sti.length) {
    d.modus = 'gaa'; d.fase += dt * 15; let igjen = (e && avst > 3 ? 4.2 : 2.6) * dt;
    while (igjen > 0 && d.sti.length) { const [tx, ty] = d.sti[0], dx = tx - d.x, dy = ty - d.y, l = Math.abs(dx) + Math.abs(dy);
      if (l > .001) d.retning = Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 0 : 2) : (dy > 0 ? 1 : 3);
      if (l <= igjen) { d.x = tx; d.y = ty; d.sti.shift(); igjen -= l; } else { d.x += Math.sign(dx) * Math.min(Math.abs(dx), igjen); d.y += Math.sign(dy) * Math.min(Math.abs(dy), igjen); igjen = 0; } }
    if (!d.sti.length) { d.modus = 'staa'; d.fase = 0; d.vent = .5 + Math.random() * 2; }
    return;
  }
  if (e && avst > 3.2 && d.vent > .35) d.vent = .35;
  d.vent -= dt; if (d.vent > 0) return;
  const her = [Math.round(d.x), Math.round(d.y)], naer = (cx, cy, r) => { for (let i = 0; i < 10; i++) { const til = [Math.round(cx) + Math.floor(Math.random() * (2 * r + 1)) - r, Math.round(cy) + Math.floor(Math.random() * (2 * r + 1)) - r]; if (til[0] === her[0] && til[1] === her[1]) continue; if (vannet.has(nk(...til))) continue; const s = sti(her, til, vannet); if (s && s.length && s.length < 14) return s; } return null; };
  if (e && avst > 3.2) { d.sti = naer(e.x, e.y, 1) || []; d.vent = .8; return; }
  const z = Math.random();
  if (z < .42) { d.sti = naer(e ? e.x : d.x, e ? e.y : d.y, 2) || []; d.vent = 1; }
  else if (z < .72) { d.modus = 'sitt'; d.vent = 3 + Math.random() * 4; }
  else if (z < .9 && (!e || e.sete || !e.sti.length)) { d.modus = 'sov'; d.vent = 6 + Math.random() * 7; }
  else { d.modus = 'staa'; d.vent = 1 + Math.random() * 2; }
}

/* ---------- Dansetrinn ---------- */
const DANSER = [['Tråkk', 1, 'alle har den'], ['Hendene i været', 1, 'alle har den'], ['Disko', 1, 'spill 5 kvelder · du har den'], ['Snurr', 1, 'nå nivå 5 · du har den'], ['Bølgen', 0, 'vinn 10 leker'], ['Hopp', 0, 'vær vert 3 ganger'], ['Roboten', 0, 'kjøpes for 300 vorskroner', 300], ['Måneskritt', 0, 'nå nivå 15'], ['Gullregn', 1, 'bare for grunnleggere']];
function dansPose(n, t) {
  /* Alle takter går opp i 2π sekunder (heltall), så dansen kan gå i løkke uten hopp: grunntakt 8, halvtakt 4,
     og trinnene (k, vending, side til side) teller et helt antall ganger rundt per løkke */
  const w = t * 8, a = Math.abs(Math.sin(w * .5)), k = Math.floor(t * 10 / Math.PI);
  return [
    { gaar: 1, fase: w, tf: `translate(${(Math.sin(w * .5) * 4).toFixed(1)} 0)` },
    { gaar: 1, fase: w, arm: { h: -152 + Math.sin(w) * 16, v: 152 + Math.sin(w) * 16 }, tf: `translate(0 ${(-a * 4).toFixed(1)})` },
    { arm: Math.floor(t * 5 / Math.PI) % 2 ? { h: -138, v: -24 } : { h: 24, v: 138 }, tf: `translate(${(Math.sin(w * .5) * 3).toFixed(1)} ${(-a * 2).toFixed(1)})` },
    { retning: Math.floor(t * 14 / Math.PI) % 4, arm: { h: -64, v: 64 }, tf: `translate(0 ${(-a * 2.4).toFixed(1)})` },
    { arm: { h: -90 + Math.sin(t * 5) * 52, v: 90 + Math.sin(t * 5 - 1.3) * 52 }, tf: `rotate(${(Math.sin(t * 2) * 6).toFixed(1)})` },
    { gaar: 1, fase: w, arm: { h: -165 * a, v: 165 * a }, tf: `translate(0 ${(-a * 13).toFixed(1)})` },
    { arm: { h: [-90, 0, -90, -180][k % 4], v: [0, 90, 180, 90][k % 4] }, tf: `translate(${(k % 2) * 4 - 2} 0) rotate(${(k % 2) * 6 - 3})` },
    { gaar: 1, fase: -w, arm: { h: -14, v: 14 }, tf: `translate(${(((t * 2 / Math.PI) % 1) * 16 - 8).toFixed(1)} 0)` },
    { gaar: 1, fase: w, arm: { h: -150 + Math.sin(w) * 20, v: 150 - Math.sin(w) * 20 }, tf: `translate(0 ${(-a * 5).toFixed(1)})`, gull: 1 },
  ][n % DANSER.length];
}

/* ---------- Lyd: små toner laget i nettleseren, av til du slår dem på ---------- */
let lydPaa = false, AC = null, mTid = 0, mSteg = 0;
function tone(fr, dur, type = 'sine', vol = .1, naar = 0, til = 0) { if (!lydPaa || !AC) return; const t0 = AC.currentTime + naar, o = AC.createOscillator(), g = AC.createGain(); o.type = type; o.frequency.setValueAtTime(fr, t0); if (til) o.frequency.exponentialRampToValueAtTime(til, t0 + dur); g.gain.setValueAtTime(vol, t0); g.gain.exponentialRampToValueAtTime(.0008, t0 + dur); o.connect(g).connect(AC.destination); o.start(t0); o.stop(t0 + dur + .02); }
function stoy(dur, vol = .1, naar = 0, frekv = 1800) { if (!lydPaa || !AC) return; const t0 = AC.currentTime + naar, n = Math.floor(AC.sampleRate * dur), b = AC.createBuffer(1, n, AC.sampleRate), d = b.getChannelData(0); for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1; const s = AC.createBufferSource(), g = AC.createGain(), fl = AC.createBiquadFilter(); fl.type = 'lowpass'; fl.frequency.setValueAtTime(frekv, t0); fl.frequency.exponentialRampToValueAtTime(Math.max(120, frekv * .2), t0 + dur); s.buffer = b; g.gain.setValueAtTime(vol, t0); g.gain.exponentialRampToValueAtTime(.0008, t0 + dur); s.connect(fl).connect(g).connect(AC.destination); s.start(t0); }
function lyd(hva, x) {
  if (typeof APPLYD !== 'undefined') { if (APPLYD.length < 6) APPLYD.push(hva); return; }
  if (!lydPaa || !AC) return;
  if (LBUF[hva]) { const k = AC.createBufferSource(), g = AC.createGain(); k.buffer = LBUF[hva]; g.gain.value = hva === 'klikk' || hva === 'blip' ? .35 : .55; k.connect(g); g.connect(AC.destination); k.start(); return; }
  if (hva === 'plask') { stoy(.55, .22, 0, 2600); tone(300, .25, 'sine', .08, 0, 90); }
  else if (hva === 'klirr') { tone(1900, .12, 'triangle', .07); tone(2500, .16, 'triangle', .05, .05); }
  else if (hva === 'blip') { tone(660, .07, 'square', .04); tone(990, .09, 'square', .04, .07); }
  else if (hva === 'pling') { tone(528, 1.1, 'sine', .07); tone(792, 1.1, 'sine', .03, .02); }
  else if (hva === 'klikk') tone(1500, .03, 'square', .04);
  else if (hva === 'dump') tone(180, .16, 'sine', .08, 0, 90);
  else if (hva === 'dyr') { if (x === 'hund') { tone(420, .09, 'sawtooth', .06, 0, 260); tone(440, .1, 'sawtooth', .06, .16, 250); } else if (x === 'katt') tone(760, .4, 'triangle', .07, 0, 480); else if (x === 'rev') { tone(900, .08, 'sawtooth', .04, 0, 600); tone(1000, .1, 'sawtooth', .04, .12, 620); } else tone(1200, .06, 'sine', .05, 0, 900); }
}
const SKALA = [262, 294, 330, 392, 440, 523, 587, 659];
function musikk(dt) {
  if (!lydPaa || !AC || innred || !meg) return;
  const br = meg.bruker ? meg.bruker.t : meg.sete && !meg.ov ? kat[meg.sete.m.k].bruk : null, danser = !meg.sti.length && !meg.ov && !meg.sete && !meg.stup && flisPaa[nk(...rute(meg))] === 'disko';
  if (!danser && !{ trommer: 1, gitar: 1, flygel: 1, karaoke: 1, dj: 1, jukeboks: 1, spill: 1 }[br]) { mTid = 0; return; }
  mTid += dt; if (mTid < .25) return; mTid -= .25; const i = mSteg++ % 16, kick = () => tone(130, .16, 'sine', .14, 0, 48), skarp = () => stoy(.1, .07, 0, 4200), hatt = () => stoy(.03, .03, 0, 9000);
  if (br === 'spill') { if (i % 2 === 0) tone([523, 659, 784, 1047][Math.floor(Math.random() * 4)], .06, 'square', .03); return; }
  if (danser || br === 'dj' || br === 'jukeboks') { if (i % 4 === 0) kick(); if (i % 4 === 2) hatt(); if (i % 8 === 4) skarp(); if (i % 2 === 0) tone([98, 98, 131, 110][Math.floor(i / 4)], .2, 'triangle', .07); return; }
  if (br === 'trommer') { if (i % 4 === 0 || i === 10) kick(); if (i % 8 === 4) skarp(); hatt(); if (i === 15) { tone(200, .12, 'sine', .09, 0, 120); } return; }
  const mel = [0, 2, 4, 5, 4, 2, 3, 1, 0, 2, 4, 7, 5, 4, 2, 0][i];
  if (br === 'flygel') { tone(SKALA[mel], .5, 'triangle', .08); if (i % 4 === 0) tone(SKALA[mel] / 2, .8, 'sine', .06); }
  else if (br === 'gitar') { if (i % 2 === 0) [0, 2, 4].forEach((k, j) => tone(SKALA[(mel + k) % 8] / 2, .35, 'sawtooth', .025, j * .03)); }
  else if (br === 'karaoke') { if (i % 2 === 0) tone(SKALA[mel], .42, 'sine', .08, 0, SKALA[mel] * 1.02); if (i % 4 === 0) kick(); }
}
/* Går figuren mot en rute noen andre står på eller er på vei inn i? */
/* Figurene går gjennom hverandre (ellers kan noen bli stengt inne bak møbler og folk, f.eks. når en står i døra).
   staar: noen andre står stille på ruta – bare din egen figur bryr seg, og stopper da ett skritt før. */
const staar = (x, y, f) => folk.some((g) => { if (g === f || g.sete || g.tp || g.stup || g.ov || g.gaarUt || g.sti.length || (FEST && FEST.tv && g.meg)) return false; const r = rute(g); return r[0] === x && r[1] === y; });
function gaaTilBruk(f, m) {
  const fo = fot(m), [dx, dy] = UT[m.rot || 0], inni = (q) => fo.some(([x, y]) => x === q[0] && y === q[1]), kand = [...fo.map(([x, y]) => [x + dx, y + dy]), ...fo.flatMap(([x, y]) => [[x, y + 1], [x + 1, y], [x - 1, y], [x, y - 1]])].filter((q) => !inni(q));
  for (const q of kand) if (gaaTil(f, q)) { f.vilBruk = m; return q; } return null;
}
function brukStart(f) {
  const m = f.vilBruk, k = kat[m.k], w = m.rot % 2 ? k.d : k.w, d = m.rot % 2 ? k.w : k.d, dx = m.x + w / 2 - .5 - f.x, dy = m.y + d / 2 - .5 - f.y; f.vilBruk = null;
  f.retning = Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 0 : 2) : (dy > 0 ? 1 : 3);
  if (k.bruk.startsWith('drikk:')) { const t = k.bruk.slice(6); f.haand = { t, til: tid + 50 }; if (f.meg) { lyd('klirr'); status(`Du tok ${TINGNAVN[t]} fra ${k.navn.toLowerCase()}. Den følger med deg en stund.`); } return; }
  f.bruker = { m, t: k.bruk }; f.vent = 7 + Math.random() * 6;
  if (f.meg) spillTekst(k);
}
function spillTekst(k) { lyd('blip'); status({ spill: `Du spiller på ${k.navn.toLowerCase()}.`, sving: `Du spiller ${k.navn.toLowerCase()}.`, trommer: 'Du spiller trommer.', gitar: 'Du spiller gitar.', flygel: 'Du spiller flygel.', karaoke: 'Du synger karaoke.', dj: 'Du står bak DJ-bordet.', jukeboks: 'Du satte på en låt.' }[k.bruk] + ' Gå et annet sted for å slutte.'); }
function brukPose(f, t, b = f.bruker.t) {
  /* Grunntakt 8 og bare heltall, så det går i løkke uten hopp (se dansPose) */
  const w = t * 8;
  if (b === 'spill') return { arm: { h: -22, hb: 78 + Math.sin(w) * 10, v: 22, vb: -78 + Math.sin(w + 2) * 10 } };
  if (b === 'sving') return { arm: { h: -74 + Math.sin(t * 6) * 62, v: 14 }, tf: `translate(${(Math.sin(t * 3) * 3).toFixed(1)} 0)` };
  if (b === 'trommer') return { arm: { h: -34 + Math.sin(w) * 8, hb: 112 + Math.sin(w) * 26, v: 34 + Math.sin(w) * 8, vb: -112 + Math.sin(w) * 26 }, note: 1 };
  if (b === 'gitar') return { arm: { h: -18, hb: 70 + Math.sin(w) * 16, v: 52, vb: -58 }, note: 1, tf: `rotate(${(Math.sin(w * .25) * 3).toFixed(1)})` };
  if (b === 'flygel') return { arm: { h: -18 + Math.sin(w * .5) * 4, hb: 72 + Math.sin(w) * 6, v: 18 + Math.sin(w * .5) * 4, vb: -72 + Math.sin(w + 2) * 6 }, note: 1 };
  if (b === 'karaoke') return { arm: { h: -64, hb: 150, v: 24 + Math.sin(w * .5) * 12 }, note: 1, tf: `rotate(${(Math.sin(w * .25) * 5).toFixed(1)})` };
  if (b === 'dj') return { arm: { h: -26, hb: 66 + Math.sin(w) * 14, v: 150 + Math.sin(w * .5) * 14 }, note: 1, tf: `translate(0 ${(-Math.abs(Math.sin(w * .5)) * 3).toFixed(1)})` };
  return { gaar: 1, fase: w, note: 1, tf: `translate(${(Math.sin(w * .5) * 3).toFixed(1)} 0)` };
}

let yogaP = new Set(), profDans = null, profMeld = '';
/* Dyner og stolper som tegnes oppå den som ligger */
const bretten = (L, u0, u1, v, z, f) => L.fl([[u0, v, z], [u1, v, z], [u1, v + .18, z], [u0, v + .18, z]], f, 1.2);
kat.seng.dyne = (L, i) => { const u = i ? 1.02 : .08; return L.b(u, .9, 19, .9, 1.02, 8, F.bla) + bretten(L, u, u + .9, .9, 27.2, HVIT); };
kat.enkeltseng.dyne = (L) => L.b(.09, .92, 15, .82, 1, 8, F.gronn) + bretten(L, .09, .91, .92, 23.2, HVIT);
kat.futon.dyne = (L) => L.b(.08, .94, 6, .84, .98, 7, F.marine) + bretten(L, .08, .92, .94, 13.2, F.gull);
kat.himmelseng.dyne = (L, i) => { const u = i ? 1 : .14, tre = '#5A3A26', stolpe = (a, b) => L.b(a, b, 0, .12, .12, 74, tre);
  return L.b(u, .8, 18, .86, 1.06, 8, VIN) + bretten(L, u, u + .86, .8, 26.2, F.gull) + stolpe(.04, 1.84) + stolpe(1.84, .04) + stolpe(1.84, 1.84) + L.b(0, 0, 74, 2, 2, 5, VIN) + L.f(0, 2, 74, `<path d="M0 0${'q5.33 8 10.67 0'.repeat(6)}z" fill="${F.gull}" ${st(1.2)}/>`) + L.syl(.1, 1.9, 79, 2.4, 3, F.gull, 1) + L.syl(1.9, 1.9, 79, 2.4, 3, F.gull, 1) + L.syl(1.9, .1, 79, 2.4, 3, F.gull, 1); };


// --- Runde 18: snakkebobler, bevegelser, profilkort, av og på, rettigheter, liker, gaver, vinnerpokal ---
K('vinnerpokal', 'Kveldspokal', 'rar', 0, 2, 1, 1, (L) => { const [a, b] = L.p(.5, .5, 22), sv = '#DDE3EA', sm = '#9AA5B1', h = (s) => `<path d="M${a + s * 9} ${b - 27}q${s * 8} -1 ${s * 7} 6q${-s * .8} 5.6 ${-s * 8} 6" fill="none" stroke="${B}" stroke-width="5" stroke-linecap="round"/><path d="M${a + s * 9} ${b - 27}q${s * 8} -1 ${s * 7} 6q${-s * .8} 5.6 ${-s * 8} 6" fill="none" stroke="${sv}" stroke-width="2.2" stroke-linecap="round"/>`;
  return L.b(.14, .16, 0, .72, .7, 4, F.gull) + L.b(.2, .22, 4, .6, .58, 14, F.sort) + L.f(.2, .8, 4, `<rect x="1.6" y="-12.6" width="16" height="11" rx="1" fill="${F.gull}" ${st(.8)}/>` + rett(L, 19.2, `<text x="9.6" y="-7.6" font-size="4.4" font-weight="900" text-anchor="middle" fill="${B}">DEG</text><text x="9.6" y="-3.2" font-size="3.4" font-weight="800" text-anchor="middle" fill="${B}">10.12.26</text>`)) + L.b(.16, .18, 18, .68, .66, 4, F.gull)
    + `<ellipse cx="${a}" cy="${b - 1.4}" rx="7.4" ry="3.2" fill="${sv}" ${st(1.5)}/><path d="M${a - 1.8} ${b - 2}q1 -4 0 -8h3.6q-1 4 0 8z" fill="${sm}" ${st(1.3)}/>` + h(-1) + h(1)
    + `<path d="M${a - 9.6} ${b - 31}q-.6 20 9.6 22q10.2 -2 9.6 -22z" fill="${sv}" ${st()}/><path d="M${a + 4} ${b - 31}q1.4 15 -2.6 21.4q8.2 -3.6 8.2 -21.4z" fill="${B}" opacity=".14"/><path d="M${a - 6.6} ${b - 28}q0 8 3 13" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round"/><path d="M${a - 9.2} ${b - 23.6}q9.2 4.4 18.4 0" fill="none" stroke="${F.gull}" stroke-width="2"/><text x="${a}" y="${b - 14.6}" font-size="7" font-weight="900" text-anchor="middle" fill="${sm}">1</text><ellipse cx="${a}" cy="${b - 31}" rx="9.6" ry="3.3" fill="${F.gull}" ${st(1.6)}/><ellipse cx="${a}" cy="${b - 30.8}" rx="7" ry="2" fill="#FFE89A"/>` + gnist(a, b - 16, L.t + 3); }, { vunnet: 'Kveldens vinner: Deg, 10. desember 2026', opplag: 1 });
['lampe', 'tv', 'peis', 'kule', 'lava', 'papirlykt', 'kandelaber', 'balpanne', 'fakkel'].forEach((id) => { if (kat[id]) kat[id].lys = 1; });
['tvvegg', 'fakkelv'].forEach((id) => { if (vkat[id]) vkat[id].lys = 1; });
/* Slår av lyset på en tegning: flammer og glød tas bort, skjermer blir mørke */
function slukk(s, id) {
  s = s.replace(/<g data-lys="1">[^]*?<\/g>/g, '').replace(/<(circle|ellipse|rect)[^>]*fill="(#FFD23F|#FF5B1F)"[^>]*opacity="[^"]*"\/>/g, '');
  if (id === 'lampe' || id === 'papirlykt') s = s.split('fill="#FFD23F"').join('fill="#A8924A"').split('fill="#FFF3D6"').join('fill="#CFC6B0"');
  if (id === 'lava') s = s.replace(/<ellipse[^>]*fill="#FFD23F"\/>/g, '').split('fill="#FF5B1F"').join('fill="#8A4A36"');
  if (id === 'tv') s = s.replace(/<rect x="[\d.]+" y="-25" width="2\.5" height="17" fill="[^"]*"\/>/g, '').replace(/<rect x="3\.2"[^>]*opacity="\.55"\/>/, '').split('fill="#BFE6F5"').join('fill="#262A33"');
  if (id === 'tvvegg') s = s.replace(/<path d="M27 -33\.6[^]*?(?=<circle cx="50")/, '').split('fill="#3E9E62"').join('fill="#22252C"');
  if (id === 'kule') s = s.replace(/<circle[^>]*r="2\.6"[^>]*opacity="\.75"\/>/g, '');
  return s;
}

/* ---------- Si noe og gjør noe ---------- */
const FRASER = ['Skål!', 'Hei!', 'Kom hit', 'Haha', 'Bra spilt!', 'Én til?', '👍', '😂', '❤️', '🍻'], GESTER = [['vink', 'Vink'], ['juble', 'Juble'], ['skaal', 'Skål'], ['klapp', 'Klapp'], ['kyss', 'Slengkyss']];
let pratTid = 5;
/* Snakkebobler: hele setningen står i bobla (opptil fire linjer à tjue tegn). Sier figuren noe nytt mens den forrige bobla står, glir den gamle opp og blekner. */
const bobLinjer = (t) => { const ord = String(t == null ? '' : t).replace(/[<>]/g, '').trim().split(/\s+/), ut = []; let l = '';
  for (let o of ord) { while ([...o].length > 20) { if (l) { ut.push(l); l = ''; } ut.push([...o].slice(0, 19).join('') + '-'); o = [...o].slice(19).join(''); }
    if (!l) l = o; else if ([...l].length + 1 + [...o].length <= 20) l += ' ' + o; else { ut.push(l); l = o; } }
  if (l || !ut.length) ut.push(l);
  if (ut.length > 4) { ut.length = 4; ut[3] = [...ut[3]].slice(0, 19).join('') + '…'; }
  return ut; };
const si = (f, t) => { const l = bobLinjer(t); if (f.sier && tid < f.sier.til) f.sagt = { t: f.sier.t, l: f.sier.l, til: tid + 3 }; f.sier = { t, l, fra: tid, til: tid + 3.4 + Math.min(4, [...String(t)].length * .06) }; };
/* navn: hvem som sier det, med små bokstaver øverst i bobla (ikke på din egen) */
const BOBNAVN = 11;
const bobTegn = (a, bunn, l, gul, svak, hale, strek, navn) => { const nv = navn ? String(navn).toUpperCase() : '', nh = nv ? BOBNAVN : 0, w = Math.max(Math.max(...l.map((x) => [...x].length), 1) * 7.3, [...nv].length * 6) + 24 + (strek ? 6 : 0), h = l.length * 15 + 9 + nh, fy = gul ? F.gul : '#fff', y = bunn - h / 2;
  return `<g transform="translate(${a.toFixed(1)} ${y.toFixed(1)})"${svak < 1 ? ` opacity="${svak.toFixed(2)}"` : ''}>${hale ? `<path d="M-6 ${h / 2 - 2}l6 10 6 -10z" fill="${fy}" ${st(1.6)}/>` : ''}<rect x="${-w / 2}" y="${-h / 2}" width="${w}" height="${h}" rx="11" fill="${fy}" ${st(1.6)}/>${hale ? `<path d="M-4.6 ${h / 2 - .8}h9.2" stroke="${fy}" stroke-width="2.6"/>` : ''}`
    + (nv ? `<text y="${(-h / 2 + 13).toFixed(1)}" text-anchor="middle" font-size="8.5" font-weight="900" letter-spacing=".6" fill="${mork(F.rust, .85)}">${nv}</text>` : '')
    + l.map((x, i) => `<text x="${strek && i === l.length - 1 ? -3 : 0}" y="${(-h / 2 + 16.5 + nh + i * 15).toFixed(1)}" text-anchor="middle" font-size="12.5" font-weight="800" fill="${B}">${x}</text>`).join('')
    + (strek ? `<rect x="${([...l[l.length - 1]].length * 3.65 + 1).toFixed(1)}" y="${h / 2 - 19}" width="2" height="13.5" fill="${B}"/>` : '') + '</g>'; };
const gjor = (f, t, sek = 2.6) => { f.gest = { t, til: tid + sek }; };
function gestPose(f, t) {
  const w = t * 7, g = f.gest.t;
  if (g === 'vink') return { arm: { h: -150 + Math.sin(w * 1.6) * 24, v: null } };
  if (g === 'juble') return { arm: { h: -160 + Math.sin(w) * 10, v: 160 - Math.sin(w) * 10 }, tf: `translate(0 ${(-Math.abs(Math.sin(w * .8)) * 9).toFixed(1)})` };
  if (g === 'skaal') return { arm: { h: -118, v: null }, ting: f.haand ? f.haand.t : 'ol' };
  if (g === 'klapp') return { arm: { h: -62 + Math.sin(w * 2.4) * 18, v: 62 - Math.sin(w * 2.4) * 18 } };
  return { arm: { h: -128 + Math.sin(w * .8) * 20, v: null }, hjerte: 1 };
}
function svarPaa(t) {
  if (FEST) return;   /* på fest er de andre ekte folk: ingen svarer av seg selv */
  const andre = folk.filter((f) => !f.meg).sort((p, q) => Math.abs(p.x - meg.x) + Math.abs(p.y - meg.y) - Math.abs(q.x - meg.x) - Math.abs(q.y - meg.y))[0]; if (!andre) return;
  const svar = { 'Skål!': ['Skål!', 'skaal'], 'Hei!': ['Hei!', 'vink'], 'Kom hit': ['Kommer!', null], 'Haha': ['😂', null], 'Bra spilt!': ['Takk!', 'juble'], 'Én til?': ['Ja!', 'juble'], '🍻': ['🍻', 'skaal'], '❤️': ['❤️', 'kyss'] }[t]; if (!svar) return;
  setTimeout(() => { if (!folk.includes(andre)) return; si(andre, svar[0]); if (svar[1]) gjor(andre, svar[1]); if (t === 'Kom hit') gaaTil(andre, ledigNaer(...rute(meg))); }, 800);
}

/* ---------- Venner, liker, rettigheter, gaver ---------- */
let MITT = '', VENNER = new Set(), LIKT = new Set(), GAVER = [], fkort = null;
const NPROF = { ida: { tittel: 'Vertskap', niva: 14, motto: 'Kongen av sofaen', merker: [1, 2, 3, 4], farge: '#FFE3A3' }, marius: { tittel: 'Quizkonge', niva: 9, motto: 'Taper aldri i quiz', merker: [1, 2, 5], farge: '#BFEFD8' }, sara: { tittel: 'Skålmester', niva: 11, motto: 'Skål!', merker: [1, 2, 3], farge: '#FFD1E3' }, emil: { tittel: 'Innreder', niva: 6, motto: 'Bare her for snacksen', merker: [1, 2], farge: '#CFE0FF' } };
const kanInnrede = () => { const c = ROM[naa]; return naa === MITT || c.innredere === 'alle' || (c.innredere === 'venner' && VENNER.has(naa)); };
function visLik() { const el = document.getElementById('likk'), c = ROM[naa]; if (!el) return; el.textContent = `♥ ${c.liker}`; el.classList.toggle('pa', LIKT.has(naa)); el.title = `${c.besok} besøk`; }
function gaaInn(id) {
  const c = ROM[id], inn = () => { if (innred) settModus(false); c.besok++; byggRom(id, true); };
  if (id !== MITT && c.dorL === 'last') return status(`Døra til ${c.navn} er låst.`);
  if (id !== MITT && c.dorL === 'ringe' && !VENNER.has(id)) { status(`Du ringer på hos ${c.navn} …`); lyd('pling'); setTimeout(() => { inn(); status(`Du ble sluppet inn i ${c.navn}.`); }, 1400); } else inn();
}
const gaveS = `<svg viewBox="-16 -22 32 30" width="40" height="38"><rect x="-12" y="-10" width="24" height="16" rx="2" fill="${F.rod}" ${st(1.8)}/><rect x="-13.6" y="-14" width="27.2" height="6" rx="2" fill="${F.rust}" ${st(1.8)}/><path d="M0 -14v20" stroke="${F.gul}" stroke-width="4"/><path d="M0 -14q-9 -9 -9 -3q1 3 9 3q9 -9 9 -3q-1 3 -9 3z" fill="${F.gul}" ${st(1.5)}/></svg>`;
function visGave() { const el = document.getElementById('gave'); if (!el) return; el.hidden = !GAVER.length; if (GAVER.length) el.innerHTML = `${gaveS}<span>Du har fått en gave fra ${FOLK[GAVER[0].fra].navn}.</span><button class="chip pa" data-aapne="1">Åpne</button>`; }
function visKort() {
  const el = document.getElementById('fkort'); if (!fkort) { el.hidden = true; return; }
  const id = fkort.id, o = FOLK[id], p = NPROF[id] || NPROF.emil, ds = NPCSEKK[id] || (NPCSEKK[id] = { lava: 1, bregne: 1 }), hylle = Object.keys(ds).filter((k) => ds[k] > 0 && (kat[k] || vkat[k])).slice(0, 3), mine = Object.keys(sekk).filter((k) => sekk[k] > 0 && (kat[k] || vkat[k]) && !(kat[k] || vkat[k]).vunnet && !(kat[k] || vkat[k]).grunnl);
  el.hidden = false; el.innerHTML = `<div class="pkort" style="background:${p.farge};max-width:360px;width:100%"><div class="ptopp"><svg viewBox="-38 -132 76 146" style="width:92px;height:150px;flex:none;background:${HVIT};border:2px solid ${B};border-radius:14px">${fig(o, 0, 0, false, 0)}</svg><div><div class="pnavn">${o.navn}<span class="pniv">Nivå ${p.niva}</span></div><div class="ptit">${p.tittel}</div><div class="pmotto">«${p.motto}»</div><small>${VENNER.has(id) ? 'Dere er venner' : 'Ikke venn ennå'}</small></div></div>
<h4>Merker</h4><div class="pmerker">${p.merker.map((i) => merkeS([MERKER[i][0], MERKER[i][1], 1])).join('')}</div><h4>Hylla</h4><div style="display:flex;gap:8px">${hylle.map((k) => `<div style="flex:1;background:${HVIT};border:2px solid ${B};border-radius:12px;padding:4px;text-align:center;font-size:11px;font-weight:800">${mini(kat[k] || vkat[k])}${(kat[k] || vkat[k]).navn}</div>`).join('') || '<small>Tom hylle</small>'}</div>
${fkort.gave ? `<h4>Velg en ting fra Sekken</h4><div class="chips" style="max-height:112px;overflow:auto">${mine.map((k) => `<button class="chip" data-gi="${k}">${(kat[k] || vkat[k]).navn} · ${sekk[k]}</button>`).join('') || '<small>Sekken er tom.</small>'}</div>` : ''}
<div class="chips" style="margin-top:12px"><button class="chip pa" data-fk="bytt">Bytt ting</button><button class="chip" data-fk="gave">${fkort.gave ? 'Avbryt gave' : 'Gi en gave'}</button><button class="chip" data-fk="venn">${VENNER.has(id) ? 'Fjern venn' : 'Legg til venn'}</button><button class="chip" data-fk="lukk">Lukk</button></div></div>`;
}
const aapneKort = (id) => { fkort = { id, gave: false }; visKort(); };

let bTilbud = 0, bobTid = -1, bobler = [], lastet = false;
/* Navnene står ikke fast over figurene: trykk på en figur, så kommer navnet opp en liten stund (navnTil).
   Holder du fingeren på rommet, står alle navnene så lenge du holder (alleNavn). */
let alleNavn = false;
const visNavn = (f, sek = 2.4) => { f.navnFra = f.navnTil > tid ? f.navnFra : tid; f.navnTil = tid + sek; };
const LYDFIL = {}, LBUF = {};
function lastLyder() { if (!AC || lastet) return; lastet = true; for (const [k, b64] of Object.entries(LYDFIL)) { const bin = atob(b64), u = new Uint8Array(bin.length); for (let i = 0; i < bin.length; i++) u[i] = bin.charCodeAt(i); AC.decodeAudioData(u.buffer, (buf) => { LBUF[k] = buf; }, () => {}); } }
const FL = (id, navn, tema, pris, sj, h, topp, pynt) => K(id, navn, tema, pris, sj, 1, 1, null, { flat: 1, flis: 1, h, topp, pynt });
FL('disko', 'Diskogulv', 'fest', 150, 1, -8, () => '#2A2730', (Pf, m, h, t) => { const q = (a, b) => Pf(m.x + a, m.y + b, h); return polyg([q(.04, .04), q(.96, .04), q(.96, .96), q(.04, .96)], [F.rust, F.gul, F.mint, F.rosa, F.bla][(m.x * 3 + m.y * 2 + Math.floor(t * 2.5)) % 5], 0) + polyg([q(.1, .1), q(.5, .1), q(.1, .5)], '#fff', 0, 'opacity=".28"'); });
FL('scene', 'Scene', 'fest', 60, 0, 6, () => '#C98B52', (Pf, m, h) => [.33, .66].map((u) => `<path d="M${Pf(m.x + u, m.y, h).join(' ')}L${Pf(m.x + u, m.y + 1, h).join(' ')}" stroke="${B}" stroke-opacity=".3" stroke-width="1"/>`).join(''));
FL('gress', 'Gress', 'skille', 20, 0, 0, () => '#6FBF5A', (Pf, m, h) => [[.2, .3], [.6, .2], [.4, .6], [.8, .7], [.25, .8]].map(([u, v]) => { const [a, b] = Pf(m.x + u, m.y + v, h); return `<path d="M${a - 2} ${b}l1 -4 1 4 1.5 -3.5 1 3.5" fill="none" stroke="#3E9E62" stroke-width="1.1" stroke-linejoin="round"/>`; }).join(''));
FL('marmor', 'Marmorgulv', 'skille', 80, 0, 0, (m) => (m.x + m.y) % 2 ? '#F6F3EE' : '#E6E0D6', (Pf, m, h) => { const q = (a, b) => Pf(m.x + a, m.y + b, h), l = (...p) => p.map((c, i) => (i ? 'L' : 'M') + q(...c).join(' ')).join(''), var2 = (m.x * 7 + m.y * 3) % 3;
  const arer = [[[.08, .3], [.35, .42], [.55, .38], [.92, .62]], [[.2, .92], [.38, .6], [.62, .5], [.78, .1]], [[.1, .7], [.4, .78], [.6, .55], [.9, .4]]][var2], gren = [[[.35, .42], [.45, .75]], [[.62, .5], [.9, .7]], [[.4, .78], [.3, .95]]][var2];
  return polyg([q(.55, .05), q(.75, .05), q(.25, .95), q(.05, .95)], '#fff', 0, 'opacity=".45"') + `<path d="${l(...arer)}${l(...gren)}" fill="none" stroke="#A9A297" stroke-width="1.1" stroke-linejoin="round"/><path d="${l([0, 0], [1, 0], [1, 1], [0, 1], [0, 0])}" fill="none" stroke="#BDB5A8" stroke-width=".9"/>`
    + [[0, 0, 1, 1], [1, 0, -1, 1], [1, 1, -1, -1], [0, 1, 1, -1]].map(([a, b, da, db]) => polyg([q(a, b), q(a + da * .12, b), q(a, b + db * .12)], F.gull, 0)).join(''); });
FL('tatami', 'Tatami', 'japan', 40, 0, 0, () => '#D9C98A', (Pf, m, h) => { const lig = (m.x + m.y) % 2, k = (a, b) => lig ? Pf(m.x + a, m.y + b, h) : Pf(m.x + b, m.y + a, h); return polyg([k(0, 0), k(1, 0), k(1, .09), k(0, .09)], '#3E6B4A', 0) + polyg([k(0, .91), k(1, .91), k(1, 1), k(0, 1)], '#3E6B4A', 0) + `<path d="M${k(0, .5).join(' ')}L${k(1, .5).join(' ')}" stroke="${B}" stroke-opacity=".25" stroke-width="1"/>`; });
FL('mose', 'Mosegulv', 'jungel', 25, 0, 0, () => '#4E9A55', (Pf, m, h) => [[.2, .25, 5], [.65, .2, 4], [.4, .6, 6], [.8, .7, 4], [.2, .8, 3.5]].map(([u, v, rr], i) => { const [a, b] = Pf(m.x + u, m.y + v, h); return `<ellipse cx="${a}" cy="${b}" rx="${rr}" ry="${rr / 2}" fill="${i % 2 ? '#3F8548' : '#67B56B'}"/>`; }).join(''));
let klN = 0;
/* idk: fast navn på klippet (rommets flis nr.), så gulvet blir likt fra bilde til bilde og appen kan bruke det om igjen */
function flisTegn(Pf, m, k, nab, idk) {
  const h = k.h, x = m.x, y = m.y, z = Math.max(h, 0);
  const flate = (mm) => polyg([Pf(mm.x, mm.y, h), Pf(mm.x + 1, mm.y, h), Pf(mm.x + 1, mm.y + 1, h), Pf(mm.x, mm.y + 1, h)], k.topp(mm), 0) + k.pynt(Pf, mm, h, tid);
  let u = '';
  if (h < 0) {
    const id = idk != null ? 'klr' + idk : 'kl' + (klN = (klN + 1) % 1000000), aapning = [Pf(x, y, 0), Pf(x + 1, y, 0), Pf(x + 1, y + 1, 0), Pf(x, y + 1, 0)];
    u += `<clipPath id="${id}"><polygon points="${pk(aapning)}"/></clipPath><g clip-path="url(#${id})">` + polyg(aapning, '#5E5966', 0);
    [[-1, -1], [0, -1], [-1, 0]].forEach(([dx, dy]) => { if (nab(dx, dy)) u += flate({ ...m, x: x + dx, y: y + dy }); });
    u += flate(m);
    if (!nab(0, -1)) u += polyg([Pf(x, y, h), Pf(x + 1.3, y, h), Pf(x + 1.3, y + .16, h), Pf(x, y + .16, h)], '#000', 0, 'opacity=".25"') + polyg([Pf(x, y, 0), Pf(x + 1.3, y, 0), Pf(x + 1.3, y, h), Pf(x, y, h)], '#7A7482', 1.4);
    if (!nab(-1, 0)) u += polyg([Pf(x, y, h), Pf(x, y + 1.3, h), Pf(x + .16, y + 1.3, h), Pf(x + .16, y, h)], '#000', 0, 'opacity=".25"') + polyg([Pf(x, y, 0), Pf(x, y + 1.3, 0), Pf(x, y + 1.3, h), Pf(x, y, h)], '#5E5966', 1.4);
    u += '</g>';
  } else {
    u += flate(m);
    if (h > 0) { if (!nab(0, 1)) u += polyg([Pf(x, y + 1, h), Pf(x + 1, y + 1, h), Pf(x + 1, y + 1, 0), Pf(x, y + 1, 0)], mork(k.topp(m), .9), 1.4); if (!nab(1, 0)) u += polyg([Pf(x + 1, y, h), Pf(x + 1, y + 1, h), Pf(x + 1, y + 1, 0), Pf(x + 1, y, 0)], mork(k.topp(m), .74), 1.4); }
  }
  const kant = (p, q) => `<path d="M${p.join(' ')}L${q.join(' ')}" ${st(1.6)}/>`;
  if (!nab(0, -1)) u += kant(Pf(x, y, z), Pf(x + 1, y, z)); if (!nab(-1, 0)) u += kant(Pf(x, y, z), Pf(x, y + 1, z));
  if (!nab(0, 1)) u += kant(Pf(x, y + 1, z), Pf(x + 1, y + 1, z)); if (!nab(1, 0)) u += kant(Pf(x + 1, y, z), Pf(x + 1, y + 1, z));
  return u;
}
/* Basis og kolleksjoner (eier, 16. des 2026): det som koster 150 eller mindre, og vanlige ting til stua (vors), står alltid
   i butikken. Resten hører til en kolleksjon per stil. Hver kolleksjon er i butikken i 8 uker og går så ut for godt –
   etterpå finnes den bare hos dem som har den, og på Markedet. Datoene settes på serveren (KOLLEKSJON_SLUTT i
   src/lib/leilighet.js) og kommer hit med leiligheten (KOLSLUTT i dor.js). Jungel hører til bassengkolleksjonen. */
const KOLL = { basseng: 'Ved bassenget', jungel: 'Ved bassenget', fest: 'Fest', hytte: 'Hytta', japan: 'Japan', old: 'Old money', rik: 'Rikmann' };
const kollAv = (k) => (k && !(k.sj >= 2) && k.pris > 150 && KOLL[k.tema] ? (k.tema === 'jungel' ? 'basseng' : k.tema) : '');
const STIL = [['', 'Alle stiler'], ['vors', 'Vors'], ['hytte', 'Hytte'], ['rik', 'Rikmann'], ['old', 'Old money'], ['basseng', 'Basseng'], ['japan', 'Japan'], ['fest', 'Fest'], ['jungel', 'Jungel']]; let stil = '';
const TEMA = [['ny', 'Nyheter'], ['sitte', 'Sofaer og stoler'], ['bord', 'Bord'], ['seng', 'Senger'], ['lager', 'Hyller og skap'], ['lys', 'Lys og varme'], ['plante', 'Planter'], ['teppe', 'Tepper'], ['gulv', 'Gulv'], ['skille', 'Skillevegger'], ['vegg', 'På veggen'], ['spill', 'Spill og musikk'], ['mat', 'Kjøkken og bar'], ['bad', 'Bad'], ['ute', 'Ute og basseng'], ['pynt', 'Pynt og statuer'], ['rar', 'Sjeldne'], ['sekk', 'Sekken'], ['rom', 'Rommet']];
const VEGGF = ['#BFEFD8', '#FFD9E6', '#FFE9A6', '#C9DAFB', '#FFF8EE', '#DDAA72', '#B9773F', '#C66A4A', '#F4B7A6', '#D9D9D9', '#2F5D50', '#2B3560', '#8E2430', '#1C1B1F'];
const GULVF = ['#F6E3C3', '#FFF1E4', '#E9E4DC', '#D2AC84', '#C89A6A', '#B8793A', '#7A4A2A', '#B9B4AA', '#F4B7A6', '#8FD3A8', '#9BB8E8', '#3A3A44'];
/* Mønstrene under «Rommet» er gratis. Appen leser listene herfra; serveren har de samme navnene i src/lib/leilighet.js. */
const VEGGM = [['ens', 'Ensfarget'], ['stripe', 'Striper'], ['panel', 'Brystpanel'], ['tapet', 'Tapet'], ['mur', 'Murstein'], ['flis', 'Fliser'], ['tommer', 'Tømmer']];
const GULVM = [['rute', 'Ruter'], ['planke', 'Planker'], ['parkett', 'Parkett'], ['flis', 'Fliser'], ['heller', 'Steinheller'], ['ens', 'Ensfarget']];

const T = (k, x, y, rot = 0) => ({ k, x, y, rot });
const ROM = {
  ida: { eier: 'ida', etg: 3, navn: 'Idas stue', nx: 7, ny: 7, gulv: ['#F6E3C3', '#EED3A8'], vegg: '#BFEFD8', dor: 5,
    vegger: [{ t: 'lys' }, { t: 'tv', a: 1.3, b: 3.5 }, { t: 'vindu', v: 'x', a: 1, b: 2.7 }, V('hylle', 'x', 3.4)],
    ting: [T('disko', 3, 4), T('disko', 4, 4), T('disko', 5, 4), T('disko', 3, 5), T('disko', 4, 5), T('disko', 5, 5), T('scene', 1, 6), T('scene', 2, 6), T('stripe', 2, 2), T('plante', 0, 0), T('hoyttaler', 4, 0), T('sofa', 0, 3, 1), T('bord', 3, 3), T('lampe', 0, 6), T('sekk', 5, 3), T('dj', 1, 6), T('kiosk', 0, 1, 1), T('kiosk', 6, 1), T('jukeboks', 2, 0)],
    gjester: ['ida', 'marius', 'sara'] },
  emil: { eier: 'emil', etg: 4, navn: 'Emils hytte', nx: 6, ny: 8, gulv: ['#C89A6A', '#BC8C5C'], vegg: '#DDAA72', dor: 1,
    vegger: [{ t: 'vindu', a: 4.6, b: 5.8 }, V('hylle', 'x', 5)],
    ting: [T('skinn', 2, 2), T('filler', 4, 4), T('peis', 2, 0), T('ved', 5, 1), T('tommer', 0, 2, 1), T('kubbe', 2, 4), T('kubbe', 3, 3), T('bjorn', 0, 7), T('lampe', 5, 7), T('bord', 1, 5)], gjester: [] },
  sara: { eier: 'sara', etg: 2, navn: 'Saras takterrasse', nx: 8, ny: 6, gulv: ['#D2AC84', '#C39B72'], vegg: '#2B3560', dor: 6,
    vegger: [{ t: 'stjerner' }, { t: 'lys' }],
    ting: [T('basseng', 1, 2), T('palme', 0, 0), T('tiki', 1, 0), T('palme', 7, 5), T('solseng', 5, 3), T('solseng', 7, 2), T('parasoll', 6, 4), T('flamingo', 2, 3), T('badeball', 0, 5), T('stupebrett', 0, 3, 1), T('badeand', 3, 2), T('plante', 4, 0), T('fakkel', 0, 2), T('fakkel', 4, 5)], gjester: [] },
  marius: { eier: 'marius', etg: 1, navn: 'Marius sitt herreværelse', nx: 7, ny: 6, gulv: ['#B8793A', '#A96C30'], vegg: '#2F5D50', dor: 1,
    vegger: [{ t: 'plakat', v: 'x', a: 4.2, b: 5.4, f: F.gull }],
    veggM: 'panel',
    ting: [T('perser', 2, 2), T('loper', 1, 0), T('safe', 2, 0), T('chester', 3, 0), T('gulvur', 6, 0), T('bokhylle', 0, 1, 1), T('eikebord', 3, 2), T('globus', 0, 5), T('kiste', 6, 5), T('trone', 5, 4), T('sjakk', 2, 5), T('gullbar', 6, 2), T('tau', 4, 4, 1), T('gris', 6, 3)], gjester: [] },
};
ROM.te = { eier: '', etg: 5, navn: 'Tehuset på taket', nx: 7, ny: 7, gulv: ['#C9A27A', '#BC9468'], gulvM: 'planke', vegg: '#EFE3C8', veggM: 'panel', dor: 5,
  vegger: [{ t: 'vindu', v: 'x', a: 4.2, b: 5.8 }],
  ting: [...[2, 3, 4].flatMap((x) => [2, 3, 4].map((y) => T('tatami', x, y))), T('tebord', 3, 3), T('pute', 3, 2), T('pute', 2, 3), T('pute', 4, 3), T('pute', 3, 4), T('drage', 0, 0), T('lykt', 2, 0), T('bonsai', 0, 2), T('shoji', 0, 4, 1), T('shoji', 0, 5, 1), T('koi', 5, 5), T('katt', 6, 2), T('lykt', 0, 6), T('bonsai', 3, 0)], gjester: [] };
ROM.bar = { eier: '', etg: 6, navn: 'Baren på toppen', nx: 7, ny: 6, gulv: ['#B8793A', '#A96C31'], gulvM: 'planke', vegg: '#8E2430', veggM: 'panel', dor: 5, vegger: [],
  ting: [T('bar', 1, 1), T('krakk', 1, 2), T('krakk', 2, 2), T('slot', 0, 0), T('jukeboks', 3, 0), T('popcorn', 6, 2), T('biljard', 3, 4), T('tv', 0, 4, 1), T('lava', 0, 3), T('plate', 6, 4)], gjester: [] };
ROM.rar = { eier: '', etg: 7, navn: 'Skattkammeret', nx: 7, ny: 7, gulv: ['#3A3A44', '#34343D'], vegg: '#2B3560', veggM: 'stripe', dor: 5, vegger: [],
  ting: [...[2, 3, 4].flatMap((x) => [2, 3, 4].map((y) => T('marmor', x, y))), T('kule', 3, 3), T('krone', 1, 1), T('neon', 2, 0), T('gullsofa', 0, 2, 1), T('svane', 1, 5), T('drage', 6, 6), T('pokal', 5, 5), T('gullkiosk', 6, 3), T('gullkiosk', 0, 6, 1), T('tau', 3, 5)], gjester: [] };
ROM.jungel = { eier: '', etg: 8, navn: 'Jungelen', nx: 7, ny: 7, gulv: ['#C9A27A', '#BC9468'], gulvM: 'planke', vegg: '#2F5D50', dor: 5,
  vegger: [V('blader', 'x', 0), V('liane', 'x', 1.2), V('blader', 'x', 2.6), V('foss', 'x', 4), V('liane', 'x', 5.2), V('blader', 'x', 6), V('blader', 'y', 0), V('liane', 'y', 1), V('blader', 'y', 2.4), V('liane', 'y', 3.6), V('liane', 'y', 6.1)],
  ting: [...[1, 2, 3, 4].flatMap((x) => [1, 2, 3, 4].map((y) => T('mose', x, y))), T('banan', 0, 0), T('bregne', 2, 0), T('soyle', 1, 1), T('papegoye', 3, 2), T('bregne', 0, 3), T('koye', 2, 5), T('bregne', 6, 6), T('banan', 0, 6), T('soyle', 6, 3), T('bregne', 4, 0)], gjester: ['sara'] };
ROM.emil.vegger.push(V('elg', 'x', 2));
ROM.bar.vegger.push(V('dart', 'y', 1.5), V('klokke', 'x', 1), V('sverdfisk', 'x', 3));
ROM.rar.vegger.push(V('gullplate', 'y', .5), V('maleri', 'y', 3), V('drageh', 'x', 3.5));
ROM.ida.ting.push(T('ballong', 6, 6), T('mikrofon', 3, 6)); ROM.ida.vegger.push(V('basket', 'y', 3.9));
ROM.emil.ting.push(T('ski', 0, 0), T('hems', 5, 3, 1)); ROM.emil.vegger.push(V('gjokur', 'x', 3.8));
ROM.sara.ting.push(T('grill', 7, 0));
ROM.marius.vegger.push(V('bokv', 'y', 3.3), V('fakkelv', 'x', 3));
ROM.te.ting.push(T('sakura', 6, 0), T('gong', 1, 6));
ROM.bar.ting.push(T('fotball', 4, 2)); ROM.bar.vegger.push(V('neonv', 'y', 3));
ROM.rar.ting.push(T('gulltoalett', 6, 1)); ROM.rar.vegger.push(V('speil', 'y', 1.8));
ROM.jungel.ting.push(T('totem', 5, 1));
const VERT = 'ida';
const SLIPP = ['nyttårsslippet', '17. mai-slippet', 'appens første bursdag', 'milepælen 100 kvelder', 'sommerslippet'];
const slipp = (k) => k.vunnet ? 'kvelden du vant' : k.grunnl ? 'grunnleggerpakken' : SLIPP[[...k.id].reduce((n, c) => n + c.charCodeAt(0), 0) % SLIPP.length], opplagAv = (k) => k.opplag || [50, 100, 250, 500][k.id.length % 4];
const harAnt = (id) => (sekk[id] || 0) + Object.values(ROM).reduce((n, c) => n + c.ting.filter((m) => m.min && m.k === id).length + c.vegger.filter((w) => w.min && w.k === id).length, 0);
const proveListe = (c) => [...c.ting.filter((m) => m.prove).map((m) => [m, kat[m.k]]), ...c.vegger.filter((w) => w.prove).map((w) => [w, vkat[w.k]])];
function ryddProve(c) { if (!c) return 0; const n = proveListe(c).length; c.ting = c.ting.filter((m) => !m.prove); c.vegger = c.vegger.filter((w) => !w.prove); return n; }
function visProve() {
  const el = document.getElementById('prove'), l = innred && ROM[naa] ? proveListe(ROM[naa]) : [];
  if (!l.length) { el.hidden = true; return; }
  const sum = l.reduce((n, [, k]) => n + k.pris, 0);
  el.hidden = false; el.innerHTML = `<span>På prøve: ${l.length} ${l.length === 1 ? 'ting' : 'ting'} for ${sum} vorskroner. Ingenting er kjøpt ennå.</span><button data-p="alt">Kjøp alt</button><button data-p="bort">Fjern prøvene</button>`;
}
// Pris for å gjøre rommet én rute større: første utvidelse, og hvor mye dyrere hver neste blir (eierbordet endrer dette)
const UTVID = [300, 0];   /* hver utvidelse koster det samme (eier, 16. des 2026) */
const ROMMAKS = 16;
const utvPris = (c) => UTVID[0] + UTVID[1] * (c.utv || 0);
function maal() { const c = ROM[naa]; ox = 40 + c.ny * 32; oy = H + 34; svg.setAttribute('viewBox', `0 0 ${(c.nx + c.ny) * 32 + 80} ${oy + (c.nx + c.ny) * 16 + 30}`); }
function utvid(akse) {
  const c = ROM[naa], p = utvPris(c);
  if (c[akse] >= ROMMAKS) return status('Rommet kan ikke bli større den veien.');
  if (saldo < p) return status('Du har ikke nok vorskroner.');
  saldo -= p; lyd('kjop'); c[akse]++; c.utv = (c.utv || 0) + 1; maal(); beregn(); nyStatisk(); visSaldo(); status(`Rommet er utvidet til ${c.nx} × ${c.ny} ruter.`);
}
const fot = (m) => { const c = kat[m.k], w = m.rot % 2 ? c.d : c.w, d = m.rot % 2 ? c.w : c.d, ut = []; for (let i = 0; i < w; i++) for (let j = 0; j < d; j++) ut.push([m.x + i, m.y + j]); return ut; };
const nk = (x, y) => x + ',' + y;
const vsp = (c) => c.vegger.filter((w) => w.t === 'v' && vkat[w.k].gulv).flatMap((w) => { const ut = []; for (let i = Math.floor(w.a); i < Math.ceil(w.b); i++) ut.push(w.v === 'x' ? [0, i] : [i, 0]); return ut; });
let hvorfor = ''; const UT = [[0, 1], [1, 0], [0, -1], [-1, 0]];
/* Holder en vannting seg i/ved vann hvis bassenget flyttes? */
function passerUten(o, c, gml, ny) {
  const ko = kat[o.k], f = fot(o), vr = (x, y) => c.ting.some((t) => (kat[t.k].vann || (ko.liten && kat[t.k].vflate != null)) && fot(t === gml ? ny : t).some(([a, b]) => a === x && b === y));
  return ko.kunvann ? f.every(([x, y]) => vr(x, y)) : vr(o.x + UT[o.rot || 0][0], o.y + UT[o.rot || 0][1]);
}
function passer(m, utenom) {
  hvorfor = '';
  const c = ROM[naa], k = kat[m.k], f = fot(m);
  if (f.some(([x, y]) => x < 0 || y < 0 || x >= c.nx || y >= c.ny)) return false;
  if (k.kant) { const r = m.rot & 1, lin = r ? m.x : m.y, ann = r ? m.y : m.x;
    if (lin < 1 || lin > (r ? c.nx : c.ny) - 1 || ann < 0 || ann >= (r ? c.ny : c.nx)) { hvorfor = 'Innervegger står mellom to ruter inne i rommet, ikke langs ytterveggen.'; return false; }
    if (c.ting.some((o, i) => i !== utenom && kat[o.k].kant && kantNok(o.x, o.y, o.rot) === kantNok(m.x, m.y, m.rot))) { hvorfor = 'Det står allerede en vegg der.'; return false; }
    const a = r ? [m.x - 1, m.y] : [m.x, m.y - 1], o = c.ting.find((o, i) => i !== utenom && !kat[o.k].kant && !kat[o.k].flat && [a, [m.x, m.y]].every(([x, y]) => fot(o).some(([p, q]) => p === x && q === y)));
    if (o) { hvorfor = `${kat[o.k].navn} står over kanten der veggen skal stå.`; return false; }
    return true; }
  if (k.flis) return !c.ting.some((o, i) => i !== utenom && kat[o.k].flis && o.x === m.x && o.y === m.y);
  const vannR = (x, y) => c.ting.some((o, i) => i !== utenom && (kat[o.k].vann || (k.liten && kat[o.k].vflate != null)) && fot(o).some(([a, b]) => a === x && b === y));
  if (k.kunvann && !f.every(([x, y]) => vannR(x, y))) { hvorfor = `${k.navn} må ligge i vann${k.liten ? ': i basseng, boblebad, badekar eller koidam' : '. Sett ut et basseng først, og legg den oppi'}.`; return false; }
  if (k.vedvann && !vannR(m.x + UT[m.rot || 0][0], m.y + UT[m.rot || 0][1])) { hvorfor = `${k.navn} må stå inntil et basseng og peke ut over vannet.`; return false; }
  if ((k.vann || k.vflate != null) && utenom >= 0) { const gml = c.ting[utenom]; if (c.ting.some((o) => (kat[o.k].kunvann || kat[o.k].vedvann) && !passerUten(o, c, gml, m))) { hvorfor = 'Ta opp det som flyter i vannet eller står ved bassenget før du flytter det.'; return false; } }
  if (k.flat && !k.vann) return true;
  if (f.some(([x, y]) => x === c.dor && y === 0)) return false;
  const over = c.vegger.find((w) => underVegg(c, m, w)); if (over) { hvorfor = `${k.navn} er for høy til å stå under ${veggNavn(over).toLowerCase()}.`; return false; }
  if (vsp(c).some(([x, y]) => f.some(([a, b]) => a === x && b === y))) return false;
  for (const [i, o] of c.ting.entries()) {
    if (i === utenom) continue; const ko = kat[o.k];
    if (ko.kant) { const r = o.rot & 1, a = r ? [o.x - 1, o.y] : [o.x, o.y - 1]; if ([a, [o.x, o.y]].every(([x, y]) => f.some(([p, q]) => p === x && q === y))) { hvorfor = `${k.navn} får ikke plass over veggen.`; return false; } continue; }
    if (ko.flat && !ko.vann) continue;
    if (!fot(o).some(([x, y]) => f.some(([a, b]) => a === x && b === y))) continue;
    if (k.liten && ko.vflate != null) continue;
    if (k.vann && ko.vann) return false;
    if (k.vann) { if (!ko.flyt) return false; } else if (ko.vann) { if (!k.flyt) return false; } else return false;
  }
  return true;
}
function beregn() {
  const c = ROM[naa]; sperret = new Set(); vannet = new Set(); seter = []; kiosker = []; flisPaa = {}; yogaP = new Set();
  for (const m of c.ting) {
    const k = kat[m.k];
    if (k.vann) fot(m).forEach(([x, y]) => vannet.add(nk(x, y)));
    if (k.tele) kiosker.push(m);
    if (k.yoga) fot(m).forEach(([x, y]) => yogaP.add(nk(x, y)));
    if (k.flis) flisPaa[nk(m.x, m.y)] = m.k;
    if (!k.flat && !k.gaa && !k.kant) fot(m).forEach(([x, y]) => sperret.add(nk(x, y)));
  }
  vsp(c).forEach(([x, y]) => sperret.add(nk(x, y)));
  const sig0 = [...KANT].sort().join(); soneBeregn(c); if (valgtSone && (valgtSone[0] >= c.nx || valgtSone[1] >= c.ny)) valgtSone = null;
  if ([...KANT].sort().join() !== sig0 && document.getElementById('statisk').innerHTML) nyStatisk();
  for (const m of c.ting) {
    const k = kat[m.k]; if (!k.sete) continue;
    for (const [su, sv, du = 0, dv = .17, vend] of k.sete) {
      const R = m.rot || 0, sw = R % 2, bk = R > 1, sg = bk ? -1 : 1, su2 = bk ? k.w - 1 - su : su, sv2 = bk ? k.d - 1 - sv : sv, du2 = bk ? -du : du, tx = m.x + (sw ? sv2 : su2), ty = m.y + (sw ? su2 : sv2);
      const foran = sw ? [tx + sg, ty] : [tx, ty + sg], alle = [foran, [tx + 1, ty], [tx, ty + 1], [tx - 1, ty], [tx, ty - 1]];
      /* vend: hvilken vei den som sitter ser, i møbelets egne retninger ([0, -1] = innover, mot tangentene) */
      const ret = vend ? ((a, b) => a > 0 ? 0 : a < 0 ? 2 : b > 0 ? 1 : 3)(...[vend, [vend[1], vend[0]], [-vend[0], -vend[1]], [-vend[1], -vend[0]]][R]) : [1, 0, 3, 2][R];
      seter.push({ m, rute: [tx, ty], fx: k.fri ? tx + .1 : sw ? tx + dv * sg : tx + du2, fy: k.fri ? ty + .1 : sw ? ty + du2 : ty + dv * sg, retning: ret, bak: bk && !k.fri, adk: k.fri ? alle : [foran], loft: k.loft == null ? 3 : k.loft, fri: k.fri });
      const sx = seter[seter.length - 1], rundt = () => fot(m).flatMap(([x, y]) => [[x, y + 1], [x + 1, y], [x - 1, y], [x, y - 1]]);
      if (k.bad) Object.assign(sx, { bad: k.bad, fri: 1, bak: false, fx: tx, fy: ty, adk: rundt(), retning: sw ? 0 : 1 });
      if (k.ligg) { const [fu, fv, ak] = k.ligg[k.sete.findIndex((q) => q[0] === su && q[1] === sv)]; let X = bk ? k.w - fu : fu, Y = bk ? k.d - fv : fv, dx = ak === 'u' ? -sg : 0, dy = ak === 'u' ? 0 : -sg; if (sw) { [X, Y] = [Y, X]; [dx, dy] = [dy, dx]; }
        const v = Math.atan2((dx - dy) * 32, -(dx + dy) * 16) * 180 / Math.PI; Object.assign(sx, { ligg: v, bak: false, fri: 0, fx: m.x + X - .5, fy: m.y + Y - .5, midt: [m.x + X + dx * .45, m.y + Y + dy * .45], adk: rundt(), retning: v > 0 ? 1 : 0 }); if (k.dyne) { const ix = k.sete.findIndex((q) => q[0] === su && q[1] === sv); sx.dyne = (L) => k.dyne(L, ix); } }
    }
  }
  if (innred && FEST) { for (const f of folk) if (!f.meg && (f.sete || f.vilSete || f.sti.length || f.bruker || sperret.has(nk(...rute(f))))) {
    Object.assign(f, { sete: null, ov: null, tp: null, stup: null, vilStup: null, vilBruk: null, bruker: null, liggV: null, badS: false, rotv: 0, sti: [], vilSete: null, q: 0, hz: 0, sk: 1 }); const [x, y] = ledigNaer(...rute(f)); f.x = x; f.y = y; }
    FEST.pos = {}; }
}
const veggAv = (w) => w.t === 'hylle' ? 'x' : w.v === 'x' ? 'x' : 'y';
/* Målt fra tegningene (scripts/etasje/maal-hoyder.mjs): hvor høyt hvert møbel rekker der det står inntil veggen,
   og hvor høyt hver veggting henger [fra, til]. Rommet er 118 høyt. Nye ting uten mål regnes som høye. */
const HOY = {sofa:36,stol:36,bord:23,olbong:23,plante:39,hoyttaler:49,lampe:84,sekk:13,kjoleskap:66,peis:81,tommer:32,ved:28,kubbe:3,bjorn:56,trone:59,champ:38,safe:42,gullbar:13,chester:36,skinnstol:36,eikebord:20,globus:54,bokhylle:72,gulvur:78,sjakk:20,solseng:27,parasoll:73,palme:77,flamingo:24,tiki:31,badeball:6,arkade:60,dj:30,pokalskap:57,kiste:39,kassa:47,gris:23,tau:17,drage:81,lykt:43,bonsai:53,tebord:3,pute:0,koi:20,katt:32,kiosk:72,jukeboks:49,pokal:58,koye:27,fakkel:63,hekk:21,gjerde:26,shoji:51,tv:47,lava:38,plate:50,krakk:17,bar:37,biljard:22,popcorn:50,slot:51,kule:54,neon:42,gullsofa:36,svane:30,krone:43,gullkiosk:72,bregne:10,banan:62,papegoye:58,soyle:35,seng:35,gaming:40,gamestol:49,kjokken:32,akvarium:46,hems:60,ski:61,flygel:47,rustning:58,grill:36,boblebad:18,fotball:24,mikrofon:54,ballong:71,sakura:60,gong:51,totem:60,gulltoalett:35,kontorstol:39,gyngestol:40,benk:31,kinostol:37,eggstol:90,sjeselong:30,spisebord:20,skrivepult:30,glassbord:13,pokerbord:20,nattbord:19,enkeltseng:29,himmelseng:79,futon:4,kommode:47,klesskap:67,vinreol:59,kandelaber:72,papirlykt:47,balpanne:36,kaktus:44,monstera:69,bambus:71,juletre:62,bordtennis:19,trommer:38,gitar:62,karaoke:66,flipper:52,kaffe:42,olkran:41,pizzaovn:52,brus:59,isdisk:60,stupebrett:26,fontene:29,telt:27,badekar:21,toalett:30,vask:62,badeand:5,gullfisk:30,byste:67,snomann:51,kjegle:18,robot:44,gullskal:73,gstatue:81,gullbong:20,gullflaske:73,vinnerpokal:40};
const VZ = {blader:[19,104],liane:[37,112],foss:[-7,105],elg:[49,103],maleri:[52,90],klokke:[61,83],dart:[57,83],sverdfisk:[61,82],gullplate:[50,82],drageh:[48,72],hylle:[57,69],bokv:[55,73],basket:[56,89],gjokur:[40,89],fakkelv:[50,75],speil:[47,91],neonv:[63,80],lyslenke:[85,98],plakatv:[49,90],gitarv:[32,105],tvvegg:[55,84],hengeplante:[36,86],gneon:[53,82],gplakett:[42,98]};
const veggZ = (w) => w.t === 'v' ? VZ[w.k] || [30, 100] : { vindu: [44, 100], tv: [40, 92], plakat: [46, 98], hylle: [58, 80] }[w.t] || [0, 0];
const veggUt = (w) => w.t === 'v' ? vkat[w.k].ut || 0 : w.t === 'hylle' ? .3 : 0;
const veggNavn = (w) => w.t === 'v' ? vkat[w.k].navn : VNAVN[w.t] || 'Lysene';
/* Løse ting som henger over andre: lianer og lyslenker kan gå over det meste, blader kan henge over møbler */
const LOS = { liane: 2, lyslenke: 2, blader: 1 };
/* Henger veggtingen w oppå en annen veggting? Ulike høyder går fint, og i hjørnet møtes ting som stikker ut. */
function veggKrasj(c, w, utenom) {
  const [z0, z1] = veggZ(w), inn = (p, q) => veggUt(p) > 0 && q.a < veggUt(p) && p.a < Math.max(veggUt(q), .01);
  for (const [i, o] of c.vegger.entries()) {
    if (i === utenom || o.a == null || LOS[w.k] === 2 || LOS[o.k] === 2) continue;
    const [q0, q1] = veggZ(o); if (q0 >= z1 - 4 || z0 >= q1 - 4) continue;
    if (veggAv(o) === veggAv(w) ? o.a < w.b - .05 && w.a < o.b - .05 : inn(w, o) || inn(o, w)) return `Det henger allerede noe der: ${veggNavn(o).toLowerCase()}.`;
  }
  return '';
}
const veggMobel = (c, w) => { const m = c.ting.find((o) => underVegg(c, o, w)); return m ? `${veggNavn(w)} ville hengt inn i ${kat[m.k].navn.toLowerCase()}.` : ''; };
/* Rekker møbelet m opp i noe som stikker ut fra veggen over det? */
function underVegg(c, m, w) {
  const ut = veggUt(w); if (!ut || LOS[w.k] || kat[m.k].flat) return false;
  const y = veggAv(w) === 'y', topp = (HOY[m.k] ?? 90) + hoydeAv(m.x, m.y);
  return topp > veggZ(w)[0] + 3 && fot(m).some(([x, yy]) => (y ? yy : x) < ut && (y ? x : yy) + 1 > w.a + .05 && (y ? x : yy) < w.b - .05);
}
/* Fugene er lysere enn flisene, men mørkere når flisene allerede er nesten hvite */
const fuge = (hex, k) => { const n = parseInt(hex.slice(1), 16); return ((n >> 16) + ((n >> 8) & 255) + (n & 255)) / 3 > 200 ? mork(hex, .84) : mork(hex, k); };
/* Rom i leiligheten (eier, 16. des 2026): innervegger (kat.kant) deler gulvet i rom. Hvert rom kan få egen vegg og eget
   gulv: et merke i c.soner ({ x, y, vegg?, veggM?, gulvF?, gulvM? }) inni rommet gjelder hele rommet, det siste vinner.
   Det merket ikke sier, og rom uten merke, følger valgene for hele leiligheten. Med bare ett rom gjelder ingen merker. */
let SONE = {}, SONEANT = 1, KANT = new Set(), KANTSPERR = new Set(), valgtSone = null;
const kantNok = (x, y, rot) => ((rot & 1) ? 'y:' : 'x:') + x + ',' + y;
const kantMellom = (x, y, dx, dy) => dx === 1 ? kantNok(x + 1, y, 1) : dx === -1 ? kantNok(x, y, 1) : dy === 1 ? kantNok(x, y + 1, 0) : kantNok(x, y, 0);
const grunnStil = (c) => ({ vegg: c.vegg, veggM: c.veggM, gulvM: c.gulvM, g0: c.gulvF || c.gulv[0], g1: c.gulvF ? mork(c.gulvF, .93) : c.gulv[1] });
function soneStil(c, x, y) {
  const s = grunnStil(c), r = SONE[nk(x, y)]; if (SONEANT < 2 || r == null) return s;
  let o = null; for (const z of c.soner || []) if (SONE[nk(z.x, z.y)] === r) o = z;
  if (o) { if (o.vegg) s.vegg = o.vegg; if (o.veggM) s.veggM = o.veggM; if (o.gulvM) s.gulvM = o.gulvM; if (o.gulvF) { s.g0 = o.gulvF; s.g1 = mork(o.gulvF, .93); } }
  return s;
}
const soneNok = (s) => [s.vegg, s.veggM, s.g0, s.g1, s.gulvM].join('|');
/* Rutene i hvert rom, funnet ved å fylle utover fra hver rute uten å krysse en innervegg */
function soneBeregn(c) {
  KANT = new Set(); KANTSPERR = new Set(); SONE = {}; SONEANT = 0;
  for (const m of c.ting) if (kat[m.k] && kat[m.k].kant) { const n = kantNok(m.x, m.y, m.rot); KANT.add(n); if (!kat[m.k].apen) KANTSPERR.add(n); }
  for (let x = 0; x < c.nx; x++) for (let y = 0; y < c.ny; y++) { if (SONE[nk(x, y)] != null) continue;
    const r = SONEANT++, ko = [[x, y]]; SONE[nk(x, y)] = r;
    while (ko.length) { const [a, b] = ko.pop(); for (const [dx, dy] of UT) { const q = [a + dx, b + dy]; if (q[0] < 0 || q[1] < 0 || q[0] >= c.nx || q[1] >= c.ny || SONE[nk(...q)] != null || KANT.has(kantMellom(a, b, dx, dy))) continue; SONE[nk(...q)] = r; ko.push(q); } } }
  if (c.soner) c.soner = c.soner.filter((z) => z.x < c.nx && z.y < c.ny).slice(-64);
}
/* Endre vegg eller gulv: i rommet du har trykket på, eller i hele leiligheten */
function settStil(k, x) {
  const c = ROM[naa];
  if (!valgtSone || !['vegg', 'veggM', 'gulvF', 'gulvM'].includes(k)) { c[k] = x; return; }
  const r = SONE[nk(...valgtSone)], gml = (c.soner || []).filter((z) => SONE[nk(z.x, z.y)] === r).pop();
  c.soner = (c.soner || []).filter((z) => SONE[nk(z.x, z.y)] !== r); c.soner.push({ ...(gml || {}), x: valgtSone[0], y: valgtSone[1], [k]: x });
}
function velgSone(til) {
  if (SONEANT < 2) { valgtSone = null; return status('Sett opp innervegger først. Da kan hvert rom få sin egen vegg og sitt eget gulv.'); }
  valgtSone = til; const r = SONE[nk(...til)], n = Object.values(SONE).filter((q) => q === r).length;
  visButikk(); nyStatisk(); status(`Du endrer rommet du trykket på (${n} ruter). Velg vegg og gulv under, eller trykk «Hele leiligheten».`);
}
/* Mønsteret på begge veggene, tegnet i veggens eget plan. Strekene samles i få path-er så rommet er raskt å tegne. */
function veggMonster(c, m, inni) {
  let ut = '';
  for (const [n, pt, sk] of [[c.ny, (u, z) => P(0, u, z), .93], [c.nx, (u, z) => P(u, 0, z), 1]]) {
    if (!n) continue;
    const f = mork(c.vegg, sk), L = (u1, z1, u2, z2) => `M${pk([pt(u1, z1)])}L${pk([pt(u2, z2)])}`, fl = (u1, u2, z1, z2, farge) => polyg([pt(u1, z2), pt(u2, z2), pt(u2, z1), pt(u1, z1)], farge, 0);
    let d = '', d2 = '', fyll = '';
    if (m === 'mur' || m === 'flis') { const h = m === 'mur' ? 10 : 6.5, l = m === 'mur' ? .5 : .3;
      for (let z = 7, r = 0; z < H - .1; z += h, r++) { const z2 = Math.min(H, z + h); if (z2 < H) d += L(0, z2, n, z2);
        for (let u = (r % 2) * l / 2; u < n; u += l) { if (u > 0) d += L(u, z, u, z2); if (m === 'mur' && (r * 7 + Math.round(u / l) * 3) % 5 === 0) fyll += fl(u, Math.min(n, u + l), z, z2, mork(f, .9)); } }
      ut += fyll + `<path d="${d}" fill="none" stroke="${fuge(f, m === 'mur' ? 1.25 : 1.32)}" stroke-width="${m === 'mur' ? 1.8 : 1.3}"/>`; }
    if (m === 'tommer') { for (let z = 7; z < H - 2; z += 12) { fyll += fl(0, n, z, z + 3.5, mork(f, .86)); d += L(0, z, n, z); if (z + 8.5 < H - 1) d2 += L(0, z + 8.5, n, z + 8.5); }
      ut += fyll + `<path d="${d}" fill="none" stroke="${mork(f, .6)}" stroke-width="1.8"/><path d="${d2}" fill="none" stroke="${mork(f, 1.15)}" stroke-width="2.6" stroke-linecap="round"/>`; }
    if (m === 'tapet') { for (let z = 20, r = 0; z < H - 6; z += 15, r++) for (let u = .25 + (r % 2) * .25; u < n - .05; u += .5) { const [a, b] = pt(u, z); d += `M${a.toFixed(1)} ${(b - 4.5).toFixed(1)}l3 4.5-3 4.5-3-4.5z`; }
      ut += `<path d="${d}" fill="${mork(f, .87)}"/>`; }
    if (m === 'stripe') for (let i = 0; i < n; i++) ut += fl(i + .25, Math.min(n, i + .75), 1, H - 1, mork(f, .88));
    if (m === 'panel') { ut += polyg([pt(0, 44), pt(n, 44), pt(n, 0), pt(0, 0)], mork(f, .78), 1.6); for (let u = .5; u < n; u += .5) d += L(u, 7, u, 43); ut += `<path d="${d}" fill="none" stroke="${B}" stroke-width="1" opacity=".22"/>` + polyg([pt(0, 48), pt(n, 48), pt(n, 43), pt(0, 43)], mork(f, .92), 1.4); }
    if (!inni) ut += polyg([pt(0, H), pt(n, H), pt(n, 0), pt(0, 0)], 'none', 2.4);   /* kantene ligger over mønsteret */
  }
  return ut;
}
/* Mønsteret på gulvet, oppå rutene. g1 er den andre gulvfargen. */
function gulvMonster(c, g0, g1) {
  const m = c.gulvM, L = (x1, y1, x2, y2) => `M${pk([P(x1, y1)])}L${pk([P(x2, y2)])}`, fl = (x1, y1, x2, y2) => polyg([P(x1, y1), P(x2, y1), P(x2, y2), P(x1, y2)], g1, 0);
  let d = '', d2 = '', fyll = '';
  if (m === 'planke') { for (let i = 0; i < c.nx * 4; i++) { const x = i / 4; if (i) d += L(x, 0, x, c.ny); if (i % 3 === 1) fyll += fl(x, 0, x + .25, c.ny); for (let y = (i * .37) % 1 + .15; y < c.ny - .1; y += 1.3) d2 += L(x, y, x + .25, y); }
    return fyll + `<path d="${d}" fill="none" stroke="${mork(g0, .62)}" stroke-width="1.1"/><path d="${d2}" fill="none" stroke="${mork(g0, .62)}" stroke-width="1"/>`; }
  if (m === 'parkett') { for (let qi = 0; qi < c.nx * 2; qi++) for (let qj = 0; qj < c.ny * 2; qj++) { const x = qi / 2, y = qj / 2, p = (qi + qj) % 2; if (p) fyll += fl(x, y, x + .5, y + .5);
      for (const t of [1 / 6, 1 / 3]) d += p ? L(x, y + t, x + .5, y + t) : L(x + t, y, x + t, y + .5); }
    for (let i = 1; i < c.nx * 2; i++) d2 += L(i / 2, 0, i / 2, c.ny); for (let j = 1; j < c.ny * 2; j++) d2 += L(0, j / 2, c.nx, j / 2);
    return fyll + `<path d="${d}" fill="none" stroke="${mork(g0, .7)}" stroke-width=".8"/><path d="${d2}" fill="none" stroke="${mork(g0, .6)}" stroke-width="1.2"/>`; }
  if (m === 'flis') { for (let i = 1; i < c.nx * 3; i++) d += L(i / 3, 0, i / 3, c.ny); for (let j = 1; j < c.ny * 3; j++) d += L(0, j / 3, c.nx, j / 3);
    return `<path d="${d}" fill="none" stroke="${fuge(g0, 1.2)}" stroke-width="1.6"/><path d="${d}" fill="none" stroke="${mork(g0, .8)}" stroke-width=".5" transform="translate(0 1)"/>`; }
  if (m === 'heller') { for (let j = 0; j < c.ny * 2; j++) { const y = j / 2; if (j) d += L(0, y, c.nx, y); for (let x = (j % 2) * .5; x < c.nx; x += 1) { if (x > 0) d += L(x, y, x, y + .5); if ((j * 5 + Math.round(x * 2) * 3) % 7 < 2) fyll += fl(x, y, Math.min(c.nx, x + 1), y + .5); } }
    return fyll + `<path d="${d}" fill="none" stroke="${mork(g0, .66)}" stroke-width="1.8"/>`; }
  return '';
}
function vegger(c) {
  const vY = (x1, x2, z1, z2) => [P(x1, 0, z2), P(x2, 0, z2), P(x2, 0, z1), P(x1, 0, z1)], vX = (y1, y2, z1, z2) => [P(0, y1, z2), P(0, y2, z2), P(0, y2, z1), P(0, y1, z1)];
  let v = '';
  /* Hvert rom maler sin del av ytterveggene (en bit per rad med samme stil) */
  for (const [len, y] of [[c.ny, false], [c.nx, true]]) for (let a = 0; a < len;) {
    const s = y ? soneStil(c, a, 0) : soneStil(c, 0, a); let b = a + 1;
    while (b < len && soneNok(y ? soneStil(c, b, 0) : soneStil(c, 0, b)) === soneNok(s)) b++;
    const o = y ? P(a, 0) : P(0, a), o0 = P(0, 0);
    v += `<g transform="translate(${(o[0] - o0[0]).toFixed(1)} ${(o[1] - o0[1]).toFixed(1)})">` + polyg(y ? vY(0, b - a, 0, H) : vX(0, b - a, 0, H), y ? s.vegg : mork(s.vegg, .93), 2.4)
      + (s.veggM && s.veggM !== 'ens' ? veggMonster(y ? { nx: b - a, ny: 0, vegg: s.vegg } : { nx: 0, ny: b - a, vegg: s.vegg }, s.veggM) : '') + '</g>';
    a = b;
  }
  v += polyg(vX(0, c.ny, 0, 7), HVIT, 1.6) + polyg(vY(0, c.nx, 0, 7), HVIT, 1.6);
  c.vegger.forEach((w, vi) => {
    if (w.t === 'v' && !vkat[w.k].ut) v += w.prove ? `<g opacity=".6">${(w.av ? slukk(vkat[w.k].tegn(vlok(P, w)), w.k) : vkat[w.k].tegn(vlok(P, w)))}</g>` : (w.av ? slukk(vkat[w.k].tegn(vlok(P, w)), w.k) : vkat[w.k].tegn(vlok(P, w)));
    const q = w.v === 'x' ? vX : vY, mid = (z) => (w.v === 'x' ? P(0, (w.a + w.b) / 2, z) : P((w.a + w.b) / 2, 0, z));
    if (w.t === 'vindu') { const [a, b] = mid(74); v += polyg(q(w.a, w.b, 44, 100), HVIT) + polyg(q(w.a + .12, w.b - .12, 49, 95), '#27335C', 1.6) + `<circle cx="${a + 8}" cy="${b - 8}" r="6" fill="${F.gul}"/><circle cx="${a - 12}" cy="${b + 6}" r="1.3" fill="#fff"/><path d="M${mid(49).join(' ')}L${mid(95).join(' ')}" ${st(1.6)}/>`; }
    if (w.t === 'tv') v += polyg(q(w.a, w.b, 40, 92), F.sort) + polyg(q(w.a + .12, w.b - .12, 45, 87), F.rust, 1.4) + polyg(q(w.a + .55, w.b - .55, 54, 78), F.gul, 1.4);
    if (w.t === 'plakat') { const [a, b] = mid(72); v += polyg(q(w.a, w.b, 46, 98), w.f) + `<circle cx="${a}" cy="${b}" r="9" fill="${HVIT}" ${st(1.6)}/><path d="M${a - 4} ${b - 1}q4 5 8 0" fill="none" ${st(1.5)}/>`; }
    if (w.t === 'hylle') { v += boksP(P, 0, w.a, 60, .3, w.b - w.a, 4, F.brun); for (let i = 0; i < w.n; i++) { const [a, b] = P(.16, w.a + .3 + i * ((w.b - w.a - .6) / Math.max(1, w.n - 1)), 64); v += `<g transform="translate(${a} ${b})"><path d="M-5 -15h10v4q0 6-5 6t-5-6z" fill="${F.gul}" ${st(1.6)}/><rect x="-3.5" y="-5" width="7" height="5" fill="${F.gul}" ${st(1.6)}/></g>`; } }
    if (w.t === 'lys') for (let i = 0; i <= 14; i++) { const t = i / 14, [a, b] = P(t * c.nx, 0, H - 10 - Math.sin(((t * 3.5) % 1) * Math.PI) * 9); v += `<circle cx="${a}" cy="${b}" r="3.2" fill="${[F.gul, F.rust, F.mint, F.rosa, F.bla][i % 5]}" ${st(1.2)}/>`; }
    if (innred && vi === valgtVegg && w.a != null) v += polyg(vlok(P, { v: veggAv(w), a: w.a, b: w.b }).q(0, w.b - w.a, 9, H - 4), F.mint, 2, 'fill-opacity=".3" stroke-dasharray="6 4"');
    if (w.t === 'stjerner') for (let i = 0; i < 26; i++) { const t = (i * 0.6180339) % 1, z = 28 + ((i * 37) % 80), [a, b] = i % 2 ? P(t * c.nx, 0, z) : P(0, t * c.ny, z); v += `<circle cx="${a}" cy="${b}" r="${i % 5 ? 1.2 : 2}" fill="#fff" opacity=".85"/>`; }
  });
  const d = c.dor, [sa, sb] = P(d + .5, 0, 102);
  v += `<g data-dor="1">` + polyg(vY(d + .06, d + .94, 0, 90), HVIT) + polyg(vY(d + .15, d + .85, 0, 83), '#B06A3A', 1.8) + polyg(vY(d + .24, d + .76, 44, 75), '#C98B52', 1.4) + `<circle cx="${P(d + .74, 0, 38)[0]}" cy="${P(d + .74, 0, 38)[1]}" r="2.6" fill="${F.gul}" ${st(1.4)}/>` + polyg(vY(d - .28, d + 1.28, 93, 107), F.gul, 1.6) + `<text transform="matrix(1 .5 0 1 ${sa} ${sb})" text-anchor="middle" y="5.5" font-size="9" font-weight="900" fill="${B}">BESØK</text></g>`;
  return v;
}
function gulv(c) {
  let g = '', alleRute = true; const grupper = new Map();
  for (let x = 0; x < c.nx; x++) for (let y = 0; y < c.ny; y++) { const st = soneStil(c, x, y), n = soneNok(st); if (!grupper.has(n)) grupper.set(n, { s: st, ruter: [] }); grupper.get(n).ruter.push([x, y]); }
  let gi = 0;
  for (const { s, ruter } of grupper.values()) {
    const rute = !s.gulvM || s.gulvM === 'rute', grid = innred ? .45 : rute || s.gulvM === 'ens' ? .1 : 0, poly = (x, y) => pk([P(x, y), P(x + 1, y), P(x + 1, y + 1), P(x, y + 1)]);
    if (!rute && s.gulvM !== 'ens') alleRute = false;
    for (const [x, y] of ruter) g += `<polygon points="${poly(x, y)}" fill="${rute && (x + y) % 2 ? s.g1 : s.g0}" stroke="${B}" stroke-opacity="${grid}" ${innred ? 'stroke-dasharray="3 3"' : ''}/>`;
    const mo = gulvMonster({ nx: c.nx, ny: c.ny, gulvM: s.gulvM }, s.g0, s.g1);
    if (mo) g += grupper.size > 1 ? `<clipPath id="gk${gi}">${ruter.map(([x, y]) => `<polygon points="${poly(x, y)}"/>`).join('')}</clipPath><g clip-path="url(#gk${gi++})">${mo}</g>` : mo;
  }
  /* Rutenettet i innredning ligger over mønsteret */
  if (innred && !alleRute) { let d = ''; for (let i = 1; i < c.nx; i++) d += `M${pk([P(i, 0)])}L${pk([P(i, c.ny)])}`; for (let j = 1; j < c.ny; j++) d += `M${pk([P(0, j)])}L${pk([P(c.nx, j)])}`; g += `<path d="${d}" fill="none" stroke="${B}" stroke-opacity=".45" stroke-dasharray="3 3"/>`; }
  /* Rommet du endrer under «Rommet» lyser opp */
  if (innred && valgtSone && SONEANT > 1) { const r = SONE[nk(...valgtSone)]; for (const [k, q] of Object.entries(SONE)) if (q === r) { const [x, y] = k.split(',').map(Number); g += polyg([P(x, y), P(x + 1, y), P(x + 1, y + 1), P(x, y + 1)], F.mint, 0, 'fill-opacity=".28"'); } }
  const g1 = grunnStil(c).g1;
  g += polyg([P(0, c.ny), P(c.nx, c.ny), P(c.nx, c.ny, -10), P(0, c.ny, -10)], mork(g1, .88)) + polyg([P(c.nx, 0), P(c.nx, c.ny), P(c.nx, c.ny, -10), P(c.nx, 0, -10)], mork(g1, .74)) + polyg([P(0, 0), P(c.nx, 0), P(c.nx, c.ny), P(0, c.ny)], 'none', 2.4);
  return g + polyg([P(c.dor + .15, .12), P(c.dor + .85, .12), P(c.dor + .85, .62), P(c.dor + .15, .62)], F.rust, 1.6);
}
function nyStatisk() { const c = ROM[naa]; document.getElementById('statisk').innerHTML = vegger(c) + gulv(c); }
function ledigNaer(x, y) { const c = ROM[naa]; let best = null, bd = 1e9; for (let i = 0; i < c.nx; i++) for (let j = 0; j < c.ny; j++) if (!sperret.has(nk(i, j))) { const d = Math.abs(i - x) + Math.abs(j - y); if (d < bd) { bd = d; best = [i, j]; } } return best || [0, 0]; }
function byggRom(id, fraDor) {
  naa = id; const c = ROM[id];
  maal();
  document.getElementById('tittel').textContent = `${c.navn} · ${c.etg}. etasje${id === VERT ? ' · verten' : ''}`;
  svg.innerHTML = `<g id="statisk"></g><g id="flatt"></g><g id="merke"></g><g id="ting"></g>`;
  beregn(); nyStatisk();
  folk = c.gjester.map((g, i) => { const [x, y] = ledigNaer(2 + i * 2, 2 + (i * 3) % 4); return { id: g, x, y, retning: i % 2, fase: 0, sti: [], vent: 1 + Math.random() * 4 }; });
  const [mx, my] = fraDor ? [c.dor, 0] : ledigNaer(3, c.ny - 1);
  meg = { id: 'emil', x: mx, y: my, retning: fraDor ? 1 : 0, fase: 0, sti: fraDor && !sperret.has(nk(c.dor, 1)) ? [[c.dor, 1]] : [], meg: true, vent: 1 };
  folk.push(meg); visLik(); dyrene = []; if (PROF.dyr) dyrene.push(nyttDyr(PROF.dyr, meg, ...ledigNaer(mx, my))); if (c.dyr) dyrene.push(nyttDyr(c.dyr, null, ...ledigNaer(1, c.ny - 2))); mot = null; vilDor = false; valgtTing = -1; valgtVegg = -1; visValgt();
}
function sti(fra, til, unngaa) {
  const c = ROM[naa], fri = (x, y) => x >= 0 && y >= 0 && x < c.nx && y < c.ny && !sperret.has(nk(x, y)) && !(unngaa && unngaa.has(nk(x, y)));
  if (!fri(til[0], til[1])) return null;
  const forr = new Map([[nk(...fra), null]]), ko = [fra];
  while (ko.length) {
    const [x, y] = ko.shift();
    if (x === til[0] && y === til[1]) { const ut = []; let p = [x, y]; while (p && !(p[0] === fra[0] && p[1] === fra[1])) { ut.unshift(p); p = forr.get(nk(...p)); } return ut; }
    for (const [dx, dy] of [[1, 0], [0, 1], [-1, 0], [0, -1]]) { const q = [x + dx, y + dy]; if (fri(...q) && !forr.has(nk(...q)) && !KANTSPERR.has(kantMellom(x, y, dx, dy))) { forr.set(nk(...q), [x, y]); ko.push(q); } }
  }
  return null;
}
const rute = (f) => [Math.round(f.x), Math.round(f.y)];
function settDeg(f) { const s = f.vilSete; f.vilSete = null; if (!s || (s.opptatt && s.opptatt !== f)) return; s.opptatt = f; f.fra = rute(f); f.sete = s; f.retning = s.retning; f.fase = 0; f.liggV = s.ligg == null ? null : s.ligg; f.badS = s.bad || false; f.ov = { ned: true, fra: [f.x, f.y], til: [s.fx, s.fy], t: 0, loft: s.loft }; if (f.meg && kat[s.m.k].bruk) spillTekst(kat[s.m.k]); }
function gaaTil(f, til, sete, tele) {
  if (f.tp) return false;
  const fra = f.sete ? f.fra : f.ov ? f.ov.til : f.sti.length ? f.sti[0] : rute(f), s = sti(fra, til);
  if (!s) return false;
  if (f.sete) { f.ov = { ned: false, fra: [f.x, f.y], til: fra, t: 0, loft: f.hz || 0, q0: f.q || 0, s0: f.sete }; f.sete.opptatt = null; f.sete = null; }
  f.sti = f.ov ? s : f.sti.length ? [f.sti[0], ...s] : s; f.vilSete = sete || null; f.vilTele = tele || null; f.vilStup = null; f.vilBruk = null; f.bruker = null; return true;
}
const foranKiosk = (m) => { const [dx, dy] = [[0, 1], [1, 0], [0, -1], [-1, 0]][m.rot || 0]; return [m.x + dx, m.y + dy]; };
function teleStart(f, m) { const andre = kiosker.filter((k) => k !== m); if (!andre.length) return; const til = andre[Math.floor(Math.random() * andre.length)]; f.tp = { t: 0, inn: m, til, fra: [f.x, f.y] }; m.lys = til.lys = tid + 1.5; f.retning = ([1, 0, 3, 2][m.rot || 0] + 2) % 4; }
const gaaTilSete = (f, s) => !(s.opptatt && s.opptatt !== f) && s.adk.some((a) => gaaTil(f, a, s));
function rusle(f) {
  const c = ROM[naa], ledige = seter.filter((s) => !s.opptatt);
  if (kiosker.length > 1 && Math.random() < .12) { const m = kiosker[Math.floor(Math.random() * kiosker.length)]; if (gaaTil(f, foranKiosk(m), null, m)) return; }
  const brukbare = c.ting.filter((m) => kat[m.k].bruk && !kat[m.k].sete); if (brukbare.length && Math.random() < .22 && gaaTilBruk(f, brukbare[Math.floor(Math.random() * brukbare.length)])) return;
  const brett = c.ting.filter((m) => kat[m.k].stup); if (brett.length && Math.random() < .14 && gaaTilStup(f, brett[Math.floor(Math.random() * brett.length)])) return;
  if (ledige.length && Math.random() < .35) { if (gaaTilSete(f, ledige[Math.floor(Math.random() * ledige.length)])) f.vent = 6 + Math.random() * 8; }
  else gaaTil(f, [Math.floor(Math.random() * c.nx), Math.floor(Math.random() * c.ny)]);
}
function flytt(f, dt) {
  /* Badekar og boblebad: figuren synker ned allerede under hoppet inn, og fort, så den ikke står oppå vannet */
  const iVann = (vannet.has(nk(...rute(f))) && !f.sete) || !!(f.sete && f.sete.bad), kar = !!(f.sete && f.sete.bad);
  if (f.stup) { stupSteg(f, dt); return; } f.dyp = (f.dyp || 0) + ((iVann ? 1 : 0) - (f.dyp || 0)) * Math.min(1, dt * (kar ? 30 : 9));
  f.gh = (f.gh || 0) + (hoydeAv(...rute(f)) - (f.gh || 0)) * Math.min(1, dt * 12);
  if (f.tp) {
    const o = f.tp; o.t += dt / 1.3;
    if (o.t < .3) { const e = o.t / .3; f.x = o.fra[0] + (o.inn.x - o.fra[0]) * e * .7; f.y = o.fra[1] + (o.inn.y - o.fra[1]) * e * .7; f.sk = 1 - e; }
    else if (o.t < .7) { f.sk = 0; if (!o.byttet) { o.byttet = 1; const u = foranKiosk(o.til); o.ut = sperret.has(nk(...u)) || u[0] >= ROM[naa].nx || u[1] >= ROM[naa].ny ? ledigNaer(...u) : u; f.x = o.til.x; f.y = o.til.y; } }
    else { const e = Math.min(1, (o.t - .7) / .3); f.x = o.til.x + (o.ut[0] - o.til.x) * (.3 + .7 * e); f.y = o.til.y + (o.ut[1] - o.til.y) * (.3 + .7 * e); f.sk = e; f.retning = [1, 0, 3, 2][o.til.rot || 0]; }
    if (o.t >= 1) { f.x = o.ut[0]; f.y = o.ut[1]; f.sk = 1; f.tp = null; }
    return;
  }
  if (f.ov) {
    /* Et lite hopp (0,12 s) i sluttstillingen: inn i setet, eller ut på ruta foran */
    const o = f.ov; o.t = Math.min(1, o.t + dt / .3); const ligg = f.liggV != null, e = ligg ? (o.t < .5 ? 0 : 1) : o.t * o.t * (3 - 2 * o.t);
    f.x = o.fra[0] + (o.til[0] - o.fra[0]) * e; f.y = o.fra[1] + (o.til[1] - o.fra[1]) * e;
    const i = !ligg || (o.t < .5) !== o.ned; f.q = i ? (o.ned ? 1 : o.q0) : 0; f.hz = Math.sin(Math.PI * o.t) * 5 + (i ? o.loft : 0);
    if (o.t >= 1) { f.ov = null; if (!o.ned) { f.q = 0; f.hz = 0; f.liggV = null; f.badS = false; } }
    return;
  }
  if (!f.sti.length) {
    if (f.vilBruk) { brukStart(f); return; }
    if (f.vilStup) { stupStart(f); return; }
    if (f.vilSete) { settDeg(f); return; }
    if (f.vilTele) { const m = f.vilTele; f.vilTele = null; teleStart(f, m); return; }
    /* Festen: den andre snudde seg på telefonen sin, og står slik når figuren er fremme */
    if (f.vilR != null) { if (!f.sete) f.retning = f.vilR; f.vilR = null; }
    /* Festen: den andre har gått og står nå i døra – ut */
    if (f.gaarUt) { folk = folk.filter((x) => x !== f); return; }
    if (!f.styrt && (!f.meg || megFri)) { f.vent -= dt; if (f.vent < 0) { f.vent = 9 + Math.random() * 11; rusle(f); } }   /* lange pauser mellom rusleturene: hver tur koster 30 bilder i sekundet på telefonen */
    return;
  }
  /* Din egen figur på vei til en vanlig rute der en annen står stille: stopp ett skritt før, så dere ikke står oppå hverandre.
     Gjelder ikke døra, seter, kiosker og annet du skal videre fra – og ikke de andres figurer: de går dit telefonen deres sier. */
  const stoppFor = () => { if (!f.meg || f.sti.length !== 1 || vilDor || f.vilSete || f.vilTele || f.vilStup || f.vilBruk) return false; const [nx2, ny2] = f.sti[0], her = rute(f);
    if ((nx2 === her[0] && ny2 === her[1]) || Math.abs(f.x - her[0]) + Math.abs(f.y - her[1]) >= .02 || !staar(nx2, ny2, f) || staar(her[0], her[1], f)) return false;
    f.sti = []; f.fase = 0; mot = null; return true; };
  if (stoppFor()) return;
  let igjen = (2.7 - .9 * (f.dyp || 0)) * dt; f.fase += dt * 11;
  while (igjen > 0 && f.sti.length) {
    const [tx, ty] = f.sti[0], dx = tx - f.x, dy = ty - f.y, l = Math.abs(dx) + Math.abs(dy);
    if (l > .001) f.retning = Math.abs(dx) > Math.abs(dy) ? (dx > 0 ? 0 : 2) : (dy > 0 ? 1 : 3);
    if (l <= igjen) { f.x = tx; f.y = ty; f.sti.shift(); igjen -= l; if (stoppFor()) return; } else { f.x += Math.sign(dx) * Math.min(Math.abs(dx), igjen); f.y += Math.sign(dy) * Math.min(Math.abs(dy), igjen); igjen = 0; }
  }
  if (!f.sti.length) {
    f.fase = 0;
    if (f.meg) { mot = null; if (vilDor) { vilDor = false; f.retning = 3; aapneOppgang(); } }
  }
}
function sorter(a) {
  const E = .01, ut = [], rem = a.slice(), sum = (q) => q.x0 + q.x1 + q.y0 + q.y1;
  const ovl = (p, q) => p.x0 < q.x1 - E && q.x0 < p.x1 - E && p.y0 < q.y1 - E && q.y0 < p.y1 - E;
  const bak = (p, q) => { if (!p.vegg !== !q.vegg && ovl(p, q)) { const v = p.vegg ? p : q, o = p.vegg ? q : p, vForan = !!v.hoyt && !o.fig; return p.vegg ? !vForan : vForan; } if (p.foer && p.foer === q.ref) return true; if (q.foer && q.foer === p.ref) return false; if (q.etterL && q.etterL.includes(p.ref)) return true; if (p.etterL && p.etterL.includes(q.ref)) return false; if (q.etter && q.etter === p.ref) return true; if (p.etter && p.etter === q.ref) return false; const pf = p.x1 <= q.x0 + E || p.y1 <= q.y0 + E, qf = q.x1 <= p.x0 + E || q.y1 <= p.y0 + E; return pf !== qf ? pf : pf ? false : sum(p) < sum(q); };
  while (rem.length) { let i = rem.findIndex((q, qi) => !rem.some((p, pi) => pi !== qi && bak(p, q))); if (i < 0) { i = 0; rem.forEach((q, qi) => { if (sum(q) < sum(rem[i])) i = qi; }); } ut.push(rem.splice(i, 1)[0]); }
  return ut;
}
const hoydeAv = (x, y) => { const id = flisPaa[nk(x, y)]; return id ? kat[id].h : 0; };
function tegn() {
  const c = ROM[naa], KS = .8, liste = [], fliser = []; let flatt = '', skilt = '';
  c.ting.forEach((m, i) => {
    const k = kat[m.k], pr = m.prove ? ' opacity=".6"' : '';
    if (m.prove) { const [pa, pb] = P(m.x + (m.rot % 2 ? k.d : k.w) / 2, m.y + (m.rot % 2 ? k.w : k.d) / 2, 6); skilt += `<g transform="translate(${pa} ${pb})" pointer-events="none"><rect x="-19" y="-7" width="38" height="14" rx="7" fill="${F.gul}" ${st(1.4)}/><text y="3.4" text-anchor="middle" font-size="8.4" font-weight="900" fill="${B}">PRØVE</text></g>`; }
    if (k.flis) { fliser.push([m.x + m.y, `<g data-i="${i}"${pr}>${flisTegn(P, m, k, (dx, dy) => flisPaa[nk(m.x + dx, m.y + dy)] === m.k, i)}</g>`]); return; }
    const vert = k.liten ? c.ting.find((o) => o !== m && kat[o.k].vflate != null && fot(o).some(([x, y]) => x === m.x && y === m.y)) : null, hz = hoydeAv(m.x, m.y) + (vert ? kat[vert.k].vflate : 0), Pz = hz ? (x, y, z = 0) => P(x, y, z + hz) : P, s = APPM(m, [i, pr, m.k, m.x, m.y, m.rot | 0, m.av ? 1 : 0, hz, k.kant ? soneNok(soneStil(c, m.x, m.y)) : 0], () => `<g data-i="${i}"${pr}>${m.av ? slukk(bakSort(k.tegn(lok(Pz, m))), m.k) : bakSort(k.tegn(lok(Pz, m)))}</g>`);
    if (k.flat) { flatt += s; return; }
    const w = m.rot % 2 ? k.d : k.w, d = m.rot % 2 ? k.w : k.d, boks = !k.kant ? { x0: m.x, y0: m.y, x1: m.x + w, y1: m.y + d } : m.rot % 2 ? { x0: m.x - .07, x1: m.x + .07, y0: m.y, y1: m.y + 1 } : { x0: m.x, x1: m.x + 1, y0: m.y - .07, y1: m.y + .07 };
    /* Noen sitter eller ligger her: møbelet deles, og det som er foran kroppen tegnes etter figurene */
    const opp = innred && !FEST ? [] : folk.filter((f) => { const s = seteAv(f); return s && s.m === m; });
    if (opp.length) { DELMERK = true; const [sb, sf] = delOpp(bakSort(k.tegn(lok(Pz, m))), opp, seter.filter((s) => s.m === m && !opp.some((f) => seteAv(f) === s))); DELMERK = false;
      const g = (x) => `<g data-i="${i}"${pr}>${m.av ? slukk(x, m.k) : x}</g>`;
      liste.push({ ref: m, ...boks, s: g(sb), etter: vert || null });
      if (sf) liste.push({ ref: { foran: m }, ...boks, s: g(sf), etterL: opp });
      return; }
    liste.push({ ref: m, ...boks, s, etter: vert || null });
  });
  c.vegger.forEach((w) => { if (w.t !== 'v') return; const k = vkat[w.k]; if (!k.ut) return; const y = w.v !== 'x'; liste.push({ ref: w, vegg: 1, hoyt: k.hoyt, x0: y ? w.a : 0, x1: y ? w.b : k.ut, y0: y ? 0 : w.a, y1: y ? k.ut : w.b, s: APPM(w, [w.k, w.v, w.a, w.b, w.av ? 1 : 0, w.prove ? 1 : 0], () => `<g pointer-events="none"${w.prove ? ' opacity=".6"' : ''}>${w.av ? slukk(k.tegn(vlok(P, w)), w.k) : k.tegn(vlok(P, w))}</g>`) }); });
  fliser.sort((p, q) => p[0] - q[0]); flatt = fliser.map((q) => q[1]).join('') + flatt;
  if (!innred || FEST) folk.forEach((f, i) => {
    if (innred && f.meg) return;   /* du innreder: bare gjestene vises */
    if (FEST && FEST.tv && f.meg) return;   /* TV-en er tilskuer: ingen egen figur i rommet */
    const sv = f.sete && !f.ov && kat[f.sete.m.k].svai ? kat[f.sete.m.k].svai(typeof APPLOOP === 'function' ? APPLOOP() : tid) : null, [a0, b00] = P(f.x + .5, f.y + .5), a = a0 + (sv ? sv[0] : 0), b0 = b00 + (sv ? sv[1] : 0), dyp = f.dyp || 0, sk = f.sk == null ? 1 : f.sk, b = b0 - (f.hz || 0) - (f.gh || 0) + dyp * (f.badS === 2 ? 34 : f.badS ? 46 : 22) * KS, o = FOLK[f.id], navn = (f.meg ? 'Deg' : o.navn) + (f.id === VERT || (FEST && f.id === FEST.vert) ? ' · vert' : ''), bw = navn.length * 6.6 + 16;
    if (sv && typeof APPA !== 'undefined') APPA = 1;
    const lg = f.liggV != null ? Math.min(1, (f.q || 0) / .6) : 0, ps = poseAv(f);
    if (f.haand && tid > f.haand.til) f.haand = null;
    const holder = !!f.haand && !lg && !f.stup && !ps.arm, slurk = holder ? Math.max(0, Math.sin((typeof APPLOOP === 'function' ? APPLOOP() : tid) + f.x * 3) - .8) * 5 : 0;
    if (holder && typeof APPA !== 'undefined') APPA = 1;
    const pz = { h: holder ? -26 - 96 * slurk : ps.arm ? ps.arm.h : null, v: ps.arm ? ps.arm.v : null, hb: ps.arm ? ps.arm.hb : null, vb: ps.arm ? ps.arm.vb : null, ting: ps.ting || (holder ? f.haand.t : null), lukk: !!ps.lukk || lg > .8 };
    let kropp = fig(o, ps.retning ?? f.retning, ps.fase ?? TRINN(f.fase), !!ps.gaar || (f.sti.length > 0 && !f.ov && !f.tp), lg || f.badS || ps.zen || ps.kryss ? 0 : (ps.sitt ?? (f.q || 0)), pz);
    /* Bena i kryss: på sittepute (zen) og i eggstolen (kryss) */
    if (ps.zen || ps.kryss) { const un = o.under || { t: 'shorts', f: F.graa }, bf = { bukse: 1, jogge: 1, russ: 1 }[un.t] ? un.f : o.hud, sf = (o.sko || { f: HVIT }).f;
      kropp = `<g transform="translate(0 21)"><clipPath id="kz${i}"><rect x="-40" y="-150" width="80" height="120"/></clipPath><g clip-path="url(#kz${i})">${kropp.replace(/<ellipse cx="1" cy="0" rx="16" ry="4.5"[^>]*\/>/, '')}</g></g>${ps.zen ? `<ellipse cx="1" cy="-1" rx="21" ry="5" fill="${B}" opacity=".18"/>` : ''}<path d="M-17 -7q-3 -8 7 -9l11 2 11 -2q10 1 7 9q-2 5 -9 5h-18q-7 0 -9 -5z" fill="${bf}" ${st(2.3)}/><path d="M-5 -4l11 -8M7 -4l-11 -8" fill="none" stroke="${B}" stroke-width="1.3" opacity=".45"/><ellipse cx="-13" cy="-4" rx="5" ry="3" fill="${sf}" ${st(1.8)}/><ellipse cx="15" cy="-4" rx="5" ry="3" fill="${sf}" ${st(1.8)}/>`; }
    if (lg > .3 || f.badS || f.rotv) kropp = kropp.replace(/<ellipse cx="1" cy="0" rx="16" ry="4.5"[^>]*\/>/, '');
    if (lg) kropp = `<g transform="rotate(${(f.liggV * lg).toFixed(1)}) scale(${(1 - .07 * lg).toFixed(3)})">${kropp}</g>`;
    if (f.rotv) kropp = `<g transform="rotate(${f.rotv.toFixed(0)} 0 -46)">${kropp}</g>`;
    if (ps.tf) kropp = `<g transform="${ps.tf}">${kropp}</g>`;
    if (lg > .9) { const vr = f.liggV * Math.PI / 180, zt = (tid * .6) % 1; skilt += `<text x="${(P(f.x + .5, f.y + .5)[0] + Math.sin(vr) * 62 + zt * 8).toFixed(1)}" y="${(P(f.x + .5, f.y + .5)[1] - (f.hz || 0) - Math.cos(vr) * 62 - 16 - zt * 14).toFixed(1)}" font-size="${(9 + zt * 6).toFixed(1)}" font-weight="900" fill="${HVIT}" stroke="${B}" stroke-width="2.4" paint-order="stroke" opacity="${(1 - zt).toFixed(2)}">z</text>`; }
    if (ps.note) skilt += [0, .5].map((d0, j) => { const zt = (tid * .7 + d0) % 1, [na, nb] = P(f.x + .5, f.y + .5); return `<text x="${(na + 10 + j * 12 + Math.sin(zt * 6) * 4).toFixed(1)}" y="${(nb - 66 - zt * 28).toFixed(1)}" font-size="16" font-weight="900" fill="${[F.gul, F.mint][j]}" stroke="${B}" stroke-width="2.6" paint-order="stroke" opacity="${(1 - zt).toFixed(2)}">${j ? '♫' : '♪'}</text>`; }).join('');
    if (ps.gull) skilt += [0, 1, 2, 3, 4, 5].map((j) => { const zt = (tid * .8 + j / 6) % 1, [na, nb] = P(f.x + .5, f.y + .5), gx = na + Math.sin(j * 2.4) * 22, gy = nb - 96 + zt * 80; return `<path d="M${gx.toFixed(1)} ${(gy - 3.4).toFixed(1)}l1 2.4 2.4 1 -2.4 1 -1 2.4 -1 -2.4 -2.4 -1 2.4 -1z" fill="${F.gull}" stroke="${B}" stroke-width=".6" opacity="${(1 - zt).toFixed(2)}"/>`; }).join('');
    if (ps.hjerte) { const zt = (tid * .9) % 1, [na, nb] = P(f.x + .5, f.y + .5); skilt += `<path d="M0 -3q-4 -5 -8 -1q-3 4 8 12q11 -8 8 -12q-4 -4 -8 1z" fill="${F.rod}" ${st(1.4)} opacity="${(1 - zt).toFixed(2)}" transform="translate(${(na + 16 + zt * 10).toFixed(1)} ${(nb - 70 - zt * 26).toFixed(1)}) scale(.8)"/>`; }
    if (ps.zen) { const [za, zb] = P(f.x + .5, f.y + .5), zt = (tid * .4) % 1; skilt += `<circle cx="${za}" cy="${(zb - (f.hz || 0) - 78).toFixed(1)}" r="${(4 + zt * 9).toFixed(1)}" fill="none" stroke="${F.gul}" stroke-width="1.6" opacity="${(.8 * (1 - zt)).toFixed(2)}"/>`; }
    if (dyp > .02) kropp = `<clipPath id="kl${i}"><rect x="-40" y="-150" width="80" height="${(150 - (f.badS === 2 ? 34 : f.badS ? 46 : 22) * dyp).toFixed(1)}"/></clipPath><g clip-path="url(#kl${i})">${kropp}</g>${f.badS === 2 ? '' : `<ellipse cx="0" cy="${(-(f.badS ? 46 : 22) * dyp).toFixed(1)}" rx="15" ry="5" fill="none" stroke="#fff" stroke-width="2" opacity="${(.8 * dyp).toFixed(2)}"/>`}`;
    /* Deg: en gul ring under føttene når det er flere i rommet (navnet ditt står ikke fast lenger) */
    if (f.meg && folk.length > 1 && (f.q || 0) < .5 && !lg && dyp < .02 && !f.badS && !ps.zen) kropp = `<ellipse cx="1" cy="0" rx="22" ry="7.5" fill="none" stroke="${B}" stroke-width="5.6" opacity=".55"/><ellipse cx="1" cy="0" rx="22" ry="7.5" fill="none" stroke="${F.gul}" stroke-width="3.4"/>` + kropp;
    if (sk < .04) return;
    const [tx, ty] = rute(f), fid = flisPaa[nk(tx, ty)];
    const grop = (g) => { if (!fid || kat[fid].h >= 0 || (f.gh || 0) > -3) return g; const X1 = flisPaa[nk(tx + 1, ty)] === fid ? tx + 30 : tx + 1, Y1 = flisPaa[nk(tx, ty + 1)] === fid ? ty + 30 : ty + 1; return `<clipPath id="kg${i}"><polygon points="${pk([P(X1, Y1), P(X1, -40), P(-40, -40), P(-40, Y1)])}"/></clipPath><g clip-path="url(#kg${i})">${g}</g>`; };
    liste.push({ ref: f, fig: 1, etter: f.stup ? (f.stup.t < 1.7 ? f.stup.m : null) : f.tp ? (f.tp.byttet ? f.tp.til : f.tp.inn) : f.sete ? f.sete.m : seteAv(f) ? seteAv(f).m : null, x0: f.x + .15, y0: f.y + .15, x1: f.x + .85, y1: f.y + .85, ...(() => { const g = (tr) => `<g transform="${tr}scale(${(KS * sk).toFixed(3)})"${f.meg ? ' data-meg="1"' : ` data-f="${f.id}"`}>${kropp}</g>`, hel = g(`translate(${a.toFixed(1)} ${b.toFixed(1)}) `), gr = grop(hel), dyne = f.sete && f.sete.dyne && lg > .5 ? bakSort(f.sete.dyne(lok(P, f.sete.m))) : '';
      /* s0/fl: bare når figuren er hele bildet (ikke klippet av en grop, ingen dyne over) */
      return typeof APPLOOP === 'function' && gr === hel && !dyne ? { s: hel, s0: g(''), fl: [+a.toFixed(1), +b.toFixed(1)] } : { s: gr + dyne }; })() });
    { const utkast = f.meg && f.skriver != null, naaB = utkast ? { l: bobLinjer(f.skriver) } : f.sier && tid < f.sier.til ? f.sier : null, gml = f.sagt && tid < f.sagt.til ? f.sagt : null;
      if ((naaB || gml) && sk > .5) { if (bobTid !== tid) { bobTid = tid; bobler = []; }
        let bunn = b - (lg ? 58 : 102 - 10 * (f.q || 0)); const lag = [];
        if (naaB) lag.push([naaB.l || (naaB.l = bobLinjer(naaB.t)), utkast ? 1 : Math.min(1, (naaB.til - tid) / .3), 1]);
        if (gml) lag.push([gml.l || (gml.l = bobLinjer(gml.t)), .45 * Math.min(1, (gml.til - tid) / .5), !naaB]);
        const bnavn = f.meg ? '' : o.navn, nh = (j) => (bnavn && !j ? BOBNAVN : 0);
        const mw = Math.max(...lag.map(([l]) => Math.max(Math.max(...l.map((x) => [...x].length), 1) * 7.3, [...bnavn].length * 6) + 30)), mh = lag.reduce((n, [l], j) => n + l.length * 15 + 14 + nh(j), 0);
        while (bobler.some(([x, y, w, h]) => Math.abs(x - a) < (w + mw) / 2 + 4 && Math.abs(y - (bunn - mh / 2)) < (h + mh) / 2 + 3)) bunn -= 6;
        bobler.push([a, bunn - mh / 2, mw, mh]);
        /* Den gamle bobla glir opp over den nye i løpet av et kvart sekund */
        const glid = naaB && gml && !utkast ? Math.min(1, (tid - (naaB.fra || 0)) / .25) : 1;
        lag.forEach(([l, svak, hale], j) => { skilt += bobTegn(a, j ? bunn - (lag[0][0].length * 15 + 14 + nh(0)) * glid : bunn, l, f.meg, svak, hale, utkast && !j, j ? '' : bnavn); }); } }
    /* Med over nett (ikke i samme rom som verten): en liten klode ved hodet, hele tiden */
    if (FEST && sk > .5 && (f.meg ? FEST.megNett : o.nett)) skilt += `<g transform="translate(${(a + 19).toFixed(1)} ${(b - (lg ? 60 - 30 * lg : 70 - 8 * (f.q || 0))).toFixed(1)})" pointer-events="none"><circle r="9" fill="#7CC6FE" ${st(1.8)}/><path d="M-8.6 0h17.2M0 -8.8c3.8 3.2 3.8 14.4 0 17.6M0 -8.8c-3.8 3.2 -3.8 14.4 0 17.6" fill="none" stroke="${B}" stroke-width="1.3" stroke-linecap="round"/></g>`;
    /* Navnelappen: bare mens noen holder fingeren på rommet, eller en liten stund etter et trykk på figuren. Glir inn og ut. */
    const nSyn = alleNavn ? 1 : f.navnTil > tid ? Math.min(1, (tid - (f.navnFra || 0)) / .18, (f.navnTil - tid) / .4) : 0;
    if (sk > .5 && nSyn > .01) skilt += `<g transform="translate(${a.toFixed(1)} ${(b - (lg ? 90 - 44 * lg : 90 - 10 * (f.q || 0)) - (1 - nSyn) * 6).toFixed(1)})"${nSyn < 1 ? ` opacity="${nSyn.toFixed(2)}"` : ''}><rect x="${-bw / 2}" y="-9" width="${bw}" height="18" rx="9" fill="${f.meg ? F.mint : f.id === VERT || (FEST && f.id === FEST.vert) ? F.gul : HVIT}" ${st(1.6)}/><text y="4" text-anchor="middle" font-size="11" font-weight="800" fill="${B}">${navn}</text></g>`;
  });
  if (!innred) dyrene.forEach((d, i) => { const [a, b0] = P(d.x + .5, d.y + .5), b = b0 - hoydeAv(Math.round(d.x), Math.round(d.y)), snu = d.retning === 1 || d.retning === 2;
    liste.push({ ref: d, fig: 1, x0: d.x + .3, y0: d.y + .3, x1: d.x + .7, y1: d.y + .7, ...(() => { /* Dyret står og puster: en rolig løkke (APPA = 2), så appen ikke tror noen går og tegner 30 bilder i sekundet */ if (typeof APPA !== 'undefined' && !APPA && !d.sti.length && !d.glad) APPA = 2; const inni = dyrTegn(d.t, d.retning >= 2, TRINN(d.fase), d.sti.length > 0, d.modus, typeof APPLOOP !== 'function' ? tid + i : d.sti.length > 0 ? TRINN(d.fase) : Math.round(APPLOOP() / (Math.PI / 24)) * (Math.PI / 24) + i /* 48 trinn per runde: nok til pust, blunk og hale, og få nok til at bildene huskes */, d.glad), g = (tr) => `<g data-dyr="${i}" transform="${tr}scale(${snu ? -KS : KS} ${KS})">${inni}</g>`;
      return typeof APPLOOP === 'function' ? { s: '', s0: g(''), fl: [+a.toFixed(1), +b.toFixed(1)] } : { s: g(`translate(${a.toFixed(1)} ${b.toFixed(1)}) `) }; })() });
    if (d.glad > 0) { const e = 1 - d.glad / 1.6; skilt += `<path d="M0 -3q-4 -5 -8 -1q-3 4 8 12q11 -8 8 -12q-4 -4 -8 1z" fill="${F.rod}" ${st(1.4)} opacity="${(1 - e).toFixed(2)}" transform="translate(${a.toFixed(1)} ${(b - 46 - e * 16).toFixed(1)}) scale(${(.7 + e * .4).toFixed(2)})"/>`; }
    if (d.modus === 'sov') { const zt = (tid * .6 + i * .3) % 1; skilt += `<text x="${(a + 8 + zt * 6).toFixed(1)}" y="${(b - 22 - zt * 12).toFixed(1)}" font-size="${(8 + zt * 5).toFixed(1)}" font-weight="900" fill="${HVIT}" stroke="${B}" stroke-width="2.2" paint-order="stroke" opacity="${(1 - zt).toFixed(2)}">z</text>`; } });
  plask = plask.filter((q) => tid - q.t0 < 1.1);
  for (const q of plask) { const e = (tid - q.t0) / 1.1, [pa, pb] = P(q.x + .5, q.y + .5);
    skilt += [0, .25].map((d) => { const k = Math.max(0, e - d); return `<ellipse cx="${pa}" cy="${pb}" rx="${(6 + k * 30).toFixed(1)}" ry="${(3 + k * 15).toFixed(1)}" fill="none" stroke="#fff" stroke-width="2.2" opacity="${(1 - e).toFixed(2)}"/>`; }).join('')
      + [-1, -.6, -.2, .2, .6, 1].map((v, i) => `<circle cx="${(pa + v * 26 * e).toFixed(1)}" cy="${(pb - (30 + (i % 2) * 12) * Math.sin(Math.PI * Math.min(1, e * 1.2))).toFixed(1)}" r="${(3.2 - e * 2).toFixed(1)}" fill="#E8F8FF" stroke="${B}" stroke-width=".8" opacity="${(1 - e).toFixed(2)}"/>`).join(''); }
  document.getElementById('flatt').innerHTML = flatt;
  APPUT.deler = sorter(liste); APPUT.skilt = skilt;
  const felt = (ruter, f) => ruter.map(([x, y]) => `<polygon points="${pk([P(x, y), P(x + 1, y), P(x + 1, y + 1), P(x, y + 1)])}" fill="${f}" fill-opacity=".7" stroke="${B}" stroke-width="2" stroke-dasharray="6 4"/>`).join('');
  let merke = '';
  if (mot && !innred) merke = felt([mot], F.mint);
  if (innred && valgtTing >= 0 && c.ting[valgtTing]) merke = felt(fot(c.ting[valgtTing]), F.mint);
  document.getElementById('merke').innerHTML = merke;
}

/* ---------- Innredning ---------- */
const status = (t) => { document.getElementById('status').textContent = t; };
function visSaldo() { document.getElementById('saldo').textContent = saldo; document.getElementById('saldo2').textContent = saldo; }
function visValgt() {
  const el = document.getElementById('valgt'), c = ROM[naa], m = c && c.ting[valgtTing];
  const vg = c && c.vegger[valgtVegg];
  visProve();
  if (innred && valgtVare) { const k = kat[valgtVare] || vkat[valgtVare]; el.hidden = false; el.innerHTML = `<span>${k.navn}</span><span style="font-weight:700;opacity:.8">${vkat[valgtVare] ? 'Trykk på en vegg' : 'Trykk på en rute'} for å ${valgtFraSekk ? 'sette den ut' : 'prøve den der. Det koster ingenting å prøve'}.</span>`; return; }
  if (innred && vg) { el.hidden = false; el.innerHTML = `<span>${vg.t === 'v' ? vkat[vg.k].navn : VNAVN[vg.t] || 'Veggting'}${vg.prove ? ' · på prøve' : ''}</span>${vg.prove ? `<button data-h="vkjop">Kjøp for ${vkat[vg.k].pris}</button><button data-h="vfjern">Fjern</button>` : '<button data-h="vfjern">Legg i Sekken</button>'}<button data-h="ferdig">Ferdig</button><span style="font-weight:700;opacity:.8">Trykk på veggen for å flytte</span>`; return; }
  if (!innred || !m) { el.hidden = true; return; }
  el.hidden = false; el.innerHTML = `<span>${kat[m.k].navn}${m.prove ? ' · på prøve' : ''}</span>${m.prove ? `<button data-h="kjopen">Kjøp for ${kat[m.k].pris}</button>` : ''}<button data-h="snu">Snu</button><button data-h="fjern">${m.prove ? 'Fjern' : 'Legg i Sekken'}</button><button data-h="ferdig">Ferdig</button><span style="font-weight:700;opacity:.8">Trykk på en rute for å flytte</span>`;
}
function mini(k) {
  if (k.vegg) { const Pv = (x, y, z = 0) => [(x - y) * 32, (x + y) * 16 - z]; return `<svg viewBox="-22 -112 ${k.w * 32 + 30} ${128 + k.w * 16}">${k.tegn(vlok(Pv, { v: 'y', a: 0, b: k.w }))}</svg>`; }
  const Pf = (x, y, z = 0) => [(x - y) * 32, (x + y) * 16 - z], hoy = { gullskal: 78, gstatue: 84, gullflaske: 80, monstera: 84, eggstol: 92, klesskap: 82, himmelseng: 88, kandelaber: 80, juletre: 96, telt: 62, isdisk: 84, brus: 72, bambus: 86, vinreol: 78, gitar: 84, karaoke: 80, pizzaovn: 74, vask: 76, byste: 80, snomann: 74, flipper: 64, kinostol: 50, papirlykt: 66, trommer: 62, fontene: 66, kontorstol: 54, gyngestol: 54, olkran: 64, robot: 66, globus: 70, bonsai: 70, ved: 56, seng: 46, gaming: 62, gamestol: 64, hems: 72, ski: 82, flygel: 100, rustning: 78, grill: 66, ballong: 98, sakura: 88, gong: 66, totem: 78, akvarium: 58, mikrofon: 72, parasoll: 110, palme: 100, gulvur: 90, bokhylle: 80, drage: 90, lampe: 100, bjorn: 78, trone: 68, kiosk: 84, peis: 95, kjoleskap: 72, arkade: 72, lykt: 66, shoji: 64, fakkel: 64, katt: 54, jukeboks: 72, koye: 44, kiste: 50, pokal: 60, kule: 78, gullkiosk: 84, tv: 70, slot: 68, plate: 66 }[k.id] || (k.flat ? 6 : 62);
  return `<svg viewBox="${-k.d * 32 - 6} ${-hoy} ${(k.w + k.d) * 32 + 12} ${hoy + (k.w + k.d) * 16 + 6}">${k.flis ? flisTegn(Pf, { x: 0, y: 0 }, k, () => false) : k.tegn(lok(Pf, { x: 0, y: 0, rot: 0 }))}</svg>`;
}
function visButikk() {
  document.getElementById('stiler').innerHTML = ['rar', 'sekk', 'rom'].includes(fane) || sokT ? '' : STIL.map(([id, n]) => `<button class="chip${stil === id ? ' pa' : ''}" data-stil="${id}">${n}</button>`).join('');
  document.getElementById('faner').innerHTML = TEMA.map(([id, n]) => `<button class="modus${fane === id && !sokT ? ' pa' : ''}" data-fane="${id}">${n}${id === 'sekk' ? ' (' + Object.values(sekk).reduce((a, b) => a + b, 0) + ')' : ''}</button>`).join('');
  const visEl = document.getElementById('vis'), vk = valgtVare && (kat[valgtVare] || vkat[valgtVare]);
  if (vk) { const fakta = [vk.vegg ? `Henger på veggen, ${vk.w} ${vk.w === 1 ? 'rute' : 'ruter'} bred` : `${vk.w} × ${vk.d} ruter`, (TEMA.find(([id]) => id === typeAv(vk)) || [0, 'Pynt'])[1], 'stil: ' + (STIL.find(([id]) => id && id === vk.tema) || [0, 'blandet'])[1].toLowerCase()]; if (vk.stup) fakta.push('kan stupes fra'); if (vk.yoga) fakta.push('yoga når du står på den'); if (vk.bruk) fakta.push(vk.bruk.startsWith('drikk:') ? `gir deg ${TINGNAVN[vk.bruk.slice(6)]} i hånda` : 'kan brukes'); if (vk.sete) fakta.push(vk.ligg ? 'kan ligges på' : vk.bad ? 'kan bades i' : 'kan sittes på'); if (vk.flat || vk.flis) fakta.push('ligger på gulvet'); if (vk.tele) fakta.push('kan reises med'); if (vk.sj === 1) fakta.push('sjelden'); if (vk.sj === 2) fakta.push(`fra ${slipp(vk)}`, `opplag på ${opplagAv(vk)}`, 'kommer aldri tilbake');
    visEl.hidden = false; visEl.innerHTML = `${mini(vk)}<div><h3>${vk.navn}</h3><p>${fakta.concat(vk.kunvann ? ['må ligge i vann'] : vk.vedvann ? ['må stå inntil vann'] : []).join(' · ')}<br>Du har ${harAnt(vk.id)}, og ${sekk[vk.id] || 0} av dem ligger i Sekken.</p>${vk.sj >= 2 ? '' : `<button data-h="kjop">Kjøp til Sekken for ${vk.pris} vorskroner</button> <small>Omtrent ${Math.max(1, Math.round(vk.pris / 130))} ${vk.pris < 195 ? 'kveld' : 'kvelder'} med spilling.</small>`}</div>`; } else visEl.hidden = true;
  if (fane === 'rom') {
    const c = ROM[naa], cs = valgtSone ? soneStil(c, ...valgtSone) : grunnStil(c), g0 = cs.g0, sw = (liste, naaF, hva) => liste.map((f) => `<button class="farge${naaF === f ? ' pa' : ''}" style="background:${f}" data-rf="${hva}" data-x="${f}" aria-label="${hva} ${f}"></button>`).join('') + `<label class="egen"><input type="color" data-rc="${hva}" value="${naaF}">Egen farge</label>`;
    const ch = (liste, naaM, hva) => liste.map(([id, n]) => `<button class="chip${naaM === id ? ' pa' : ''}" data-rm="${hva}" data-x="${id}">${n}</button>`).join('');
    document.getElementById('kort').innerHTML = `<div class="valg romvalg"><h3>Størrelse</h3><div class="chips" style="align-items:center"><b style="font-size:13px">Rommet er ${c.nx} × ${c.ny} ruter.</b>${[['nx', 'Bredere'], ['ny', 'Dypere']].map(([a, n]) => c[a] >= ROMMAKS ? '' : `<button class="chip" data-utv="${a}">${n} · ${utvPris(c)} vorskroner</button>`).join('')}</div>${valgtSone ? '<p style="margin:8px 0 0"><b>Du endrer rommet du trykket på.</b> <button class="chip" data-sone="hele">Hele leiligheten</button></p>' : SONEANT > 1 ? '<p style="margin:8px 0 0">Trykk i et rom for å gi det egen vegg og eget gulv.</p>' : ''}<h3>Veggfarge</h3><div class="chips">${sw(VEGGF, cs.vegg, 'vegg')}</div><h3>Veggmønster</h3><div class="chips">${ch(VEGGM, cs.veggM || 'ens', 'veggM')}</div><h3>Gulvfarge</h3><div class="chips">${sw(GULVF, g0, 'gulvF')}</div><h3>Gulvmønster</h3><div class="chips">${ch(GULVM, cs.gulvM || 'rute', 'gulvM')}</div><h3>Hvem får innrede her</h3>${naa === MITT ? `<div class="chips">${ch([['meg', 'Bare jeg'], ['venner', 'Venner'], ['alle', 'Alle']], c.innredere, 'innredere')}</div><h3>Døra</h3><div class="chips">${ch([['apen', 'Åpen'], ['ringe', 'Ringeklokke'], ['last', 'Låst']], c.dorL, 'dorL')}</div>` : `<p style="margin:0;font-size:14px">${{ meg: 'Bare eieren', venner: 'Eieren og vennene', alle: 'Alle' }[c.innredere]} får innrede her. Døra er ${{ apen: 'åpen', ringe: 'med ringeklokke', last: 'låst' }[c.dorL]}. Dette styrer du i ditt eget rom.</p>`}</div>`;
    return;
  }
  const alleV = [...Object.values(kat), ...Object.values(vkat)], rare = alleV.filter((k) => k.sj === 2);
  let varer = sokT ? alleV.filter((k) => k.sj < 2 && k.navn.toLowerCase().includes(sokT)) : fane === 'sekk' ? Object.keys(sekk).filter((id) => sekk[id] > 0).map((id) => kat[id] || vkat[id]) : fane === 'rar' ? rare.filter((k) => harAnt(k.id) > 0) : alleV.filter((k) => k.sj < 2 && (fane === 'ny' ? k.ny : typeAv(k) === fane) && (!stil || k.tema === stil));
  const srt = document.getElementById('sorter').value; if (srt) varer = varer.slice().sort((p, q) => srt === 'opp' ? p.pris - q.pris : q.pris - p.pris);
  const topp = sokT ? `<div class="romvalg rarinfo">${varer.length} treff på «${sokT}» i hele katalogen.</div>` : fane === 'rar' ? `<div class="romvalg rarinfo"><span>Du har ${varer.length} av ${rare.length} sjeldne ting. De kan verken kjøpes eller vinnes i en vanlig lek. De deles ut i nummererte opplag ved spesielle anledninger og milepæler, og kommer aldri tilbake. De du ikke har, er hemmelige. Du kan få flere av samme ting ved å bytte.</span><button class="chip" data-vinn="1">Få en fra et slipp (prøveknapp)</button></div>` : '';
  document.getElementById('kort').innerHTML = topp + varer.map((k) => `<button class="vare${k.sj === 2 ? ' leg' : k.sj === 1 ? ' sj' : ''}${valgtVare === k.id ? ' pa' : ''}" data-vare="${k.id}">${mini(k)}${k.ny ? '<em class="nyt">Ny</em> ' : ''}${k.navn}<span>${fane === 'rar' && !sokT ? `Du har ${harAnt(k.id)} · opplag ${opplagAv(k)}` : fane === 'sekk' && !sokT ? `Du har ${sekk[k.id]} · settes ut gratis` : k.sj === 2 ? (k.opplag ? `Nr. ${k.nr} av ${k.opplag} · kan ikke kjøpes` : 'Spesialutgave') : `${k.pris} vorskroner${k.sj === 1 ? ' · sjelden' : ''}${sekk[k.id] > 0 ? ' · har ' + sekk[k.id] + ' i Sekken' : ''}`}</span></button>`).join('') || (fane === 'sekk' ? '<i>Sekken er tom. Alt du kjøper, tar ned eller bytter til deg havner her.</i>' : '');
}
function settModus(paa) {
  if (paa && !kanInnrede()) return status(ROM[naa].innredere === 'venner' ? `Bare venner av ${ROM[naa].navn} får innrede her. Legg til som venn på profilkortet.` : `Bare eieren får innrede i ${ROM[naa].navn}.`);
  const ryddet = paa ? 0 : ryddProve(ROM[naa]);
  innred = paa; valgtVare = null; valgtTing = -1; valgtVegg = -1; valgtSone = null;
  document.getElementById('mInnred').classList.toggle('pa', paa); document.getElementById('mGaa').classList.toggle('pa', !paa);
  document.getElementById('butikk').hidden = !paa; visValgt(); nyStatisk();
  if (paa) { visButikk(); status('Velg et møbel under og trykk på en rute, eller trykk på et møbel i rommet for å flytte det. Det koster ingenting å prøve. Farger og utvidelse ligger under «Rommet».'); }
  else { beregn(); for (const f of folk) { Object.assign(f, { sete: null, ov: null, tp: null, stup: null, vilStup: null, vilBruk: null, bruker: null, liggV: null, badS: false, rotv: 0, sti: [], vilSete: null, q: 0, hz: 0, sk: 1 }); const [x, y] = ledigNaer(...rute(f)); f.x = x; f.y = y; } megFri = false; status('Trykk på en rute for å gå dit. Trykk på en sofa for å sitte, en seng for å legge deg, et stupebrett for å stupe, et spill eller instrument for å spille og en bar eller et kjøleskap for å hente noe å drikke. Stå på diskogulvet for å danse og på yogamatta for yoga. Trykk på et dyr for å kose. Trykk på en annen figur for å se profilen, bytte eller gi en gave, på en lampe, TV eller peis for å slå av og på, og på døra for å bytte etasje.'); if (ryddet) status(`${ryddet} ting sto bare på prøve og er ryddet bort. Du betalte ikke for dem.`); visProfil(); }
}
document.getElementById('mInnred').onclick = () => settModus(true);
document.getElementById('mGaa').onclick = () => settModus(false);
document.getElementById('butikk').addEventListener('click', (e) => {
  const f = e.target.closest('[data-fane]'), v = e.target.closest('[data-vare]'), rf = e.target.closest('[data-rf],[data-rm]');
  if (e.target.closest('.egen')) return;
  if (rf) { settStil(rf.dataset.rf || rf.dataset.rm, rf.dataset.x); nyStatisk(); }
  if (e.target.closest('[data-sone]')) { valgtSone = null; nyStatisk(); }
  if (e.target.closest('.ksok')) return;
  if (e.target.closest('[data-h=kjop]')) return kjopSekk();
  if (e.target.closest('[data-stil]')) stil = e.target.closest('[data-stil]').dataset.stil;
  if (e.target.closest('[data-utv]')) utvid(e.target.closest('[data-utv]').dataset.utv);
  if (e.target.closest('[data-vinn]')) { const alle = [...Object.values(kat), ...Object.values(vkat)].filter((k) => k.sj === 2), k = alle[Math.floor(Math.random() * alle.length)]; sekk[k.id] = (sekk[k.id] || 0) + 1; status(`Du fikk ${k.navn} fra ${slipp(k)}! Den ligger i Sekken, og du har nå ${harAnt(k.id)}.`); visProfil(); }
  if (f) { fane = f.dataset.fane; valgtVare = null; if (valgtSone) { valgtSone = null; nyStatisk(); } sokT = ''; document.getElementById('sok').value = ''; visValgt(); }
  if (v && !sokT && (fane === 'sekk' || fane === 'rar') && !(sekk[v.dataset.vare] > 0)) return status('Alle du har av den står allerede ute i et rom. Ta en ned for å flytte den.');
  if (v) { valgtFraSekk = !sokT && (fane === 'sekk' || fane === 'rar'); valgtVare = valgtVare === v.dataset.vare ? null : v.dataset.vare; valgtTing = -1; if (valgtVegg >= 0) { valgtVegg = -1; nyStatisk(); } visValgt(); if (valgtVare) status(`${(kat[valgtVare] || vkat[valgtVare]).navn}: ${vkat[valgtVare] ? 'trykk på veggen der den skal henge' : 'trykk på ruta der den skal stå'}.`); }
  visButikk();
});
document.getElementById('butikk').addEventListener('input', (e) => { if (e.target.id === 'sok' || e.target.id === 'sorter') { sokT = document.getElementById('sok').value.trim().toLowerCase(); visButikk(); return; } const k = e.target.dataset.rc; if (k) { settStil(k, e.target.value); nyStatisk(); } });
document.getElementById('valgt').addEventListener('click', (e) => {
  const h = e.target.closest('button'), c = ROM[naa], m = c.ting[valgtTing];
  if (h && valgtVegg >= 0) { const w = c.vegger[valgtVegg];
    if (h.dataset.h === 'vkjop' && w) { const k = vkat[w.k]; if (saldo < k.pris) return status('Du har ikke nok vorskroner.'); saldo -= k.pris; lyd('kjop'); delete w.prove; w.min = 1; visSaldo(); visValgt(); nyStatisk(); return status(`${k.navn} er kjøpt og er din for alltid.`); }
    if (h.dataset.h === 'vfjern' && w) { c.vegger.splice(valgtVegg, 1); if (w.prove) status(`${vkat[w.k].navn} var bare på prøve og er tatt bort.`); else { if (w.t === 'v') { sekk[w.k] = (sekk[w.k] || 0) + 1; visButikk(); } status(w.t === 'v' ? `${vkat[w.k].navn} ligger i Sekken. Den er fortsatt din.` : 'Veggtingen er tatt ned.'); } }
    valgtVegg = -1; visValgt(); nyStatisk(); return; }
  if (!h || !m) return;
  if (h.dataset.h === 'snu' && kat[m.k].kant) { m.rot = (m.rot & 1) ^ 1; if (!passer(m, valgtTing)) { m.rot ^= 1; status(hvorfor || 'Ikke plass til å snu den der.'); } else status('Veggen står nå på den andre kanten av ruta.'); }
  else if (h.dataset.h === 'snu') { const g0 = m.rot || 0; let ok = false; for (let i = 1; i < 4 && !ok; i++) { m.rot = (g0 + i) % 4; ok = passer(m, valgtTing); } if (!ok) { m.rot = g0; status(hvorfor || 'Ikke plass til å snu den der.'); } else status(['Fronten peker mot høyre.', 'Fronten peker mot venstre.', 'Ryggen peker mot høyre.', 'Ryggen peker mot venstre.'][m.rot]); }
  if (h.dataset.h === 'kjopen') { const k = kat[m.k]; if (saldo < k.pris) return status('Du har ikke nok vorskroner.'); saldo -= k.pris; lyd('kjop'); delete m.prove; m.min = 1; visSaldo(); status(`${k.navn} er kjøpt og er din for alltid.`); }
  if (h.dataset.h === 'fjern') { const k = kat[m.k]; if ((k.vann || k.vflate != null) && c.ting.some((o) => (kat[o.k].kunvann || kat[o.k].vedvann) && !passerUten(o, c, m, { k: m.k, x: -9, y: -9 }))) return status('Ta opp det som flyter i eller står ved bassenget før du tar det bort.'); c.ting.splice(valgtTing, 1); valgtTing = -1; if (m.prove) status(`${k.navn} var bare på prøve og er tatt bort.`); else { sekk[k.id] = (sekk[k.id] || 0) + 1; status(`${k.navn} ligger i Sekken. Den er fortsatt din.`); } visButikk(); }
  if (h.dataset.h === 'ferdig') valgtTing = -1;
  beregn(); visValgt();
});
function kjopSekk() { const k = kat[valgtVare] || vkat[valgtVare]; if (!k || k.sj >= 2) return; if (saldo < k.pris) return status('Du har ikke nok vorskroner.'); saldo -= k.pris; lyd('kjop'); sekk[k.id] = (sekk[k.id] || 0) + 1; visSaldo(); visButikk(); visProfil(); status(`${k.navn} er kjøpt og ligger i Sekken. Du kan sette den ut når du vil.`); }
document.getElementById('prove').addEventListener('click', (e) => {
  const k = e.target.closest('button'), c = ROM[naa]; if (!k) return; const l = proveListe(c);
  if (k.dataset.p === 'alt') { const sum = l.reduce((n, [, v]) => n + v.pris, 0); if (saldo < sum) return status(`Du mangler ${sum - saldo} vorskroner for å kjøpe alt. Kjøp tingene én og én, eller fjern noe.`); saldo -= sum; lyd('kjop'); l.forEach(([m]) => { delete m.prove; m.min = 1; }); visSaldo(); status(`Kjøpt: ${l.length} ting for ${sum} vorskroner. De er dine for alltid.`); }
  else { ryddProve(c); valgtTing = -1; valgtVegg = -1; beregn(); status('Prøvene er ryddet bort. Du har ikke betalt noe.'); }
  visValgt(); nyStatisk(); visButikk();
});
/* Kanten nærmest der du trykket: [x, y, rot] for en innervegg */
const kantPaa = ([fx, fy]) => { const x = Math.floor(fx), y = Math.floor(fy), u = fx - x, v = fy - y; return [[v, x, y, 0], [u, x, y, 1], [1 - v, x, y + 1, 0], [1 - u, x + 1, y, 1]].sort((p, q) => p[0] - q[0])[0].slice(1); };
function innredTrykk(e, til, fp) {
  const c = ROM[naa], el = e.target.closest && e.target.closest('[data-i]');
  if (valgtVegg >= 0) { valgtVegg = -1; visValgt(); nyStatisk(); }
  if (valgtVare && vkat[valgtVare]) return status('Trykk på en vegg for å henge den opp.');
  if (!valgtVare && fane === 'rom') return velgSone(til);
  if (valgtVare) {
    const k = kat[valgtVare], m = k.kant && fp ? T(valgtVare, ...kantPaa(fp)) : T(valgtVare, til[0], til[1]);
    if (!passer(m) && kat[m.k].vedvann) for (const rr of [1, 2, 3]) { m.rot = rr; if (passer(m)) break; } if (!passer(m)) return status(hvorfor || 'Ikke plass der. Prøv en annen rute.');
    c.ting.push(m);
    valgtTing = c.ting.indexOf(m); if (valgtFraSekk) { sekk[k.id]--; m.min = 1; } else m.prove = 1; valgtVare = null; lyd('sett'); visButikk(); beregn(); visValgt();
    return status(m.prove ? `${k.navn} står på prøve. Den er ikke kjøpt før du trykker «Kjøp».` : `${k.navn} er plassert. Snu, flytt eller fjern den med knappene.`);
  }
  if (el && +el.dataset.i !== valgtTing) { valgtTing = +el.dataset.i; visValgt(); return status(''); }
  if (valgtTing < 0) { const rang = (m) => kat[m.k].kant ? -1 : kat[m.k].flis ? 0 : kat[m.k].flat ? 1 : 2, i = c.ting.map((m, j) => [m, j]).filter(([m]) => fot(m).some(([x, y]) => x === til[0] && y === til[1])).sort((p, q) => rang(q[0]) - rang(p[0]) || q[1] - p[1])[0]; if (i) { valgtTing = i[1]; visValgt(); } return; }
  const m = c.ting[valgtTing], gx = m.x, gy = m.y, gr = m.rot; if (kat[m.k].kant && fp) [m.x, m.y, m.rot] = kantPaa(fp); else { m.x = til[0]; m.y = til[1]; }
  if (!passer(m, valgtTing)) { m.x = gx; m.y = gy; m.rot = gr; status(hvorfor || 'Ikke plass der.'); } else { status(''); beregn(); }
}
svg.addEventListener('pointerdown', (e) => {
  const c = ROM[naa], pt = new DOMPoint(e.clientX, e.clientY).matrixTransform(svg.getScreenCTM().inverse());
  const a = (pt.x - ox) / 32, b = (pt.y - oy) / 16, rt = [Math.floor((a + b) / 2), Math.floor((b - a) / 2)];
  const paaVegg = !e.target.closest('[data-i]') && (rt[0] < 0 || rt[1] < 0) ? (a >= 0 ? { v: 'y', pos: a } : { v: 'x', pos: -a }) : null;
  if (innred) return paaVegg ? veggTrykk(paaVegg) : innredTrykk(e, rt, [(a + b) / 2, (b - a) / 2]);
  megFri = false;
  const dEl = e.target.closest('[data-dyr]'); if (dEl) { const d = dyrene[+dEl.dataset.dyr]; if (d) { d.glad = 1.6; d.sti = []; d.modus = 'staa'; d.vent = 1.8; lyd('dyr', d.t); status(d.eier === meg ? `${DYRDEF[d.t].navn}en din ble glad for kos.` : `${DYRDEF[d.t].navn}en bor her og liker kos.`); } return; }
  const fEl = e.target.closest('[data-f]'); if (fEl) { const ff = folk.find((x) => x.id === fEl.dataset.f); if (ff) visNavn(ff); if (FEST) return; return aapneKort(fEl.dataset.f); }
  if (e.target.closest('[data-meg]')) visNavn(meg);
  if (paaVegg) { const w = c.vegger.find((v) => v.t === 'v' && vkat[v.k].lys && veggAv(v) === paaVegg.v && paaVegg.pos >= v.a && paaVegg.pos <= v.b); if (w) { w.av = !w.av; lyd('klikk'); nyStatisk(); return status(`${vkat[w.k].navn} er slått ${w.av ? 'av' : 'på'}.`); } }
  let til = rt, sete = null; const vz = oy + a * 16 - pt.y;
  if (e.target.closest('[data-dor]') || (a >= c.dor && a <= c.dor + 1 && vz > 2 && vz < 95)) { til = [c.dor, 0]; vilDor = true; }
  else {
    vilDor = til[0] === c.dor && til[1] === 0;
    const mEl = e.target.closest('[data-i]'), mm = mEl && c.ting[+mEl.dataset.i], avst = (q) => Math.abs(q.rute[0] - til[0]) + Math.abs(q.rute[1] - til[1]);
    if (mm && kat[mm.k].tele) { vilDor = false; if (kiosker.length < 2) return status('Du trenger to telefonkiosker for å reise.'); const fr = foranKiosk(mm); if (gaaTil(meg, fr, null, mm)) mot = fr; return; }
    if (mm && kat[mm.k].lys) { mm.av = !mm.av; lyd('klikk'); return status(`${kat[mm.k].navn} er slått ${mm.av ? 'av' : 'på'}.`); }
    if (mm && kat[mm.k].vunnet) status(kat[mm.k].vunnet + '.');
    if (mm && kat[mm.k].bruk && !kat[mm.k].sete) { vilDor = false; const q = gaaTilBruk(meg, mm); if (q) mot = q; else status('Du kommer ikke bort dit.'); return; }
    if (mm && kat[mm.k].stup) { vilDor = false; const q = gaaTilStup(meg, mm); if (q) mot = q; else status('Du kommer ikke bort til stupebrettet.'); return; }
    if (mm) sete = seter.filter((q) => q.m === mm && !(q.opptatt && q.opptatt !== meg)).sort((p1, p2) => avst(p1) - avst(p2))[0] || null;
    if (!sete) sete = seter.find((q) => q.rute[0] === til[0] && q.rute[1] === til[1]) || null;
  }
  const her = rute(meg), stille = !meg.sti.length && !meg.ov && !meg.tp;
  if (stille && (e.target.closest('[data-meg]') || (!sete && !meg.sete && til[0] === her[0] && til[1] === her[1]))) { vilDor = false; if (meg.sete) { /* retningen følger møbelet slik verten har satt det */ } else if (flisPaa[nk(...her)] === 'disko') { meg.dansN = ((meg.dansN || 0) + 1) % PROF.dans.length; lyd('blip'); status(`Dansetrinn: ${DANSER[PROF.dans[meg.dansN]][0]}. Trykk på deg selv for neste. Du velger trinn på profilen.`); }
    else if (flisPaa[nk(...her)] === 'tatami' || yogaP.has(nk(...her))) { lyd('pling'); meg.yogaN = ((meg.yogaN || 0) + 1) % YOGA.length; status(`Yoga: ${YOGA[meg.yogaN]}. Trykk på deg selv for neste.`); }
    else meg.retning = (meg.retning + 1) % 4; return; }
  if (sete && sete === meg.sete) return;
  if (sete) { vilDor = false; if (gaaTilSete(meg, sete)) mot = sete.rute; return; }
  if (gaaTil(meg, til)) mot = til; else vilDor = false;
  if (vilDor && !meg.sti.length && !meg.ov) { vilDor = false; aapneOppgang(); }
});
function veggTrykk(h) {
  const c = ROM[naa], n = h.v === 'y' ? c.nx : c.ny, snapp = (w) => Math.max(0, Math.min(n - w, Math.round((h.pos - w / 2) * 2) / 2)), vedDor = (a0, w) => h.v === 'y' && a0 < c.dor + 1.2 && a0 + w > c.dor - .2;
  if (valgtVare && vkat[valgtVare]) {
    const k = vkat[valgtVare], a0 = snapp(k.w);
    if (vedDor(a0, k.w)) return status('Ikke plass ved døra.');
    const nw = { t: 'v', k: k.id, v: h.v, a: a0, b: a0 + k.w }, feil = veggKrasj(c, nw, -1) || veggMobel(c, nw); if (feil) return status(feil);
    c.vegger.push(nw); if (valgtFraSekk) { sekk[k.id]--; nw.min = 1; } else nw.prove = 1; valgtVegg = c.vegger.length - 1; valgtTing = -1; valgtVare = null; visButikk(); visValgt(); nyStatisk();
    return status(nw.prove ? `${k.navn} henger på prøve. Den er ikke kjøpt før du trykker «Kjøp».` : `${k.navn} henger på veggen. Trykk et annet sted på veggen for å flytte den.`);
  }
  if (valgtVare) return status('Den må stå på gulvet.');
  const treff = c.vegger.map((w, i) => [w, i]).reverse().find(([w]) => w.a != null && veggAv(w) === h.v && h.pos >= w.a && h.pos <= w.b);
  if (treff && treff[1] !== valgtVegg) { valgtVegg = treff[1]; valgtTing = -1; visValgt(); nyStatisk(); return status(''); }
  const w = c.vegger[valgtVegg]; if (!w) return;
  if (w.t !== 'v' && veggAv(w) !== h.v) return status('Den kan bare flyttes langs sin egen vegg.');
  const br = w.b - w.a, a0 = snapp(br); if (vedDor(a0, br)) return status('Ikke plass ved døra.');
  const ny = { ...w, v: w.t === 'v' ? h.v : w.v, a: a0, b: a0 + br }, feil = veggKrasj(c, ny, valgtVegg) || veggMobel(c, ny); if (feil) return status(feil);
  if (w.t === 'v') w.v = h.v; w.a = a0; w.b = a0 + br; nyStatisk();
}
/* ---------- Bytting: begge legger inn, begge må godta ---------- */
const bEl = document.getElementById('bytte');
function lukkBytte() { clearTimeout(bTid); bytte = null; bEl.hidden = true; }
function npcGodta() { clearTimeout(bTid); bTid = setTimeout(() => { if (bytte) { bytte.okDem = true; visBytte(); fullfor(); } }, 1800); }
function endret() { bytte.okMeg = false; bytte.okDem = false; visBytte(); npcGodta(); }
function aapneBytte(id) {
  const ds = NPCSEKK[id] || (NPCSEKK[id] = { lava: 1, bregne: 1 });
  bytte = { med: id, mitt: {}, deres: {}, kr: 0, okMeg: false, okDem: false }; visBytte(); clearTimeout(bTid); clearTimeout(bTilbud);
  bTilbud = setTimeout(() => { if (!bytte) return; const ids = Object.keys(ds).filter((k) => ds[k] > 0); if (ids.length) bytte.deres[ids[Math.floor(Math.random() * ids.length)]] = 1; endret(); }, 1200);
}
function fullfor() {
  const b = bytte; if (!b || !b.okMeg || !b.okDem) return;
  const ds = NPCSEKK[b.med], navn = FOLK[b.med].navn, liste = (o) => Object.entries(o).filter(([, n]) => n > 0).map(([k, n]) => (kat[k] || vkat[k]).navn + (n > 1 ? ` × ${n}` : ''));
  for (const [k, n] of Object.entries(b.mitt)) { sekk[k] -= n; ds[k] = (ds[k] || 0) + n; }
  for (const [k, n] of Object.entries(b.deres)) { ds[k] -= n; sekk[k] = (sekk[k] || 0) + n; }
  saldo -= b.kr; visSaldo();
  const ga = [...liste(b.mitt), ...(b.kr ? [`${b.kr} vorskroner`] : [])].join(', '), fikk = liste(b.deres).join(', ');
  lukkBytte(); lyd('bytt'); if (innred) visButikk(); visProfil();
  status(`Byttet med ${navn} er gjort. Du ga ${ga || 'ingenting'} og fikk ${fikk || 'ingenting'}.${fikk ? ' Det du fikk ligger i Sekken under «Innred».' : ''}`);
}
function visBytte() {
  const b = bytte; if (!b) return;
  const navn = FOLK[b.med].navn, kl = (k) => `vare${(kat[k] || vkat[k]).sj === 2 ? ' leg' : (kat[k] || vkat[k]).sj === 1 ? ' sj' : ''}`;
  const rad = (o, mine) => Object.entries(o).filter(([, n]) => n > 0).map(([k, n]) => `<button class="${kl(k)}" ${mine ? `data-ut="${k}"` : 'disabled'}>${mini((kat[k] || vkat[k]))}${(kat[k] || vkat[k]).navn}${n > 1 ? ` × ${n}` : ''}${mine ? '<span>Trykk for å ta ut</span>' : ''}</button>`).join('') || '<i>Ingenting</i>';
  const igjen = Object.entries(sekk).map(([k, n]) => [k, n - (b.mitt[k] || 0)]).filter(([k, n]) => n > 0 && !((kat[k] || vkat[k]) || {}).vunnet);
  bEl.innerHTML = `<div class="bboks"><h3>Bytt med ${navn}</h3><p>Legg inn det du vil gi. Du kan også gi noe uten å få noe tilbake. Begge må godta, og endrer noen på tilbudet, må begge godta på nytt.</p>
<div class="bsider"><div class="bside${b.okMeg ? ' ok' : ''}"><b>Du gir</b><span class="bst">${b.okMeg ? 'Godtatt' : 'Ikke godtatt'}</span><div class="kort">${rad(b.mitt, true)}</div><div class="bkr"><button data-kr="-50" aria-label="Færre vorskroner">−</button><span><span class="mynt">V</span> ${b.kr}</span><button data-kr="50" aria-label="Flere vorskroner">+</button></div></div>
<div class="bside${b.okDem ? ' ok' : ''}"><b>${navn} gir</b><span class="bst">${b.okDem ? 'Godtatt' : 'Tenker …'}</span><div class="kort">${rad(b.deres, false)}</div></div></div>
<b>Sekken din</b><div class="kort">${igjen.map(([k, n]) => `<button class="${kl(k)}" data-inn="${k}">${mini((kat[k] || vkat[k]))}${(kat[k] || vkat[k]).navn}<span>Du har ${n}</span></button>`).join('') || '<i>Ikke mer i sekken</i>'}</div>
<div class="bknapper"><button data-b="avbryt">Avbryt</button><button data-b="godta" class="hoved"${b.okMeg ? ' disabled' : ''}>${b.okMeg ? `Venter på ${navn}` : 'Godta byttet'}</button></div></div>`;
  bEl.hidden = false;
}
bEl.addEventListener('click', (e) => {
  const k = e.target.closest('button'), b = bytte; if (!k || !b) return;
  if (k.dataset.inn) { b.mitt[k.dataset.inn] = (b.mitt[k.dataset.inn] || 0) + 1; endret(); }
  else if (k.dataset.ut) { b.mitt[k.dataset.ut]--; endret(); }
  else if (k.dataset.kr) { b.kr = Math.max(0, Math.min(saldo, b.kr + +k.dataset.kr)); endret(); }
  else if (k.dataset.b === 'avbryt') { lukkBytte(); status('Byttet ble avbrutt. Ingenting ble flyttet.'); }
  else if (k.dataset.b === 'godta') { b.okMeg = true; visBytte(); fullfor(); }
});
const oppgang = document.getElementById('oppgang');
function aapneOppgang() {
  if (FEST) return;   /* på fest går ingen ut døra og på besøk andre steder */
  document.getElementById('etasjer').innerHTML = Object.entries(ROM).sort((a, b) => b[1].etg - a[1].etg).map(([id, c]) => `<button data-rom="${id}" class="${id === naa ? 'her' : ''}"><b>${c.etg}</b>${c.navn}<small>${[id === naa ? 'du er her' : id === MITT ? 'ditt rom' : id === VERT ? 'verten' : '', `♥ ${c.liker}`, `${c.besok} besøk`, c.liker === Math.max(...Object.values(ROM).map((x) => x.liker)) ? '★ mest likt' : '', id !== MITT && c.dorL === 'last' ? 'låst' : id !== MITT && c.dorL === 'ringe' ? 'ringeklokke' : ''].filter(Boolean).join(' · ')}</small></button>`).join('');
  oppgang.hidden = false;
}
oppgang.addEventListener('click', (e) => { const k = e.target.closest('button'); oppgang.hidden = true; if (k && k.dataset.rom !== naa) gaaInn(k.dataset.rom); });

const PROF = { tittel: 0, farge: F.gull, motto: 0, hylle: ['kule', 'pokal', 'lava'], dans: [0, 1, 2, 3, 8], dyr: 'hund', dyrEid: { hund: 1 } };
const TITLER = [['Grunnlegger', 1, 'var med fra starten'], ['Nybegynner', 1, 'alle starter her'], ['Skålmester', 1, 'vinn Skålsprinten 5 ganger'], ['Quizkonge', 1, 'vinn Kategorikongen'], ['Innreder', 1, 'sett ut 20 møbler'], ['Samler', 0, 'ha 5 sjeldne ting'], ['Vertskap', 0, 'vær vert for 10 kvelder'], ['Legende', 0, 'nå nivå 25']];
const MERKER = [['Grunnlegger', F.gull, 1, 'var med fra starten, kan aldri fås senere'], ['Første vors', F.mint, 1, 'spill din første kveld'], ['Ti kvelder', F.gul, 1, 'vær med på 10 kvelder'], ['Byttehandel', F.bla, 1, 'gjør et bytte med en annen spiller'], ['Fullt hus', F.rosa, 0, 'ha 8 spillere i rommet ditt'], ['Tre på rad', F.rust, 0, 'vinn tre leker på rad'], ['Storsamler', F.gull, 0, 'ha 10 sjeldne ting']];
const MOTTO = ['Skål!', 'Sist i seng', 'Taper aldri i quiz', 'Bare her for snacksen', 'Kongen av sofaen'];
const merkeS = ([, f, har]) => `<svg viewBox="-17 -17 34 34"><path d="M-7 4l-4 12 6 -3 3 4 2 -9zM7 4l4 12 -6 -3 -3 4 -2 -9z" fill="${har ? F.rod : '#D9D9D9'}" ${st(1.4)}/><circle r="12" cy="-3" fill="${har ? f : '#E9E4DC'}" ${st(1.8)}/>${har ? `<path d="M0 -10.4l2.2 4.6 5 .7 -3.6 3.5 .9 5 -4.5 -2.4 -4.5 2.4 .9 -5 -3.6 -3.5 5 -.7z" fill="#fff" ${st(1.1)}/>` : `<text y="1.4" text-anchor="middle" font-size="12" font-weight="900" fill="#8B8479">?</text>`}</svg>`;
function visProfil() {
  const el = document.getElementById('profil'); if (!el) return;
  const rare = [...Object.values(kat), ...Object.values(vkat)].filter((k) => k.sj === 2).reduce((n, k) => n + harAnt(k.id), 0), har = MERKER.filter((m) => m[2]);
  PROF.hylle = PROF.hylle.map((id) => id && harAnt(id) > 0 ? id : null);
  const hylle = PROF.hylle.map((id, i) => { const k = id && (kat[id] || vkat[id]); return `<button data-pv="${i}" aria-label="Bytt ting på hylleplass ${i + 1}">${k ? mini(k) + k.navn : '<svg viewBox="0 0 10 10"></svg>Tom plass'}</button>`; }).join('');
  el.innerHTML = `<div class="pkort" style="background:${PROF.farge}"><div class="ptopp"><svg id="pfig" viewBox="-38 -132 76 146"></svg><div><div class="pnavn">Deg<span class="pniv">Nivå 7</span></div><div class="ptit">${TITLER[PROF.tittel][0]}</div><div class="pmotto">«${MOTTO[PROF.motto]}»</div><div class="pbar"><i style="width:62%"></i></div><small>620 av 1000 poeng til nivå 8</small></div></div>
<div class="pstat"><div><b>14</b>kvelder</div><div><b>9</b>seire</div><div><b>${rare}</b>sjeldne</div></div><h4>Merker</h4><div class="pmerker">${har.map(merkeS).join('')}</div><h4>Venner</h4><div style="font-weight:700;font-size:14px">${[...VENNER].map((id) => FOLK[id].navn).join(', ') || 'Ingen ennå'}</div><h4>Hylla mi</h4><div class="phylle">${hylle}</div></div>
<div class="valg"><h3>Tittel</h3><div class="chips">${TITLER.map(([n, har2, hvordan], i) => `<button class="chip${PROF.tittel === i ? ' pa' : ''}" data-pt="${i}"${har2 ? '' : ' disabled style="opacity:.55"'} title="${hvordan}">${n}${har2 ? '' : ' · låst'}</button>`).join('')}</div>
<h3>Motto</h3><div class="chips">${MOTTO.map((n, i) => `<button class="chip${PROF.motto === i ? ' pa' : ''}" data-pm="${i}">${n}</button>`).join('')}</div>
<h3>Farge på kortet</h3><div class="chips">${[F.gull, ...VEGGF.slice(0, 7)].map((f) => `<button class="farge${PROF.farge === f ? ' pa' : ''}" style="background:${f}" data-pf="${f}" aria-label="Kortfarge ${f}"></button>`).join('')}</div>
<h3>Dansetrinn</h3><p style="margin:0 0 8px;font-size:14px">De som er markert, bruker du på dansegulvet. Trykk på et trinn for å se det på figuren over. Låste trinn låses opp ved å spille.</p><div class="chips">${DANSER.map(([n, har2, hvordan, pris], i) => `<button class="chip${PROF.dans.includes(i) ? ' pa' : ''}" data-pdans="${i}" title="${hvordan}"${har2 || pris ? '' : ' style="opacity:.6"'}>${n}${har2 ? '' : pris ? ` · kjøp for ${pris}` : ' · låst'}</button>`).join('')}</div>${profMeld ? `<p style="margin:8px 0 0;font-size:14px;font-weight:700">${profMeld}</p>` : ''}
<div class="merkeliste">${DANSER.filter((d) => !d[1]).map((d) => `<div><span><b>${d[0]}</b> <i>${d[2]}</i></span></div>`).join('')}</div>
<h3>Kjæledyr</h3><p style="margin:0 0 8px;font-size:14px">Dyret følger deg fra rom til rom. Trykk på det i rommet for å kose.</p><div class="chips"><button class="chip${PROF.dyr ? '' : ' pa'}" data-pd="">Ingen</button>${Object.entries(DYRDEF).filter(([id, D]) => !D.unik || PROF.dyrEid[id]).map(([id, D]) => `<button class="chip${PROF.dyr === id ? ' pa' : ''}" data-pd="${id}" style="display:inline-flex;align-items:center;gap:6px"><svg viewBox="-32 -52 64 56" width="46" height="40">${dyrTegn(id, false, 0, false, 'staa', 0, 0)}</svg>${D.navn}${PROF.dyrEid[id] ? '' : ` · ${D.pris}`}</button>`).join('')}</div>
<h3>Merker og hvordan du får dem</h3><div class="merkeliste">${MERKER.map((m) => `<div>${merkeS(m)}<span><b>${m[0]}</b> <i>${m[3]}${m[2] ? ' · du har det' : ''}</i></span></div>`).join('')}</div>
<h3>Låste titler</h3><div class="merkeliste">${TITLER.filter((t) => !t[1]).map((t) => `<div><span><b>${t[0]}</b> <i>${t[2]}</i></span></div>`).join('')}</div></div>`;
}
document.getElementById('profil').addEventListener('click', (e) => {
  const k = e.target.closest('button'); if (!k || k.disabled) return; const d = k.dataset;
  if (d.pdans != null) { const i = +d.pdans, D = DANSER[i]; profMeld = '';
    if (!D[1] && D[3]) { if (saldo < D[3]) profMeld = `Du har ikke nok vorskroner til ${D[0]}.`; else { saldo -= D[3]; lyd('kjop'); D[1] = 1; PROF.dans.push(i); visSaldo(); profMeld = `${D[0]} er kjøpt og lagt til.`; } }
    else if (!D[1]) profMeld = `${D[0]} er låst: ${D[2]}. Du ser den på figuren nå.`;
    else if (PROF.dans.includes(i)) { if (PROF.dans.length > 1) PROF.dans = PROF.dans.filter((x) => x !== i); else profMeld = 'Du må ha minst ett dansetrinn.'; }
    else PROF.dans.push(i);
    profDans = { n: i, til: tid + 5 }; meg.dansN = 0; }
  if (d.pd != null) { const id = d.pd; profMeld = '';
    if (id && !PROF.dyrEid[id]) { const D = DYRDEF[id]; if (D.unik) return; if (saldo < D.pris) { status(`Du har ikke nok vorskroner til ${D.navn.toLowerCase()}.`); return; } saldo -= D.pris; lyd('kjop'); PROF.dyrEid[id] = 1; visSaldo(); }
    PROF.dyr = id || null; dyrene = dyrene.filter((x) => x.eier !== meg); if (PROF.dyr) dyrene.push(nyttDyr(PROF.dyr, meg, ...ledigNaer(...rute(meg)))); }
  if (d.pt) PROF.tittel = +d.pt; if (d.pm) PROF.motto = +d.pm; if (d.pf) PROF.farge = d.pf;
  if (d.pv) { const mine = [null, ...[...Object.values(kat), ...Object.values(vkat)].filter((v) => harAnt(v.id) > 0).map((v) => v.id)].filter((id) => id === PROF.hylle[+d.pv] || !PROF.hylle.includes(id) || id === null); PROF.hylle[+d.pv] = mine[(mine.indexOf(PROF.hylle[+d.pv]) + 1) % mine.length]; }
  visProfil();
});
let forrige = performance.now();
function bilde(naaTid) {
  const dt = Math.min(.05, (naaTid - forrige) / 1000); forrige = naaTid; tid += dt;
  if (!innred) { for (const f of folk) flytt(f, dt); for (const d of dyrene) dyrFlytt(d, dt); }
  else if (FEST) for (const f of folk) if (!f.meg) flytt(f, dt);
  musikk(dt);
  if (!innred) { pratTid -= dt; if (pratTid < 0) { pratTid = 7 + Math.random() * 9; const np = folk.filter((f) => !f.meg && !f.styrt && !f.stup && f.liggV == null);   /* ekte spillere sier bare det de selv har sagt */ if (np.length) { const f = np[Math.floor(Math.random() * np.length)]; si(f, FRASER[Math.floor(Math.random() * FRASER.length)]); if (Math.random() < .5 && !f.sti.length) gjor(f, GESTER[Math.floor(Math.random() * GESTER.length)][0]); } } }
  if (!APPHOPP) tegn();
  const pf = null; if (pf) { const dp = profDans && tid < profDans.til ? dansPose(profDans.n, tid) : null; pf.innerHTML = dp ? `<g transform="${dp.tf || ''}">${fig(meg0, dp.retning ?? 0, dp.fase ?? 0, !!dp.gaar, 0, dp.arm)}</g>` : fig(meg0, 0, 0, false, 0); }
  requestAnimationFrame(bilde);
}
MITT = ROM.emil ? 'emil' : VERT; VENNER = new Set([VERT]); GAVER = [{ fra: VERT, id: 'kaktus' }];
Object.entries(ROM).forEach(([id, c], i) => Object.assign(c, { innredere: 'alle', dorL: 'apen', besok: 40 + (i * 37) % 90, liker: 5 + (i * 13) % 30 }));
{ const demo = Object.keys(ROM).find((id) => id !== VERT && id !== MITT && FOLK[id]); if (demo) { ROM[demo].dorL = 'ringe'; ROM[demo].innredere = 'venner'; } }
document.getElementById('prat').innerHTML = '<b>Si:</b>' + FRASER.map((t, i) => `<button class="chip" data-si="${i}">${t}</button>`).join('') + '<b style="margin-left:8px">Gjør:</b>' + GESTER.map(([id, n]) => `<button class="chip" data-gjor="${id}">${n}</button>`).join('');
document.getElementById('prat').addEventListener('click', (e) => { const k = e.target.closest('button'); if (!k || innred) return; if (k.dataset.si) { const t = FRASER[+k.dataset.si]; si(meg, t); lyd('blip'); svarPaa(t); } else { gjor(meg, k.dataset.gjor); if (k.dataset.gjor === 'skaal') lyd('klirr'); } });
document.getElementById('likk').addEventListener('click', () => { const c = ROM[naa]; if (LIKT.has(naa)) { LIKT.delete(naa); c.liker--; } else { LIKT.add(naa); c.liker++; lyd('blip'); status(`Du liker ${c.navn}.`); } visLik(); });
document.getElementById('gave').addEventListener('click', (e) => { if (!e.target.closest('[data-aapne]')) return; const g = GAVER.shift(), k = kat[g.id] || vkat[g.id]; sekk[g.id] = (sekk[g.id] || 0) + 1; lyd('gave'); status(`Gaven fra ${FOLK[g.fra].navn} var ${k.navn}. Den ligger i Sekken.`); visGave(); if (innred) visButikk(); });
document.getElementById('fkort').addEventListener('click', (e) => { const k = e.target.closest('button'); if (!k) { if (e.target.id === 'fkort') { fkort = null; visKort(); } return; } const id = fkort.id, navn = FOLK[id].navn, f = folk.find((x) => x.id === id);
  if (k.dataset.gi) { const t = k.dataset.gi, v = kat[t] || vkat[t]; sekk[t]--; NPCSEKK[id][t] = (NPCSEKK[id][t] || 0) + 1; fkort = null; visKort(); if (f) { si(f, 'Tusen takk!'); gjor(f, 'juble'); } lyd('pling'); status(`Du ga ${v.navn} til ${navn}.`); if (innred) visButikk(); return; }
  const h = k.dataset.fk; if (h === 'lukk') fkort = null; else if (h === 'bytt') { fkort = null; visKort(); return aapneBytte(id); } else if (h === 'gave') fkort.gave = !fkort.gave; else if (h === 'venn') { if (VENNER.has(id)) VENNER.delete(id); else { VENNER.add(id); if (f) { si(f, 'Venner!'); gjor(f, 'vink'); } } visProfil(); }
  visKort(); });
document.getElementById('kort').addEventListener('click', (e) => { const k = e.target.closest('[data-rm="innredere"],[data-rm="dorL"]'); if (!k) return; ROM[naa][k.dataset.rm] = k.dataset.x; visButikk(); });
visGave();
ROM[VERT].dyr = 'katt'; if (ROM.emil) ROM.emil.dyr = 'rev';
document.getElementById('lydk').addEventListener('click', (e) => { lydPaa = !lydPaa; if (lydPaa) { AC = AC || new (window.AudioContext || window.webkitAudioContext)(); AC.resume(); lastLyder(); lyd('pling'); } e.currentTarget.textContent = 'Lyd: ' + (lydPaa ? 'på' : 'av'); });
tegnValg(); visSaldo(); byggRom(VERT, false); visProfil();
document.getElementById('gpakke').innerHTML = GPAKKE.map((id) => { const k = kat[id] || vkat[id]; return `<div class="vare leg">${mini(k)}${k.navn}<span>${(TEMA.find(([t]) => t === typeAv(k)) || [0, 'Pynt'])[1]}</span></div>`; }).join('') + `<div class="vare leg"><svg viewBox="-38 -132 76 146">${fig(Object.assign(klon(), { hatt: { t: 'grunnl', f: F.gull } }), 0, 0, false, 0)}</svg>Grunnleggerkronen<span>På hodet</span></div><div class="vare leg">${merkeS(['', F.gull, 1])}Tittel, merke og gullkort<span>På profilen</span></div>`; status('Figuren din rusler fritt til du trykker. Trykk på en rute for å gå dit.');
requestAnimationFrame(bilde);

/* Appens dør inn til kjernen. Limes bak prototypen av scripts/bygg-etasje.mjs – redigeres her. */
/* ---------- Appens dør inn til kjernen ---------- */
/* Nivået ditt slik serveren har regnet det ut (APP.frem). 0 = ikke lest ennå: da vises ikke noe nivå. */
let FREM = { niva: 0, xp: 0, fra: 0, til: 0, kvelder: 0, seire: 0 };
/* Numrene dine på opplagstingene, fra serveren: { neon: { nr: [12], av: 250 } } */
let OPPLAG = {};
/* Kolleksjonene: siste dag i butikken ({ fest: '2027-03-01' }, fra serveren), og laget/brent per ting ({ dj: [120, 4] }) */
let KOLSLUTT = {}, VARETALL = {};
const utgaar = (k) => { const s = KOLSLUTT[kollAv(k)]; return s ? String(s) : ''; };
const utgatt = (k) => { const s = utgaar(k); return !!s && new Date().toISOString().slice(0, 10) > s; };
const datoTekst = (s) => { const d = new Date(s + 'T12:00:00Z'); return d.getUTCDate() + '. ' + ['januar', 'februar', 'mars', 'april', 'mai', 'juni', 'juli', 'august', 'september', 'oktober', 'november', 'desember'][d.getUTCMonth()]; };
/* Folkene på lekebildene og i «Se en runde» (scripts/lag-lekebilder.mjs leser dem herfra): hver med sitt eget utseende */
const DEMOFOLK = {
  ida: { hud: '#F2C6A0', haar: { t: 'lang', f: '#E8B84A' }, over: { t: 'kjole', f: F.rust }, under: { t: 'shorts', f: F.sort }, sko: { t: 'sko', f: F.sort }, vipper: 1 },
  marius: { hud: '#C68E62', haar: { t: 'kort', f: F.sort }, over: { t: 'skjorte', f: F.bla }, under: { t: 'bukse', f: F.sort }, sko: { t: 'stovler', f: F.brun }, skjegg: 'full' },
  sara: { hud: '#8A5A3A', haar: { t: 'bolle', f: F.sort }, over: { t: 'topp', f: F.gul }, under: { t: 'skjort', f: F.rosa }, sko: { t: 'sko', f: HVIT }, briller: 'briller' },
  emil: { hud: '#E9B58E', haar: { t: 'kort', f: F.brun }, over: { t: 'tee', f: HVIT }, under: { t: 'shorts', f: F.graa }, sko: { t: 'sko', f: HVIT } },
  nora: { hud: '#E9B58E', haar: { t: 'hestehale', f: '#B5651D' }, over: { t: 'hette', f: F.mint }, under: { t: 'bukse', f: F.jeans }, sko: { t: 'sko', f: HVIT }, vipper: 1 },
  jonas: { hud: '#F2C6A0', haar: { t: 'krus', f: '#E8B84A' }, over: { t: 'hawaii', f: F.rosa }, under: { t: 'shorts', f: F.sort }, sko: { t: 'sko', f: HVIT } },
  aksel: { hud: '#5A3A26', haar: { t: 'kortkrus', f: F.sort }, over: { t: 'polo', f: F.gronn }, under: { t: 'bukse', f: F.jeans }, sko: { t: 'sko', f: HVIT }, skjegg: 'stubb' },
  live: { hud: '#F7D7BD', haar: { t: 'bob', f: '#FF9CC2' }, over: { t: 'strikk', f: F.marine }, under: { t: 'skjort', f: F.sort }, sko: { t: 'sko', f: F.sort }, vipper: 1 },
  tobias: { hud: '#C68E62', haar: { t: 'side', f: '#7A4A2A' }, over: { t: 'jakke', f: F.rust }, under: { t: 'bukse', f: F.sort }, sko: { t: 'sko', f: HVIT }, skjegg: 'bart' },
  mia: { hud: '#F2C6A0', haar: { t: 'fletter', f: '#B5651D' }, over: { t: 'singlet', f: F.rosa }, under: { t: 'bukse', f: F.jeans }, sko: { t: 'sko', f: HVIT }, vipper: 1 },
};
/* Møbler tegnes én gang og huskes. De som rører seg, går i appens løkke (APPLOOP): hvert av de APP_N bildene tegnes
   én gang og får sitt eget nummer, så appen bare bytter mellom ferdige bilder når løkka går rundt igjen. */
function APPM(m, deler, lag) {
  const hva = deler.join('|'); let anim = APPANIM[hva];
  if (anim === undefined) { const t0 = tid; tid = 0; const a = lag(); tid = .37; const b = lag(); tid = 1.1; const c = lag(); tid = t0; anim = APPANIM[hva] = a !== b || b !== c; }
  if (m.__n !== hva) {
    if (m.__b) { for (const k in m.__b) delete APPSVG[m.__b[k].id]; } else if (m.__id) delete APPSVG[m.__id];
    m.__n = hva; m.__b = anim ? {} : null;
    if (!anim) { m.__s = lag(); m.__id = APPN++; APPSVG[m.__id] = m.__s; }
  }
  if (!anim) return m.__s;
  APPA = 1;
  const nr = APPNR(); let b = m.__b[nr];
  if (!b) { const t0 = tid; tid = nr * APP_DT; const s = lag(); tid = t0; b = m.__b[nr] = { s, id: APPN++ }; APPSVG[b.id] = s; }
  m.__s = b.s; m.__id = b.id;
  return m.__s;
}
/* Hovedsiden er din egen leilighet, uten andre til stede. De som er i lobbyen, bor i hver sin leilighet du kan besøke. */
/* Appen viser bare det som er ekte: ingen prøveleiligheter, ingen oppdiktede folk, tall, gaver eller vorskroner.
   Prototypens prøvedata blir bare med når testen ber om det (APPDEMO), så bytting og gaver fortsatt kan prøves der. */
const APPLOBBY = globalThis.APPDEMO ? [...ROM[VERT].gjester].filter((id) => id !== MITT) : [];
ROM[MITT].gjester = [];
if (!globalThis.APPDEMO) {
  for (const id of Object.keys(ROM)) if (id !== MITT) delete ROM[id];
  /* Startpakken: et lite rom med noen få gratis møbler */
  Object.assign(ROM[MITT], { navn: 'Leiligheten din', nx: 5, ny: 5, dor: 1, gulv: ['#F6E3C3', '#EED3A8'], gulvF: undefined, gulvM: undefined, vegg: '#BFEFD8', veggM: undefined, vegger: [],
    ting: [T('sofa', 0, 1, 1), T('bord', 2, 2), T('lampe', 0, 4), T('plante', 4, 0)], dyr: null, besok: 0, liker: 0, innredere: 'meg', dorL: 'apen' });
  saldo = 0; for (const k of Object.keys(sekk)) delete sekk[k]; eier.clear();
  Object.assign(meg0, JSON.parse(JSON.stringify(SETT[0][1]))); meg0.navn = 'Du';
  for (const [slot, g] of Object.entries(GARD)) if (!g.bryter) { const t = g.ting.find((x) => x.id === g.les()); if (!t || !harTing(slot, t)) g.sett(meg0, g.ting.find((x) => harTing(slot, x)).id); }
  TITLER.forEach((t, i) => t[1] = i === 1 ? 1 : 0); MERKER.forEach((m) => m[2] = 0); DANSER.forEach((d, i) => { d[1] = i < 2 ? 1 : 0; d[2] = d[2].replace(' · du har den', ''); });
  Object.assign(PROF, { tittel: 1, hylle: [null, null, null], dans: [0, 1], dyr: null, dyrEid: {} });
  VENNER = new Set(); LIKT = new Set(); GAVER = []; visGave(); visSaldo();
}
byggRom(MITT, false);
globalThis.APP = (() => {
  let statisk = '', flatt = '', sv = 0, fv = 0, gardFor = null;
  /* Figurer som ser like ut som sist, får samme nummer – da har appen bildet fra før */
  const figId = new Map(), figNr = (s) => { let id = figId.get(s); if (!id) { id = APPN++; figId.set(s, id); APPSVG[id] = s; } return id; };
  const ren = (o) => JSON.parse(JSON.stringify(o, (k, v) => k.startsWith('__') ? undefined : v));
  const tidere = () => { const naaT = __tidere.filter((q) => q.t <= __klokke); __tidere = __tidere.filter((q) => q.t > __klokke); for (const q of naaT) q.f(); };
  const romrad = ([id, c]) => ({ id, navn: c.navn, eier: c.eier && FOLK[c.eier] ? FOLK[c.eier].navn : '', etg: c.etg, liker: c.liker, besok: c.besok, her: id === naa, dor: c.dorL });
  const falsk = (tag) => ({ closest(sel) { const m = /^\[data-([a-z]+)\]$/.exec(sel); if (!m || !tag) return null; const [hva, verdi] = tag.split(':'); return hva === m[1] ? { dataset: { [hva]: verdi == null ? '1' : verdi } } : null; } });
  const kall = (id, type, e) => { for (const f of (__el[id] && __el[id].__lyttere[type]) || []) f(e); };
  const valgtInfo = (c) => { if (!innred) return null; const vg = c.vegger[valgtVegg], m = c.ting[valgtTing];
    if (valgtVare) { const k = kat[valgtVare] || vkat[valgtVare]; return { t: 'vare', navn: k.navn, hint: `${vkat[valgtVare] ? 'Trykk på en vegg' : 'Trykk på en rute'} for å ${valgtFraSekk ? 'sette den ut' : 'prøve den der'}.` }; }
    if (vg) return { t: 'vegg', navn: vg.t === 'v' ? vkat[vg.k].navn : VNAVN[vg.t] || 'Veggting', prove: vg.prove ? 1 : 0, pris: vg.t === 'v' ? vkat[vg.k].pris : 0 };
    if (m) return { t: 'ting', navn: kat[m.k].navn, prove: m.prove ? 1 : 0, pris: kat[m.k].pris };
    return null; };
  /* Den fremre delen av et møbel noen sitter i (armlenet, kanten) er samme møbel når du trykker */
  const merkeAv = (ref, c) => ref && ref.foran ? merkeAv(ref.foran, c) : ref === meg ? 'meg' : folk.includes(ref) ? 'f:' + ref.id : dyrene.includes(ref) ? 'dyr:' + dyrene.indexOf(ref) : c.ting.includes(ref) ? 'i:' + c.ting.indexOf(ref) : '';
  return {
    /* Ett steg fram i tid (ms). Svaret er bildet som skal tegnes, som JSON. */
    steg(ms) {
      /* Lange steg (når appen tegner sjeldnere fordi alt står stille) deles opp, så tida går like fort */
      let igjen = ms; APPHOPP = 1; while (igjen > 50) { __klokke += 50; tidere(); bilde(__klokke); igjen -= 50; } APPHOPP = 0;
      __klokke += igjen; tidere(); APPA = 0; bilde(__klokke);
      /* Plass til en hel dans-løkke for flere figurer, så bildene kan brukes om igjen */
      if (figId.size > 900) { for (const x of figId.values()) delete APPSVG[x]; figId.clear(); }
      const c = ROM[naa], s = __el.statisk.innerHTML, f = __el.flatt.innerHTML;
      if (s !== statisk) { statisk = s; sv++; } if (f !== flatt) { flatt = f; fv++; }
      const vb = (__el.rom.__attr.viewBox || '0 0 600 500').split(' ').map(Number);
      const ly = APPLYD.splice(0);
      /* me: der figuren din står (føttene), så appen kan følge den når rommet er zoomet inn */
      return JSON.stringify({ vb: [vb[2], vb[3]], s: sv, f: fv, ly, m: __el.merke.innerHTML, k: APPUT.skilt, me: meg ? P(meg.x, meg.y, 0).map(Math.round) : null,
        /* Figurer og dyr: bildet (uten plassen) og plassen for seg, så samme bilde brukes om igjen der figuren står eller går */
        d: APPUT.deler.map((t) => t.s0 ? [1, figNr(t.s0), merkeAv(t.ref, c), t.fl[0], t.fl[1]] : t.ref.__s === t.s ? [0, t.ref.__id, merkeAv(t.ref, c)] : [1, figNr(t.s), merkeAv(t.ref, c)]),
        st: __el.status.textContent, ti: naa === MITT ? 'Leiligheten din' : c.navn, mitt: naa === MITT ? 1 : 0, g: folk.some((x) => x.sti.length || x.navnTil > tid || (x.gest && tid < x.gest.til)) || dyrene.some((x) => x.sti && x.sti.length) ? 1 : 0, a: APPA, op: !__el.oppgang.hidden, ko: fkort ? fkort.id : '', rom: naa, inn: innred ? 1 : 0, by: bytte ? JSON.stringify([bytte.med, bytte.mitt, bytte.deres, bytte.kr, bytte.okMeg, bytte.okDem]) : '', saldo, v: valgtInfo(c), pr: (() => { const l = proveListe(c); return [l.length, l.reduce((n, [, k]) => n + k.pris, 0)]; })(), lik: [c.liker, LIKT.has(naa) ? 1 : 0], gave: GAVER.length ? FOLK[GAVER[0].fra].navn : '' });
    },
    svg(id) { return APPSVG[id] || ''; },
    lag(hva) { return hva === 's' ? statisk : flatt; },
    trykk(x, y, tag) { kall('rom', 'pointerdown', { clientX: x, clientY: y, target: falsk(tag) }); },
    /** Fingeren holdes på rommet: alle navnene står så lenge (paa = true), og glir bort når den slippes */
    alleNavn(paa) { const var0 = alleNavn; alleNavn = !!paa; if (var0 && !alleNavn) for (const f of folk) { f.navnFra = tid - 1; f.navnTil = tid + .4; } return ''; },
    klikk(id, data) {
      const treff = (sel) => sel.split(',').some((d) => { d = d.trim(); if (d === 'button') return true; const m = /^\[data-([a-z]+)(?:="?([^"\]]*)"?)?\]$/.exec(d); return !!m && data[m[1]] != null && (m[2] == null || String(data[m[1]]) === m[2]); });
      kall(id, 'click', { target: { id, dataset: data, closest: (sel) => treff(sel) ? { dataset: data, id: data.id || '' } : null }, currentTarget: __el[id] });
    },
    valg() { return JSON.stringify({ fraser: FRASER, gester: GESTER }); },
    /* Døra: leilighetene til dem i lobbyen først, så noen å utforske */
    besok() { __el.oppgang.hidden = true;
      const andre = Object.entries(ROM).filter(([id]) => id !== MITT), stokk = andre.map((r) => [Math.random(), r]).sort((p, q) => p[0] - q[0]).map((p) => p[1]);
      return JSON.stringify({ hjemme: naa === MITT ? 1 : 0, grupper: [
        { id: 'lobby', navn: 'I lobbyen', tom: 'Ingen i lobbyen har leilighet ennå.', rom: andre.filter(([id]) => APPLOBBY.includes(id)).map(romrad) },
        { id: 'tilf', navn: 'Tilfeldige', tom: '', rom: stokk.slice(0, 5).map(romrad) },
        { id: 'pop', navn: 'Populære', tom: '', rom: [...andre].sort((p, q) => q[1].besok - p[1].besok).slice(0, 5).map(romrad) },
        { id: 'uopp', navn: 'Lite besøkt', tom: '', rom: [...andre].sort((p, q) => p[1].besok - q[1].besok).slice(0, 4).map(romrad) }] }); },
    /* Festen: vertens leilighet med alle som er i rommet. De andre går dit serveren sier (pos), du går selv.
       d: { vertErMeg, vert, vertNavn, romV, rom, folk: [{ id, navn, fig, nokkel, pynt, meg }], pos: { id: [x, y] } } */
    fest(tekst) {
      try {
        const d = JSON.parse(tekst); if (!d || !Array.isArray(d.folk)) return '';
        const andre = d.folk.filter((p) => !p.meg), jeg = d.folk.find((p) => p.meg), pos = d.pos || {};
        /* Nettsiden: gjesten har ingen konto, så figuren er den de valgte da de ble med */
        if (d.gjest && jeg) { Object.assign(meg0, portrettFig(jeg.fig || null, String(jeg.nokkel || jeg.id), jeg.pynt || null)); meg0.navn = String(jeg.navn || '').slice(0, 20) || 'Du'; }
        const nokkel = (d.vertErMeg ? 'meg' : 'v:' + d.vert) + '|' + (d.romV || '');
        for (const p of andre) { const o = portrettFig(p.fig || null, String(p.nokkel || p.id), p.pynt || null); o.navn = String(p.navn || '').slice(0, 20); o.nett = !!p.nett; FOLK['p:' + p.id] = o; }
        const gaa = (f, q) => { const c = ROM[naa], x = Math.max(0, Math.min(c.nx - 1, q[0] | 0)), y = Math.max(0, Math.min(c.ny - 1, q[1] | 0));
          const s = seter.find((z) => z.rute[0] === x && z.rute[1] === y && !(z.opptatt && z.opptatt !== f));
          if (s) { if (s !== f.sete && s !== f.vilSete) gaaTilSete(f, s); }
          else { const her = rute(f); if ((her[0] !== x || her[1] !== y || f.sete) && !gaaTil(f, [x, y])) gaaTil(f, ledigNaer(x, y)); }
          /* Tredje tall: retningen den andre står i (de snudde seg ved å trykke på figuren sin) */
          if (q.length > 2 && !s) f.vilR = (q[2] | 0) & 3; };
        /* Du innreder hjemme: gjestene kommer inn (og går) uten at rommet bygges på nytt, så du mister ikke det du holder på med */
        let ny = !FEST || FEST.nokkel !== nokkel;
        if (ny && d.vertErMeg && innred && naa === MITT) { FEST = { nokkel, vert: meg.id, pos: {}, tv: false, megId: jeg ? String(jeg.id) : '' }; megFri = false; ny = false; }
        if (ny) {
          let id = MITT;
          if (!d.vertErMeg) { id = 'b:fest'; /* verten har ingen leilighet (nettgjest): startleiligheten */
            const r = d.rom && d.rom.nx ? d.rom : { nx: 5, ny: 5, ting: [{ k: 'sofa', x: 0, y: 1, rot: 1 }, { k: 'bord', x: 2, y: 2 }, { k: 'lampe', x: 0, y: 4 }, { k: 'plante', x: 4, y: 0 }] };
            ROM[id] = { eier: '', etg: 0, navn: d.vertNavn ? `Hos ${d.vertNavn}` : 'Festen', nx: Math.min(ROMMAKS, Math.max(5, r.nx | 0)), ny: Math.min(ROMMAKS, Math.max(5, r.ny | 0)), gulv: r.gulv || ['#F6E3C3', '#EED3A8'], gulvF: r.gulvF, gulvM: r.gulvM, vegg: r.vegg || '#BFEFD8', veggM: r.veggM, soner: Array.isArray(r.soner) ? r.soner : [], dor: 1,
              vegger: (r.vegger || []).filter((w) => w.t === 'v' && vkat[w.k]), ting: (r.ting || []).filter((m) => kat[m.k]).map((m) => Object.assign(T(m.k, m.x, m.y, m.rot), m.av ? { av: m.av } : {})), gjester: [], dyr: DYRDEF[r.dyr] ? r.dyr : null, innredere: 'meg', dorL: 'apen', besok: 0, liker: 0 }; }
          if (innred) settModus(false);
          FEST = { nokkel, vert: d.vertErMeg ? meg.id : 'p:' + d.vert, pos: {}, tv: !!d.tv, megId: jeg ? String(jeg.id) : '' };
          ROM[id].gjester = andre.map((p) => 'p:' + p.id); byggRom(id, !d.vertErMeg); ROM[id].gjester = [];
          FEST.vert = d.vertErMeg ? meg.id : 'p:' + d.vert; megFri = false;
          for (const f of folk) { if (f.meg) { const q = jeg && pos[jeg.id]; if (q && d.vertErMeg) { const [x, y] = ledigNaer(q[0] | 0, q[1] | 0); f.x = x; f.y = y; f.sti = []; } continue; }
            f.styrt = true; visNavn(f, 3.5); const q = pos[f.id.slice(2)]; if (q) { const [x, y] = ledigNaer(q[0] | 0, q[1] | 0); f.x = x; f.y = y; gaa(f, q); } }
          /* Du kommer inn døra: gå dit du sto sist, ellers til nærmeste rute ingen andre står på eller er på vei til */
          if (!d.vertErMeg && !d.tv && meg) { const c = ROM[naa], mq = jeg && pos[jeg.id], opptatt = new Set();
            for (const f of folk) if (!f.meg) { opptatt.add(nk(...rute(f))); if (f.sti.length) opptatt.add(nk(...f.sti[f.sti.length - 1])); const q = pos[f.id.slice(2)]; if (q) opptatt.add(nk(q[0] | 0, q[1] | 0)); }
            let best = null, bd = 1e9;
            if (mq && !sperret.has(nk(mq[0] | 0, mq[1] | 0)) && sti([c.dor, 0], [mq[0] | 0, mq[1] | 0])) best = [mq[0] | 0, mq[1] | 0];
            else for (let x = 0; x < c.nx; x++) for (let y = 1; y < c.ny; y++) { const a = Math.abs(x - c.dor) + Math.abs(y - 1); if (a < bd && !sperret.has(nk(x, y)) && !opptatt.has(nk(x, y)) && sti([c.dor, 0], [x, y])) { bd = a; best = [x, y]; } }
            if (best) { meg.sti = []; gaaTil(meg, best); } }
        } else {
          const c = ROM[naa], ider = new Set(andre.map((p) => 'p:' + p.id));
          /* Gikk, eller mistet linja: figuren går ut døra (og forsvinner der). Kan den ikke gå dit, forsvinner den med en gang. */
          for (const f of folk) if (!f.meg && !ider.has(f.id) && !f.gaarUt) { if (fkort && fkort.id === f.id) fkort = null; f.gaarUt = true; f.vilSete = null; f.vilR = null; if (!gaaTil(f, [c.dor, 0])) { f.borte = true; if (f.sete) f.sete.opptatt = null; } }
          folk = folk.filter((f) => f.meg || ider.has(f.id) || (f.gaarUt && !f.borte));
          for (const p of andre) { const id = 'p:' + p.id, q = pos[p.id]; let f = folk.find((x) => x.id === id);
            if (f && f.gaarUt) { f.gaarUt = false; gaa(f, q || ledigNaer(c.dor, 1)); }   /* snudde i døra: kom tilbake */
            else if (!f) {   /* ny gjest: kommer inn døra */
              f = { id, x: c.dor, y: 0, retning: 1, fase: 0, sti: [], vent: 1, styrt: true }; folk.push(f); visNavn(f, 3.5);   /* så alle får hilst */
              gaa(f, q || ledigNaer(c.dor, 1));
            } else if (q && String(q) !== String(FEST.pos[p.id] || '')) gaa(f, q); }
        }
        FEST.pos = JSON.parse(JSON.stringify(pos)); FEST.megNett = !!(jeg && jeg.nett);
        return naa;
      } catch (e) { return ''; }
    },
    /* Noe en i festen har sagt (eller reagert med): snakkeboble over figuren, brutt over opptil fire linjer. */
    festSi(id, tekst, erMeg) { if (!FEST) return; const f = erMeg ? meg : folk.find((x) => x.id === 'p:' + id), t = String(tekst || '').trim(); if (f && t) si(f, t); },
    /* Det du holder på å skrive, står i bobla over figuren din (bare hos deg). skrivSlutt = ferdig eller avbrutt. */
    skriv(tekst) { if (meg) meg.skriver = String(tekst == null ? '' : tekst); },
    skrivSlutt() { if (meg) meg.skriver = null; },
    /* Det som skjer i leken, vist på figurene. type: drikk | bom | pekt | vinner | pall | straff, eller en gest (vink, juble, skaal, klapp, kyss).
       ider (JSON): de det gjelder; for pall er det [vinneren, den som drakk mest]. */
    festHend(type, idTekst, tekst) { if (!FEST) return; let ider = []; try { ider = JSON.parse(idTekst) || []; } catch (e) {}
      const av = (id) => folk.find((x) => x.id === 'p:' + id) || (!FEST.tv && id && FEST.megId === String(id) ? meg : null), mine = ider.map(av).filter(Boolean), andre = folk.filter((f) => !mine.includes(f) && !(FEST.tv && f.meg));
      const lenge = (f, t, sek) => { f.sier = { t, til: tid + sek }; };
      /* Skjermen som kaller kan gi ordene selv («Bom!|Oi!»), f.eks. TV-en som ikke bruker emoji. Uten tekst: de vanlige tegnene. */
      const ord = type === 'straff' ? [] : String(tekst || '').split('|'), o = (i, e) => (ord[i] || '').trim() || e;
      if (type === 'drikk') mine.forEach((f) => { gjor(f, 'skaal', 3); si(f, o(0, '🍺')); });
      else if (type === 'bom') { mine.forEach((f) => si(f, o(0, '💥'))); andre.forEach((f) => si(f, o(1, '😱'))); }
      else if (type === 'pekt') mine.forEach((f) => si(f, o(0, '😳')));
      else if (type === 'vinner') { mine.forEach((f) => { gjor(f, 'juble', 4); si(f, o(0, '🏆')); }); andre.forEach((f) => gjor(f, 'klapp', 3)); }
      else if (type === 'pall') { const v = av(ider[0]), t = av(ider[1]); if (v) { gjor(v, 'juble', 60); lenge(v, o(0, '🏆'), 60); } if (t && t !== v) lenge(t, o(1, '😵'), 20); folk.filter((f) => f !== v && f !== t && !(FEST.tv && f.meg)).forEach((f) => gjor(f, 'klapp', 4)); }
      else if (type === 'straff') mine.forEach((f) => { gjor(f, 'skaal', 3); const k = [...String(tekst || '🍺').trim()]; si(f, k.length > 22 ? k.slice(0, 21).join('') + '…' : k.join('')); });
      else if (GESTER.some((g) => g[0] === type)) mine.forEach((f) => gjor(f, type)); },
    /* Leken stiller figurene opp i rommet, likt på alle skjermer (din egen figur også).
       'rundt': [[den det gjelder, de som går bort til hen …], …] – Pekeleken: du går bort til den du pekte på.
       'sider': [[venstre gruppe …], [høyre gruppe …]] – Jeg har aldri: rommet deler seg i to. */
    festStill(type, tekst) { if (!FEST) return; let g = []; try { g = JSON.parse(tekst) || []; } catch (e) {} if (!Array.isArray(g)) return;
      const c = ROM[naa], av = (id) => folk.find((x) => x.id === 'p:' + id) || (!FEST.tv && id && FEST.megId === String(id) ? meg : null), tatt = new Set();
      const send = (f, x, y) => { if (!f) return; const kl = (v, n) => Math.max(0, Math.min(n - 1, Math.round(v)));
        let q = ledigNaer(kl(x, c.nx), kl(y, c.ny));
        for (let r = 1; tatt.has(nk(q[0], q[1])) && r < 6; r++) q = ledigNaer(kl(x + (r % 2 ? r : -r), c.nx), kl(y + (r % 3 ? -r : r), c.ny));
        tatt.add(nk(q[0], q[1])); if (rute(f)[0] !== q[0] || rute(f)[1] !== q[1]) gaaTil(f, q); };
      const RING = [[1, 0], [0, 1], [-1, 0], [0, -1], [1, 1], [-1, 1], [1, -1], [-1, -1], [2, 0], [0, 2], [-2, 0], [0, -2]];
      if (type === 'rundt') for (const rad of g) { const m = av(rad && rad[0]); if (!m) continue; const [mx, my] = rute(m); tatt.add(nk(mx, my));
        rad.slice(1).map(av).filter((f) => f && f !== m).forEach((f, i) => { const o = RING[i % RING.length]; send(f, mx + o[0], my + o[1]); }); }
      else if (type === 'sider') { const SPRE = [[0, 0], [1, 0], [0, -1], [1, -1], [2, 0], [0, -2], [2, -1], [1, -2]];
        (g[0] || []).map(av).filter(Boolean).forEach((f, i) => { const o = SPRE[i % SPRE.length]; send(f, 1 + o[0], c.ny - 2 + o[1]); });
        (g[1] || []).map(av).filter(Boolean).forEach((f, i) => { const o = SPRE[i % SPRE.length]; send(f, c.nx - 2 - o[0], 1 - o[1]); }); } },
    /* Ruta du er på vei til (eller står på) – appen sender den til de andre */
    /* medR: når du står stille, kommer retningen med som tredje tall, så de andre ser det når du snur deg */
    festMaal(medR) { if (!FEST || !meg) return ''; const s = meg.vilSete || meg.sete, t = s ? s.rute : meg.sti.length ? meg.sti[meg.sti.length - 1] : rute(meg);
      const stille = !s && !meg.sti.length && !meg.ov && !meg.tp;
      return JSON.stringify(medR && stille ? [t[0] | 0, t[1] | 0, meg.retning & 3] : [t[0] | 0, t[1] | 0]); },
    /* Festen er over (eller du gikk): hjem til din egen leilighet, alene */
    festSlutt() { if (!FEST) return; const myk = innred && naa === MITT; FEST = null;
      if (myk) { for (const f of folk) if (!f.meg && f.sete) f.sete.opptatt = null; folk = folk.filter((f) => f.meg); if (fkort && String(fkort.id).startsWith('p:')) fkort = null; } for (const id of Object.keys(FOLK)) if (id.startsWith('p:')) delete FOLK[id]; for (const id of Object.keys(ROM)) if (id.startsWith('b:')) delete ROM[id];
      ROM[MITT].gjester = []; megFri = true; if (myk) return; if (innred) settModus(false); byggRom(MITT, false); },
    hjem() { if (naa !== MITT) { if (innred) settModus(false); byggRom(MITT, false); } for (const id of Object.keys(ROM)) if (id.startsWith('b:')) delete ROM[id]; },
    gaaInn(id) { if (id !== naa) gaaInn(id); },
    kort() { if (!fkort) return ''; const id = fkort.id;
      /* Ekte folk (p:…): kortet viser det serveren sendte med figuren (fig.prof) – ellers bare navn og figur, aldri noe oppdiktet */
      const e = id.startsWith('p:') ? FOLK[id].prof || {} : null;
      const p = e ? { tittel: e.n && TITLER[e.t] ? TITLER[e.t][0] : '', niva: e.n | 0, motto: e.n && MOTTO[e.m] ? MOTTO[e.m] : '', farge: figurFarge(e.f) || '#FFE3A3', merker: (Array.isArray(e.k) ? e.k : []).filter((i) => MERKER[i]) } : NPROF[id] || NPROF.emil;
      return JSON.stringify({ id, navn: FOLK[id].navn, tittel: p.tittel, niva: p.niva, motto: p.motto, farge: p.farge, venn: VENNER.has(id), figur: fig(FOLK[id], 0, 0, false, 0),
      merker: p.merker.map((i) => [MERKER[i][0], MERKER[i][1]]), hylle: Object.keys(NPCSEKK[id] || {}).filter((k) => NPCSEKK[id][k] > 0 && (kat[k] || vkat[k])).slice(0, 3).map((k) => ({ id: k, navn: (kat[k] || vkat[k]).navn })),
      gaver: Object.keys(sekk).filter((k) => sekk[k] > 0 && (kat[k] || vkat[k]) && !(kat[k] || vkat[k]).vunnet && !(kat[k] || vkat[k]).grunnl).map((k) => ({ id: k, navn: (kat[k] || vkat[k]).navn, n: sekk[k] })) }); },
    /* Bytting: begge legger inn, begge må godta */
    bytte() { const bt = bytte; if (!bt) return ''; const rad = (o) => Object.entries(o).filter(([, n]) => n > 0).map(([k, n]) => ({ id: k, navn: (kat[k] || vkat[k]).navn, n }));
      return JSON.stringify({ med: bt.med, navn: FOLK[bt.med].navn, mitt: rad(bt.mitt), deres: rad(bt.deres), kr: bt.kr, okMeg: bt.okMeg ? 1 : 0, okDem: bt.okDem ? 1 : 0, saldo,
        sekk: Object.entries(sekk).map(([k, n]) => [k, n - (bt.mitt[k] || 0)]).filter(([k, n]) => n > 0 && (kat[k] || vkat[k]) && !(kat[k] || vkat[k]).vunnet).map(([k, n]) => ({ id: k, navn: (kat[k] || vkat[k]).navn, n })) }); },
    /* Nivå, merker og titler fra serveren (den teller leker, seire og kvelder): { niva, xp, fra, til, kvelder, seire, titler: [plass], merker: [plass] } */
    frem(tekst) { try { const d = JSON.parse(tekst); if (!d || !d.niva) return;
      FREM = { niva: d.niva | 0, xp: d.xp | 0, fra: d.fra | 0, til: d.til | 0, kvelder: d.kvelder | 0, seire: d.seire | 0 };
      OPPLAG = d.opplag && typeof d.opplag === 'object' ? d.opplag : {};
      TITLER.forEach((t, i) => t[1] = (d.titler || []).includes(i) ? 1 : 0); MERKER.forEach((m, i) => m[2] = (d.merker || []).includes(i) ? 1 : 0);
      if (!TITLER[PROF.tittel] || !TITLER[PROF.tittel][1]) PROF.tittel = 1; } catch (e) {} },
    /* Din egen profil */
    profil() { const alle = [...Object.values(kat), ...Object.values(vkat)], rare = alle.filter((k) => k.sj === 2).reduce((n, k) => n + harAnt(k.id), 0);
      PROF.hylle = PROF.hylle.map((id) => id && harAnt(id) > 0 ? id : null);
      return JSON.stringify({ tittel: PROF.tittel, titler: TITLER.map(([n, har, hvordan]) => [n, har ? 1 : 0, hvordan]), motto: PROF.motto, mottoer: MOTTO, farge: PROF.farge, farger: [F.gull, ...VEGGF.slice(0, 7)],
        niva: globalThis.APPDEMO ? 7 : FREM.niva, poeng: globalThis.APPDEMO ? '620 av 1000 poeng til nivå 8' : FREM.niva ? `${FREM.xp - FREM.fra} av ${FREM.til - FREM.fra} poeng til nivå ${FREM.niva + 1}` : '',
        del: globalThis.APPDEMO ? .62 : FREM.til > FREM.fra ? Math.max(0, Math.min(1, (FREM.xp - FREM.fra) / (FREM.til - FREM.fra))) : 0, stat: globalThis.APPDEMO ? [14, 9, rare] : [FREM.kvelder, FREM.seire, rare], merker: MERKER.map((m) => [m[0], m[1], m[2] ? 1 : 0, m[3]]), venner: [...VENNER].map((id) => FOLK[id].navn),
        hylle: PROF.hylle.map((id) => id ? { id, navn: (kat[id] || vkat[id]).navn } : null), dans: DANSER.map(([n, har, hvordan, pris], i) => [n, har ? 1 : 0, hvordan, pris || 0, PROF.dans.includes(i) ? 1 : 0]),
        dyr: Object.entries(DYRDEF).filter(([id, D]) => !D.unik || PROF.dyrEid[id]).map(([id, D]) => ({ id, navn: D.navn, pris: D.pris || 0, eid: PROF.dyrEid[id] ? 1 : 0, valgt: PROF.dyr === id ? 1 : 0 })), melding: profMeld, saldo, figur: fig(FOLK[meg.id], 0, 0, false, 0) }); },
    kortValg(h) { if (fkort) APP.klikk('fkort', { fk: h }); },
    /* Innredning */
    innred(paa) { settModus(!!paa); return innred ? '1' : ''; },
    katalog(f, st, sok) {
      if (f && f !== fane) { fane = f; valgtVare = null; visValgt(); }
      stil = st || ''; sokT = (sok || '').trim().toLowerCase();
      const c = ROM[naa], alleV = [...Object.values(kat), ...Object.values(vkat)], rare = alleV.filter((k) => k.sj === 2), iSekk = Object.values(sekk).reduce((a, b) => a + b, 0);
      /* Hvordan den sjeldne tingen fås (reglene ligger på serveren: SJELDNE i src/lib/fremgang.js) */
      const KRAV = { gteppe: 'grunnlegger', gplakett: 'grunnlegger, 10 kvelder', gneon: 'grunnlegger, 50 kvelder', vinnerpokal: '25 seire', pokal: '100 seire', krone: '7 seire på rad',
        kule: '50 kvelder', gstatue: '150 kvelder', gullplate: 'vert 50 kvelder', drage: 'nivå 30', drageh: 'nivå 40' };
      const varer = sokT ? alleV.filter((k) => k.sj < 2 && !utgatt(k) && k.navn.toLowerCase().includes(sokT)) : fane === 'rom' ? [] : fane === 'sekk' ? Object.keys(sekk).filter((id) => sekk[id] > 0).map((id) => kat[id] || vkat[id]) : fane === 'rar' ? [...rare.filter((k) => harAnt(k.id) > 0), ...rare.filter((k) => harAnt(k.id) <= 0 && KRAV[k.id])] : alleV.filter((k) => k.sj < 2 && !utgatt(k) && (fane === 'ny' ? k.ny : typeAv(k) === fane) && (!stil || k.tema === stil));
      /* Kolleksjonsting: når den går ut av butikken, og hvor mange som finnes */
      const kolTekst = (k) => { const s = utgaar(k); return s && !utgatt(k) ? ' · utgår ' + datoTekst(s) : ''; };
      const tallTekst = (k) => { const t = kollAv(k) && VARETALL[k.id]; return t ? ` Laget: ${t[0]}. Finnes nå: ${Math.max(0, t[0] - t[1])}.` : ''; };
      const nrTekst = (id) => { const o = OPPLAG[id]; return o && Array.isArray(o.nr) && o.nr.length ? 'nr. ' + o.nr.join(', ') + ' av ' + o.av : ''; };
      const under = (k) => fane === 'rar' && !sokT && harAnt(k.id) <= 0 ? 'Fås ved: ' + KRAV[k.id] : fane === 'rar' && !sokT ? `Du har ${harAnt(k.id)}${KRAV[k.id] ? ' · ' + KRAV[k.id] : ''}${nrTekst(k.id) ? ' · ' + nrTekst(k.id) : ''}` : fane === 'sekk' && !sokT ? `Du har ${sekk[k.id]} · settes ut gratis` : k.sj === 2 ? 'Spesialutgave' : `${k.pris} vorskroner${k.sj === 1 ? ' · sjelden' : ''}${kolTekst(k)}${sekk[k.id] > 0 ? ' · har ' + sekk[k.id] + ' i Sekken' : ''}`;
      const vk = valgtVare && (kat[valgtVare] || vkat[valgtVare]), cs = valgtSone ? soneStil(c, ...valgtSone) : grunnStil(c), g0 = cs.g0;
      return JSON.stringify({ fane, stil, faner: TEMA.map(([id, n]) => [id, id === 'sekk' ? `${n} (${iSekk})` : n]), stiler: ['rar', 'sekk', 'rom'].includes(fane) || sokT ? [] : STIL,
        varer: varer.map((k) => ({ id: k.id, navn: k.navn, under: under(k), sj: k.sj, ny: k.ny ? 1 : 0, valgt: valgtVare === k.id ? 1 : 0, laast: fane === 'rar' && !sokT && harAnt(k.id) <= 0 ? 1 : 0 })),
        info: sokT ? `${varer.length} treff på «${sokT}» i hele katalogen.` : fane === 'rar' ? `Du har ${varer.filter((k) => harAnt(k.id) > 0).length} av ${rare.length} sjeldne ting. De kan ikke kjøpes, men de kan byttes og gis bort. De nedtonede får du når du når milepælen; resten er hemmelige.` : fane === 'sekk' && !varer.length ? 'Sekken er tom. Alt du kjøper, tar ned eller bytter til deg havner her.' : '',
        vis: vk ? { id: vk.id, navn: vk.navn, tekst: `${vk.vegg ? `Henger på veggen, ${vk.w} ${vk.w === 1 ? 'rute' : 'ruter'} bred` : `${vk.w} × ${vk.d} ruter`}. Du har ${harAnt(vk.id)}, og ${sekk[vk.id] || 0} av dem ligger i Sekken.${kollAv(vk) ? ` Fra kolleksjonen ${KOLL[vk.tema]}${utgatt(vk) ? ', som er gått ut av butikken' : utgaar(vk) ? `, i butikken til ${datoTekst(utgaar(vk))}` : ''}.` : ''}${tallTekst(vk)}`, pris: vk.sj === 2 || utgatt(vk) ? 0 : vk.pris } : null,
        rom: fane === 'rom' && !sokT ? { nx: c.nx, ny: c.ny, maks: ROMMAKS, utv: utvPris(c), vegg: cs.vegg, veggF: VEGGF, veggM: cs.veggM || 'ens', veggMV: VEGGM, gulv: g0, gulvF: GULVF, gulvM: cs.gulvM || 'rute', gulvMV: GULVM, sone: valgtSone ? 'rom' : SONEANT > 1 ? 'kan' : '', mitt: naa === MITT ? 1 : 0, innredere: c.innredere, dorL: c.dorL } : null });
    },
    /* Garderoben: figuren din, plaggene i fanen og det du prøver uten å eie */
    garderobe(f) { if (f) gfane = f; if (!gardFor) gardFor = klon();
      const g = GARD[gfane], sv = (o) => fig(o, 0, 0, false, 0), mangler = iBruk().filter(([slot, t]) => !harTing(slot, t)), kjop = mangler.filter(([, t]) => t.sj < 2);
      const kort = !g ? SETT.map(([n, sett], i) => ({ id: String(i), navn: n, under: 'Prøv på', sj: 0, paa: 0, svg: sv(Object.assign(klon(), JSON.parse(JSON.stringify(sett)))) }))
        : g.ting.map((t) => { const o = klon(); if (g.bryter) o[t.id] = true; else g.sett(o, t.id); const paa = g.bryter ? g.les(t.id) : g.les() === t.id;
          return { id: t.id, navn: t.navn, under: g.bryter ? (paa ? 'På' : 'Av') : harTing(gfane, t) ? 'Har' : t.sj === 2 ? 'Spesialutgave' : `${t.pris} vorskroner`, sj: t.sj, paa: paa ? 1 : 0, svg: sv(o) }; });
      return JSON.stringify({ fane: gfane, faner: [...Object.entries(GARD).map(([id, x]) => [id, x.navn]), ['sett', 'Hele antrekk']], vb: (g ? g.vb : HEL).split(' ').map(Number), kort,
        note: !g ? 'Et helt antrekk bytter klær, sko, hatt, briller og halspynt på én gang. Håret og ansiktet beholder du.' : gfane === 'under' && meg0.over.t === 'kjole' ? 'Kjolen dekker underdelen. Bytt overdel for å se den.' : '',
        farger: g && g.farger && !(g.ufarget && g.ufarget[g.les()]) ? { navn: g.fargenavn || 'Farge', liste: g.farger[0], valgt: g.farger[1]() } : null,
        paa: iBruk().map(([slot, t]) => ({ id: slot, hva: GARD[slot].navn, navn: t.navn })), kjop: kjop.map(([, t]) => t.navn), sum: kjop.reduce((a, [, t]) => a + t.pris, 0),
        laast: mangler.filter(([, t]) => t.sj === 2).map(([, t]) => t.navn), saldo, figur: fig(meg0, speilRetn, 0, false, 0) }); },
    gardValg(d) { if (d.tilf) APP.klikk('gTilf', {}); else if (d.snu) speilRetn = (speilRetn + 1) % 4; else APP.klikk('skap', d); },
    /* Garderoben lukkes: det du prøvde uten å kjøpe, byttes tilbake til det du hadde på */
    gardFerdig() { if (gardFor) for (const [slot, t] of iBruk()) if (!harTing(slot, t)) meg0[slot] = gardFor[slot] == null ? gardFor[slot] : JSON.parse(JSON.stringify(gardFor[slot])); gardFor = null; speilRetn = 0; },
    /* Navnet ditt, slik det står over figuren */
    navn(n) { meg0.navn = String(n || '').trim().slice(0, 20) || 'Du'; },
    figur() { return fig(meg0, 0, 0, false, 0); },
    /* Nettsiden: gjestens figur (valgt i figurvelgeren) i startleiligheten */
    gjest(fj, nokkel, pj) { try { const les = (t) => { try { return t ? JSON.parse(t) : null; } catch (e) { return null; } }; Object.assign(meg0, portrettFig(les(fj), String(nokkel || 'gjest'), les(pj))); } catch (e) {} },
    /* En hvilken som helst spiller, til lobbyen og spillene (appen klipper ut hode og overkropp).
       fj: figuren rommet sendte (JSON) eller '' – da en fast figur ut fra nøkkelen, lik hver gang (pj: gjestens valg fra nettsiden). ut: '' | 'oi' | 'flat' */
    portrett(fj, nokkel, ut, pj) {
      try {
        const les = (t) => { try { return t ? JSON.parse(t) : null; } catch (e) { return null; } };
        return fig(portrettFig(les(fj), nokkel, les(pj)), 0, 0, false, 0, ut ? { ut: String(ut) } : null);
      } catch (e) { return ''; }
    },
    /* «Se en runde» i lekvelgeren: en av DEMOFOLK i en positur. r: 0 mot høyre, 1 mot venstre. pj: positur som JSON ({ h, ut, ting }) */
    demo(navn, r, pj) {
      try { const o = DEMOFOLK[navn]; return o ? fig(JSON.parse(JSON.stringify(o)), r | 0, 0, false, 0, pj ? JSON.parse(pj) : null) : ''; } catch (e) { return ''; }
    },
    /* Alt som er ditt, som tekst appen lagrer på telefonen – og leser inn igjen ved start */
    lagre() { const c = ROM[MITT]; APP.gardFerdig();
      return JSON.stringify({ v: 1, fig: meg0, eier: [...eier], saldo, sekk, prof: PROF, dans: DANSER.map((x) => x[1] ? 1 : 0), venner: [...VENNER], gaver: GAVER,
        rom: ren({ nx: c.nx, ny: c.ny, utv: c.utv || 0, vegg: c.vegg, veggM: c.veggM, gulv: c.gulv, gulvF: c.gulvF, gulvM: c.gulvM, soner: c.soner || [], innredere: c.innredere, dorL: c.dorL, ting: c.ting.filter((m) => !m.prove).map((m) => ({ k: m.k, x: m.x, y: m.y, rot: m.rot, av: m.av })), vegger: c.vegger.filter((w) => !w.prove) }) }); },
    /* Leser inn leiligheten: fra telefonen (det lagre() ga) eller fra serveren, som eier saldoen, skapet og Sekken */
    last(tekst) { let ok = '';
      try { const d = JSON.parse(tekst); if (d && d.v === 1) {
        if (d.fig) { const navn = meg0.navn; Object.assign(meg0, d.fig); meg0.navn = navn; }
        eier.clear(); (d.eier || []).forEach((x) => eier.add(x)); saldo = d.saldo | 0; for (const k of Object.keys(sekk)) delete sekk[k]; Object.assign(sekk, d.ny ? {} : d.sekk || {});   /* helt ny konto: startmøblene står alt ute i rommet */
        if (d.prof) Object.assign(PROF, d.prof); if (d.dyrEid) PROF.dyrEid = d.dyrEid; if (!PROF.dyrEid) PROF.dyrEid = {};
        (d.dans || []).forEach((har, i) => { if (har && DANSER[i]) DANSER[i][1] = 1; }); if (d.frem) APP.frem(JSON.stringify(d.frem)); VENNER = new Set(d.venner || []); GAVER = (d.gaver || []).filter((x) => FOLK[x.fra] && (kat[x.id] || vkat[x.id]));
        if (d.kol && typeof d.kol === 'object') KOLSLUTT = d.kol; if (d.vare && typeof d.vare === 'object') VARETALL = d.vare;
        if (d.rom) { const r = d.rom; if (r.utv == null) r.utv = Math.max(0, r.nx + r.ny - 10);
          r.ting = (r.ting || []).filter((m) => kat[m.k]).map((m) => Object.assign(T(m.k, m.x, m.y, m.rot), m.av ? { av: m.av } : {})); r.vegger = (r.vegger || []).filter((w) => w.t !== 'v' || vkat[w.k]);
          Object.assign(ROM[MITT], { veggM: undefined, gulvM: undefined, gulvF: undefined, soner: [] }, r); }
        ok = '1'; } } catch (e) { ok = ''; }
      for (const id of Object.keys(ROM)) if (id.startsWith('b:')) delete ROM[id];
      if (innred) settModus(false); visSaldo(); visGave(); byggRom(MITT, false); return ok; },
    /* På besøk: en annens leilighet slik serveren ga den. Du kan se og gå rundt, ikke innrede. */
    besokRom(tekst) {
      try { const d = JSON.parse(tekst), r = d && d.rom; if (!r || !d.pid) return ''; const id = 'b:' + d.pid;
        ROM[id] = { eier: '', etg: 0, navn: d.navn ? `Hos ${d.navn}` : 'På besøk', nx: Math.min(ROMMAKS, Math.max(5, r.nx | 0)), ny: Math.min(ROMMAKS, Math.max(5, r.ny | 0)), gulv: r.gulv || ['#F6E3C3', '#EED3A8'], gulvF: r.gulvF, gulvM: r.gulvM, vegg: r.vegg || '#BFEFD8', veggM: r.veggM, soner: Array.isArray(r.soner) ? r.soner : [], dor: 1,
          vegger: (r.vegger || []).filter((w) => w.t === 'v' && vkat[w.k]), ting: (r.ting || []).filter((m) => kat[m.k]).map((m) => Object.assign(T(m.k, m.x, m.y, m.rot), m.av ? { av: m.av } : {})), gjester: [],
          dyr: d.prof && DYRDEF[d.prof.dyr] ? d.prof.dyr : null, innredere: 'meg', dorL: 'apen', besok: d.besok | 0, liker: d.liker | 0 };
        if (d.likt) LIKT.add(id); else LIKT.delete(id);
        if (innred) settModus(false); byggRom(id, true); return id; } catch (e) { return ''; } },
    /* Serverens tall for liker i leiligheten du er i */
    settLik(liker, likt) { const c = ROM[naa]; if (!c || naa === MITT) return; c.liker = liker | 0; if (likt) LIKT.add(naa); else LIKT.delete(naa); visLik(); },
    mini(id) { const k = kat[id] || vkat[id]; if (!k) return ''; const m = /viewBox="([^"]*)">([^]*)<\/svg>$/.exec(mini(k)); return m ? JSON.stringify({ vb: m[1].split(' ').map(Number), svg: m[2] }) : ''; },
  };
})();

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
