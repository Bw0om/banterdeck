// Leiligheten på serveren: det en konto eier (møbler, klær, dansetrinn, kjæledyr, romstørrelse) og vorskronene.
// Appen innreder og kjøper hos seg selv og sender hele leiligheten hit. Serveren stoler ikke på tallene den får:
// den ser hva som er nytt siden sist, regner ut prisen fra katalogen (leilighet-varer.js) og trekker fra saldoen.
// Det som ikke er betalt for, eller som ikke kan kjøpes, blir avvist – og appen får tilbake det som faktisk gjelder.
import VARER from './leilighet-varer.js';
// Katalogoppslag: bare varer som står i katalogen selv. Et navn som «constructor» eller «toString» finnes på alle
// objekter i JavaScript, og må aldri regnes som en vare (da ble prisen «ikke et tall» og kjøpet gratis).
const egen = (tabell, k) => (typeof k === 'string' && Object.prototype.hasOwnProperty.call(tabell, k) ? tabell[k] : undefined);
const katMobel = (k) => egen(VARER.mobler, k);
const katPlagg = (k) => egen(VARER.plagg, k);
const katDyr = (k) => egen(VARER.dyr, k);

export const START = 5;                       // rommet er 5 × 5 ruter til å begynne med
export const MAKS_TING = 250;                 // møbler og veggting i ett rom
// minKontoer (eier, 20. des 2026): minst to av spillerne må ha konto, så ingen tjener alene med gjester de har laget selv
/** Største leilighet er 16 × 16 ruter (ROMMAKS i scripts/etasje/prototype.html): plasser serveren tar imot, må romme hele */
export const ROM_RUTER = 16;
export const KRONER = { perLek: 10, vinner: 25, dagstak: 150, minSpillere: 3, minKontoer: 2 };
/**
 * Vertsbonus (eier, 16. des 2026): verten får 25 én gang om dagen, innenfor dagstaket, når minst 3 andre kontoer som er
 * minst 7 dager gamle, har spilt en lek ferdig i rommet.
 */
export const VERTSBONUS = { kr: 25, andre: 3, dager: 7 };
/**
 * Vorskroner i bytte mellom venner (eier, 11. des 2026): 10 % av det som sendes forsvinner ut av spillet, ingen sender
 * mer enn 500 om dagen, og bare kontoer som er 14 dager gamle og på nivå 5 kan legge kroner i et bytte.
 * Gaver er fortsatt bare ting.
 */
export const KR_BYTTE = { avgift: 10, dagmaks: 500, minNiva: 5, minDager: 14 };
/**
 * Markedsplassen (eier, 16. des 2026): gratis å legge ut, 10 % av salgsprisen forsvinner ut av spillet. Selgeren må ha
 * hatt kontoen i 7 dager og spilt 10 leker. Møbler fra butikken kan selges etter 3 dager. Prisen kan være høyst 10 ganger
 * snittet siste 7 dager (uten salg: 10 ganger butikkprisen, ellers maksPris).
 */
export const MARKED = { avgift: 10, minDager: 7, minLeker: 10, holdDager: 3, ganger: 10, maksPris: 50000, maksAnnonser: 20, snittDager: 7 };
/**
 * Auksjon (eier, 16. des 2026, «slik som på WoW»): selgeren velger fast pris eller auksjon med startbud, valgfri «kjøp nå»
 * og 12, 24 eller 48 timer. Depositum: 2 % av startbudet per 12 timer (minst 1) – tilbake ved salg, borte ellers.
 * Hvert bud minst 5 % (og minst 1) over det forrige; budet holdes av fra saldoen. Bud de siste 5 minuttene forlenger
 * auksjonen med 5 minutter. En auksjon med bud kan ikke trekkes. Høyst 3 auksjoner om gangen per selger.
 */
