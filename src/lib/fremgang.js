// Nivå, merker, titler og dansetrinn som låses opp – regnet ut på serveren fra det kontoen faktisk har gjort.
// Navnene er de samme som i kjernen (TITLER, MERKER og DANSER i scripts/etasje/prototype.html); plassene i listene
// kommer fra leilighet-varer.js, så en ny tittel i kjernen uten regel her bare forblir låst.
import VARER from './leilighet-varer.js';

/** Poeng: hver lek (minst tre spillere), hver seier og hver kveld */
export const XP = { lek: 10, seier: 15, kveld: 30 };
/** Kontoer laget før denne dagen er grunnleggere */
export const GRUNNLEGGER_FOR = '2027-01-01';
/** Poengene som trengs for å nå et nivå: 0, 30, 90, 180, 300 … (nivå 5 = 300, nivå 15 = 3150, nivå 25 = 9000) */
export const krav = (niva) => 15 * (niva - 1) * niva;

const TITLER = {
  Grunnlegger: (t) => t.grunnlegger, Nybegynner: () => true, 'Skålmester': (t) => t.skaal >= 5, Quizkonge: (t) => t.quiz >= 1,
  Innreder: (t) => t.ute >= 20, Samler: (t) => t.sjeldne >= 5, Vertskap: (t) => t.vert >= 10, Legende: (t) => t.niva >= 25,
};
const MERKER = {
  Grunnlegger: (t) => t.grunnlegger, 'Første vors': (t) => t.kvelder >= 1, 'Ti kvelder': (t) => t.kvelder >= 10, Byttehandel: (t) => t.bytter >= 1,
  'Fullt hus': (t) => t.maks_gjester >= 8, 'Tre på rad': (t) => t.rad_best >= 3, Storsamler: (t) => t.sjeldne >= 10,
};
const DANS = {
  Disko: (t) => t.kvelder >= 5, Snurr: (t) => t.niva >= 5, 'Bølgen': (t) => t.seire >= 10, Hopp: (t) => t.vert >= 3, 'Måneskritt': (t) => t.niva >= 15, Gullregn: (t) => t.grunnlegger,
};
/**
 * Sjeldne ting kan ikke kjøpes. Disse elleve deles ut én gang per konto når kravet er nådd (og kan siden byttes eller
 * gis bort – de låses aldri til kontoen). Kravene er satt høyt med vilje (eier, 11. des 2026): en vanlig kveld gir
 * rundt 100 poeng, så nivå 30 er ca. 115 kvelder. Nøkkelen er tingens id i katalogen.
 * De åtte andre (neon, gulltoalett, svane, gullflaske, gullskal, gullbong, gullsofa, gullkiosk) er nummererte opplag
 * som skal deles ut på annen måte senere – de har ingen regel her.
 */
export const SJELDNE = {
  gteppe: (t) => t.grunnlegger, gplakett: (t) => t.grunnlegger && t.kvelder >= 10, gneon: (t) => t.grunnlegger && t.kvelder >= 50,
  vinnerpokal: (t) => t.seire >= 25, pokal: (t) => t.seire >= 100, krone: (t) => t.rad_best >= 7,
  kule: (t) => t.kvelder >= 50, gstatue: (t) => t.kvelder >= 150, gullplate: (t) => t.vert >= 50,
  drage: (t) => t.niva >= 30, drageh: (t) => t.niva >= 40,
};
const plasser = (navn, regler, t) => (navn || []).map((n, i) => (regler[n] && regler[n](t) ? i : -1)).filter((i) => i >= 0);

/**
 * `tall` er raden fra databasen (fremgang_hent), `rad` leiligheten (det kontoen eier og rommet).
 * Svaret: nivået, poengene, og plassene (indeksene) til titlene, merkene og dansetrinnene kontoen har låst opp.
 */
export function fremgang(tall, rad) {
  const t = { leker: 0, seire: 0, rad_best: 0, skaal: 0, quiz: 0, vert: 0, maks_gjester: 0, bytter: 0, kvelder: 0, laget: '', ...(tall || {}) };
  const eid = (rad && rad.eid) || {}, rom = (rad && rad.data && rad.data.rom) || {};
  t.ute = (rom.ting || []).length + (rom.vegger || []).length;
  t.sjeldne = Object.entries(eid.mobler || {}).reduce((n, [k, ant]) => n + (VARER.mobler[k] && VARER.mobler[k][1] === 2 ? Number(ant) || 0 : 0), 0);
  t.grunnlegger = !!t.laget && t.laget < GRUNNLEGGER_FOR;
  const xp = t.leker * XP.lek + t.seire * XP.seier + t.kvelder * XP.kveld;
  let niva = 1; while (niva < 99 && xp >= krav(niva + 1)) niva++;
  t.niva = niva;
  return { niva, xp, fra: krav(niva), til: krav(niva + 1), kvelder: t.kvelder, seire: t.seire, leker: t.leker,
    titler: plasser(VARER.titler, TITLER, t), merker: plasser(VARER.merker, MERKER, t), dans: plasser(VARER.dansNavn, DANS, t),
    sjeldne: Object.keys(SJELDNE).filter((k) => VARER.mobler[k] && VARER.mobler[k][1] === 2 && SJELDNE[k](t)) };
}

/**
 * Figuren slik andre får den, med det som står på profilkortet (fig.prof): tittelen, mottoet og fargen kontoen har valgt,
 * nivået og merkene – regnet ut her, så kortet aldri viser noe kontoen ikke har. `hent` er rpc, `rens` er rensFig.
 * null = ingen lagret figur.
 */
export async function figMedProf(hent, rens, u, rad) {
  const d = (rad && rad.data) || {}, fig = rens(d.fig);
  if (!fig || !d.prof) return fig;
  try {
    const f = fremgang(await hent('fremgang_hent', { p_user: u }), rad);
    const farge = typeof d.prof.farge === 'string' && /^#[0-9a-f]{6}$/i.test(d.prof.farge) ? d.prof.farge : '#FFE3A3';
    fig.prof = { t: d.prof.tittel | 0, m: d.prof.motto | 0, f: farge, n: f.niva, k: f.merker.slice(0, 12) };
  } catch { /* uten tall: kortet viser bare navn og figur */ }
  return fig;
}
