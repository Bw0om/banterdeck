import { FIGUR_VALG } from './figur-ny.js';
// Gjestens figurvalg, og temaer og ting for stua. Felles for server (rom.ts), telefonene og TV-en.

/* Figuren tegnes av kjernen (figur-ny.js). Uten konto velger man bare frisyre, skjegg og farger (FIGUR_VALG);
   klær, hatter, kjæledyr og danser kjøpes med vorskroner i appen og ligger i figuren (fig) på kontoen. */
/** Bevegelsen alle gjør når de trykker på seg selv i stua. */
export const BEVEG_GRATIS = 'vink';

/** Stua kan se annerledes ut. Pluss-temaene velger verten når rommet har Pluss. Julebordstua er gratis i desember. */
export const TEMAER = [
  { id: 'stue', navn: ['Stua', 'The living room'], pluss: false },
  { id: 'hytte', navn: ['Hytta', 'The cabin'], pluss: false },
  { id: 'julebord', navn: ['Julebordet', 'The Christmas party'], pluss: true, gratisI: 'jul' },
];

/** Gulv og lys i rommet. Disko krever Pluss i rommet; lyslenka låses opp som før (fem kvelder). */
export const STIL = { gulv: ['fliser', 'disko'], lys: ['lampe', 'lys', 'diskokule'] };
export const STIL_PLUSS = ['disko', 'diskokule'];
export function rensStil(st) {
  st = st && typeof st === 'object' ? st : {};
  return { gulv: STIL.gulv.includes(st.gulv) ? st.gulv : 'fliser', lys: STIL.lys.includes(st.lys) ? st.lys : 'lampe' };
}
/** Rommet slik verten sist hadde det: lagres sammen med pynten på kontoen. */
export function rensRom(r) {
  if (!r || typeof r !== 'object') return null;
  const st = rensStil(r);
  return { tema: temaFor(r.tema).id, gulv: st.gulv, lys: st.lys, ekstra: (Array.isArray(r.ekstra) ? r.ekstra : []).map(String).filter((id, i, a) => EKSTRA.some((e) => e.id === id) && a.indexOf(id) === i) };
}

/** Hvilken sesong det er nå (norsk tid): 'jul' fra 24. november ut året, '17mai' 1.–17. mai, ellers null. */
export function sesong(naa) {
  const d = new Date(naa || Date.now());
  const o = new Date(d.toLocaleString('en-US', { timeZone: 'Europe/Oslo' }));
  const m = o.getMonth() + 1, dag = o.getDate();
  if ((m === 11 && dag >= 24) || m === 12) return 'jul';
  if (m === 5 && dag <= 17) return '17mai';
  return null;
}

/** Rens gjestens figurvalg {haar, skjegg, fh, fhud, ftopp} og rommet verten sist hadde. Bare verdier fra FIGUR_VALG. */
export function rensPynt(valg) {
  const ut = {};
  if (!valg || typeof valg !== 'object') return ut;
  if (FIGUR_VALG.haar.includes(valg.haar)) ut.haar = valg.haar;
  if (FIGUR_VALG.skjegg.includes(valg.skjegg) && valg.skjegg !== 'ingen') ut.skjegg = valg.skjegg;
  ['fh', 'fhud', 'ftopp'].forEach((k) => { if (FIGUR_VALG[k].includes(valg[k])) ut[k] = valg[k]; });
  const rom = rensRom(valg.rom); if (rom) ut.rom = rom;
  return ut;
}

export function temaFor(id) { return TEMAER.find((t) => t.id === id) || TEMAER[0]; }
/** Kan rommet bruke temaet? Pluss-temaer krever Pluss i rommet, unntatt i sesongen der temaet er gratis. */
export function temaLov(id, harPluss, naa) { const t = temaFor(id); return !t.pluss || !!harPluss || (t.gratisI && t.gratisI === sesong(naa)); }

/** Figuren ser lik ut hver kveld for en konto: en kort nøkkel laget av konto-id-en (aldri selve id-en). */
export function figurNokkel(konto) {
  let h = 2166136261; const t = String(konto);
  for (let i = 0; i < t.length; i++) { h ^= t.charCodeAt(i); h = Math.imul(h, 16777619); }
  return 'k' + (h >>> 0).toString(36);
}

/** Små ting i rommet. Verten låser dem opp – med kontoen sin, eller ved det som skjer i rommet. */
export const EKSTRA = [
  { id: 'plante', navn: ['Plante', 'Plant'], laas: ['Tre kvelder på kontoen din', 'Three nights on your account'], kvelder: 3 },
  { id: 'lys', navn: ['Lyslenke', 'String lights'], laas: ['Fem kvelder på kontoen din', 'Five nights on your account'], kvelder: 5 },
  { id: 'plakat', navn: ['Nyhetsplakat', 'News poster'], laas: ['Spill Kategorikongen i rommet', 'Play Kategorikongen in this room'], lek: 'kategorikongen' },
  { id: 'platespiller', navn: ['Platespiller', 'Record player'], laas: ['Spill Platespilleren i rommet', 'Play The Record Player in this room'], lek: 'platespilleren' },
];
/** Kan verten slå på denne tingen? vert: {kvelder, laast}, historikk: lekene som er spilt i rommet. */
export function ekstraLov(id, vert, historikk) {
  const e = EKSTRA.find((x) => x.id === id); if (!e) return false;
  const v = vert || {};
  if (e.kvelder) return (v.kvelder || 0) >= e.kvelder;
  if (e.lek) return JSON.stringify(historikk || []).toLowerCase().includes(e.lek);   // historikken har navnene på lekene
  return false;
}
