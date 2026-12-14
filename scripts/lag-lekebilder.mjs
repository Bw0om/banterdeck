// Lager bildene til drikkelekene (480x252 SVG, vises i 240x126-forhold): små scener med de ekte figurene fra
// leiligheten. Figurene tegnes av appens egen kjerne (ios/App/App/Etasje/motor.js), så hår, klær, strek og
// skygge er de samme som i rommet. Scenen er tett på: figurene står bak et bord i forgrunnen, beskåret ved knærne.
// Ingen tekst (bildene vises også som <img> og PNG, der skriften ikke finnes).
// «Hold inne»-bevegelsene i stua.css styres av data-a på delene (kopp, kort, terning …) – alltid på en indre
// <g> uten transform, så CSS-animasjonen ikke overstyrer plasseringen.
//
// Kjør fra prosjektmappa:  node scripts/lag-lekebilder.mjs   (og så node scripts/bygg-leker.mjs for appens PNG-er)
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const ROT = join(dirname(fileURLToPath(import.meta.url)), '..');
const UT_LEK = join(ROT, 'public', 'illustrasjoner', 'lek');
const UT_MOTIV = join(ROT, 'public', 'illustrasjoner');
mkdirSync(UT_LEK, { recursive: true });

/* ---------- kjernen: figurene ---------- */
const ctx = vm.createContext({ console, APPDEMO: 1 });
vm.runInContext(readFileSync(join(ROT, 'ios', 'App', 'App', 'Etasje', 'motor.js'), 'utf8'), ctx, { filename: 'motor.js' });
const K = (x) => vm.runInContext(x, ctx);
const F = K('F'), B = K('B'), HVIT = K('HVIT');
const mork = (h, k = .72) => K(`mork(${JSON.stringify(h)}, ${k})`);
const st = (w = 2.3) => `stroke="${B}" stroke-width="${w}" stroke-linejoin="round" stroke-linecap="round"`;
const tone = (d, o = .16) => `<path d="${d}" fill="${B}" opacity="${o}"/>`;