export const AUKSJON = { timer: [12, 24, 48], depositumPst: 2, okning: 5, forleng: 5, maks: 3 };
export const depositum = (start, timer) => Math.max(1, Math.ceil(start * AUKSJON.depositumPst / 100 * (timer / 12)));
export const minsteBud = (start, bud) => (bud ? Math.max(bud + 1, Math.ceil(bud * (100 + AUKSJON.okning) / 100)) : start);
/** Butikkprisen til en ting (0 = kan ikke kjøpes i butikken), og om den er sjelden (1 = sjelden, 2 = fås bare på andre måter) */
export function vareInfo(k) { const v = katMobel(k); return v ? { pris: v[1] >= 2 ? 0 : v[0], sjelden: v[1] } : null; }
/**
 * Nummererte opplag: så mange eksemplarer finnes det i alt av de sjeldneste tingene. Hvert eksemplar har et nummer som
 * følger tingen når den byttes eller gis bort. De kan ikke kjøpes og har ingen milepæl (SJELDNE i fremgang.js).
 */
export const OPPLAG = { neon: 250, gulltoalett: 100, svane: 100, gullflaske: 50, gullskal: 50, gullbong: 25, gullsofa: 10, gullkiosk: 10 };
/**
 * Kolleksjonene (eier, 16. des 2026): siste dag hver kolleksjon er i butikken, «ÅÅÅÅ-MM-DD». Etter den dagen kan tingene
 * ikke kjøpes lenger – bare byttes og selges på Markedet. Hver kolleksjon skal stå 8 uker. Tomt til appen er lansert:
 * eieren gir beskjed, og da settes datoene her (ingen ny app trengs, telefonene får dem med leiligheten).
 * Hvilke ting som hører til hvilken kolleksjon, står i katalogen (KOLL/kollAv i scripts/etasje/prototype.html → VARER.kol).
 */
export const KOLLEKSJON_SLUTT = {};
/** Er tingen gått ut av butikken? */
export function utgatt(k, dag = new Date().toISOString().slice(0, 10)) { const s = VARER.kol && KOLLEKSJON_SLUTT[VARER.kol[k]]; return !!s && dag > s; }
/** Selg tilbake til butikken: halv pris, og bare det butikken selger (ikke sjeldne ting). 0 = kan ikke selges tilbake. */
export function tilbakePris(k) { const v = katMobel(k); return v && v[1] < 2 && v[0] > 0 && !OPPLAG[k] ? Math.floor(v[0] / 2) : 0; }
/** Nivåbelønning (eier, 16. des 2026): hvert 5. nivå til og med 25 gir 20 × nivået (100, 200 … 500 – 1 500 i alt), én gang. */
export const NIVA_KR = { hvert: 5, per: 20, til: 25 };
/** Utvidelsene kostet 200 + 100 × n før 16. des 2026. Den som betalte mer enn dagens pris, får mellomlegget tilbake én gang. */
const GML_UTVID = [200, 100];
const utvSum = (p, n) => p[0] * n + p[1] * n * (n - 1) / 2;
/**
 * Det kontoen skal ha én gang fra leiligheten: mellomlegget for utvidelser og nivåbelønningene den har nådd.
 * Svaret: { eid (med merkene utv300 og nivaKr), kr, poster: [[hva, kr, beskjed-id]] } – eller null når det ikke er noe nytt.
 */