// Folkene: hver med sitt eget utseende, så ingen to bilder ser like ut. Plagg settes som i garderoben.
const P = {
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
/** En figur fra kjernen. x = midten, i verdensenheter; føttene står under bildekanten (beskåret ved knærne).
    r: 0 mot deg mot høyre, 1 mot deg mot venstre, 2/3 ryggen til. ekstra: plagg som legges oppå (hatt, briller, hals). */
function fig(navn, x, r = 0, pose = null, ekstra = null, y = FOT) {
  const o = { ...P[navn], ...(ekstra || {}) };
  const svg = K(`fig(${JSON.stringify(o)}, ${r}, 0, false, 0, ${JSON.stringify(pose)})`);
  return `<g transform="translate(${x} ${y})"><g data-a="figur">${svg}</g></g>`;
}

/* ---------- verden: 210 x 110 enheter, skalert opp til 480 x 252 ---------- */
const Z = 480 / 210, H = 252 / Z, FOT = 128, BORD = 100;
const del = (navn, x, y, innhold, s = 1, rot = 0) =>
  `<g transform="translate(${x} ${y})${rot ? ` rotate(${rot})` : ''}${s !== 1 ? ` scale(${s})` : ''}"><g data-a="${navn}">${innhold}</g></g>`;

/* Bordet i forgrunnen: plata går over hele bredden (eller fra a til b), med en mørkere forkant */
const bord = (f = F.eik, a = -4, b = 214, y = BORD) =>
  `<path d="M${a + 6} ${y - 6}H${b - 6}L${b} ${y}V${y + 7}H${a}V${y}Z" fill="${f}" ${st()}/><path d="M${a} ${y}H${b}" ${st(1.6)}/>` +
  `<path d="M${a} ${y + 1.2}H${b}V${y + 7}H${a}z" fill="${B}" opacity=".18"/><path d="M${a + 8} ${y - 4}H${b - 8}" stroke="#fff" stroke-opacity=".35" stroke-width="1.4"/>` +
  `<rect x="${a}" y="${y + 7}" width="${b - a}" height="${H - y}" fill="${mork(f, .55)}"/><path d="M${a} ${y + 7}H${b}" ${st(1.6)}/>`;
/* Gulvet når det ikke er bord: en lysere stripe nederst */
const gulv = (bg) => `<rect x="-2" y="${H - 14}" width="214" height="16" fill="${mork(bg, 1.12)}"/><path d="M-2 ${H - 14}H212" ${st(1.4)} opacity=".35"/>`;

/* ---------- ting, tegnet med kjernens strek og flate skygge (sentrert, bunnen i y = 0) ---------- */
const T = {
  kopp: (f = F.rust) => `<path d="M-5 -12h10l-1.5 12h-7z" fill="${f}" ${st(1.5)}/><path d="M-5 -12h10" stroke="#fff" stroke-width="2"/><path d="M-5 -12h10" ${st(1.5)}/>${tone('M-3.6 -9.6h2.2l-.6 8.4h-1.2z')}`,
  koppSnudd: (f = F.rust) => `<path d="M-5 0h10l-1.5 -12h-7z" fill="${f}" ${st(1.5)}/><path d="M-5 0h10" stroke="#fff" stroke-width="2"/><path d="M-5 0h10" ${st(1.5)}/>`,
  glass: (f = F.gul, h = 9) => `<path d="M-3.6 ${-h}h7.2l-.8 ${h}h-5.6z" fill="#fff" fill-opacity=".55" ${st(1.3)}/><path d="M-3.3 ${-h * .62}h6.6l-.55 ${h * .62 - .4}h-5.5z" fill="${f}"/><path d="M-3.6 ${-h}h7.2l-.8 ${h}h-5.6z" fill="none" ${st(1.3)}/>`,
  shot: (f = F.rust) => `<path d="M-2.6 -6h5.2l-.6 6h-4z" fill="#fff" fill-opacity=".55" ${st(1.2)}/><path d="M-2.4 -3.6h4.8l-.4 3.3h-4z" fill="${f}"/>`,
  flaske: (f = F.flaske, e = F.gul) => `<path d="M-1.6 -22h3.2v5q3.4 1.6 3.4 5.2V0h-10V-11.8q0-3.6 3.4-5.2z" fill="${f}" ${st(1.4)}/><rect x="-4.2" y="-10" width="8.4" height="5.4" fill="${e}" ${st(1)}/><rect x="-2" y="-24" width="4" height="2.4" fill="${F.gull}" ${st(1)}/>${tone('M-3.6 -11v10h2.2v-10z', .2)}`,
  mugge: (f = F.gul) => `<path d="M-7 -18h12l-1 18h-10z" fill="#fff" fill-opacity=".6" ${st(1.5)}/><path d="M-6.6 -12h11.2l-.7 11.6h-9.8z" fill="${f}"/><path d="M-7 -18h12l-1 18h-10z" fill="none" ${st(1.5)}/><path d="M5 -15q5 0 5 5t-5.5 5" fill="none" ${st(1.8)}/><path d="M-7 -18l-2.4 -2" ${st(1.5)}/>`,
  ball: () => `<circle r="2.6" cy="-2.6" fill="#fff" ${st(1.1)}/>`,
  fotball: () => `<circle r="7" cy="-7" fill="#fff" ${st(1.4)}/><path d="M0 -10l2.8 2-1 3.2h-3.6l-1-3.2z" fill="${B}"/><path d="M0 -10v-3.4M2.8 -8l3.6-1.2M1.8 -4.8l2.2 3M-1.8 -4.8l-2.2 3M-2.8 -8l-3.6-1.2" ${st(1)}/>`,
  mynt: () => `<ellipse cy="-3.4" rx="3.4" ry="3.4" fill="${F.gull}" ${st(1.2)}/><circle cy="-3.4" r="1.8" fill="none" stroke="${mork(F.gull, .7)}" stroke-width="1"/>`,
  kork: () => `<rect x="-2.6" y="-3" width="5.2" height="3" rx=".8" fill="${F.gull}" ${st(1.1)}/><path d="M-2.6 -1.5h5.2" stroke="${mork(F.gull, .7)}" stroke-width=".8"/>`,
  kortBak: () => `<rect x="-4.5" y="-13" width="9" height="13" rx="1.4" fill="${F.rust}" ${st(1.3)}/><rect x="-2.8" y="-11.3" width="5.6" height="9.6" rx=".6" fill="none" stroke="#fff" stroke-width="1"/>`,
  kort: (farge = 'H', flate = HVIT) => `<rect x="-4.5" y="-13" width="9" height="13" rx="1.4" fill="${flate}" ${st(1.3)}/>` + ({
    H: `<path d="M0 -3.2q-3.4 -2.2 -3.4 -4.4a1.7 1.7 0 0 1 3.4 -.4a1.7 1.7 0 0 1 3.4 .4q0 2.2 -3.4 4.4z" fill="${F.rod}"/>`,
    R: `<path d="M0 -10l3 3.6 -3 3.6 -3 -3.6z" fill="${F.rod}"/>`,
    S: `<path d="M0 -10q-3.4 2.6 -3.4 4.2a1.6 1.6 0 0 0 3 .8l-.8 2h2.4l-.8-2a1.6 1.6 0 0 0 3 -.8q0-1.6 -3.4 -4.2z" fill="${B}"/>`,
    K: `<g fill="${B}"><circle cy="-8.4" r="1.6"/><circle cx="-1.8" cy="-6" r="1.6"/><circle cx="1.8" cy="-6" r="1.6"/><path d="M-.6 -6h1.2l.6 3h-2.4z"/></g>`,
    E: `<path d="M-2.4 -3.4l2.4 -6.6 2.4 6.6M-1.4 -5.6h2.8" fill="none" ${st(1.1)}/>`,
    krone: `<path d="M-3.2 -4l-.6 -5 2 1.6 1.8 -2.8 1.8 2.8 2 -1.6 -.6 5z" fill="${F.gull}" ${st(.9)}/>`,
    '': '',
  })[farge],
  terning: (n = 6, flate = HVIT, prikk = B) => {
    const p = { 1: [[0, 0]], 2: [[-2.2, -2.2], [2.2, 2.2]], 3: [[-2.2, -2.2], [0, 0], [2.2, 2.2]], 4: [[-2.2, -2.2], [2.2, -2.2], [-2.2, 2.2], [2.2, 2.2]],
      5: [[-2.2, -2.2], [2.2, -2.2], [0, 0], [-2.2, 2.2], [2.2, 2.2]], 6: [[-2.2, -2.6], [2.2, -2.6], [-2.2, 0], [2.2, 0], [-2.2, 2.6], [2.2, 2.6]] }[n];
    return `<g transform="translate(0 -4.6)"><rect x="-4.6" y="-4.6" width="9.2" height="9.2" rx="2" fill="${flate}" ${st(1.3)}/>${p.map(([x, y]) => `<circle cx="${x}" cy="${y}" r=".95" fill="${prikk}"/>`).join('')}${tone('M2.4 -3.4h1.2v7.6h-1.2z', .12)}</g>`;
  },
  telefon: (skjerm = F.bla, ikon = '') => `<rect x="-5" y="-17" width="10" height="17" rx="2" fill="${F.sort}" ${st(1.3)}/><rect x="-3.6" y="-15" width="7.2" height="12.6" rx=".8" fill="${skjerm}"/>${ikon ? `<g transform="translate(0 -8.7) scale(.34)">${ikon}</g>` : ''}`,
  plate: () => `<circle r="11" cy="-11" fill="${F.sort}" ${st(1.4)}/><circle r="7.6" cy="-11" fill="none" stroke="#fff" stroke-opacity=".14" stroke-width=".8"/><circle r="5" cy="-11" fill="none" stroke="#fff" stroke-opacity=".14" stroke-width=".8"/><circle r="3.4" cy="-11" fill="${F.gul}" ${st(1)}/><circle r=".8" cy="-11" fill="${B}"/><path d="M-7 -16a8.6 8.6 0 0 1 4 -3.4" stroke="#fff" stroke-opacity=".4" stroke-width="1.2" fill="none"/>`,
  platespiller: () => `<rect x="-17" y="-7" width="34" height="7" rx="1.6" fill="${F.brun}" ${st(1.4)}/><ellipse cy="-7.6" rx="13" ry="3.6" fill="${F.sort}" ${st(1.3)}/><ellipse cy="-7.6" rx="3.4" ry="1" fill="${F.gul}"/><path d="M14 -10l-6 3" ${st(1.6)}/><circle cx="14" cy="-10.4" r="1.4" fill="${F.graa}" ${st(.9)}/>`,
  tv: (innhold = '', f = F.bla) => `<rect x="-30" y="-36" width="60" height="36" rx="3" fill="${F.sort}" ${st(1.6)}/><rect x="-27" y="-33" width="54" height="30" rx="1.4" fill="${f}"/>${innhold}<path d="M-25 -31l6 0" stroke="#fff" stroke-opacity=".4" stroke-width="1.4"/>`,
  hjul: () => `<circle r="20" cy="-20" fill="${HVIT}" ${st(1.6)}/>` + [F.rust, F.gul, F.mint, F.bla, F.rosa, F.gul, F.mint, F.rust].map((f, i) => {
    const a = (i * 45 - 90) * Math.PI / 180, b = ((i + 1) * 45 - 90) * Math.PI / 180;
    return `<path d="M0 -20L${(18 * Math.cos(a)).toFixed(1)} ${(-20 + 18 * Math.sin(a)).toFixed(1)}A18 18 0 0 1 ${(18 * Math.cos(b)).toFixed(1)} ${(-20 + 18 * Math.sin(b)).toFixed(1)}z" fill="${f}" ${st(1)}/>`;
  }).join('') + `<circle cy="-20" r="3" fill="${F.gull}" ${st(1.2)}/><path d="M0 -43l-3 -5h6z" fill="${B}"/>`,
  klokke: () => `<circle r="13" cy="-13" fill="${HVIT}" ${st(1.6)}/><circle r="10.4" cy="-13" fill="none" stroke="${F.rust}" stroke-width="1.6"/><path d="M0 -13v-7M0 -13l5 3" ${st(1.8)}/><circle cy="-13" r="1.2" fill="${B}"/>`,
  bingo: () => `<rect x="-10" y="-20" width="20" height="20" rx="2" fill="${F.gul}" ${st(1.4)}/>` + [0, 1, 2].flatMap((i) => [0, 1, 2].map((j) => `<rect x="${-8 + i * 6}" y="${-18 + j * 6}" width="4.6" height="4.6" rx=".6" fill="${HVIT}" ${st(.7)}/>`)).join('') + [[0, 0], [1, 1], [2, 2], [2, 0]].map(([i, j]) => `<circle cx="${-5.7 + i * 6}" cy="${-15.7 + j * 6}" r="1.7" fill="${F.rust}"/>`).join(''),
  avis: () => `<rect x="-12" y="-16" width="24" height="16" rx="1" fill="${HVIT}" ${st(1.3)}/><rect x="-10" y="-14" width="20" height="3.2" fill="${B}"/><path d="M-10 -8.6h9M-10 -6h9M-10 -3.4h9" ${st(1)}/><rect x="1.4" y="-9" width="8.6" height="6.6" fill="${F.bla}" ${st(.8)}/>`,
  ark: (f = HVIT) => `<rect x="-8" y="-20" width="16" height="20" rx="1" fill="${f}" ${st(1.3)}/><path d="M-5 -15h10M-5 -11.4h10M-5 -7.8h7" ${st(1)}/>`,
  medalje: () => `<path d="M-4 -24l4 9 4 -9" fill="${F.rust}" ${st(1.2)}/><circle cy="-10" r="6" fill="${F.gull}" ${st(1.3)}/><path d="M0 -13l1 2 2.2.3 -1.6 1.5.4 2.2 -2 -1 -2 1 .4 -2.2 -1.6 -1.5 2.2 -.3z" fill="${HVIT}"/>`,
  tavle: () => `<rect x="-26" y="-30" width="52" height="30" rx="1.4" fill="${F.flaske}" ${st(1.6)}/><path d="M-20 -22h14M-20 -16h22M-20 -10h10" stroke="#fff" stroke-opacity=".75" stroke-width="1.4" stroke-linecap="round"/><path d="M8 -22l4 4 7 -9" fill="none" stroke="${F.gul}" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>`,
  sjakk: () => `<path d="M-22 0l4 -10h36l4 10z" fill="${HVIT}" ${st(1.4)}/>` + [0, 1, 2, 3, 4, 5].map((i) => `<path d="M${-22 + i * 7.33 + (i % 2 ? 0 : 0)} 0l${0.9} -2.5h6.1l-.9 2.5z" fill="${i % 2 ? B : 'none'}"/>`).join('') +
    [-14, -4, 6, 16].map((x, i) => `<g transform="translate(${x} -4)">${T.shot(i % 2 ? F.rust : F.gul)}</g>`).join(''),
  uno: () => [[-8, -12, F.rust], [-3, -4, F.gul], [3, 4, F.mint], [8, 12, F.bla]].map(([x, r, f]) => `<g transform="translate(${x} 0) rotate(${r})"><rect x="-4.5" y="-14" width="9" height="14" rx="1.4" fill="${f}" ${st(1.2)}/><ellipse cy="-7" rx="2.6" ry="4.2" transform="rotate(30 0 -7)" fill="#fff"/></g>`).join(''),
  lampe: (f = F.rod) => `<path d="M0 -60v26" ${st(1.4)}/><path d="M-9 -26q0 -9 9 -9t9 9z" fill="${f}" ${st(1.4)}/><circle cy="-25" r="3" fill="#FFE9A8" ${st(1)}/><path d="M-20 -2l14 -22M20 -2l-14 -22" stroke="${f}" stroke-opacity=".35" stroke-width="10" stroke-linecap="round"/>`,
  hoytaler: () => `<rect x="-8" y="-24" width="16" height="24" rx="2" fill="${F.sort}" ${st(1.4)}/><circle cy="-15.6" r="4.6" fill="${F.graa}" ${st(1)}/><circle cy="-15.6" r="1.6" fill="${B}"/><circle cy="-5" r="2.6" fill="${F.graa}" ${st(1)}/>`,
  kontroller: (f = F.rosa) => `<path d="M-9 -7q0 -5 5 -5h8q5 0 5 5v1q0 5 -4 5q-2 0 -3 -2h-4q-1 2 -3 2q-4 0 -4 -5z" fill="${f}" ${st(1.2)}/><path d="M-5.6 -7.4h3.6M-3.8 -9.2v3.6" ${st(1.1)}/><circle cx="3.4" cy="-8.4" r="1" fill="${B}"/><circle cx="5.4" cy="-6.6" r="1" fill="${B}"/>`,
  flagg: (f = F.rust) => `<path d="M0 0V-26" ${st(1.4)}/><path d="M0 -26h14l-3 5 3 5H0z" fill="${f}" ${st(1.2)}/>`,
  sau: () => `<g transform="translate(0 -9)">${[[-5, 0], [0, -3], [5, 0], [-2.5, 3], [3, 3]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="4.4" fill="#fff" ${st(1.2)}/>`).join('')}<ellipse cx="8" cy="-1" rx="3" ry="3.8" fill="${B}"/><circle cx="8.8" cy="-1.6" r=".7" fill="#fff"/><path d="M-4 6v3M3 6v3" ${st(1.4)}/></g>`,
  buss: () => `<rect x="-14" y="-12" width="28" height="10" rx="2.4" fill="${F.gul}" ${st(1.4)}/>${[-10, -4, 2].map((x) => `<rect x="${x}" y="-10.4" width="4.4" height="3.6" rx=".6" fill="${F.bla}" ${st(.8)}/>`).join('')}<rect x="8.4" y="-10.4" width="3.6" height="7" rx=".6" fill="${F.bla}" ${st(.8)}/><circle cx="-8" cy="-1.6" r="2.4" fill="${F.sort}" ${st(1)}/><circle cx="7" cy="-1.6" r="2.4" fill="${F.sort}" ${st(1)}/>`,
  maalflagg: () => `<path d="M0 0V-28" ${st(1.4)}/><rect x="0" y="-28" width="14" height="10" fill="#fff" ${st(1.1)}/>${[[0, 0], [2, 1], [1, 0], [3, 1], [0, 2], [2, 3], [1, 2], [3, 3]].map(([i, j]) => `<rect x="${i * 3.5}" y="${-28 + j * 2.5}" width="3.5" height="2.5" fill="${B}"/>`).join('')}`,
  klype: () => `<rect x="-1.6" y="-9" width="3.2" height="9" rx=".8" fill="${F.bla}" ${st(1)}/><circle cy="-5.6" r=".9" fill="${F.graa}"/>`,
  lapp: (f = F.gul) => `<rect x="-6" y="-6" width="12" height="11" rx=".6" fill="${f}" ${st(1.1)}/>`,
  konvolutt: () => `<rect x="-9" y="-13" width="18" height="13" rx="1" fill="${HVIT}" ${st(1.3)}/><path d="M-9 -13l9 7 9 -7" fill="none" ${st(1.2)}/><circle cy="-5" r="2.6" fill="${F.rod}" ${st(.9)}/>`,
  hjerte: (f = F.rosa) => `<path d="M0 -1q-8 -5 -8 -10a4 4 0 0 1 8 -1a4 4 0 0 1 8 1q0 5 -8 10z" fill="${f}" ${st(1.4)}/>`,
};

/* Snakkebobler med et tegn i (ingen tekst): x,y = midten, hale mot figuren (v/h/n = venstre/høyre/ned) */
const IKON = {
  spm: `<path d="M-3.4 -4.4q0 -4 3.6 -4t3.6 3.4q0 2.4 -2.6 3.4q-1 .5 -1 2v.6" fill="none" stroke="${B}" stroke-width="2.4" stroke-linecap="round"/><circle cx=".2" cy="5.6" r="1.5" fill="${B}"/>`,
  utrop: `<path d="M0 -7.4v8" stroke="${B}" stroke-width="2.8" stroke-linecap="round"/><circle cy="5.4" r="1.6" fill="${B}"/>`,
  note: `<path d="M-2.6 4.6V-6.4l7 -1.8V2.8" fill="none" stroke="${B}" stroke-width="1.8" stroke-linejoin="round"/><ellipse cx="-4.4" cy="4.8" rx="2.4" ry="1.8" fill="${B}"/><ellipse cx="2.6" cy="3" rx="2.4" ry="1.8" fill="${B}"/>`,
  hjerte: `<path d="M0 6q-7 -4.4 -7 -8.8a3.6 3.6 0 0 1 7 -1a3.6 3.6 0 0 1 7 1q0 4.4 -7 8.8z" fill="${F.rod}"/>`,
  hake: `<path d="M-5.6 .4l3.8 3.8 7.6 -8.4" fill="none" stroke="${F.gronn}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>`,
  kryss: `<path d="M-4.6 -4.6l9.2 9.2M4.6 -4.6l-9.2 9.2" stroke="${F.rod}" stroke-width="3" stroke-linecap="round"/>`,
  lyn: `<path d="M1.6 -8l-6 9h4.6l-1.8 7.4 6.4 -9.6h-4.6z" fill="${F.gul}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/>`,
  flamme: `<path d="M0 7q-6 0 -6 -5.6q0 -4.4 4.4 -8.4q0 3.4 2.4 4.6q.8 -3 3 -5q3.2 3.6 3.2 8.4q0 6 -7 6z" fill="${F.rust}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/><path d="M0 7q-2.6 0 -2.6 -2.6q0 -2 2.2 -3.6q.6 1.6 1.6 2q.4 -1.2 1.2 -2q1.2 1.8 1.2 3.6q0 2.6 -3.6 2.6z" fill="${F.gul}"/>`,
  ol: `<path d="M-4 -5h7v11h-7z" fill="${F.gul}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/><path d="M-4.6 -5q0 -3 3 -2.4q1.4 -2.4 3.6 -.6q2.4 -.4 2.2 3z" fill="#fff" stroke="${B}" stroke-width="1.1"/><path d="M3 -2.6h1.6q1.6 0 1.6 1.6v2q0 1.6 -1.6 1.6H3" fill="none" stroke="${B}" stroke-width="1.2"/>`,
  vin: `<path d="M-3.6 -7h7.2q0 5.4 -3.6 6q-3.6 -.6 -3.6 -6z" fill="${F.rod}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/><path d="M0 -1v6.4M-3 5.4h6" stroke="${B}" stroke-width="1.3" stroke-linecap="round"/>`,
  pizza: `<path d="M-6.4 -5.4q6.4 -3 12.8 0L0 7z" fill="${F.gul}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/><path d="M-6.4 -5.4q6.4 -3 12.8 0" fill="none" stroke="${F.brun}" stroke-width="2"/><circle cx="-1.6" cy="-1.6" r="1.2" fill="${F.rod}"/><circle cx="1.8" cy="1.6" r="1.1" fill="${F.rod}"/>`,
  fisk: `<path d="M-6.6 0q4 -5 9 -2.6l3.4 -2.6v10.4l-3.4 -2.6q-5 2.4 -9 -2.6z" fill="${F.vann}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/><circle cx="-3.4" cy="-.8" r=".9" fill="${B}"/>`,
  liste: `<rect x="-5.4" y="-7" width="10.8" height="14" rx="1" fill="${HVIT}" stroke="${B}" stroke-width="1.2"/><path d="M-3 -3.6h6M-3 -.4h6M-3 2.8h4" stroke="${B}" stroke-width="1.1" stroke-linecap="round"/>`,
  opp: `<path d="M-4.6 0l4.6 -5.6 4.6 5.6M0 -5.4V6" fill="none" stroke="${F.gronn}" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>`,
  ned: `<path d="M-4.6 0l4.6 5.6 4.6 -5.6M0 5.4V-6" fill="none" stroke="${F.rod}" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>`,
  oppned: `<path d="M-6.4 -1.4l3 -4 3 4M-3.4 -5.2V5.4" fill="none" stroke="${F.gronn}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/><path d="M.4 1.4l3 4 3 -4M3.4 5.2V-5.4" fill="none" stroke="${F.rod}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>`,
  haand: `<path d="M-4 6v-7.6M-4 -1.6v-4.4q0 -1.4 1.3 -1.4t1.3 1.4v4M-1.4 -2v-5.6q0 -1.4 1.3 -1.4t1.3 1.4v5.6M1.2 -2v-4.6q0 -1.4 1.3 -1.4t1.3 1.4v5.8M3.8 -.6v-3q0 -1.4 1.3 -1.4t1.3 1.4v5.4q0 4.6 -5 4.6h-1.6q-3 0 -5 -3.4l-2.4 -4q-.6 -1.2 .6 -1.8t2 .6l1.4 1.8" fill="#F2C6A0" stroke="${B}" stroke-width="1.1" stroke-linejoin="round" stroke-linecap="round"/>`,
  tommel: `<path d="M-5 6V-1h-1.6V6zM-3.4 -1q2.6 -3 3 -7.4q2.6 -.4 2.6 3l-.6 2.8h4q1.8 0 1.6 2l-1 6q-.4 1.6 -2 1.6h-7.6z" fill="#E9B58E" stroke="${B}" stroke-width="1.1" stroke-linejoin="round"/>`,
  stjerne: `<path d="M0 -7.4l2.2 4.6 5 .7 -3.6 3.5.9 5 -4.5 -2.4 -4.5 2.4.9 -5 -3.6 -3.5 5 -.7z" fill="${F.gul}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/>`,
  krone: `<path d="M-6.4 4.4l-1.2 -9 4 3.2 3.6 -5.4 3.6 5.4 4 -3.2 -1.2 9z" fill="${F.gull}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/>`,
  kalender: `<rect x="-6.4" y="-5.6" width="12.8" height="11.6" rx="1.4" fill="${HVIT}" stroke="${B}" stroke-width="1.2"/><rect x="-6.4" y="-5.6" width="12.8" height="3.6" fill="${F.rust}" stroke="${B}" stroke-width="1.2"/><path d="M-3.4 1.6l2 2 4.4 -4.4" fill="none" stroke="${B}" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/>`,
  sverd: `<path d="M-5.6 5.6l9.4 -9.4 2 -2.2 .4 2.6 -9.6 9.6zM-6.6 2.6l4 4" fill="${F.graa}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round" stroke-linecap="round"/>`,
  buss: `<g transform="scale(.42) translate(0 6)">${T.buss()}</g>`,
  hus: `<path d="M-6.4 .4L0 -6l6.4 6.4M-4.6 -1.2V6h9.2v-7.2" fill="${HVIT}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/>`,
  sko: `<path d="M-6.4 3v-5.4q2.4 1.6 4.4 0l7 3q1.8 .8 1.8 2.4z" fill="${F.rust}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/>`,
  tre: `<path d="M-5.4 3.6q-2 -5 4.2 -9.6q6.6 3.6 6 9.6z" fill="${F.gronn}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/><path d="M0 3.6V7" stroke="${B}" stroke-width="1.8" stroke-linecap="round"/>`,
  myntkast: `<circle r="6.4" fill="${F.gull}" stroke="${B}" stroke-width="1.2"/><path d="M0 -6.4a6.4 6.4 0 0 1 0 12.8z" fill="${mork(F.gull, .8)}"/>`,
  telefon: `<rect x="-4" y="-7" width="8" height="14" rx="1.6" fill="${F.sort}" stroke="${B}" stroke-width="1"/><rect x="-2.8" y="-5.6" width="5.6" height="10" rx=".6" fill="${F.bla}"/>`,
  blyant: `<path d="M-6 6l1.2 -4 9 -9 2.8 2.8 -9 9z" fill="${F.gul}" stroke="${B}" stroke-width="1.2" stroke-linejoin="round"/><path d="M-6 6l1.2 -4 2.8 2.8z" fill="${F.beige}" stroke="${B}" stroke-width="1"/>`,
  shh: `<path d="M-7 0h14" stroke="${B}" stroke-width="2.4" stroke-linecap="round"/><path d="M-5 -2v4M-2.4 -2v4M.2 -2v4M2.8 -2v4M5.4 -2v4" stroke="${B}" stroke-width="1.1" stroke-linecap="round"/><rect x="5.6" y="-1.8" width="3.4" height="3.6" rx=".8" fill="${F.gull}" stroke="${B}" stroke-width="1"/>`,
  tryne: `<ellipse rx="7" ry="5.2" fill="${F.rosa}" stroke="${B}" stroke-width="1.3"/><ellipse cx="-2.4" rx="1.3" ry="2" fill="${B}"/><ellipse cx="2.4" rx="1.3" ry="2" fill="${B}"/>`,
  mikrofon: `<rect x="-3" y="-7.6" width="6" height="9" rx="3" fill="${F.graa}" stroke="${B}" stroke-width="1.2"/><path d="M-5 -1q0 4.4 5 4.4t5 -4.4M0 3.4V7" fill="none" stroke="${B}" stroke-width="1.2" stroke-linecap="round"/>`,
};
/** Snakkeboble: x,y = midten, r = radius (rund) eller [b, h], hale v/h/n, flere tegn ved siden av hverandre */
function boble(x, y, ikoner, { f = HVIT, hale = 'v', b = 0, h = 20, tanke = false, s = 1 } = {}) {
  const ik = [].concat(ikoner), w = b || Math.max(22, ik.length * 17 + 6);
  const hx = hale === 'v' ? -w / 2 + 7 : hale === 'h' ? w / 2 - 7 : 0;
  const haleD = hale === 'n' ? `M-4 ${h / 2 - 1}l4 7 4 -7` : `M${hx - 3.6} ${h / 2 - 1}l${hale === 'v' ? -4 : 4} 7 ${hale === 'v' ? 9 : -2} -7`;
  const form = tanke
    ? `<ellipse rx="${w / 2}" ry="${h / 2}" fill="${f}" ${st(1.5)}/><circle cx="${hx}" cy="${h / 2 + 4}" r="2.4" fill="${f}" ${st(1.2)}/><circle cx="${hx + (hale === 'v' ? -3 : 3)}" cy="${h / 2 + 8.4}" r="1.4" fill="${f}" ${st(1)}/>`
    : `<g transform="translate(1.8 1.8)"><rect x="${-w / 2}" y="${-h / 2}" width="${w}" height="${h}" rx="6" fill="${B}"/><path d="${haleD}" fill="${B}"/></g>` +
      `<rect x="${-w / 2}" y="${-h / 2}" width="${w}" height="${h}" rx="6" fill="${f}" ${st(1.5)}/><path d="${haleD}" fill="${f}" ${st(1.5)}/><path d="${haleD.replace(/l.*$/, '')}h${hale === 'h' ? -5.5 : 7}" stroke="${f}" stroke-width="2.2"/>`;
  const tegn = ik.map((k, i) => `<g transform="translate(${(i - (ik.length - 1) / 2) * 17} 0)">${IKON[k]}</g>`).join('');
  return `<g transform="translate(${x} ${y}) scale(${s})"><g data-a="${tanke ? 'tanke' : 'boble'}">${form}${tegn}</g></g>`;
}
const gnist = (x, y, s = 1) => `<path class="a-gnist" transform="translate(${x} ${y}) scale(${s})" d="M0 -3.4L.9 -.9L3.4 0L.9 .9L0 3.4L-.9 .9L-3.4 0L-.9 -.9z" fill="${HVIT}" stroke="${B}" stroke-width=".8" stroke-linejoin="round"/>`;
const bue = (d) => `<path d="${d}" fill="none" stroke="${B}" stroke-width="1.2" stroke-dasharray="1.2 3.4" stroke-linecap="round" opacity=".55"/>`;
const fart = (x, y, retn = 1) => `<path d="M${x} ${y}h${-6 * retn}M${x} ${y + 3}h${-4 * retn}M${x} ${y - 3}h${-4 * retn}" ${st(1.1)} opacity=".6"/>`;

/* Veggen bak: et bilde eller vindu, så det ser ut som en stue */
const VEGG = {
  ramme: (x, y, f = F.gul) => `<rect x="${x}" y="${y}" width="22" height="16" rx="1" fill="${f}" ${st(1.3)}/><path d="M${x + 4} ${y + 12}l5 -6 4 4 3 -3 3 5z" fill="${mork(f, .8)}"/>`,
  vindu: (x, y) => `<rect x="${x}" y="${y}" width="30" height="34" rx="2" fill="#CFEFFF" ${st(1.4)}/><path d="M${x + 15} ${y}v34M${x} ${y + 17}h30" ${st(1.4)}/><path d="M${x + 3} ${y + 6}l6 -3" stroke="#fff" stroke-width="1.6" stroke-linecap="round"/>`,
  hylle: (x, y) => `<path d="M${x} ${y}h30" ${st(2)}/><rect x="${x + 3}" y="${y - 9}" width="4" height="9" fill="${F.rust}" ${st(.9)}/><rect x="${x + 7.5}" y="${y - 11}" width="4" height="11" fill="${F.bla}" ${st(.9)}/><rect x="${x + 12}" y="${y - 8}" width="4" height="8" fill="${F.gul}" ${st(.9)}/><circle cx="${x + 23}" cy="${y - 4}" r="4" fill="${F.mint}" ${st(.9)}/>`,
  plante: (x, y) => `<path d="M${x} ${y}q-6 -10 -2 -18M${x} ${y}q5 -9 1 -20M${x} ${y}q9 -6 9 -14" fill="none" stroke="${F.gronn}" stroke-width="3" stroke-linecap="round"/><path d="M${x - 5} ${y}h10l-1.4 9h-7.2z" fill="${F.rust}" ${st(1.2)}/>`,
};