export function engangs(eid, niva) {
  const ny = { ...eid }, poster = [];
  if (!eid.utv300) {
    const n = Math.max(0, (Number(eid.nx) || START) + (Number(eid.ny) || START) - 2 * START), mer = utvSum(GML_UTVID, n) - utvSum(VARER.utvid, n);
    if (mer > 0) poster.push(['mellomlegg', mer, 'mellomlegg']);
    ny.utv300 = 1;
  }
  const betalt = Number(eid.nivaKr) || 0;
  for (let l = NIVA_KR.hvert; l <= Math.min(Number(niva) || 0, NIVA_KR.til); l += NIVA_KR.hvert) if (l > betalt) { poster.push(['niva', NIVA_KR.per * l, 'niva:' + l]); ny.nivaKr = l; }
  if (ny.utv300 === eid.utv300 && ny.nivaKr === eid.nivaKr) return null;
  return { eid: ny, kr: poster.reduce((s, p) => s + p[1], 0), poster };
}
const SLOTTER = ['haar', 'skjegg', 'hatt', 'briller', 'hals', 'over', 'under', 'sko'];
const tall = (x, ellers = 0) => (Number.isFinite(+x) ? Math.trunc(+x) : ellers);
const tekst = (x, n = 40) => (typeof x === 'string' ? x.slice(0, n) : '');
const farge = (x, ellers) => (typeof x === 'string' && /^#[0-9a-fA-F]{6}$/.test(x) ? x : ellers);
/* Samme navn som VEGGM og GULVM i scripts/etasje/prototype.html */
const monster = (x) => (['ens', 'stripe', 'panel', 'tapet', 'mur', 'flis', 'tommer', 'rute', 'planke', 'parkett', 'heller'].includes(x) ? x : undefined);
/**
 * Rommene i leiligheten (innervegger): et merke i et rom gir det rommet egen vegg og eget gulv ({ x, y, vegg?, veggM?,
 * gulvF?, gulvM? }). Bare kjente verdier, inne i rommet, høyst 64.
 */
function rensSoner(s, nx, ny) {
  return (Array.isArray(s) ? s : []).slice(-64).map((z) => {
    const x = tall(z && z.x, -1), y = tall(z && z.y, -1);
    if (x < 0 || y < 0 || x >= nx || y >= ny) return null;
    const o = { x, y }, v = farge(z.vegg), g = farge(z.gulvF), vm = monster(z.veggM), gm = monster(z.gulvM);
    if (v) o.vegg = v; if (vm) o.veggM = vm; if (g) o.gulvF = g; if (gm) o.gulvM = gm;
    return Object.keys(o).length > 2 ? o : null;
  }).filter(Boolean);
}

/** Startpakken: et lite rom med noen få gratis møbler, null vorskroner. */
export function nyLeilighet() {
  return {
    saldo: 0,
    // Startmøblene hører til kontoen (fast): de kan ikke gis bort, byttes eller selges tilbake – ellers kunne nye kontoer
    // brukes til å lage vorskroner (src/lib/leilighet.js tilbakePris, ledig() i sky/src/db.ts)
    eid: { mobler: { sofa: 1, bord: 1, lampe: 1, plante: 1 }, fast: { sofa: 1, bord: 1, lampe: 1, plante: 1 }, plagg: [], dans: [0, 1], dyr: [], nx: START, ny: START, utv300: 1 },
    data: null,
  };
}

/** Plagget figuren har på i en plass («over:tee»). Samme regler som garderoben i kjernen. */
function paa(fig, slot) {
  const f = fig || {};
  if (slot === 'skjegg') return f.skjegg === 1 || f.skjegg === true ? 'full' : tekst(f.skjegg) || 'ingen';
  if (slot === 'briller') return tekst(f.briller) || 'ingen';
  return tekst(f[slot] && f[slot].t);
}

/** Prisen for å utvide rommet fra `fra` til `til` utvidelser (hver koster mer enn den forrige). */
function utvidPris(fra, til) { let s = 0; for (let i = fra; i < til; i++) s += VARER.utvid[0] + VARER.utvid[1] * i; return s; }

/**
 * Kontrollerer leiligheten appen sender, mot det kontoen eier. Svaret er { rad } (ny saldo, nytt eie, lagret leilighet)
 * eller { feil } («ugyldig», «saldo», «laast»). `rad` er det som ligger på serveren fra før (eller nyLeilighet()).
 * `titler`: plassene til titlene kontoen har låst opp (fremgang.js) – en tittel den ikke har, blir til «Nybegynner».
 */
export function lagre(rad, inn, titler) {
  if (!inn || typeof inn !== 'object' || !inn.rom || typeof inn.rom !== 'object' || !inn.fig || typeof inn.fig !== 'object') return { feil: 'ugyldig' };
  // En gave eller et bytte har endret Sekken siden telefonen leste den: da skal den lese på nytt, ikke lagre over
  // (ellers ville det som mangler i Sekken, blitt kjøpt på nytt). Eldre apper sender ikke «rev» og slipper gjennom.
  if (inn.rev != null && tall(inn.rev) !== (rad.eid.rev || 0)) return { feil: 'utdatert' };
  const eid = JSON.parse(JSON.stringify(rad.eid));
  let pris = 0;
  const kjop = (p) => { if (!p) return 'ugyldig'; if (p[1] >= 2) return 'laast'; pris += p[0]; return ''; };

  // Rommet: størrelsen, og møblene som står ute. Det som ikke står ute, ligger i Sekken – den regner serveren ut selv.
  const nx = tall(inn.rom.nx), ny = tall(inn.rom.ny);
  if (nx < START || ny < START || nx > VARER.maks || ny > VARER.maks) return { feil: 'ugyldig' };
  if (nx < eid.nx || ny < eid.ny) return { feil: 'ugyldig' };
  pris += utvidPris(eid.nx + eid.ny - 2 * START, nx + ny - 2 * START);
  const ting = [], vegger = [], ute = {};
  for (const m of Array.isArray(inn.rom.ting) ? inn.rom.ting : []) {
    const k = tekst(m && m.k), x = tall(m && m.x, -1), y = tall(m && m.y, -1);
    if (!katMobel(k) || x < 0 || y < 0 || x >= nx || y >= ny) return { feil: 'ugyldig' };
    ting.push({ k, x, y, rot: tall(m.rot) & 3, ...(m.av ? { av: 1 } : {}) }); ute[k] = (ute[k] || 0) + 1;
  }
  for (const w of Array.isArray(inn.rom.vegger) ? inn.rom.vegger : []) {
    if (!w || w.t !== 'v') continue;                       // faste veggting (vindu, lys) hører ikke til startpakken
    const k = tekst(w.k), a = +w.a, b = +w.b;
    if (!katMobel(k) || !(a >= 0 && b > a && b <= VARER.maks) || (w.v !== 'x' && w.v !== 'y')) return { feil: 'ugyldig' };
    vegger.push({ t: 'v', k, v: w.v, a, b, ...(w.av ? { av: 1 } : {}) }); ute[k] = (ute[k] || 0) + 1;
  }
  if (ting.length + vegger.length > MAKS_TING) return { feil: 'ugyldig' };
  const onsket = { ...ute }, kjopt = {};
  for (const [k, n] of Object.entries(inn.sekk && typeof inn.sekk === 'object' ? inn.sekk : {})) if (katMobel(k) && tall(n) > 0) onsket[k] = (onsket[k] || 0) + Math.min(tall(n), 99);
  for (const [k, n] of Object.entries(onsket)) {
    const nye = n - (eid.mobler[k] || 0);
    if (nye <= 0) continue;
    if (utgatt(k)) return { feil: 'utgaatt' };
    for (let i = 0; i < nye; i++) { const f = kjop(katMobel(k)); if (f) return { feil: f }; }
    eid.mobler[k] = n; kjopt[k] = nye;
  }

  // Klærne: nye plagg i skapet betales, og figuren kan bare ha på seg det som er gratis eller eid
  for (const id of Array.isArray(inn.eier) ? inn.eier.map((x) => tekst(x)) : []) {
    if (eid.plagg.includes(id)) continue;
    const f = kjop(katPlagg(id)); if (f) return { feil: f };
    eid.plagg.push(id);
  }
  for (const slot of SLOTTER) {
    const id = slot + ':' + paa(inn.fig, slot), p = katPlagg(id);
    if (!p || ((p[0] > 0 || p[1] >= 2) && !eid.plagg.includes(id))) return { feil: 'ugyldig' };
  }

  // Dansetrinn og kjæledyr
  const prof = inn.prof && typeof inn.prof === 'object' ? inn.prof : {};
  (Array.isArray(inn.dans) ? inn.dans : []).forEach((har, i) => {
    if (!har || eid.dans.includes(i) || VARER.dans[i] == null) return;
    if (VARER.dans[i] > 0) { pris += VARER.dans[i]; eid.dans.push(i); }   // de som må låses opp, kan ikke tas på denne måten
  });
  for (const id of Object.keys(prof.dyrEid && typeof prof.dyrEid === 'object' ? prof.dyrEid : {})) {
    if (!prof.dyrEid[id] || eid.dyr.includes(id)) continue;
    if (katDyr(id) == null) return { feil: 'ugyldig' };
    pris += katDyr(id); eid.dyr.push(id);
  }
  // Mellomlegget for utvidelser til gammel pris, hvis det ikke er gitt ennå (vanligvis gjør frem() i api/konto/leilighet.ts det først)
  const e = engangs(eid, 0), gave = e ? e.poster : [], tilgode = e ? e.kr : 0;
  if (e) Object.assign(eid, e.eid);
  if (!Number.isFinite(pris) || pris < 0) return { feil: 'ugyldig' };   // en pris som ikke er et tall, er aldri et kjøp
  if (pris > rad.saldo + tilgode) return { feil: 'saldo' };
  eid.nx = nx; eid.ny = ny;

  // Det som lagres, er serverens sannhet: saldo, eie og Sekken kommer herfra, ikke fra appen
  const sekk = {};
  for (const [k, n] of Object.entries(eid.mobler)) if (n - (ute[k] || 0) > 0) sekk[k] = n - (ute[k] || 0);
  const hylle = (Array.isArray(prof.hylle) ? prof.hylle : []).slice(0, 3).map((id) => (eid.mobler[tekst(id)] ? tekst(id) : null));
  while (hylle.length < 3) hylle.push(null);
  const dyr = eid.dyr.includes(prof.dyr) ? prof.dyr : null;
  const fig = JSON.parse(JSON.stringify(inn.fig)); delete fig.navn;
  if (JSON.stringify(fig).length > 2000) return { feil: 'ugyldig' };
  const g = Array.isArray(inn.rom.gulv) ? inn.rom.gulv : [];
  const data = {
    v: 1, fig, prof: { tittel: Array.isArray(titler) && !titler.includes(tall(prof.tittel, 1)) ? 1 : tall(prof.tittel, 1), farge: farge(prof.farge, '#F2B632'), motto: tall(prof.motto), hylle, dans: (Array.isArray(prof.dans) ? prof.dans : []).map((i) => tall(i)).filter((i) => eid.dans.includes(i)).slice(0, 9), dyr },
    rom: { nx, ny, vegg: farge(inn.rom.vegg, '#BFEFD8'), veggM: monster(inn.rom.veggM), gulv: [farge(g[0], '#F6E3C3'), farge(g[1], '#EED3A8')], gulvF: farge(inn.rom.gulvF, undefined), gulvM: monster(inn.rom.gulvM),
      soner: rensSoner(inn.rom.soner, nx, ny), innredere: 'meg', dorL: ['apen', 'ringe', 'last'].includes(inn.rom.dorL) ? inn.rom.dorL : 'apen', ting, vegger },
  };
  return { rad: { saldo: rad.saldo + tilgode - pris, eid, data }, pris, kjopt, gave };
}

/** Det appen leser inn (APP.last): den lagrede leiligheten med saldo, klesskap, Sekk og dansetrinn fra serveren. */
export function tilApp(rad) {
  const d = rad.data || {}, eid = rad.eid, ute = {};
  for (const m of [...((d.rom && d.rom.ting) || []), ...((d.rom && d.rom.vegger) || [])]) ute[m.k] = (ute[m.k] || 0) + 1;
  const sekk = {};
  for (const [k, n] of Object.entries(eid.mobler)) if (n - (ute[k] || 0) > 0) sekk[k] = n - (ute[k] || 0);
  return { v: 1, ny: rad.data ? 0 : 1, rev: eid.rev || 0, saldo: rad.saldo, eier: eid.plagg, sekk, dans: VARER.dans.map((_, i) => (eid.dans.includes(i) ? 1 : 0)), dyrEid: Object.fromEntries(eid.dyr.map((id) => [id, 1])),
    fig: d.fig || null, prof: d.prof || null, rom: d.rom || null };
}

/** Svaret appen får om sin egen leilighet: det den leser inn, pluss adressen og tallene */
export function tilEier(rad) { return { ...tilApp(rad), pid: rad.pid, besok: rad.besok, liker: rad.liker }; }

/** Det i Sekken som kan gis bort: Sekken uten eksemplarene som er låst til kontoen (eid.fast – se ledig() i sky/src/db.ts). */
export function kanGis(rad) {
  const sekk = tilApp(rad).sekk, fast = rad.eid.fast || {}, ut = {};
  for (const [k, n] of Object.entries(sekk)) { const igjen = Math.min(n, (rad.eid.mobler[k] || 0) - (fast[k] || 0)); if (igjen > 0) ut[k] = igjen; }
  return ut;
}

/** Ting med navn, slik appen viser dem: { sofa: 2 } → [{ id, navn, n }]. Opplagsting får numrene sine (nr) og opplaget (av). */
export function medNavn(ting, nr) {
  return Object.entries(ting || {}).filter(([k, n]) => katMobel(k) && n > 0).map(([k, n]) => ({ id: k, navn: (VARER.navn && VARER.navn[k]) || k, n,
    ...(OPPLAG[k] && nr && nr[k] && nr[k].length ? { nr: nr[k], av: OPPLAG[k] } : {}) }));
}

/** Det en besøkende får se: rommet og hylla, ikke saldo eller Sekk. */
export function tilGjest(rad) {
  const d = rad.data || {};
  return { fig: d.fig || null, prof: d.prof ? { tittel: d.prof.tittel, farge: d.prof.farge, motto: d.prof.motto, hylle: d.prof.hylle, dyr: d.prof.dyr } : null, rom: d.rom || null };
}

/**
 * Rommet slik det følger med en fest (vertens leilighet): bare møbler og veggting fra katalogen, farger og størrelse.
 * null = ingen lagret leilighet, da tegnes startrommet.
 */
export function rensRom(rom, dyr) {
  if (!rom || typeof rom !== 'object') return null;
  const nx = Math.min(VARER.maks, Math.max(START, tall(rom.nx, START))), ny = Math.min(VARER.maks, Math.max(START, tall(rom.ny, START)));
  const ting = [], vegger = [];
  for (const m of Array.isArray(rom.ting) ? rom.ting.slice(0, MAKS_TING) : []) {
    const k = tekst(m && m.k), x = tall(m && m.x, -1), y = tall(m && m.y, -1);
    if (katMobel(k) && x >= 0 && y >= 0 && x < nx && y < ny) ting.push({ k, x, y, rot: tall(m.rot) & 3, ...(m.av ? { av: 1 } : {}) });
  }
  for (const w of Array.isArray(rom.vegger) ? rom.vegger.slice(0, MAKS_TING) : []) {
    const k = tekst(w && w.k), a = +(w && w.a), b = +(w && w.b);
    if (w && w.t === 'v' && katMobel(k) && a >= 0 && b > a && b <= VARER.maks && (w.v === 'x' || w.v === 'y')) vegger.push({ t: 'v', k, v: w.v, a, b, ...(w.av ? { av: 1 } : {}) });
  }
  const gulv = Array.isArray(rom.gulv) && rom.gulv.length === 2 ? [farge(rom.gulv[0], '#F6E3C3'), farge(rom.gulv[1], '#EED3A8')] : ['#F6E3C3', '#EED3A8'];
  return { nx, ny, vegg: farge(rom.vegg, '#BFEFD8'), veggM: monster(rom.veggM), gulv, gulvF: farge(rom.gulvF, undefined), gulvM: monster(rom.gulvM), soner: rensSoner(rom.soner, nx, ny), ting, vegger, ...(typeof dyr === 'string' && katDyr(dyr) != null ? { dyr } : {}) };
}

/**
 * Figuren slik de andre i rommet får den: bare kjente felt, korte og ufarlige verdier (de havner i SVG hos alle som ser på).
 * null = ingen lagret figur, da tegnes en fast figur ut fra spillerens nøkkel.
 */
const FIG_PAR = ['haar', 'over', 'under', 'sko', 'hatt', 'hals'], FIG_ORD = ['briller', 'skjegg'], FIG_BRYTER = ['bart', 'vipper', 'fregner', 'leppe', 'skygge', 'ore', 'hoere', 'arr'];
const figOrd = (v) => (typeof v === 'string' && /^[a-z0-9]{0,16}$/i.test(v) ? v : null);
const figFarge = (v) => (typeof v === 'string' && /^#[0-9a-f]{6}$/i.test(v) ? v : null);
export function rensFig(fig) {
  if (!fig || typeof fig !== 'object') return null;
  const hud = figFarge(fig.hud); if (!hud) return null;
  const ut = { hud };
  for (const k of FIG_PAR) { const x = fig[k]; if (x && typeof x === 'object') { const t = figOrd(x.t), f = figFarge(x.f); if (t !== null && f) ut[k] = { t, f }; } }
  if (!ut.over || !ut.over.t) return null;
  for (const k of FIG_ORD) { const v = fig[k] === 1 || fig[k] === true ? (k === 'skjegg' ? 'full' : '') : figOrd(fig[k]); if (v) ut[k] = v; }
  for (const k of FIG_BRYTER) if (fig[k]) ut[k] = 1;
  return ut;
}