/* ---------- én scene: bakgrunnsfarge, vegg, folk, bord og ting ---------- */
function scene({ bg, vegg = '', folk = [], bord: b = 'eik', foran = '', bak = '', over = '' }) {
  const bordF = b === false ? gulv(bg) : bord({ eik: F.eik, hvit: HVIT, mork: F.brun, gronn: F.flaske, bla: F.marine }[b] || b);
  // Den svarte streken med runde hjørner står på nesten hver del: én stilregel (lks) i stedet for fire attributter hver gang
  const inne = `${vegg}${b === false ? bordF : ''}${bak}${folk.join('')}${b === false ? '' : bordF}${foran}${over}`
    .replace(new RegExp(`stroke="${B}" stroke-width="([\\d.]+)" stroke-linejoin="round" stroke-linecap="round"`, 'g'), 'class="lks" stroke-width="$1"')
    .replace(/(\d\.\d\d)\d+/g, '$1');
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 480 252" width="480" height="252"><style>.lks{stroke:${B};stroke-linejoin:round;stroke-linecap:round}</style><rect width="480" height="252" fill="${bg}"/>` +
    `<g transform="scale(${Z.toFixed(4)})">${inne}</g></svg>`;
}
/** En ting i scenen. Står den på bordet (y nær bordkanten), blir den større og sprer seg litt ut fra midten: scenen er tett på */
const pa = (x, ting, navn, y = BORD - 1, s = 1, rot = 0) => (y >= 95 ? del(navn, 105 + (x - 105) * 1.25, y, ting, s * 1.45, rot) : del(navn, x, y, ting, s, rot));

/* ---------- lekene ---------- */
const BG = { mint: F.mint, rosa: F.rosa, bla: '#7CC6FE', krem: HVIT, fersken: '#FFB98A', gul: F.gul, lilla: '#C7B8FF' };
const L = {
  // Med kortstokk
  'ring-of-fire': { bg: BG.rosa, vegg: VEGG.ramme(150, 10), folk: [fig('ida', 46, 0, { h: -150, ting: 'vin' }), fig('aksel', 166, 1, { ut: 'oi' })],
    foran: pa(105, T.flaske(), 'flaske', 98) + [[-24, -8], [-16, 6], [16, 6], [24, -8], [-8, 10], [8, 10]].map(([dx, r]) => pa(105 + dx, T.kortBak(), 'kortBak', 101, .9, r * 4)).join('') +
      pa(58, T.kort('K'), 'kort', 70, 1.1, -12) },
  'fuck-the-dealer': { bg: BG.mint, vegg: VEGG.vindu(160, 6), folk: [fig('tobias', 50, 0, { h: -70 }, { hatt: { t: 'caps', f: F.sort } }), fig('live', 160, 1, { ut: 'oi' })],
    foran: pa(80, T.kortBak(), 'kortBak', 98, 1.2) + pa(118, T.kort('E'), 'kort', 98, 1.2, 6) + pa(130, T.kort('H'), 'kort', 98, 1.2, 14), over: boble(128, 26, 'spm', { hale: 'h' }) },
  'bussruta': { bg: BG.bla, vegg: VEGG.hylle(150, 22), folk: [fig('emil', 48, 0, { h: -60, ting: '' }), fig('mia', 168, 1, { ting: 'ol' })],
    foran: pa(105, T.buss(), 'buss', 98, 1.4) + [80, 92, 118, 130].map((x, i) => pa(x, i % 2 ? T.kort('S') : T.kort('H'), 'kort', 98, .9)).join(''), over: boble(106, 30, ['opp', 'ned'], { hale: 'n' }) },
  'veddelopet': { bg: BG.gul, vegg: VEGG.ramme(20, 12, F.mint), folk: [fig('jonas', 60, 0, { h: -150 }), fig('sara', 160, 1, { h: -140, ting: 'ol' })],
    foran: [['H', 0], ['S', 8], ['R', -6], ['K', 3]].map(([k, d], i) => pa(84 + i * 13, T.kort(k), 'kort', 99 - d * .4 - (i % 2) * 2, 1)).join('') + pa(150, T.maalflagg(), 'maalflagg', 99, .9) },
  'krig': { bg: BG.fersken, folk: [fig('marius', 44, 0, { h: -40 }), fig('nora', 166, 1, { h: -40 })],
    foran: pa(88, T.kort('S'), 'kort', 98, 1.3, -10) + pa(122, T.kort('H'), 'kort', 98, 1.3, 10), over: boble(105, 40, 'sverd', { hale: 'n', b: 22 }) + gnist(92, 74) + gnist(118, 72) },
  'pyramiden': { bg: BG.lilla, vegg: VEGG.vindu(14, 8), folk: [fig('aksel', 54, 0, { h: -90 }), fig('ida', 168, 1, { ut: 'oi', ting: 'drink' })],
    foran: [[0, 0], [10, 0], [20, 0], [30, 0], [5, -9], [15, -9], [25, -9], [10, -18], [20, -18], [15, -27]].map(([dx, dy], i) => pa(92 + dx, i === 9 ? T.kort('R') : T.kortBak(), 'kortBak', 99 + dy * .9, .9)).join('') },
  'over-eller-under': { bg: BG.mint, folk: [fig('live', 58, 0, { h: -120 }), fig('tobias', 160, 1, { ting: 'ol' })],
    foran: pa(76, T.kort('R'), 'kort', 70, 1.3, -6) + pa(118, T.kortBak(), 'kortBak', 98, 1.2), over: boble(110, 32, 'oppned', { hale: 'h', b: 26 }) },
  'president': { bg: BG.gul, vegg: VEGG.ramme(90, 8, F.rosa), folk: [fig('sara', 52, 0, { h: -150, ting: 'vin' }, { hatt: { t: 'krone', f: F.gull } }), fig('emil', 160, 1, { ting: 'ol' })],
    foran: [-12, -4, 4, 12].map((r, i) => pa(110 + i * 5, T.kort(['K', 'H', 'R', 'S'][i]), 'kort', 99, 1, r)).join(''), over: gnist(30, 20) + gnist(74, 14, 1.2) },
  'gris': { bg: BG.rosa, folk: [fig('mia', 50, 0, { h: -172 }), fig('jonas', 108, 0, { ut: 'oi' }), fig('marius', 168, 1, { h: -172 })],
    foran: [-1, 0, 1].map((i) => pa(108 + i * 10, T.kort(['H', 'S', 'R'][i + 1]), 'kort', 99, 1, i * 10)).join(''), over: boble(140, 26, 'tryne', { b: 22, hale: 'v' }) },
  // Pek, stem og avslør
  'pekeleken': { bg: BG.fersken, vegg: VEGG.plante(196, 80), folk: [fig('jonas', 40, 0, { h: -90 }), fig('ida', 105, 0, { ut: 'oi', ting: 'vin' }), fig('marius', 170, 1, { h: -90 })], bord: false,
    over: boble(132, 20, 'utrop', { hale: 'v', b: 20 }) },
  'forraeder': { bg: BG.mint, folk: [fig('tobias', 54, 0, { h: -100 }, { briller: 'sol' }), fig('sara', 160, 1, { ut: 'oi' })],
    foran: pa(88, T.telefon(F.bla, IKON.spm), 'telefon', 70, 1.2, -6), over: boble(126, 28, 'spm', { hale: 'h' }) },
  'regelfabrikken': { bg: BG.gul, vegg: VEGG.hylle(84, 20), folk: [fig('nora', 50, 0, { h: -100 }), fig('aksel', 164, 1, { h: -100 })],
    foran: pa(74, T.telefon(F.mint, IKON.blyant), 'telefon', 76, 1.1) + pa(140, T.telefon(F.rosa, IKON.blyant), 'telefon', 76, 1.1) + [0, 1, 2].map((i) => pa(96 + i * 9, T.kort('', [F.gul, F.mint, F.rosa][i]), 'kort', 99, 1, (i - 1) * 12)).join('') },
  'jeg-har-aldri': { bg: BG.mint, vegg: VEGG.ramme(160, 8, F.rosa), folk: [fig('ida', 40, 0, { ting: 'vin' }), fig('marius', 105, 0, { h: -150, ting: 'ol', ut: 'oi' }), fig('nora', 170, 1, { ting: 'drink' })], bord: false,
    over: boble(52, 22, 'haand', { hale: 'h', b: 22 }) },
  '100-sporsmal': { bg: BG.lilla, folk: [fig('sara', 50, 0, { h: -100 }), fig('emil', 108, 0, { ting: 'ol' }), fig('mia', 168, 1, { ting: 'drink', ut: 'oi' })],
    foran: pa(68, T.telefon(F.gul, IKON.spm), 'telefon', 74, 1.1), over: boble(80, 20, 'spm', { hale: 'v', b: 20 }) },
  'jug': { bg: BG.bla, vegg: VEGG.vindu(164, 6), folk: [fig('marius', 60, 0, { h: -80 }), fig('live', 166, 1, { ut: 'oi' })],
    foran: pa(80, T.mugge(), 'mugge', 82, 1.1, -30) + [104, 118, 132, 146].map((x, i) => pa(x, T.glass(i === 2 ? F.mint : F.gul), 'glass', 99)).join(''), over: boble(140, 30, 'spm', { hale: 'n', b: 20 }) },
  'hvem-skrev-det': { bg: BG.bla, folk: [fig('ida', 48, 0, { h: -100 }), fig('aksel', 164, 1, { h: -100 })],
    foran: pa(72, T.telefon(F.rosa), 'telefon', 74, 1.1) + pa(140, T.telefon(F.mint), 'telefon', 74, 1.1) + pa(106, T.konvolutt(), 'brev', 99, 1.4), over: boble(106, 34, 'spm', { hale: 'n', b: 20 }) },
  'bloffquizen': { bg: BG.rosa, folk: [fig('jonas', 50, 0, { h: -100 }), fig('nora', 166, 1, { ut: 'oi' })],
    foran: pa(76, T.telefon(F.vann, IKON.fisk), 'telefon', 74, 1.2), over: boble(124, 28, 'fisk', { hale: 'h' }) },
  'samme-svar': { bg: BG.mint, folk: [fig('live', 42, 0), fig('emil', 105, 0), fig('sara', 168, 1)], bord: false,
    over: boble(42, 20, 'hjerte', { b: 20, hale: 'n' }) + boble(105, 20, 'hjerte', { b: 20, hale: 'n' }) + boble(168, 20, 'hjerte', { b: 20, hale: 'n' }) + pa(176, T.sau(), 'sau', 104, .9) },
  'spionen': { bg: BG.krem, vegg: VEGG.hylle(150, 18), folk: [fig('emil', 44, 0), fig('tobias', 105, 0, { ut: 'oi' }, { briller: 'sol', hatt: { t: 'cowboy', f: F.brun } }), fig('mia', 168, 1)], bord: false,
    over: boble(28, 20, 'pizza', { b: 20, hale: 'h' }) + boble(130, 20, 'spm', { b: 20, hale: 'v' }) + boble(188, 20, 'pizza', { b: 20, hale: 'v' }) },
  'hemmelig-oppdrag': { bg: BG.bla, vegg: VEGG.ramme(20, 10, F.gul), folk: [fig('aksel', 70, 0, { h: -90 }, { briller: 'sol', hatt: { t: 'solhatt', f: F.sort } }), fig('ida', 168, 1, { ting: 'vin' })],
    foran: pa(96, T.konvolutt(), 'brev', 74, 1.2, -8), over: gnist(150, 24) },
  'lappen-i-panna': { bg: BG.gul, folk: [fig('marius', 62, 0, { ut: 'oi' }), fig('nora', 156, 1, { h: -90, ting: 'drink' })], bord: false,
    over: pa(62, T.lapp(F.rosa) + `<g transform="scale(.5)">${IKON.spm}</g>`, 'lapp', 50, 1.1, -6) + boble(122, 22, 'spm', { b: 20, hale: 'h' }) },
  // Med musikk
  'opus': { bg: BG.lilla, vegg: pa(190, T.hoytaler(), 'note', 80), folk: [fig('sara', 52, 0, { h: -90 }), fig('jonas', 156, 1, { ting: 'ol' })],
    foran: pa(92, T.terning(6), 'terning', 99, 1.2, -8) + pa(112, T.terning(3), 'terning', 99, 1.2, 10), over: boble(104, 28, ['note', 'note'], { hale: 'n', tanke: false }) },
  'tanken-bak-sangen': { bg: BG.rosa, vegg: VEGG.vindu(160, 8), folk: [fig('live', 72, 0, { ut: '' }, { hatt: { t: 'hodetlf', f: F.rust } }), fig('emil', 168, 1, { ting: 'ol' })], bord: false,
    over: boble(118, 26, ['note', 'hjerte'], { tanke: true, hale: 'v', b: 38, h: 22 }) },
  'power-hour': { bg: BG.gul, vegg: pa(105, T.klokke(), 'klokke', 40, 1.3), folk: [fig('aksel', 46, 0, { h: -150, ting: 'ol' }), fig('mia', 166, 1, { h: -150, ting: 'ol' })], bord: false,
    over: boble(105, 58, ['note', 'lyn'], { hale: 'n', b: 34 }) },
  'drikke-bingo': { bg: BG.bla, folk: [fig('nora', 60, 0, { h: -110 }), fig('tobias', 162, 1, { ut: 'oi', ting: 'ol' })],
    foran: pa(86, T.bingo(), 'liste', 80, 1.2), over: boble(124, 28, 'note', { hale: 'h', b: 20 }) },
  'gjett-aret': { bg: BG.bla, vegg: VEGG.hylle(90, 18), folk: [fig('emil', 44, 0, { ting: 'kaffe' }), fig('sara', 166, 1, { h: -140 })],
    foran: pa(105, T.platespiller(), 'plate', 99, 1.3), over: boble(24, 24, 'kalender', { b: 20, hale: 'h' }) + boble(130, 24, 'kalender', { b: 20, hale: 'h' }) + `<g data-a="note">${`<g transform="translate(98 62)">${IKON.note}</g>`}</g>` },
  // Drikkesanger
  'lambo': { bg: BG.fersken, folk: [fig('emil', 36, 0, { h: -130 }), fig('ida', 105, 0, { h: -165, ting: 'ol' }), fig('aksel', 174, 1, { h: -130 })], bord: false,
    over: boble(40, 22, 'note', { b: 20, hale: 'h' }) + boble(170, 22, 'note', { b: 20, hale: 'v' }) },
  'rattlin-bog': { bg: BG.mint, vegg: VEGG.plante(190, 82), folk: [fig('marius', 50, 0, { h: -140, ting: 'ol' }), fig('live', 150, 1, { h: -140, ting: 'ol' })], bord: false,
    over: boble(100, 28, ['tre', 'note'], { hale: 'n', b: 36 }) },
  'roxanne': { bg: '#FF8A7A', vegg: pa(105, T.lampe(), 'lampe', 46), folk: [fig('jonas', 42, 0, { h: -150, ting: 'ol' }), fig('sara', 168, 1, { ting: 'vin' })], bord: false,
    over: boble(150, 30, 'note', { b: 20, hale: 'v' }) },
  'pisk-mig-hardt': { bg: BG.lilla, folk: [fig('tobias', 56, 0, { h: -160 }), fig('mia', 162, 1, { ut: 'oi', ting: 'drink' })], bord: false,
    over: `<path d="M78 30q16 -10 30 4t30 -2" fill="none" ${st(1.6)} stroke-dasharray="2 3"/>` + gnist(140, 26) + boble(110, 54, 'note', { b: 20, hale: 'n' }) },
  'thunderstruck': { bg: BG.krem, vegg: VEGG.ramme(20, 10, F.rust), folk: [fig('aksel', 52, 0, { h: -150, ting: 'ol' }), fig('nora', 158, 1, { ting: 'ol', ut: 'oi' })], bord: false,
    over: boble(106, 26, ['lyn', 'note'], { hale: 'n', b: 36 }) },
  // Terninger og hjul
  'drikke-yatzy': { bg: BG.mint, vegg: VEGG.vindu(170, 6), folk: [fig('ida', 50, 0, { h: -110 }), fig('marius', 166, 1, { ting: 'ol' })],
    foran: pa(76, T.ark(), 'liste', 99, 1.1) + [100, 112, 124].map((x, i) => pa(x, T.terning(6, i === 2 ? F.rust : HVIT, i === 2 ? HVIT : B), 'terning', 99, 1.1, i * 8 - 8)).join('') },
  'terningen-bestemmer': { bg: BG.gul, folk: [fig('jonas', 54, 0, { h: -140 }), fig('live', 166, 1, { ut: 'oi', ting: 'vin' })],
    foran: pa(106, T.terning(1, F.rust, HVIT), 'terning', 99, 1.6, 12), over: pa(78, T.terning(4), 'terning', 46, 1.3, -20) + boble(130, 30, 'krone', { b: 22, hale: 'h' }) },
  '21-med-terninger': { bg: BG.rosa, folk: [fig('emil', 52, 0, { h: -110 }), fig('aksel', 162, 1, { ting: 'ol' })],
    foran: pa(98, T.terning(5), 'terning', 99, 1.3, -10) + pa(116, T.terning(6), 'terning', 99, 1.3, 8), over: boble(126, 30, 'spm', { b: 20, hale: 'h' }) },
  'drikkehjulet': { bg: BG.bla, folk: [fig('mia', 54, 0, { h: -100 }), fig('tobias', 166, 1, { ut: 'oi' })],
    foran: pa(106, T.hjul(), 'hjul', 99, .85) },
  // Kopper og ball
  'beer-pong': { bg: BG.rosa, vegg: VEGG.ramme(94, 8), folk: [fig('jonas', 34, 0, { h: -140 }), fig('sara', 178, 1, { ting: 'ol', ut: 'oi' })],
    foran: [[0, 0], [10, 0], [20, 0], [5, -8], [15, -8], [10, -16]].map(([dx, dy]) => pa(126 + dx, T.kopp(), 'kopp', 99 + dy * .5)).join('') + [[0, 0], [10, 0], [5, -8]].map(([dx, dy]) => pa(60 + dx, T.kopp(F.mint), 'koppMint', 99 + dy * .5)).join(''),
    over: bue('M50 50Q96 8 132 76') + pa(132, T.ball(), 'pingpong', 82) },
  'flip-cup': { bg: BG.mint, folk: [fig('nora', 48, 0, { h: -40 }), fig('marius', 164, 1, { h: -60 })],
    foran: pa(80, T.kopp(), 'koppSnudd', 80, 1.3, 150) + pa(132, T.kopp(F.mint), 'kopp', 99, 1.3) + pa(150, T.koppSnudd(F.mint), 'koppSnudd', 99, 1.3), over: gnist(70, 64) },
  'rage-cage': { bg: BG.fersken, folk: [fig('live', 48, 0, { h: -70 }), fig('aksel', 166, 1, { h: -70 })],
    foran: [[0, 0], [10, 0], [20, 0], [30, 0], [5, -7], [15, -7], [25, -7]].map(([dx, dy], i) => pa(90 + dx, T.kopp(i === 4 ? F.mint : F.rust), 'kopp', 99 + dy * .6)).join(''), over: pa(74, T.ball(), 'pingpong', 76) + bue('M74 74q2 -12 8 -4') },
  'flunkyball': { bg: BG.mint, vegg: VEGG.vindu(90, 6), folk: [fig('emil', 34, 0, { h: -140 }), fig('mia', 178, 1, { ting: 'ol', ut: 'oi' })], bord: false,
    over: pa(105, T.flaske(F.flaske), 'flaske', 108, 1.3) + bue('M52 54Q80 30 100 80') + pa(100, T.fotball(), 'ball', 86, .8) },
  'mynt-i-glasset': { bg: BG.gul, vegg: VEGG.ramme(150, 8, F.bla), folk: [fig('sara', 50, 0, { h: -50 }), fig('jonas', 166, 1, { ut: 'oi' })],
    foran: pa(124, T.glass(F.gul, 12), 'glass', 99, 1.3), over: pa(98, T.mynt(), 'mynt', 76, 1.2) + bue('M76 94q8 -22 20 -16t24 4') },
  'korken': { bg: BG.krem, vegg: VEGG.hylle(150, 18), folk: [fig('aksel', 46, 0, { h: -100 }), fig('ida', 168, 1, { ting: 'vin' })],
    foran: pa(130, T.kopp(), 'kopp', 99, 1.4), over: pa(84, T.kork(), 'kork', 70, 1.4, -20) + bue('M90 66q20 -18 38 10') },
  'chandelier': { bg: BG.lilla, folk: [fig('tobias', 46, 0, { h: -120 }), fig('nora', 166, 1, { ut: 'oi' })],
    foran: [[-24, 0], [-12, 2], [12, 2], [24, 0]].map(([dx, dy]) => pa(106 + dx, T.kopp(F.mint), 'koppMint', 99 + dy)).join('') + pa(106, T.kopp(), 'kopp', 97, 1.3), over: pa(84, T.ball(), 'pingpong', 64) + bue('M66 52q12 -10 18 10') },
  // Prøver og konkurranser
  'nyhetsrunden': { bg: BG.krem, vegg: VEGG.vindu(160, 6), folk: [fig('marius', 60, 0, { h: -100 }), fig('live', 164, 1, { ut: 'oi', ting: 'kaffe' })],
    foran: pa(86, T.avis(), 'avis', 78, 1.3, -4), over: boble(124, 30, 'spm', { b: 20, hale: 'h' }) },
  'nasjonal-vorsprove': { bg: BG.gul, vegg: VEGG.ramme(150, 8, F.mint), folk: [fig('nora', 60, 0, { h: -150 }, { hals: { t: 'medalje', f: F.gull } }), fig('emil', 162, 1, { ting: 'ol' })],
    foran: pa(108, T.ark(), 'liste', 99, 1.2), over: gnist(34, 20) + gnist(90, 16, 1.2) },
  'tilbake-til-5-trinn': { bg: BG.mint, vegg: pa(140, T.tavle(), 'liste', 54), folk: [fig('jonas', 52, 0, { h: -150 }, { hatt: { t: 'caps', f: F.bla } }), fig('sara', 176, 1, { ut: 'oi' })],
    foran: pa(98, T.ark(), 'liste', 99, 1.1) + pa(112, `<g transform="translate(0 -4)">${IKON.blyant}</g>`, 'blyant', 99) },
  // Regler hele kvelden
  '14-sporsmal': { bg: BG.bla, folk: [fig('mia', 40, 0, { h: -150 }), fig('emil', 105, 0, { ut: 'oi', ting: 'ol' }), fig('aksel', 170, 1, { h: -150 })], bord: false,
    over: boble(72, 22, 'spm', { b: 20, hale: 'v' }) + boble(138, 22, 'utrop', { b: 20, hale: 'h' }) },
  'kategorier': { bg: BG.gul, folk: [fig('ida', 56, 0, { h: -120 }), fig('tobias', 162, 1, { ting: 'ol' })],
    foran: pa(108, T.ark(HVIT), 'liste', 99, 1.2), over: boble(108, 34, ['ol', 'hake'], { hale: 'n', b: 36 }) },
  'tommelen': { bg: BG.fersken, folk: [fig('marius', 50, 0, { h: -40 }, { hatt: { t: 'krone', f: F.gull } }), fig('live', 166, 1, { h: -40, ut: 'oi' })],
    over: boble(106, 44, 'tommel', { hale: 'n', b: 22 }) + gnist(30, 18) },
  'bossen-sier': { bg: BG.mint, vegg: VEGG.ramme(94, 8, F.rosa), folk: [fig('sara', 50, 0, { h: -150 }, { hatt: { t: 'krone', f: F.gull } }), fig('jonas', 162, 1, { h: -165 })], bord: false,
    over: boble(86, 34, 'utrop', { b: 20, hale: 'v' }) },
  'ja-eller-nei': { bg: BG.rosa, folk: [fig('aksel', 56, 0, { ut: 'oi' }), fig('nora', 158, 1, { h: -110 })], bord: false,
    over: pa(60, T.klype(), 'klype', 74, 1.2, 12) + boble(108, 30, ['hake', 'kryss'], { hale: 'h', b: 36 }) },
  'buffalo': { bg: BG.krem, vegg: VEGG.vindu(14, 8), folk: [fig('emil', 72, 1, { ting: 'ol' }), fig('mia', 162, 1, { ut: 'oi', h: -90 })], bord: false,
    over: boble(124, 30, 'haand', { b: 22, hale: 'h' }) },
  'skal-refleksen': { bg: BG.gul, folk: [fig('nora', 40, 0, { h: -160, ting: 'ol' }), fig('tobias', 105, 0, { ut: 'oi' }), fig('ida', 170, 1, { h: -160, ting: 'vin' })], bord: false,
    over: pa(132, T.telefon(F.gul, IKON.lyn), 'telefon', 80, 1.3, 8) + gnist(70, 18) + gnist(150, 16) },
  'stilleleken': { bg: BG.lilla, folk: [fig('jonas', 50, 0, { lukk: true }), fig('sara', 162, 1, { lukk: true })],
    foran: pa(106, T.telefon(F.mint, IKON.shh), 'telefon', 99, 1.5), over: boble(106, 40, 'shh', { hale: 'n', b: 22 }) },
  // Foran skjermen
  'beerio-kart': { bg: BG.rosa, vegg: pa(105, T.tv(`<g transform="translate(0 -18)">${T.maalflagg().replace('V-28', 'V-28')}</g>`, F.mint), 'tv', 52, 1), folk: [fig('aksel', 40, 0, { h: -70 }), fig('ida', 172, 1, { h: -70 })], bord: false,
    over: pa(58, T.kontroller(F.rosa), 'kontroller', 80) + pa(154, T.kontroller(F.gul), 'kontroller', 80) },
  'fotballkamp': { bg: BG.mint, vegg: pa(105, T.tv(`<g transform="translate(0 -12)">${T.fotball()}</g>`, F.gronn), 'tv', 52, 1), folk: [fig('marius', 40, 0, { h: -160 }, { hals: { t: 'skjerf', f: F.rod } }), fig('mia', 172, 1, { h: -160 }, { hals: { t: 'skjerf', f: F.bla } })], bord: false },
  'eurovision': { bg: BG.lilla, vegg: pa(105, T.tv(`<g transform="translate(0 -18)">${IKON.mikrofon}</g>` + `<g transform="translate(-16 -24) scale(.7)">${IKON.stjerne}</g><g transform="translate(16 -10) scale(.6)">${IKON.stjerne}</g>`, F.rosa), 'tv', 52, 1),
    folk: [fig('jonas', 40, 0, { h: -150 }), fig('live', 172, 1, { h: -150 })], bord: false, over: pa(30, T.flagg(F.rod), 'flagg', 62, .9) + pa(186, T.flagg(F.bla), 'flagg', 62, .9) },
  // Brett- og kortspill
  'drikke-uno': { bg: BG.bla, folk: [fig('emil', 52, 0, { h: -110 }), fig('sara', 162, 1, { ut: 'oi' })],
    foran: pa(76, T.uno(), 'kort', 78, 1) + pa(124, `<g transform="translate(0 0)"><rect x="-4.5" y="-14" width="9" height="14" rx="1.4" fill="${F.rust}" ${st(1.2)}/></g>`, 'kort', 99, 1.2, 8) },
  'sjakkdrikk': { bg: BG.krem, vegg: VEGG.hylle(20, 20), folk: [fig('tobias', 46, 0, { h: -90 }), fig('nora', 166, 1, { ut: 'oi' })],
    foran: pa(106, T.sjakk(), 'sjakk', 99, .9) },
  // Bli kjent og andre
  'to-sannheter-og-en-logn': { bg: BG.mint, folk: [fig('ida', 52, 0, { h: -120 }), fig('aksel', 168, 1, { ut: 'oi' })], bord: false,
    over: boble(112, 28, ['hake', 'hake', 'kryss'], { hale: 'v', b: 54 }) },
  'rygg-mot-rygg': { bg: BG.rosa, folk: [fig('jonas', 86, 1, { h: -150 }), fig('mia', 124, 0, { h: -150 })], bord: false,
    over: boble(40, 28, 'spm', { b: 20, hale: 'h' }) + boble(170, 28, 'spm', { b: 20, hale: 'v' }) },
  'rask-fakta': { bg: BG.gul, folk: [fig('marius', 50, 0, { h: -100 }), fig('sara', 160, 1, { h: -100 })], bord: false,
    over: boble(105, 34, 'lyn', { hale: 'n', b: 22 }) + gnist(105, 10) },
  'snurr-flasken': { bg: BG.lilla, vegg: VEGG.vindu(90, 6), folk: [fig('live', 44, 0, { ut: 'oi' }), fig('emil', 166, 1, { ut: 'oi' })],
    foran: pa(105, `<g transform="rotate(-80)">${T.flaske(F.flaske)}</g>`, 'flaskeLigg', 95, 1.2) + `<path d="M90 82q15 -8 30 0" fill="none" ${st(1)} opacity=".5"/>` },
  'enten-eller': { bg: BG.fersken, folk: [fig('nora', 105, 0, { ut: 'oi', h: -60 })], bord: false,
    over: boble(48, 32, 'ol', { b: 24, hale: 'h' }) + boble(162, 32, 'vin', { b: 24, hale: 'v' }) },
  'nodt-eller-sannhet': { bg: BG.rosa, folk: [fig('aksel', 46, 0, { h: -110 }), fig('ida', 166, 1, { ut: 'oi', ting: 'vin' })], bord: false,
    over: boble(96, 28, 'flamme', { b: 22, hale: 'v' }) + boble(126, 50, 'hjerte', { b: 22, hale: 'h' }) },
  // Leker uten lekeside her, men med bilde
  '50-50': { bg: BG.lilla, folk: [fig('emil', 54, 0, { h: -150 }), fig('live', 164, 1, { ut: 'oi' })], bord: false,
    over: pa(76, `<g transform="translate(0 -6.4)">${IKON.myntkast}</g>`, 'mynt', 40, 1.4) + boble(122, 30, ['hake', 'kryss'], { hale: 'h', b: 36 }) },
  'duoleken': { bg: BG.rosa, vegg: VEGG.ramme(94, 8, F.gul), folk: [fig('tobias', 70, 0, { h: -90 }), fig('mia', 142, 1, { h: -90 })], bord: false,
    over: boble(106, 34, 'hjerte', { hale: 'n', b: 22 }) },
  'hvem-er-jeg': { bg: BG.bla, folk: [fig('sara', 60, 0, { ut: 'oi' }), fig('marius', 156, 1, { h: -90, ting: 'ol' })], bord: false,
    over: pa(60, T.telefon(F.gul, IKON.spm), 'telefon', 54, .9) + boble(122, 22, 'spm', { b: 20, hale: 'h' }) },
  'sannhet-eller-drikk': { bg: BG.mint, folk: [fig('jonas', 50, 0, { h: -100 }), fig('nora', 162, 1, { ting: 'ol' })], bord: false,
    over: boble(106, 30, ['spm', 'ol'], { hale: 'n', b: 36 }) },
};
/* Felles bilder for lekene uten eget (rommets leker m.fl.): ett per gruppe */
const MOTIV = {
  kort: { bg: BG.rosa, folk: [fig('emil', 50, 0, { h: -110 }), fig('sara', 162, 1)], foran: [['H', -8], ['S', 0], ['R', 8]].map(([k, r], i) => pa(96 + i * 10, T.kort(k), 'kort', 99, 1.2, r)).join('') },
  bobler: { bg: BG.mint, folk: [fig('ida', 50, 0, { h: -120 }), fig('aksel', 162, 1, { ut: 'oi' })], bord: false, over: boble(80, 28, 'spm', { b: 20, hale: 'v' }) + boble(130, 46, 'utrop', { b: 20, hale: 'h' }) },
  telefoner: { bg: BG.bla, folk: [fig('nora', 42, 0, { h: -100 }), fig('jonas', 105, 0, { h: -100 }), fig('live', 168, 1, { h: -100 })], bord: false,
    over: [[64, F.mint], [127, F.gul], [146, F.rosa]].map(([x, f], i) => pa(i === 2 ? 148 : x, T.telefon(f), 'telefon', 80)).join('') },
  musikk: { bg: BG.lilla, folk: [fig('tobias', 50, 0, { h: -150, ting: 'ol' }), fig('mia', 162, 1, { h: -150 })], bord: false, over: boble(106, 30, ['note', 'note'], { hale: 'n', b: 36 }) },
  terning: { bg: BG.gul, folk: [fig('marius', 52, 0, { h: -110 }), fig('ida', 162, 1, { ut: 'oi' })], foran: pa(96, T.terning(4), 'terning', 99, 1.3, -10) + pa(116, T.terning(1, F.rust, HVIT), 'terning', 99, 1.3, 12) },
  kopper: { bg: BG.fersken, folk: [fig('emil', 46, 0, { h: -140 }), fig('nora', 166, 1, { ut: 'oi' })], foran: [0, 12, 24].map((d, i) => pa(92 + d, T.kopp(i === 1 ? F.mint : F.rust), 'kopp', 99, 1.2)).join(''), over: pa(70, T.ball(), 'pingpong', 56) },
  quiz: { bg: BG.krem, folk: [fig('sara', 54, 0, { h: -150 }), fig('jonas', 162, 1, { ut: 'oi' })], bord: false, over: boble(106, 30, ['spm', 'hake'], { hale: 'n', b: 36 }) },
  klokke: { bg: BG.gul, vegg: pa(105, T.klokke(), 'klokke', 40, 1.3), folk: [fig('aksel', 46, 0, { h: -150, ting: 'ol' }), fig('live', 166, 1, { ut: 'oi' })], bord: false },
  hjul: { bg: BG.bla, folk: [fig('mia', 54, 0, { h: -100 }), fig('emil', 166, 1, { ut: 'oi' })], foran: pa(106, T.hjul(), 'hjul', 99, .85) },
  skjerm: { bg: BG.mint, vegg: pa(105, T.tv(`<g transform="translate(0 -18)">${IKON.stjerne}</g>`, F.bla), 'tv', 52, 1), folk: [fig('tobias', 40, 0, { h: -150 }), fig('ida', 172, 1, { h: -150 })], bord: false },
};

for (const [slug, d] of Object.entries(L)) writeFileSync(join(UT_LEK, slug + '.svg'), scene(d));
for (const [navn, d] of Object.entries(MOTIV)) writeFileSync(join(UT_MOTIV, navn + '.svg'), scene(d));
writeFileSync(join(ROT, 'src', 'data', 'bannere.json'), JSON.stringify(Object.keys(L).sort()));
console.log(Object.keys(L).length, 'bilder og', Object.keys(MOTIV).length, 'motiver');
