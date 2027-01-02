// Databasen hos Cloudflare (D1). Hver funksjon har samme navn, argumenter og svar som databasefunksjonen den erstatter
// (rpc('gjeng_tilgang', …) i src/lib), så resten av koden ikke merker hvor dataene bor.
// Avvik fra den gamle: «pluss_gratis» er én gratis kveld per konto (uten e-postsjekken – kontoene her kommer fra Apple).

import { OPPDRAG, periode, dagens, ukens } from '../../src/lib/oppdrag.js';
import { MARKED, AUKSJON, OPPLAG, vareInfo, nyLeilighet, depositum, minsteBud } from '../../src/lib/leilighet.js';

type Arg = Record<string, any>;
type Db = D1Database;
const naa = () => new Date().toISOString();
const om = (ms: number, fra = Date.now()) => new Date(fra + ms).toISOString();
const DOGN = 24 * 60 * 60 * 1000;
const KODETEGN = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const json = (t: unknown, ellers: any) => { try { return t == null ? ellers : JSON.parse(String(t)); } catch { return ellers; } };
/** Leiligheten til en konto, med versjonen den ble lest i (for venner, gaver og bytte) */
/** Har en av de to blokkert den andre? */
async function erBlokkert(db: any, a: string, b: string) {
  return !!(a && b && await db.prepare('SELECT 1 FROM blokk WHERE (a = ?1 AND b = ?2) OR (a = ?2 AND b = ?1)').bind(a, b).first());
}
async function lesLeil(db: any, u: string) {
  const r = await db.prepare('SELECT user_id, saldo, eid, data, versjon FROM leilighet WHERE user_id = ?').bind(String(u || '')).first();
  return r ? { u: r.user_id as string, saldo: Number(r.saldo) || 0, eid: json(r.eid, {}) as any, data: json(r.data, null) as any, versjon: r.versjon as number } : null;
}
/**
 * Det som ligger i Sekken: det kontoen eier minus det som står ute i rommet. Bare det kan gis bort eller byttes.
 * eid.fast = eksemplarer som hører til kontoen og aldri kan gis bort eller byttes (visningsmøbler gitt av admin):
 * de trekkes fra til slutt, så bare det kontoen har skaffet seg selv, kan gå videre.
 */
function ledig(l: { eid: any; data: any }): Record<string, number> {
  if (!l.data) return {};   // ingen lagret leilighet ennå: startmøblene står ute i rommet hos appen
  const ute: Record<string, number> = {}, rom = l.data.rom || {};
  for (const m of [...(rom.ting || []), ...(rom.vegger || [])]) ute[m.k] = (ute[m.k] || 0) + 1;
  const ut: Record<string, number> = {};
  const fast: Record<string, any> = (l.eid && l.eid.fast) || {};
  for (const [k, n] of Object.entries((l.eid && l.eid.mobler) || {})) {
    const eid = Number(n) || 0, igjen = Math.min(eid - (ute[k] || 0), eid - (Number(fast[k]) || 0));
    if (igjen > 0) ut[k] = igjen;
  }
  return ut;
}
/** Flytter ting fra ett eie til et annet. «rev» teller opp, så en telefon med gammel Sekk ikke kan lagre over det nye. */
function flytt(fra: any, til: any, ting: Record<string, any>) {
  fra.mobler = fra.mobler || {}; til.mobler = til.mobler || {};
  for (const [k, n] of Object.entries(ting)) {
    const ant = Number(n) || 0;
    fra.mobler[k] = (fra.mobler[k] || 0) - ant; if (fra.mobler[k] <= 0) delete fra.mobler[k];
    til.mobler[k] = (til.mobler[k] || 0) + ant;
  }
  fra.rev = (fra.rev || 0) + 1; til.rev = (til.rev || 0) + 1;
}
/**
 * Skriver to leiligheter i én setning: begge må stå i versjonen de ble lest i, ellers skrives ingen av dem.
 * xKr/yKr er endringen i saldo (vorskroner i et bytte). Saldoen ble lest i samme versjon, så den kan ikke ha endret seg.
 */
async function skrivTo(db: any, x: { u: string; eid: any; versjon: number }, y: { u: string; eid: any; versjon: number }, xKr = 0, yKr = 0) {
  const r = await db.prepare(`UPDATE leilighet SET eid = CASE user_id WHEN ?1 THEN ?2 ELSE ?3 END, saldo = saldo + CASE user_id WHEN ?1 THEN ?8 ELSE ?9 END, versjon = versjon + 1, oppdatert = ?4
    WHERE user_id IN (?1, ?5) AND (SELECT COUNT(*) FROM leilighet WHERE (user_id = ?1 AND versjon = ?6) OR (user_id = ?5 AND versjon = ?7)) = 2`)
    .bind(x.u, JSON.stringify(x.eid), JSON.stringify(y.eid), naa(), y.u, x.versjon, y.versjon, xKr, yKr).run();
  return r.meta.changes === 2;
}
/** Numrene som går når `n` eksemplarer skifter eier: først de avsenderen har valgt (og faktisk eier), så de høyeste av resten. */
function velgNr(alle: number[], n: any, valgt?: any): number[] {
  const ant = Math.max(0, Math.min(alle.length, Math.trunc(Number(n) || 0)));
  const ut: number[] = [];
  for (const x of Array.isArray(valgt) ? valgt : []) { const nr = Math.trunc(Number(x)); if (ut.length < ant && alle.includes(nr) && !ut.includes(nr)) ut.push(nr); }
  for (let i = alle.length - 1; i >= 0 && ut.length < ant; i--) if (!ut.includes(alle[i])) ut.push(alle[i]);
  return ut.sort((a, b) => a - b);
}
/** Numrene følger tingen: de avsenderen har valgt (`valgt`), ellers de høyeste han har (så han beholder det laveste). Ting uten opplag har ingen rader. */
async function flyttOpplag(db: any, fra: string, til: string, ting: Record<string, any>, valgt?: Record<string, any>) {
  const alle = await opplagFor(db, fra), s: any[] = [];
  for (const [k, n] of Object.entries(ting)) {
    for (const nr of velgNr(alle[k] || [], n, valgt && valgt[k])) s.push(db.prepare('UPDATE opplag SET eier = ?1 WHERE ting = ?2 AND eier = ?3 AND nr = ?4').bind(til, k, fra, nr));
  }
  if (s.length) await db.batch(s);
}
/** Numrene en konto har, per ting: { neon: [3, 12] } */
async function opplagFor(db: any, u: string): Promise<Record<string, number[]>> {
  const r = await db.prepare('SELECT ting, nr FROM opplag WHERE eier = ? ORDER BY nr').bind(u).all();
  const ut: Record<string, number[]> = {};
  for (const x of r.results as any[]) (ut[x.ting] = ut[x.ting] || []).push(x.nr);
  return ut;
}
/** Hvor mye kontoen har sendt fra seg i bytter i dag */
async function sendtIDag(db: any, u: string) {
  const r = await db.prepare('SELECT sum FROM kroner_sendt WHERE user_id = ? AND dag = ?').bind(u, naa().slice(0, 10)).first();
  return r ? Number(r.sum) || 0 : 0;
}
/** Avgiften på vorskroner i et bytte: rundes opp, så små beløp ikke slipper unna. Den forsvinner ut av spillet. */
const avgiftAv = (kr: number, prosent: number) => Math.ceil(kr * prosent / 100);
function nyKode(n: number) {
  const a = new Uint32Array(n); crypto.getRandomValues(a);
  return Array.from(a, (x) => KODETEGN[x % KODETEGN.length]).join('');
}
const rensKode = (k: any) => String(k || '').trim().toUpperCase();

/** Fristen for å ønske seg et unikt kjæledyr: to måneder fra 12. des 2026 (eier) */
const DYR_ONSKE_FRIST = '2027-02-12T23:00:00.000Z';
async function plussStatus(db: Db, u: string) {
  const r = await db.prepare('SELECT til, gratis_brukt, kveldspass FROM pluss WHERE user_id = ?').bind(u).first<any>();
  return { til: r ? r.til : null, gratisBrukt: !!(r && r.gratis_brukt), aktiv: !!(r && r.til && r.til > naa()), kveldspass: r ? r.kveldspass : 0 };
}
/** Legger tid til Pluss: fra nå, eller fra der den allerede varer til. */
async function plussLegg(db: Db, u: string, ms: number, ekstra = '') {
  const t = naa();
  await db.prepare('INSERT INTO pluss (user_id, oppdatert) VALUES (?, ?) ON CONFLICT DO NOTHING').bind(u, t).run();
  const r = await db.prepare('SELECT til FROM pluss WHERE user_id = ?').bind(u).first<any>();
  const fra = Math.max(Date.now(), r && r.til ? Date.parse(r.til) || 0 : 0);
  await db.prepare(`UPDATE pluss SET til = ?, oppdatert = ?${ekstra} WHERE user_id = ?`).bind(om(ms, fra), t, u).run();
}
// ---------- oppdrag og markedsplass (eier, 16. des 2026) ----------
/**
 * Økonomien i tall (migrering 0016): vorskroner som kom inn i spillet eller gikk ut, summert per uke – aldri per konto.
 * Inn: lek, vert, oppdrag, niva, mellomlegg, selg. Ut: butikk, avgift. Telles ved siden av; feiler aldri det som skjedde.
 */
async function krLogg(db: Db, hva: string, kr: number) {
  const n = Math.trunc(Number(kr) || 0); if (!n) return;
  try { await db.prepare('INSERT INTO kr_logg (uke, hva, kr) VALUES (?, ?, ?) ON CONFLICT (uke, hva) DO UPDATE SET kr = kr + excluded.kr').bind(periode().uke, hva, n).run(); }
  catch (e) { console.warn('kr_logg:', (e as Error).message); }
}
/** Vorskroner rett på saldoen (oppdrag, ukeskiste, invitasjon): utenom taket per dag for leker. */
async function giKr(db: Db, u: string, kr: number, hva = 'oppdrag') {
  if (!(await FUNKSJONER.leilighet_hent(db, { p_user: u, p_start: nyLeilighet() }))) return false;
  await db.prepare('UPDATE leilighet SET saldo = saldo + ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ?').bind(kr, naa(), u).run();
  await krLogg(db, hva, kr);
  return true;
}
/** En beskjed om noe som er betalt: telefonen viser den én gang (oppdrag_nye) */
const meld = (db: Db, u: string, per: string, id: string, kr: number) =>
  db.prepare('INSERT INTO oppdrag (user_id, periode, id, n, kr, ferdig, sett) VALUES (?, ?, ?, 1, ?, ?, 0) ON CONFLICT DO NOTHING').bind(u, per, id, kr, naa()).run();
/** Ett stempel om dagen. Når kortet er fullt, åpnes ukeskista og kortet begynner på nytt. */
async function stempel(db: Db, u: string, dag: string) {
  await db.prepare('INSERT INTO stempler (user_id) VALUES (?) ON CONFLICT DO NOTHING').bind(u).run();
  const r = await db.prepare('UPDATE stempler SET antall = antall + 1, sist = ?1 WHERE user_id = ?2 AND (sist IS NULL OR sist != ?1) RETURNING antall').bind(dag, u).first<any>();
  if (!r || r.antall < OPPDRAG.stempler) return;
  const k = await db.prepare('UPDATE stempler SET antall = 0, kister = kister + 1 WHERE user_id = ? AND antall >= ? RETURNING kister').bind(u, OPPDRAG.stempler).first<any>();
  if (k && await giKr(db, u, OPPDRAG.kisteKr)) await meld(db, u, 'kiste', 'kiste:' + k.kister, OPPDRAG.kisteKr);
}
/**
 * Invitasjon: den vervede har spilt `med[verver]` leker sammen med den som vervet. Etter OPPDRAG.vervLeker leker får begge
 * vorskroner, én gang, og høyst OPPDRAG.vervMaaned ganger per verver i løpet av 30 dager (ellers prøves det neste gang).
 * Telles bare fra den vervedes side, så samme lek ikke telles to ganger.
 */
async function vervSammen(db: Db, u: string, med: Record<string, any>) {
  const v = await db.prepare('SELECT verver FROM vervinger WHERE vervet = ? AND kr IS NULL').bind(u).first<any>();
  if (!v) return;
  const n = Math.max(0, Math.min(60, Math.trunc(Number(med[v.verver]) || 0)));
  const r = n ? await db.prepare('UPDATE vervinger SET sammen = sammen + ? WHERE vervet = ? AND kr IS NULL RETURNING sammen').bind(n, u).first<any>()
    : await db.prepare('SELECT sammen FROM vervinger WHERE vervet = ? AND kr IS NULL').bind(u).first<any>();
  if (!r || r.sammen < OPPDRAG.vervLeker) return;
  const brukt = await db.prepare('SELECT count(*) AS n FROM vervinger WHERE verver = ? AND kr > ?').bind(v.verver, om(-30 * DOGN)).first<any>();
  if (brukt && brukt.n >= OPPDRAG.vervMaaned) return;
  if (!(await db.prepare('UPDATE vervinger SET kr = ? WHERE vervet = ? AND kr IS NULL').bind(naa(), u).run()).meta.changes) return;
  const t = String(Date.now());
  if (await giKr(db, v.verver, OPPDRAG.vervKr, 'verv')) await meld(db, v.verver, 'verv', 'v:' + t, OPPDRAG.vervKr);
  if (await giKr(db, u, OPPDRAG.vervKr, 'verv')) await meld(db, u, 'verv', 'i:' + t, OPPDRAG.vervKr);
}
/** Finnes leiligheten akkurat slik vi nettopp skrev den? Brukes som vilkår, så flere skrivinger lykkes sammen eller ikke i det hele tatt. */
const SKREVET = 'EXISTS (SELECT 1 FROM leilighet WHERE user_id = ? AND versjon = ? AND eid = ?)';
/** Snittprisen per ting for salg de siste dagene: { sofa: { snitt, antall } } */
async function snittFor(db: Db, ting: string[]) {
  const liste = [...new Set(ting)].slice(0, 90);
  if (!liste.length) return {} as Record<string, { snitt: number; antall: number }>;
  const r = await db.prepare(`SELECT ting, avg(pris) AS s, count(*) AS n FROM marked WHERE status = 1 AND endret > ? AND ting IN (${liste.map(() => '?').join(',')}) GROUP BY ting`)
    .bind(om(-MARKED.snittDager * DOGN), ...liste).all<any>();
  return Object.fromEntries(r.results.map((x: any) => [x.ting, { snitt: Math.round(x.s), antall: x.n }]));
}
/** Høyeste pris en ting kan legges ut for: 10 × snittet, ellers 10 × butikkprisen, ellers MARKED.maksPris */
async function maksPrisFor(db: Db, k: string) {
  const s = (await snittFor(db, [k]))[k], info = vareInfo(k);
  return s ? s.snitt * MARKED.ganger : info && info.pris > 0 ? info.pris * MARKED.ganger : MARKED.maksPris;
}
/** Kan kontoen selge? Alder og leker, og hvor mange av hver ting som er kjøpt i butikken for kort tid siden */
async function markedKan(db: Db, u: string) {
  const [b, f, h] = await Promise.all([
    db.prepare('SELECT laget FROM brukere WHERE id = ?').bind(u).first<any>(),
    db.prepare('SELECT leker FROM fremgang WHERE user_id = ?').bind(u).first<any>(),
    db.prepare('SELECT ting, sum(antall) AS n FROM kjopt WHERE user_id = ? AND tid > ? GROUP BY ting').bind(u, om(-MARKED.holdDager * DOGN)).all<any>(),
  ]);
  const dager = b && b.laget ? Math.floor((Date.now() - Date.parse(b.laget)) / DOGN) : 0, leker = f ? Number(f.leker) || 0 : 0;
  return { ok: dager >= MARKED.minDager && leker >= MARKED.minLeker, dager, leker, holdt: Object.fromEntries(h.results.map((x: any) => [x.ting, Number(x.n) || 0])) as Record<string, number> };
}
/** Eiet med én mer eller én mindre av en ting. «rev» teller opp, så en telefon med gammel Sekk må lese på nytt før den lagrer. */
function eieMed(eid: any, k: string, delta: number) {
  const ny = JSON.parse(JSON.stringify(eid || {}));
  ny.mobler = ny.mobler || {};
  ny.mobler[k] = (Number(ny.mobler[k]) || 0) + delta; if (ny.mobler[k] <= 0) delete ny.mobler[k];
  ny.rev = (ny.rev || 0) + 1;
  return ny;
}

/**
 * Avslutter auksjoner som har gått ut (alle kontoer, høyst 20 om gangen). Med bud: vinneren får tingen (budet er alt
 * trukket), selgeren får budet minus avgiften pluss depositumet. Uten bud: tingen går tilbake i selgerens Sekk, og
 * depositumet er borte. Kalles når noen åpner Markedet, beskjedene eller leiligheten – det finnes ingen klokke på serveren.
 */
async function avsluttAuksjoner(db: Db) {
  const t0 = naa();
  const r = await db.prepare('SELECT id, selger, ting, nr, bud, byder, depositum FROM marked WHERE status = 0 AND start IS NOT NULL AND slutt <= ? ORDER BY slutt LIMIT 20').bind(t0).all<any>();
  for (const m of r.results) {
    const mottar: string = m.byder || m.selger, solgt = !!m.byder;
    for (let i = 0; i < 4; i++) {
      const l = await lesLeil(db, mottar);
      if (!l) break;
      const eid = JSON.stringify(eieMed(l.eid, m.ting, 1)), t = naa();
      const faar = solgt ? m.bud - avgiftAv(m.bud, MARKED.avgift) + (Number(m.depositum) || 0) : 0;
      const ferdig = 'EXISTS (SELECT 1 FROM marked WHERE id = ? AND status IN (1, 2) AND endret = ?)';
      const s = [
        db.prepare('UPDATE leilighet SET eid = ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND versjon = ? AND EXISTS (SELECT 1 FROM marked WHERE id = ? AND status = 0)').bind(eid, t, mottar, l.versjon, m.id),
        solgt ? db.prepare(`UPDATE marked SET status = 1, kjoper = ?, pris = ?, sett = 0, endret = ? WHERE id = ? AND status = 0 AND ${SKREVET}`).bind(mottar, m.bud, t, m.id, mottar, l.versjon + 1, eid)
          : db.prepare(`UPDATE marked SET status = 2, endret = ? WHERE id = ? AND status = 0 AND ${SKREVET}`).bind(t, m.id, mottar, l.versjon + 1, eid),
      ];
      if (solgt) s.push(db.prepare(`UPDATE leilighet SET saldo = saldo + ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND ${ferdig}`).bind(faar, t, m.selger, m.id, t));
      if (m.nr != null) s.push(db.prepare(`UPDATE opplag SET eier = ? WHERE ting = ? AND nr = ? AND eier = ? AND ${ferdig}`).bind(mottar, m.ting, m.nr, 'm' + m.id, m.id, t));
      const svar = await db.batch(s);
      if (!svar[1].meta.changes) continue;
      if (solgt) { await krLogg(db, 'avgift', avgiftAv(m.bud, MARKED.avgift)); await meld(db, mottar, 'gave', 'vant:' + m.ting + ':' + m.id, m.bud); }
      else { await krLogg(db, 'avgift', Number(m.depositum) || 0); await meld(db, mottar, 'gave', 'utlopt:' + m.ting + ':' + m.id, 0); }
      break;
    }
  }
}

/** Oppdrag skal aldri stoppe det som utløste dem (besøk, liker, gaver, leker) */
const oppdragFeil = (e: any) => { console.warn('Oppdrag feilet:', e && e.message); return [] as string[]; };

const gjengUt = (g: any, u?: string) => ({ id: g.id, navn: g.navn, kode: g.kode, ...(u === undefined ? {} : { eier: g.eier === u }) });

const FUNKSJONER: Record<string, (db: Db, a: Arg) => Promise<any>> = {
  // ---------- profil og pynt ----------
  async brukernavn_ledig(db, a) {
    return !(await db.prepare('SELECT 1 FROM profiler WHERE lower(brukernavn) = lower(?)').bind(a.p_brukernavn).first());
  },
  async sett_brukernavn(db, a) {
    const r = await db.prepare('INSERT INTO profiler (user_id, brukernavn, laget) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(a.p_user, a.p_brukernavn, naa()).run();
    return r.meta.changes > 0;
  },
  /** Velg eller bytt brukernavn. false hvis noen andre har det (store og små bokstaver teller likt). */
  async endre_brukernavn(db, a) {
    if (await db.prepare('SELECT 1 FROM profiler WHERE lower(brukernavn) = lower(?) AND user_id != ?').bind(a.p_brukernavn, a.p_user).first()) return false;
    // Høyst ett bytte i uka. Første valg av navn teller ikke, og samme navn på nytt er ikke et bytte.
    const foer = await db.prepare('SELECT brukernavn, navn_byttet FROM profiler WHERE user_id = ?').bind(a.p_user).first<any>();
    const bytte = !!(foer && foer.brukernavn);
    if (bytte && foer.brukernavn === a.p_brukernavn) return true;
    if (bytte && foer.navn_byttet && foer.navn_byttet > om(-7 * DOGN)) return { vent: new Date(Date.parse(foer.navn_byttet) + 7 * DOGN).toISOString() };
    try {
      await db.prepare('INSERT INTO profiler (user_id, brukernavn, laget) VALUES (?, ?, ?) ON CONFLICT (user_id) DO UPDATE SET brukernavn = excluded.brukernavn, navn_byttet = ?').bind(a.p_user, a.p_brukernavn, naa(), bytte ? naa() : null).run();
      return true;
    } catch { return false; }   // noen andre rakk å ta det i samme øyeblikk
  },
  async pynt_hent(db, a) {
    const [l, p] = await db.batch<any>([
      db.prepare('SELECT id FROM pynt WHERE user_id = ? ORDER BY tid').bind(a.p_user),
      db.prepare('SELECT pynt, kvelder FROM profiler WHERE user_id = ?').bind(a.p_user),
    ]);
    const pr = p.results[0];
    return { laast: l.results.map((x) => x.id), valgt: json(pr && pr.pynt, {}), kvelder: pr ? pr.kvelder : 0 };
  },
  async pynt_velg(db, a) {
    await db.prepare('INSERT INTO profiler (user_id, laget, pynt) VALUES (?, ?, ?) ON CONFLICT (user_id) DO UPDATE SET pynt = excluded.pynt')
      .bind(a.p_user, naa(), JSON.stringify(a.p_valg || {})).run();
    return true;
  },
  async pynt_laas_opp(db, a) {
    const ider: string[] = Array.isArray(a.p_ider) ? a.p_ider.map(String) : [];
    if (!ider.length) return [];
    const t = naa();
    const svar = await db.batch(ider.map((id) => db.prepare('INSERT INTO pynt (user_id, id, tid) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(a.p_user, id, t)));
    return ider.filter((_, i) => svar[i].meta.changes > 0);
  },
  async kveld_tell(db, a) {
    const r = await db.prepare('INSERT INTO profiler (user_id, laget, kvelder) VALUES (?, ?, 1) ON CONFLICT (user_id) DO UPDATE SET kvelder = kvelder + 1 RETURNING kvelder')
      .bind(a.p_user, naa()).first<any>();
    return r ? r.kvelder : 0;
  },
  async konto_rom_spilt(db, a) {
    await db.prepare('INSERT INTO rom_spilt (user_id, tid) VALUES (?, ?) ON CONFLICT DO NOTHING').bind(a.p_user, naa()).run();
    return null;
  },

  // ---------- Pluss ----------
  pluss_status: (db, a) => plussStatus(db, a.p_user),
  async pluss_gi(db, a) {
    await plussLegg(db, a.p_user, Math.max(1, Math.min(Number(a.p_dager) || 0, 3650)) * DOGN);
    return plussStatus(db, a.p_user);
  },
  async pluss_gratis(db, a) {
    const r = await db.prepare('SELECT gratis_brukt FROM pluss WHERE user_id = ?').bind(a.p_user).first<any>();
    // Brukt før: svaret sier nei (som hos Supabase), selv om Pluss ellers er aktiv
    if (r && r.gratis_brukt) return { aktiv: false, grunn: 'brukt' };
    await plussLegg(db, a.p_user, DOGN, ', gratis_brukt = 1');
    return plussStatus(db, a.p_user);
  },
  async kveldspass_bruk(db, a) {
    const r = await db.prepare('UPDATE pluss SET kveldspass = kveldspass - 1 WHERE user_id = ? AND kveldspass > 0').bind(a.p_user).run();
    if (!r.meta.changes) return { ok: false };
    await plussLegg(db, a.p_user, DOGN);
    return { ok: true, status: await plussStatus(db, a.p_user) };
  },
  async gavekode_los(db, a) {
    const kode = rensKode(a.p_kode);
    const g = await db.prepare('SELECT * FROM gavekoder WHERE kode = ?').bind(kode).first<any>();
    if (!g) return { ok: false, melding: 'Fant ikke koden. Sjekk at den er skrevet riktig.' };
    if (g.utloper && g.utloper < naa()) return { ok: false, melding: 'Koden har gått ut.' };
    if (g.brukt >= g.maks) return { ok: false, melding: 'Koden er allerede brukt opp.' };
    // Raden i gavekode_bruk er låsen: samme konto kan ikke løse inn koden to ganger, heller ikke med to trykk samtidig
    const b = await db.prepare('INSERT INTO gavekode_bruk (kode, user_id, tid) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(kode, a.p_user, naa()).run();
    if (!b.meta.changes) return { ok: false, melding: 'Du har allerede brukt denne koden.' };
    const t = await db.prepare('UPDATE gavekoder SET brukt = brukt + 1 WHERE kode = ? AND brukt < maks').bind(kode).run();
    if (!t.meta.changes) {
      await db.prepare('DELETE FROM gavekode_bruk WHERE kode = ? AND user_id = ?').bind(kode, a.p_user).run();
      return { ok: false, melding: 'Koden er allerede brukt opp.' };
    }
    return { ok: true, dager: g.dager, status: await FUNKSJONER.pluss_gi(db, { p_user: a.p_user, p_dager: g.dager }) };
  },

  // ---------- gjenger ----------
  async gjeng_tilgang(db, a) {
    const g = await db.prepare('SELECT g.* FROM gjenger g JOIN gjeng_medlem m ON m.gjeng_id = g.id AND m.user_id = ? WHERE g.id = ?').bind(a.p_user, a.p_id).first<any>();
    return g ? gjengUt(g, a.p_user) : null;
  },
  async gjeng_lag(db, a) {
    const n = await db.prepare('SELECT count(*) AS n FROM gjenger WHERE eier = ?').bind(a.p_user).first<any>();
    if (n && n.n >= 20) return { feil: 'tak', melding: 'Du kan ha maks 20 gjenger.' };
    const id = crypto.randomUUID(), t = naa(), navn = String(a.p_navn || '').trim();
    for (let forsok = 0; forsok < 10; forsok++) {
      const kode = nyKode(8);
      const r = await db.prepare('INSERT INTO gjenger (id, navn, eier, kode, laget) VALUES (?, ?, ?, ?, ?) ON CONFLICT (kode) DO NOTHING').bind(id, navn, a.p_user, kode, t).run();
      if (!r.meta.changes) continue;
      await db.prepare('INSERT INTO gjeng_medlem (gjeng_id, user_id, laget) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(id, a.p_user, t).run();
      return { id, navn, kode, eier: true };
    }
    throw new Error('Fant ingen ledig gjengkode');
  },
  async gjeng_bli_med(db, a) {
    const g = await db.prepare('SELECT * FROM gjenger WHERE kode = ?').bind(rensKode(a.p_kode)).first<any>();
    if (!g) return { feil: 'ukjent', melding: 'Fant ingen gjeng med den koden.' };
    await db.prepare('INSERT INTO gjeng_medlem (gjeng_id, user_id, laget) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(g.id, a.p_user, naa()).run();
    return gjengUt(g);
  },
  async gjeng_mine(db, a) {
    const r = await db.prepare(`SELECT g.id, g.navn, g.kode, g.eier,
        (SELECT count(*) FROM gjeng_kvelder k WHERE k.gjeng_id = g.id) AS kvelder,
        (SELECT max(dato) FROM gjeng_kvelder k WHERE k.gjeng_id = g.id) AS sist
      FROM gjenger g JOIN gjeng_medlem m ON m.gjeng_id = g.id AND m.user_id = ? ORDER BY g.laget DESC`).bind(a.p_user).all<any>();
    return r.results.map((g) => ({ id: g.id, navn: g.navn, kode: g.kode, eier: g.eier === a.p_user, kvelder: g.kvelder, sist: g.sist }));
  },
  async gjeng_hent(db, a) {
    const g = await db.prepare('SELECT * FROM gjenger WHERE kode = ?').bind(rensKode(a.p_kode)).first<any>();
    if (!g) return null;
    const k = await db.prepare('SELECT id, dato, data FROM gjeng_kvelder WHERE gjeng_id = ? ORDER BY dato DESC LIMIT 500').bind(g.id).all<any>();
    return { id: g.id, navn: g.navn, kode: g.kode, eier: g.eier, kvelder: k.results.map((x) => ({ id: x.id, dato: x.dato, data: json(x.data, {}) })) };
  },
  async gjeng_endre(db, a) {
    return (await db.prepare('UPDATE gjenger SET navn = ? WHERE id = ? AND eier = ?').bind(String(a.p_navn || '').trim(), a.p_id, a.p_user).run()).meta.changes > 0;
  },
  async gjeng_forlat(db, a) {
    return (await db.prepare('DELETE FROM gjeng_medlem WHERE gjeng_id = ? AND user_id = ? AND EXISTS (SELECT 1 FROM gjenger g WHERE g.id = gjeng_medlem.gjeng_id AND g.eier <> ?)')
      .bind(a.p_id, a.p_user, a.p_user).run()).meta.changes > 0;
  },
  async gjeng_slett(db, a) {
    const r = await db.prepare('DELETE FROM gjenger WHERE id = ? AND eier = ?').bind(a.p_id, a.p_user).run();
    if (!r.meta.changes) return false;
    await db.batch([db.prepare('DELETE FROM gjeng_medlem WHERE gjeng_id = ?').bind(a.p_id), db.prepare('DELETE FROM gjeng_kvelder WHERE gjeng_id = ?').bind(a.p_id)]);
    return true;
  },
  async gjeng_antall(db, a) {
    const r = await db.prepare('SELECT count(*) AS n FROM gjeng_medlem WHERE gjeng_id = ?').bind(a.p_gjeng).first<any>();
    return r ? r.n : 0;
  },
  async gjeng_lov_hent(db, a) {
    const g = await db.prepare('SELECT lov, lov_versjon FROM gjenger WHERE id = ?').bind(a.p_gjeng).first<any>();
    return g ? { lov: json(g.lov, {}), versjon: g.lov_versjon } : null;
  },
  /** Lagrer bare hvis ingen andre har lagret i mellomtiden. Gir den nye versjonen, ellers null. */
  async gjeng_lov_lagre(db, a) {
    const r = await db.prepare('UPDATE gjenger SET lov = ?, lov_versjon = lov_versjon + 1 WHERE id = ? AND lov_versjon = ? RETURNING lov_versjon')
      .bind(JSON.stringify(a.p_lov || {}), a.p_gjeng, a.p_versjon).first<any>();
    return r ? r.lov_versjon : null;
  },
  async gjeng_kveld_aktiv(db, a) {
    const g = await db.prepare('SELECT kveld_rom FROM gjenger WHERE id = ? AND kveld_start > ?').bind(a.p_gjeng, om(-20 * 60 * 60 * 1000)).first<any>();
    return g ? g.kveld_rom : null;
  },
  async gjeng_kveld_aktiv_sett(db, a) {
    const rom = a.p_rom == null ? null : String(a.p_rom);
    await db.prepare('UPDATE gjenger SET kveld_rom = ?, kveld_start = ? WHERE id = ?').bind(rom, rom === null ? null : naa(), a.p_gjeng).run();
    return null;
  },
  async gjeng_kveld_lagre(db, a) {
    await db.prepare('INSERT INTO gjeng_kvelder (gjeng_id, rom, dato, data) VALUES (?, ?, ?, ?) ON CONFLICT (gjeng_id, rom) DO UPDATE SET data = excluded.data, dato = excluded.dato')
      .bind(a.p_gjeng, a.p_rom, naa(), JSON.stringify(a.p_data || {})).run();
    return null;
  },
  async gjeng_kveld_slett(db, a) {
    return (await db.prepare('DELETE FROM gjeng_kvelder WHERE id = ? AND gjeng_id = ? AND EXISTS (SELECT 1 FROM gjenger g WHERE g.id = gjeng_kvelder.gjeng_id AND g.eier = ?)')
      .bind(a.p_kveld, a.p_gjeng, a.p_user).run()).meta.changes > 0;
  },

  // ---------- kjøp (Apple): samme kjøp gir Pluss bare én gang ----------
  async betaling_hent(db, a) {
    return (await db.prepare('SELECT * FROM betalinger WHERE ref = ?').bind(a.p_ref).first<any>()) || null;
  },
  async betaling_lag(db, a) {
    await db.prepare('INSERT INTO betalinger (ref, user_id, produkt, belop_ore, laget) VALUES (?, ?, ?, ?, ?)').bind(a.p_ref, a.p_user, a.p_produkt, a.p_belop, naa()).run();
    return null;
  },
  async betaling_fullfor(db, a) {
    const b = await db.prepare("UPDATE betalinger SET status = 'fullfort', fullfort = ? WHERE ref = ? AND status = 'startet' RETURNING *").bind(naa(), a.p_ref).first<any>();
    if (b && b.user_id) await plussLegg(db, b.user_id, (b.produkt === 'aar' ? 365 : 1) * DOGN);
    return (await db.prepare('SELECT * FROM betalinger WHERE ref = ?').bind(a.p_ref).first<any>()) || null;
  },

  // ---------- det romverten ikke har: varsler i nettleseren og børsstatistikk ----------
  gjeng_varsel_mottakere: async () => [],
  gjeng_varsel_lagre: async () => null,
  gjeng_varsel_fjern: async () => null,

  // ---------- egne kortstokker og kontodata (favoritter, replikker) ----------
  async kortstokker_liste(db, a) {
    const r = await db.prepare('SELECT id, navn, kort, oppdatert, delt FROM kortstokker WHERE user_id = ? ORDER BY oppdatert DESC LIMIT 100').bind(a.p_user).all<any>();
    return r.results.map((s) => ({ id: s.id, navn: s.navn, kort: json(s.kort, []), oppdatert: s.oppdatert, delt: !!s.delt }));
  },
  async kortstokk_lagre(db, a) {
    const t = naa(), kort = JSON.stringify(a.p_kort || []), navn = String(a.p_navn || 'Uten navn');
    let id = a.p_id ? String(a.p_id) : '';
    if (id) {
      if (!(await db.prepare('UPDATE kortstokker SET navn = ?, kort = ?, oppdatert = ? WHERE id = ? AND user_id = ?').bind(navn, kort, t, id, a.p_user).run()).meta.changes) return null;
    } else {
      const n = await db.prepare('SELECT count(*) AS n FROM kortstokker WHERE user_id = ?').bind(a.p_user).first<any>();
      if (n && n.n >= 100) return { feil: 'tak' };
      id = crypto.randomUUID();
      await db.prepare('INSERT INTO kortstokker (id, user_id, navn, kort, oppdatert) VALUES (?, ?, ?, ?, ?)').bind(id, a.p_user, navn, kort, t).run();
    }
    const s = await db.prepare('SELECT id, navn, kort, oppdatert, delt FROM kortstokker WHERE id = ?').bind(id).first<any>();
    return s ? { id: s.id, navn: s.navn, kort: json(s.kort, []), oppdatert: s.oppdatert, delt: !!s.delt } : null;
  },
  async kortstokk_del(db, a) {
    return (await db.prepare('UPDATE kortstokker SET delt = ? WHERE id = ? AND user_id = ?').bind(a.p_delt ? 1 : 0, a.p_id, a.p_user).run()).meta.changes > 0;
  },
  async kortstokk_slett(db, a) {
    return (await db.prepare('DELETE FROM kortstokker WHERE id = ? AND user_id = ?').bind(a.p_id, a.p_user).run()).meta.changes > 0;
  },
  async delt_kortstokk(db, a) {
    const s = await db.prepare('SELECT navn, kort FROM kortstokker WHERE id = ? AND delt = 1').bind(a.p_id).first<any>();
    return s ? { navn: s.navn, kort: json(s.kort, []) } : null;
  },
  async kontodata_hent(db, a) {
    const r = await db.prepare('SELECT data FROM kontodata WHERE user_id = ?').bind(a.p_user).first<any>();
    return json(r && r.data, {});
  },
  /** Slår endringen sammen med det som ligger der, så replikker og favoritter ikke overskriver hverandre. */
  async kontodata_lagre(db, a) {
    const r = await db.prepare('SELECT data FROM kontodata WHERE user_id = ?').bind(a.p_user).first<any>();
    const ny = JSON.stringify({ ...json(r && r.data, {}), ...(a.p_endring || {}) });
    if (ny.length > 200_000) return false;
    await db.prepare('INSERT INTO kontodata (user_id, data, oppdatert) VALUES (?, ?, ?) ON CONFLICT (user_id) DO UPDATE SET data = excluded.data, oppdatert = excluded.oppdatert').bind(a.p_user, ny, naa()).run();
    return true;
  },

  // ---------- leiligheten: det kontoen eier, vorskronene, besøk og liker ----------
  /** Leiligheten til kontoen. Finnes den ikke, lages den med startpakken (p_start) – uten startpakke er svaret null. */
  async leilighet_hent(db, a) {
    const les = () => db.prepare('SELECT pid, saldo, eid, data, versjon, besok, liker FROM leilighet WHERE user_id = ?').bind(a.p_user).first<any>();
    let r = await les();
    if (!r && a.p_start) {
      const t = naa();
      await db.prepare('INSERT INTO leilighet (user_id, pid, saldo, eid, laget, oppdatert) VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT (user_id) DO NOTHING')
        .bind(a.p_user, nyKode(12).toLowerCase(), Number(a.p_start.saldo) || 0, JSON.stringify(a.p_start.eid || {}), t, t).run();
      r = await les();
    }
    return r ? { pid: r.pid, saldo: r.saldo, eid: json(r.eid, {}), data: json(r.data, null), versjon: r.versjon, besok: r.besok, liker: r.liker } : null;
  },
  /** Skriver leiligheten hvis ingen andre har skrevet siden den ble lest (p_versjon). false = les på nytt og prøv igjen. */
  async leilighet_skriv(db, a) {
    if (!Number.isFinite(Number(a.p_saldo)) || Number(a.p_saldo) < 0) return false;   // aldri en saldo som ikke er et tall
    const r = await db.prepare('UPDATE leilighet SET saldo = ?, eid = ?, data = ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND versjon = ?')
      .bind(Number(a.p_saldo) || 0, JSON.stringify(a.p_eid || {}), JSON.stringify(a.p_data || null), naa(), a.p_user, Number(a.p_versjon) || 0).run();
    return r.meta.changes > 0;
  },
  /** En annens leilighet. Besøket telles én gang per gjest per dag, og aldri når du ser på din egen. */
  async leilighet_vis(db, a) {
    const r = await db.prepare('SELECT l.user_id, l.pid, l.data, l.besok, l.liker, p.brukernavn FROM leilighet l LEFT JOIN profiler p ON p.user_id = l.user_id WHERE l.pid = ? AND l.data IS NOT NULL')
      .bind(String(a.p_pid || '')).first<any>();
    if (!r) return null;
    if (a.p_gjest && a.p_gjest !== r.user_id && await erBlokkert(db, String(a.p_gjest), r.user_id)) return null;
    let besok = r.besok;
    if (a.p_gjest && a.p_gjest !== r.user_id) {
      const ny = await db.prepare('INSERT INTO leilighet_besok (eier, gjest, dag) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(r.user_id, a.p_gjest, naa().slice(0, 10)).run();
      if (ny.meta.changes > 0) {
        await db.prepare('UPDATE leilighet SET besok = besok + 1 WHERE user_id = ?').bind(r.user_id).run(); besok++;
        await FUNKSJONER.oppdrag_tell(db, { p_user: a.p_gjest, p_hva: { besok: 1 } }).catch(oppdragFeil);
      }
    }
    const likt = !!(a.p_gjest && await db.prepare('SELECT 1 FROM leilighet_liker WHERE eier = ? AND gjest = ?').bind(r.user_id, a.p_gjest).first());
    return { pid: r.pid, navn: r.brukernavn || '', data: json(r.data, null), besok, liker: r.liker, likt, min: a.p_gjest === r.user_id };
  },
  /** Lik eller slutt å like en leilighet (ikke din egen). */
  async leilighet_lik(db, a) {
    const r = await db.prepare('SELECT user_id, liker FROM leilighet WHERE pid = ?').bind(String(a.p_pid || '')).first<any>();
    if (!r || !a.p_gjest || r.user_id === a.p_gjest) return null;
    const bort = await db.prepare('DELETE FROM leilighet_liker WHERE eier = ? AND gjest = ?').bind(r.user_id, a.p_gjest).run();
    if (bort.meta.changes > 0) { await db.prepare('UPDATE leilighet SET liker = max(0, liker - 1) WHERE user_id = ?').bind(r.user_id).run(); return { liker: Math.max(0, r.liker - 1), likt: false }; }
    await db.prepare('INSERT INTO leilighet_liker (eier, gjest, tid) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(r.user_id, a.p_gjest, naa()).run();
    await db.prepare('UPDATE leilighet SET liker = liker + 1 WHERE user_id = ?').bind(r.user_id).run();
    await FUNKSJONER.oppdrag_tell(db, { p_user: a.p_gjest, p_hva: { lik: 1 } }).catch(oppdragFeil);
    return { liker: r.liker + 1, likt: true };
  },
  /** Leiligheter å besøke: de i lobbyen (p_pider), noen tilfeldige, de mest besøkte og de minst besøkte. Aldri din egen. */
  async leilighet_liste(db, a) {
    const fra = 'SELECT l.pid, l.besok, l.liker, p.brukernavn FROM leilighet l JOIN profiler p ON p.user_id = l.user_id WHERE l.data IS NOT NULL AND p.brukernavn IS NOT NULL AND l.user_id != ?1 AND l.user_id NOT IN (SELECT b FROM blokk WHERE a = ?1 UNION SELECT a FROM blokk WHERE b = ?1)';
    const ut = (r: any) => ({ pid: r.pid, navn: r.brukernavn, besok: r.besok, liker: r.liker });
    const u = String(a.p_user || ''), pider: string[] = (Array.isArray(a.p_pider) ? a.p_pider : []).map(String).slice(0, 16);
    const [tilf, pop, lite, lobby] = await Promise.all([
      db.prepare(fra + ' ORDER BY random() LIMIT 8').bind(u).all<any>(),
      db.prepare(fra + ' AND l.besok > 0 ORDER BY l.besok DESC LIMIT 8').bind(u).all<any>(),
      db.prepare(fra + ' ORDER BY l.besok ASC, l.oppdatert DESC LIMIT 8').bind(u).all<any>(),
      pider.length ? db.prepare(fra + ` AND l.pid IN (${pider.map((_, i) => '?' + (i + 2)).join(',')})`).bind(u, ...pider).all<any>() : Promise.resolve({ results: [] as any[] }),
    ]);
    return { lobby: lobby.results.map(ut), tilfeldige: tilf.results.map(ut), populaere: pop.results.map(ut), lite: lite.results.map(ut) };
  },
  // ---------- fremgang: det nivå, merker og titler regnes ut av ----------
  /**
   * Teller opp: p_leker, p_res (1 = seier, 0 = ikke, i rekkefølge – styrer «på rad»), p_skaal, p_quiz, p_vert, p_gjester, p_bytter.
   * Det samme teller på oppdragene, sammen med p_stor (leker med 5 eller flere). p_med = { konto: leker spilt sammen } (invitasjoner).
   */
  async fremgang_tell(db, a) {
    const u = String(a.p_user || ''); if (!u) return null;
    const n = (x: any) => Math.max(0, Math.trunc(Number(x) || 0));
    await db.prepare('INSERT INTO fremgang (user_id) VALUES (?) ON CONFLICT (user_id) DO NOTHING').bind(u).run();
    const r = await db.prepare('SELECT rad, rad_best FROM fremgang WHERE user_id = ?').bind(u).first<any>();
    let rad = r ? r.rad : 0, best = r ? r.rad_best : 0, seire = 0;
    for (const x of (Array.isArray(a.p_res) ? a.p_res : []).slice(0, 60)) { if (x) { rad++; seire++; if (rad > best) best = rad; } else rad = 0; }
    await db.prepare('UPDATE fremgang SET leker = leker + ?, seire = seire + ?, rad = ?, rad_best = ?, skaal = skaal + ?, quiz = quiz + ?, vert = vert + ?, bytter = bytter + ?, maks_gjester = max(maks_gjester, ?) WHERE user_id = ?')
      .bind(n(a.p_leker), seire, rad, best, n(a.p_skaal), n(a.p_quiz), n(a.p_vert), n(a.p_bytter), n(a.p_gjester), u).run();
    await FUNKSJONER.oppdrag_tell(db, { p_user: u, p_hva: { leker: n(a.p_leker), seire, quiz: n(a.p_quiz), skaal: n(a.p_skaal), vert: n(a.p_vert), bytte: n(a.p_bytter), stor: n(a.p_stor) } }).catch(oppdragFeil);
    if (a.p_med && typeof a.p_med === 'object') await vervSammen(db, u, a.p_med).catch(oppdragFeil);
    return true;
  },
  /** Tallene for én konto, med antall kvelder og når kontoen ble laget. */
  async fremgang_hent(db, a) {
    const u = String(a.p_user || '');
    const [f, p, b] = await Promise.all([
      db.prepare('SELECT leker, seire, rad_best, skaal, quiz, vert, maks_gjester, bytter FROM fremgang WHERE user_id = ?').bind(u).first<any>(),
      db.prepare('SELECT kvelder FROM profiler WHERE user_id = ?').bind(u).first<any>(),
      db.prepare('SELECT laget FROM brukere WHERE id = ?').bind(u).first<any>(),
    ]);
    return { ...(f || {}), kvelder: p ? p.kvelder : 0, laget: b ? b.laget : '' };
  },

  // ---------- venner, gaver og bytte ----------
  /** Kontoen bak et brukernavn eller en leilighetsadresse (pid). null hvis den ikke finnes eller ikke har leilighet ennå. */
  async venner_finn(db, a) {
    const r = a.p_pid
      ? await db.prepare('SELECT user_id FROM leilighet WHERE pid = ?').bind(String(a.p_pid)).first<any>()
      : await db.prepare('SELECT l.user_id FROM profiler p JOIN leilighet l ON l.user_id = p.user_id WHERE lower(p.brukernavn) = lower(?)').bind(String(a.p_navn || '')).first<any>();
    return r ? r.user_id : null;
  },
  /** Vennene dine, og forespørslene som venter (inn = til deg, ut = fra deg). */
  async venner_liste(db, a) {
    const u = String(a.p_user || '');
    const r = await db.prepare(`SELECT v.a, v.status, l.pid, l.data, l.hjemme, p.brukernavn FROM venner v
      JOIN leilighet l ON l.user_id = CASE WHEN v.a = ?1 THEN v.b ELSE v.a END
      LEFT JOIN profiler p ON p.user_id = l.user_id WHERE v.a = ?1 OR v.b = ?1 ORDER BY lower(p.brukernavn)`).bind(u).all<any>();
    const ut = { venner: [] as any[], inn: [] as any[], ut: [] as any[] }, nylig = new Date(Date.now() - 150000).toISOString();
    for (const x of r.results) {
      const rad: any = { pid: x.pid, navn: x.brukernavn || '', fig: (json(x.data, null) || {}).fig || null };
      if (x.status === 1 && x.hjemme && x.hjemme > nylig) rad.hjemme = true;
      (x.status === 1 ? ut.venner : x.a === u ? ut.ut : ut.inn).push(rad);
    }
    return ut;
  },
  /**
   * Hjemme sammen: får p_user være til stede i leiligheten p_pid (tom = sin egen)? Bare eieren og eierens venner,
   * og ikke når døra er låst. Svarer med eierens leilighet og den som kommer, slik de andre skal se dem.
   */
  async hjem_inn(db, a) {
    const u = String(a.p_user || ''), pid = String(a.p_pid || '');
    const les = (hvor: string, x: string) => db.prepare('SELECT l.user_id, l.pid, l.data, l.versjon, p.brukernavn FROM leilighet l LEFT JOIN profiler p ON p.user_id = l.user_id WHERE ' + hvor + ' = ?').bind(x).first<any>();
    const meg = await les('l.user_id', u);
    if (!meg) return { feil: 'ugyldig' };
    const eier = !pid || pid === meg.pid ? meg : await les('l.pid', pid);
    if (!eier) return { feil: 'finnes-ikke' };
    const ut = (r: any) => ({ pid: r.pid, navn: r.brukernavn || '', data: json(r.data, null), versjon: r.versjon });
    if (eier.user_id === u) return { erEier: true, eier: ut(eier), meg: ut(meg) };
    if (!(await FUNKSJONER.venner_er(db, { p_user: u, p_annen: eier.user_id }))) return { feil: 'ikke-venn' };
    return { erEier: false, eier: ut(eier), meg: ut(meg) };
  },
  /** Eieren er hjemme akkurat nå (p_borte: gikk nettopp). */
  async hjem_stempel(db, a) {
    await db.prepare('UPDATE leilighet SET hjemme = ? WHERE user_id = ?').bind(a.p_borte ? null : naa(), String(a.p_user || '')).run();
    return true;
  },
  async venner_er(db, a) {
    return !!(await db.prepare('SELECT 1 FROM venner WHERE status = 1 AND ((a = ?1 AND b = ?2) OR (a = ?2 AND b = ?1))').bind(String(a.p_user), String(a.p_annen)).first());
  },
  /** spor (spør, eller godta hvis den andre alt har spurt), godta, fjern (avslå, trekke tilbake eller slutte å være venner). */
  async venner_sett(db, a) {
    const u = String(a.p_user || ''), v = String(a.p_annen || '');
    if (!u || !v || u === v) return { feil: 'ugyldig' };
    if (a.p_hva === 'fjern') { await db.prepare('DELETE FROM venner WHERE (a = ?1 AND b = ?2) OR (a = ?2 AND b = ?1)').bind(u, v).run(); return { ok: true }; }
    if (await erBlokkert(db, u, v)) return { feil: 'finnes-ikke' };
    const godta = await db.prepare('UPDATE venner SET status = 1 WHERE a = ? AND b = ? AND status = 0').bind(v, u).run();
    if (godta.meta.changes > 0 || a.p_hva === 'godta') return { ok: true, venn: godta.meta.changes > 0 };
    const n = await db.prepare('SELECT COUNT(*) AS n FROM venner WHERE a = ?1 OR b = ?1').bind(u).first<any>();
    if ((n ? n.n : 0) >= 200) return { feil: 'fullt' };
    await db.prepare('INSERT INTO venner (a, b, status, laget) VALUES (?, ?, 0, ?) ON CONFLICT DO NOTHING').bind(u, v, naa()).run();
    return { ok: true, venn: false };
  },
  /** Gir én ting fra Sekken til en annen konto. Begge leilighetene skrives i ett – eller ingen av dem. */
  async gave_gi(db, a) {
    const k = String(a.p_ting || '');
    for (let i = 0; i < 4; i++) {
      const [fra, til] = await Promise.all([lesLeil(db, a.p_fra), lesLeil(db, a.p_til)]);
      if (!fra || !til) return { feil: 'finnes-ikke' };
      if ((ledig(fra)[k] || 0) < 1) return { feil: 'har-ikke' };
      flytt(fra.eid, til.eid, { [k]: 1 });
      if (await skrivTo(db, fra, til)) {
        await flyttOpplag(db, String(a.p_fra), String(a.p_til), { [k]: 1 });
        await db.prepare('INSERT INTO gaver (fra, til, ting, laget) VALUES (?, ?, ?, ?)').bind(a.p_fra, a.p_til, k, naa()).run();
        await FUNKSJONER.oppdrag_tell(db, { p_user: String(a.p_fra), p_hva: { gave: 1 } }).catch(oppdragFeil);
        return { ok: true };
      }
    }
    return { feil: 'server' };
  },
  /** Gavene du ikke har fått beskjed om ennå – og så er de sett. */
  /** Sjeldne ting kontoen har gjort seg fortjent til: beskjed i appen, som en gave uten avsender. */
  async premie_meld(db, a) {
    for (const k of (Array.isArray(a.p_ting) ? a.p_ting : []).slice(0, 20)) await db.prepare("INSERT INTO gaver (fra, til, ting, laget, sett) VALUES ('', ?, ?, ?, 0)").bind(String(a.p_user), String(k), naa()).run();
    return true;
  },
  async gaver_nye(db, a) {
    const r = await db.prepare('SELECT g.id, g.ting, p.brukernavn FROM gaver g LEFT JOIN profiler p ON p.user_id = g.fra WHERE g.til = ? AND g.sett = 0 ORDER BY g.id LIMIT 20').bind(a.p_user).all<any>();
    if (r.results.length) await db.prepare('UPDATE gaver SET sett = 1 WHERE til = ? AND sett = 0 AND id <= ?').bind(a.p_user, r.results[r.results.length - 1].id).run();
    return r.results.map((x: any) => ({ fra: x.brukernavn || '', ting: x.ting }));
  },
  /**
   * Byttet du er i (p_id: akkurat det byttet, også etter at det er over). Bytter ingen har rørt på ti minutter, avbrytes.
   * Vorskroner: krMitt/krDeres er det hver side har lagt inn, krFaar det du sitter igjen med etter avgiften (p_avgift, prosent),
   * krMaks det meste du kan legge inn nå (saldoen din og det som er igjen av dagens tak, p_maks). nr = numrene som følger med.
   */
  async bytte_hent(db, a) {
    const u = String(a.p_user || '');
    await db.prepare('UPDATE bytter SET status = 2 WHERE status = 0 AND oppdatert < ?').bind(new Date(Date.now() - 10 * 60 * 1000).toISOString()).run();
    const r = a.p_id
      ? await db.prepare('SELECT * FROM bytter WHERE id = ? AND (a = ?2 OR b = ?2)').bind(Number(a.p_id) || 0, u).first<any>()
      : await db.prepare('SELECT * FROM bytter WHERE status = 0 AND (a = ?1 OR b = ?1) ORDER BY id DESC').bind(u).first<any>();
    if (!r) return null;
    const jegA = r.a === u, annen = jegA ? r.b : r.a;
    const [meg, de] = await Promise.all([lesLeil(db, u), db.prepare('SELECT l.pid, p.brukernavn FROM leilighet l LEFT JOIN profiler p ON p.user_id = l.user_id WHERE l.user_id = ?').bind(annen).first<any>()]);
    const mitt = json(jegA ? r.a_ting : r.b_ting, {}), deres = json(jegA ? r.b_ting : r.a_ting, {}), sekk = meg ? ledig(meg) : {};
    for (const [k, n] of Object.entries(mitt)) sekk[k] = (sekk[k] || 0) - (n as number);
    const krMitt = Number(jegA ? r.a_kr : r.b_kr) || 0, krDeres = Number(jegA ? r.b_kr : r.a_kr) || 0;
    const [nrM, nrD, sendt] = await Promise.all([opplagFor(db, u), opplagFor(db, annen), sendtIDag(db, u)]);
    // Numrene som går i byttet er de hver side har valgt, ellers de høyeste; det som blir igjen i Sekken, er resten
    const gaar = (alle: Record<string, number[]>, ting: Record<string, any>, valgt: Record<string, any>) => Object.fromEntries(Object.entries(ting).filter(([k]) => alle[k]).map(([k, n]) => [k, velgNr(alle[k], n, valgt[k])]));
    const nrMitt = gaar(nrM, mitt, json(jegA ? r.a_nr : r.b_nr, {})), nrDeres = gaar(nrD, deres, json(jegA ? r.b_nr : r.a_nr, {}));
    const nrSekk = Object.fromEntries(Object.entries(nrM).map(([k, l]) => [k, l.filter((x) => !(nrMitt[k] || []).includes(x))]));
    return { id: r.id, status: r.status, pid: de ? de.pid : '', navn: de ? de.brukernavn || '' : '', mitt, deres,
      okMeg: !!(jegA ? r.a_ok : r.b_ok), okDem: !!(jegA ? r.b_ok : r.a_ok), sekk: Object.fromEntries(Object.entries(sekk).filter(([, n]) => (n as number) > 0)),
      krMitt, krDeres, krFaar: krDeres - avgiftAv(krDeres, Number(a.p_avgift) || 0), saldo: meg ? meg.saldo : 0,
      krMaks: Math.max(0, Math.min(meg ? meg.saldo : 0, (Number(a.p_maks) || 0) - sendt)), nrMitt, nrDeres, nrSekk, nrAlle: nrM };
  },
  /** Starter et bytte med en venn. Er en av dere alt i et bytte, er svaret «opptatt» (eller byttet dere to alt har). */
  async bytte_start(db, a) {
    const u = String(a.p_user || ''), v = String(a.p_annen || '');
    const aapne = await db.prepare('SELECT id, a, b FROM bytter WHERE status = 0 AND (a IN (?1, ?2) OR b IN (?1, ?2))').bind(u, v).all<any>();
    for (const x of aapne.results) { if ((x.a === u && x.b === v) || (x.a === v && x.b === u)) return { id: x.id }; }
    if (aapne.results.length) return { feil: 'opptatt' };
    const r = await db.prepare('INSERT INTO bytter (a, b, oppdatert) VALUES (?, ?, ?)').bind(u, v, naa()).run();
    return { id: r.meta.last_row_id };
  },
  /** Det du legger i byttet (hele tilbudet ditt på nytt). Endres tilbudet, må begge godta på nytt. */
  async bytte_legg(db, a) {
    const u = String(a.p_user || '');
    const r = await db.prepare('SELECT * FROM bytter WHERE status = 0 AND (a = ?1 OR b = ?1) ORDER BY id DESC').bind(u).first<any>();
    const meg = await lesLeil(db, u);
    if (!r || !meg) return { feil: 'finnes-ikke' };
    const har = ledig(meg), ting: Record<string, number> = {};
    for (const [k, n] of Object.entries(a.p_ting && typeof a.p_ting === 'object' ? a.p_ting : {})) {
      const ant = Math.min(Math.trunc(Number(n) || 0), har[k] || 0);
      if (ant > 0) ting[k] = ant;
    }
    if (Object.keys(ting).length > 12) return { feil: 'ugyldig' };
    // Vorskroner (p_kr; utelatt = som før): aldri mer enn saldoen og det som er igjen av dagens tak
    let kr = Number(r.a === u ? r.a_kr : r.b_kr) || 0;
    if (a.p_kr != null) {
      const vil = Math.max(0, Math.trunc(Number(a.p_kr) || 0));
      if (vil > kr && !a.p_kr_lov) return { feil: 'kr-krav' };
      const tak = Math.max(0, Math.min(meg.saldo, (Number(a.p_maks) || 0) - await sendtIDag(db, u)));
      if (vil > tak && vil > kr) return { feil: vil > meg.saldo ? 'kr-saldo' : 'kr-tak' };
      kr = Math.min(vil, tak);
    }
    // Numrene du vil gi fra deg (p_nr; utelatt = som før). Bare nummer du eier, og aldri flere enn antallet du legger inn
    const egne = await opplagFor(db, u), onske = a.p_nr && typeof a.p_nr === 'object' ? a.p_nr : json(r.a === u ? r.a_nr : r.b_nr, {}), nr: Record<string, number[]> = {};
    for (const [k, n] of Object.entries(ting)) {
      const l = (Array.isArray(onske[k]) ? onske[k] : []).map((x: any) => Math.trunc(Number(x))).filter((x: number, i: number, alle: number[]) => (egne[k] || []).includes(x) && alle.indexOf(x) === i).slice(0, n);
      if (l.length) nr[k] = l;
    }
    await db.prepare(`UPDATE bytter SET ${r.a === u ? 'a_ting' : 'b_ting'} = ?, ${r.a === u ? 'a_kr' : 'b_kr'} = ?, ${r.a === u ? 'a_nr' : 'b_nr'} = ?, a_ok = 0, b_ok = 0, oppdatert = ? WHERE id = ? AND status = 0`).bind(JSON.stringify(ting), kr, JSON.stringify(nr), naa(), r.id).run();
    return { ok: true };
  },
  /** Godta (eller angre). Når begge har godtatt, flyttes tingene – begge leilighetene skrives i ett, eller ingen av dem. */
  async bytte_ok(db, a) {
    const u = String(a.p_user || '');
    const r = await db.prepare('SELECT * FROM bytter WHERE status = 0 AND (a = ?1 OR b = ?1) ORDER BY id DESC').bind(u).first<any>();
    if (!r) return { feil: 'finnes-ikke' };
    const jegA = r.a === u, ok = a.p_ok ? 1 : 0;
    const at = json(r.a_ting, {}), bt = json(r.b_ting, {}), aKr = Number(r.a_kr) || 0, bKr = Number(r.b_kr) || 0;
    if (ok && !Object.keys(at).length && !Object.keys(bt).length && !aKr && !bKr) return { feil: 'tomt' };
    await db.prepare(`UPDATE bytter SET ${jegA ? 'a_ok' : 'b_ok'} = ?, oppdatert = ? WHERE id = ? AND status = 0`).bind(ok, naa(), r.id).run();
    if (!ok || !(jegA ? r.b_ok : r.a_ok)) return { ok: true };
    for (let i = 0; i < 4; i++) {
      const [la, lb] = await Promise.all([lesLeil(db, r.a), lesLeil(db, r.b)]);
      if (!la || !lb) break;
      const ha = ledig(la), hb = ledig(lb);
      const mangler = Object.entries(at).some(([k, n]) => (ha[k] || 0) < (n as number)) || Object.entries(bt).some(([k, n]) => (hb[k] || 0) < (n as number));
      if (mangler) break;
      // Kronene må finnes, og ingen sender mer enn taket per dag
      const maks = Number(a.p_maks) || 0;
      if (la.saldo < aKr || lb.saldo < bKr || (aKr && aKr + await sendtIDag(db, r.a) > maks) || (bKr && bKr + await sendtIDag(db, r.b) > maks)) break;
      // Byttet låses først (bare ett forsøk kan vinne), så flyttes tingene
      const laas = await db.prepare('UPDATE bytter SET status = 1, oppdatert = ? WHERE id = ? AND status = 0 AND a_ok = 1 AND b_ok = 1').bind(naa(), r.id).run();
      if (!laas.meta.changes) return { ok: true };
      flytt(la.eid, lb.eid, at); flytt(lb.eid, la.eid, bt);
      const pst = Number(a.p_avgift) || 0;
      if (await skrivTo(db, la, lb, bKr - avgiftAv(bKr, pst) - aKr, aKr - avgiftAv(aKr, pst) - bKr)) {
        await flyttOpplag(db, r.a, r.b, at, json(r.a_nr, {})); await flyttOpplag(db, r.b, r.a, bt, json(r.b_nr, {}));
        const dag = naa().slice(0, 10);
        for (const [hvem, kr] of [[r.a, aKr], [r.b, bKr]] as [string, number][]) {
          if (kr > 0) await db.prepare('INSERT INTO kroner_sendt (user_id, dag, sum) VALUES (?, ?, ?) ON CONFLICT (user_id, dag) DO UPDATE SET sum = sum + excluded.sum').bind(hvem, dag, kr).run();
        }
        await krLogg(db, 'avgift', avgiftAv(aKr, pst) + avgiftAv(bKr, pst));
        await FUNKSJONER.fremgang_tell(db, { p_user: r.a, p_bytter: 1 }); await FUNKSJONER.fremgang_tell(db, { p_user: r.b, p_bytter: 1 });
        return { ok: true, ferdig: true };
      }
      await db.prepare('UPDATE bytter SET status = 0 WHERE id = ?').bind(r.id).run();
    }
    await db.prepare('UPDATE bytter SET a_ok = 0, b_ok = 0 WHERE id = ? AND status = 0').bind(r.id).run();
    return { feil: 'har-ikke' };
  },
  /** Numrene kontoen har av opplagstingene: { neon: [12] } */
  async opplag_mine(db, a) {
    return opplagFor(db, String(a.p_user || ''));
  },
  /**
   * Lager ett nytt, nummerert eksemplar av p_ting til kontoen – så lenge opplaget (p_maks) ikke er brukt opp.
   * Nummeret tas først (bare én kan få hvert nummer), så legges tingen i Sekken. Svaret er nummeret, eller feil «utsolgt».
   */
  async opplag_lag(db, a) {
    const u = String(a.p_user || ''), k = String(a.p_ting || ''), maks = Math.trunc(Number(a.p_maks) || 0);
    if (!u || !k || maks < 1) return { feil: 'ugyldig' };
    for (let i = 0; i < 4; i++) {
      const l = await lesLeil(db, u);
      if (!l) return { feil: 'finnes-ikke' };
      const ny = await db.prepare('INSERT INTO opplag (ting, nr, eier, laget) SELECT ?1, COALESCE(MAX(nr), 0) + 1, ?2, ?3 FROM opplag WHERE ting = ?1 HAVING COALESCE(MAX(nr), 0) < ?4 RETURNING nr')
        .bind(k, u, naa(), maks).first<any>();
      if (!ny) return { feil: 'utsolgt' };
      l.eid.mobler = l.eid.mobler || {}; l.eid.mobler[k] = (Number(l.eid.mobler[k]) || 0) + 1; l.eid.rev = (l.eid.rev || 0) + 1;
      const r = await db.prepare('UPDATE leilighet SET eid = ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND versjon = ?').bind(JSON.stringify(l.eid), naa(), u, l.versjon).run();
      if (r.meta.changes) return { nr: ny.nr, av: maks };
      await db.prepare('DELETE FROM opplag WHERE ting = ? AND nr = ? AND eier = ?').bind(k, ny.nr, u).run();   // Sekken ble endret imens: nummeret gis tilbake
    }
    return { feil: 'server' };
  },
  async bytte_avbryt(db, a) {
    await db.prepare('UPDATE bytter SET status = 2, oppdatert = ? WHERE status = 0 AND (a = ?2 OR b = ?2)').bind(naa(), String(a.p_user || '')).run();
    return { ok: true };
  },
  /** Adressen (pid) til leilighetene til disse kontoene – for dem som er i samme rom. */
  async leilighet_pider(db, a) {
    const ider: string[] = (Array.isArray(a.p_brukere) ? a.p_brukere : []).map(String).slice(0, 24);
    if (!ider.length) return {};
    const r = await db.prepare(`SELECT user_id, pid FROM leilighet WHERE data IS NOT NULL AND user_id IN (${ider.map(() => '?').join(',')})`).bind(...ider).all<any>();
    return Object.fromEntries(r.results.map((x: any) => [x.user_id, x.pid]));
  },
  /** Gir vorskroner, men aldri mer enn taket per dag (p_tak). Svaret er hvor mye kontoen faktisk fikk. */
  async vorskroner_gi(db, a) {
    const dag = naa().slice(0, 10), sum = Math.max(0, Math.trunc(Number(a.p_sum) || 0)), tak = Math.max(0, Math.trunc(Number(a.p_tak) || 0));
    if (sum <= 0 || !(await FUNKSJONER.leilighet_hent(db, { p_user: a.p_user, p_start: a.p_start }))) return 0;
    await db.prepare('INSERT INTO vorskroner_dag (user_id, dag, tjent) VALUES (?, ?, 0) ON CONFLICT DO NOTHING').bind(a.p_user, dag).run();
    // Dagen skrives bare hvis den står slik den ble lest: to kall samtidig kan ikke gi mer enn taket
    for (let i = 0; i < 4; i++) {
      const f = await db.prepare('SELECT tjent FROM vorskroner_dag WHERE user_id = ? AND dag = ?').bind(a.p_user, dag).first<any>();
      const gi = Math.min(sum, tak - (f ? Number(f.tjent) || 0 : 0));
      if (!f || gi <= 0) return 0;
      const r = await db.prepare('UPDATE vorskroner_dag SET tjent = tjent + ? WHERE user_id = ? AND dag = ? AND tjent = ?').bind(gi, a.p_user, dag, f.tjent).run();
      if (!r.meta.changes) continue;
      await db.prepare('UPDATE leilighet SET saldo = saldo + ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ?').bind(gi, naa(), a.p_user).run();
      await krLogg(db, 'lek', gi);
      return gi;
    }
    return 0;
  },
  /**
   * Vertsbonusen (eier, 16. des 2026): høyst én om dagen, innenfor taket per dag. Bare når minst p_min andre kontoer som er
   * p_dager dager gamle, var med i en lek som ble spilt ferdig hos verten (p_andre). Svaret er hvor mye verten fikk.
   */
  async vertsbonus_gi(db, a) {
    const u = String(a.p_user || ''), andre = [...new Set((Array.isArray(a.p_andre) ? a.p_andre : []).map(String))].filter((x) => x && x !== u).slice(0, 40);
    const min = Math.max(1, Number(a.p_min) || 3);
    if (!u || andre.length < min) return 0;
    const gamle = await db.prepare(`SELECT count(*) AS n FROM brukere WHERE laget <= ? AND id IN (${andre.map(() => '?').join(',')})`).bind(om(-(Number(a.p_dager) || 7) * DOGN), ...andre).first<any>();
    if (!gamle || gamle.n < min) return 0;
    const dag = naa().slice(0, 10);
    await db.prepare('INSERT INTO vorskroner_dag (user_id, dag, tjent) VALUES (?, ?, 0) ON CONFLICT DO NOTHING').bind(u, dag).run();
    const f = await db.prepare('SELECT tjent, vert FROM vorskroner_dag WHERE user_id = ? AND dag = ?').bind(u, dag).first<any>();
    if (!f || f.vert) return 0;
    const gi = Math.min(Math.max(0, Math.trunc(Number(a.p_sum) || 0)), Math.max(0, Math.trunc(Number(a.p_tak) || 0)) - (Number(f.tjent) || 0));
    if (gi <= 0) return 0;
    // Bonusen merkes bare hvis dagen står slik den ble lest – to kall samtidig gir ikke to bonuser (eller mer enn taket)
    const r = await db.prepare('UPDATE vorskroner_dag SET vert = 1, tjent = tjent + ? WHERE user_id = ? AND dag = ? AND vert = 0 AND tjent = ?').bind(gi, u, dag, f.tjent).run();
    if (!r.meta.changes || !(await FUNKSJONER.leilighet_hent(db, { p_user: u, p_start: a.p_start }))) return 0;
    await db.prepare('UPDATE leilighet SET saldo = saldo + ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ?').bind(gi, naa(), u).run();
    await krLogg(db, 'vert', gi);
    await meld(db, u, 'gave', 'vert:' + dag, gi);
    return gi;
  },

  // ---------- verving: begge får et kveldspass når den nye kontoen har spilt sitt første rom ----------
  async verv_min(db, a) {
    let k = (await db.prepare('SELECT kode FROM vervekoder WHERE user_id = ?').bind(a.p_user).first<any>())?.kode || null;
    for (let forsok = 0; !k && forsok < 10; forsok++) {
      const ny = nyKode(6);
      if ((await db.prepare('INSERT INTO vervekoder (user_id, kode) VALUES (?, ?) ON CONFLICT DO NOTHING').bind(a.p_user, ny).run()).meta.changes) k = ny;
      else k = (await db.prepare('SELECT kode FROM vervekoder WHERE user_id = ?').bind(a.p_user).first<any>())?.kode || null;
    }
    const n = await db.prepare('SELECT count(*) AS n FROM vervinger WHERE verver = ?').bind(a.p_user).first<any>();
    const p = await db.prepare('SELECT kveldspass FROM pluss WHERE user_id = ?').bind(a.p_user).first<any>();
    return { kode: k, antall: n ? n.n : 0, kveldspass: p ? p.kveldspass : 0 };
  },
  async verv_fullfor(db, a) {
    const v = (await db.prepare('SELECT user_id FROM vervekoder WHERE kode = ?').bind(rensKode(a.p_kode)).first<any>())?.user_id;
    if (!v) return { ok: false, grunn: 'ukjent-kode' };
    if (v === a.p_user) return { ok: false, grunn: 'seg-selv' };
    if (!(await db.prepare('SELECT 1 FROM rom_spilt WHERE user_id = ?').bind(a.p_user).first())) return { ok: false, grunn: 'ikke-spilt' };
    const n = await db.prepare('SELECT count(*) AS n FROM vervinger WHERE verver = ? AND tid > ?').bind(v, om(-365 * DOGN)).first<any>();
    if (n && n.n >= 10) return { ok: false, grunn: 'tak' };
    // Primærnøkkelen på «vervet» gjør at to samtidige kall ikke gir dobbel belønning
    if (!(await db.prepare('INSERT INTO vervinger (vervet, verver, tid) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(a.p_user, v, naa()).run()).meta.changes) return { ok: false, grunn: 'allerede' };
    const t = naa();
    await db.batch([a.p_user, v].flatMap((u) => [
      db.prepare('INSERT INTO pluss (user_id, oppdatert) VALUES (?, ?) ON CONFLICT DO NOTHING').bind(u, t),
      db.prepare('UPDATE pluss SET kveldspass = kveldspass + 1, oppdatert = ? WHERE user_id = ?').bind(t, u),
    ]));
    return { ok: true };
  },

  // ---------- admin: gavekoder, finn konto, feillogg, statistikk ----------
  async gavekode_lag(db, a) {
    await db.prepare('INSERT INTO gavekoder (kode, dager, maks, utloper, notat, laget) VALUES (?, ?, ?, ?, ?, ?)')
      .bind(rensKode(a.p_kode), Number(a.p_dager), Number(a.p_maks) || 1, a.p_utloper || null, a.p_notat || null, naa()).run();
    return db.prepare('SELECT * FROM gavekoder WHERE kode = ?').bind(rensKode(a.p_kode)).first<any>();
  },
  async gavekoder_liste(db) { return (await db.prepare('SELECT * FROM gavekoder ORDER BY laget DESC LIMIT 50').all<any>()).results; },
  async gavekode_slett(db, a) { await db.prepare('DELETE FROM gavekoder WHERE kode = ?').bind(rensKode(a.p_kode)).run(); return null; },
  /** Unikt kjæledyr: ønsket til kontoen, og om den kan sende eller endre det (Pluss nå, og før fristen) */
  async dyr_onske_hent(db, a) {
    const s = await plussStatus(db, a.p_user);
    const r = await db.prepare('SELECT tekst, gitt FROM dyr_onske WHERE user_id = ?').bind(a.p_user).first<any>();
    return { kan: s.aktiv && naa() < DYR_ONSKE_FRIST && !(r && r.gitt), frist: DYR_ONSKE_FRIST, tekst: r ? r.tekst : '', gitt: !!(r && r.gitt) };
  },
  async dyr_onske_sett(db, a) {
    const tekst = String(a.p_tekst || '').replace(/\s+/g, ' ').trim().slice(0, 200);
    if (tekst.length < 3) return { feil: 'kort' };
    const s = await plussStatus(db, a.p_user);
    if (!s.aktiv) return { feil: 'pluss' };
    if (naa() >= DYR_ONSKE_FRIST) return { feil: 'frist' };
    const r = await db.prepare('SELECT gitt FROM dyr_onske WHERE user_id = ?').bind(a.p_user).first<any>();
    if (r && r.gitt) return { feil: 'gitt' };
    const t = naa();
    await db.prepare('INSERT INTO dyr_onske (user_id, tekst, laget, oppdatert) VALUES (?1, ?2, ?3, ?3) ON CONFLICT (user_id) DO UPDATE SET tekst = ?2, oppdatert = ?3').bind(a.p_user, tekst, t).run();
    return { ok: true, tekst };
  },
  /** Admin: alle ønskene, de som venter først */
  async dyr_onske_liste(db) {
    return (await db.prepare(`SELECT o.user_id, o.tekst, o.laget, o.gitt, p.brukernavn, l.pid FROM dyr_onske o
      LEFT JOIN profiler p ON p.user_id = o.user_id LEFT JOIN leilighet l ON l.user_id = o.user_id
      ORDER BY o.gitt IS NOT NULL, o.laget LIMIT 500`).all<any>()).results;
  },
  /** Admin: dyret er tegnet og lagt på kontoen */
  async dyr_onske_gitt(db, a) {
    await db.prepare('UPDATE dyr_onske SET gitt = ? WHERE user_id = ?').bind(a.p_gitt === false ? null : naa(), a.p_user).run();
    return null;
  },
  /** Alle som har Pluss nå, lengst igjen først */
  async pluss_liste(db) {
    return (await db.prepare(`SELECT pl.user_id, pl.til, pl.kveldspass, p.brukernavn, b.epost FROM pluss pl
      LEFT JOIN profiler p ON p.user_id = pl.user_id LEFT JOIN brukere b ON b.id = pl.user_id
      WHERE pl.til > ? ORDER BY pl.til DESC LIMIT 200`).bind(naa()).all<any>()).results;
  },
  /**
   * Finn en kunde. Med Apple-innlogging er e-posten ofte en skjult videresendingsadresse kunden ikke kjenner selv, så
   * det sikre er kundenummeret (leilighetens adresse, vises i appen under Admin/Logg ut) eller brukernavnet.
   * Treff på: del av brukernavn, del av e-post, kundenummer (med eller uten bindestreker) eller konto-id.
   * Tomt søk = de nyeste kontoene.
   */
  async admin_finn_bruker(db, a) {
    const s = String(a.p_sok || '').trim().toLowerCase().replace(/^@/, ''), nr = s.replace(/[^a-z0-9]/g, '');
    const felt = `SELECT b.id AS user_id, b.epost, b.laget, p.brukernavn, p.kvelder, pl.til, l.pid FROM brukere b
      LEFT JOIN profiler p ON p.user_id = b.id LEFT JOIN pluss pl ON pl.user_id = b.id LEFT JOIN leilighet l ON l.user_id = b.id`;
    if (!s) return (await db.prepare(felt + ' ORDER BY b.laget DESC LIMIT 30').all<any>()).results;
    const lik = '%' + s.replace(/[%_\\]/g, (c) => '\\' + c) + '%';
    return (await db.prepare(felt + ` WHERE lower(p.brukernavn) LIKE ?1 ESCAPE '\\' OR lower(b.epost) LIKE ?1 ESCAPE '\\' OR l.pid = ?2 OR b.id = ?3
      ORDER BY lower(p.brukernavn) = ?3 DESC, b.laget DESC LIMIT 20`).bind(lik, nr, s).all<any>()).results;
  },
  async registrer_feil(db, a) {
    const k = (v: any, n: number) => String(v || '').slice(0, n), t = naa();
    if (String(a.p_nokkel || '').length < 8 || !a.p_melding) return null;
    const r = await db.prepare('UPDATE feillogg SET antall = antall + 1, sist = ?, side = ?, nettleser = ?, versjon = ?, kontekst = ? WHERE nokkel = ?')
      .bind(t, k(a.p_side, 120), k(a.p_nettleser, 40), k(a.p_versjon, 20), k(a.p_kontekst, 120), a.p_nokkel).run();
    if (r.meta.changes) return null;
    await db.prepare('DELETE FROM feillogg WHERE sist < ?').bind(om(-60 * DOGN)).run();
    await db.prepare('DELETE FROM feillogg WHERE (SELECT count(*) FROM feillogg) >= 2000 AND nokkel IN (SELECT nokkel FROM feillogg ORDER BY sist ASC LIMIT 100)').run();
    await db.prepare(`INSERT INTO feillogg (nokkel, melding, kilde, side, stakk, nettleser, versjon, kontekst, forst, sist) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT (nokkel) DO UPDATE SET antall = antall + 1, sist = excluded.sist`)
      .bind(k(a.p_nokkel, 64), k(a.p_melding, 300), k(a.p_kilde, 200), k(a.p_side, 120), k(a.p_stakk, 1200), k(a.p_nettleser, 40), k(a.p_versjon, 20), k(a.p_kontekst, 120), t, t).run();
    return null;
  },
  async feillogg_liste(db, a) {
    const dager = Math.max(1, Math.min(Number(a.p_dager) || 30, 365));
    return (await db.prepare('SELECT * FROM feillogg WHERE sist > ? ORDER BY sist DESC LIMIT 300').bind(om(-dager * DOGN)).all<any>()).results;
  },
  async feillogg_fjern(db, a) { await db.prepare('DELETE FROM feillogg WHERE nokkel = ?').bind(a.p_nokkel).run(); return null; },
  async populaert(db, a) {
    const fra = om(-(Number(a.p_dager) || 7) * DOGN).slice(0, 10), tak = Number(a.p_antall) || 8;
    return (await db.prepare(`SELECT type, ref, antall FROM (
        SELECT type, ref, sum(antall) AS antall, row_number() OVER (PARTITION BY type ORDER BY sum(antall) DESC) AS nr
        FROM spilt WHERE dag > ? GROUP BY type, ref) WHERE nr <= ? ORDER BY type, antall DESC`).bind(fra, tak).all<any>()).results;
  },
  async statistikk(db, a) {
    const dager = Number(a.p_dager) || 30, fra = om(-dager * DOGN).slice(0, 10), fraTid = om(-dager * DOGN), forFra = om(-2 * dager * DOGN).slice(0, 10), t = naa();
    const alle = async (sql: string, ...b: any[]) => (await db.prepare(sql).bind(...b).all<any>()).results;
    const tall = async (sql: string, ...b: any[]) => Number(((await db.prepare(sql).bind(...b).first<any>()) || {}).n || 0);
    return {
      spilt: await alle('SELECT type, ref, sum(antall) AS antall FROM spilt WHERE dag > ? GROUP BY type, ref ORDER BY antall DESC', fra),
      perDag: await alle('SELECT dag, sum(antall) AS antall FROM spilt WHERE dag > ? GROUP BY dag ORDER BY dag', fra),
      romPerDag: await alle("SELECT dag, sum(antall) AS antall FROM rom_logg WHERE hva = 'lag' AND dag > ? GROUP BY dag ORDER BY dag", fra),
      romLeker: await alle("SELECT ref, sum(antall) AS antall FROM rom_logg WHERE hva = 'lek' AND dag > ? GROUP BY ref ORDER BY antall DESC", fra),
      aktiveRom: null, // rommene bor hos hver sin vert og kan ikke telles herfra
      kontoer: await tall('SELECT count(*) AS n FROM brukere'),
      kortstokker: await tall('SELECT count(*) AS n FROM kortstokker'),
      delteStokker: await tall('SELECT count(*) AS n FROM kortstokker WHERE delt = 1'),
      varsler: 0,
      plussAktive: await tall('SELECT count(*) AS n FROM pluss WHERE til > ?', t),
      plussGratis: await tall('SELECT count(*) AS n FROM pluss WHERE gratis_brukt = 1'),
      salg: await tall("SELECT count(*) AS n FROM betalinger WHERE status = 'fullfort' AND fullfort > ?", fraTid),
      salgKr: (await tall("SELECT coalesce(sum(belop_ore), 0) AS n FROM betalinger WHERE status = 'fullfort' AND fullfort > ?", fraTid)) / 100,
      // Perioden rett før, så siden kan vise om det går opp eller ned
      forrige: {
        rom: await tall("SELECT coalesce(sum(antall), 0) AS n FROM rom_logg WHERE hva = 'lag' AND dag > ? AND dag <= ?", forFra, fra),
        apnet: await tall('SELECT coalesce(sum(antall), 0) AS n FROM spilt WHERE dag > ? AND dag <= ?', forFra, fra),
      },
      nyeKontoer: await tall('SELECT count(*) AS n FROM brukere WHERE laget > ?', fraTid),
      // Hvor rommene stopper opp: fikk med flere, startet lek 1, 2 og 3
      trakt: await alle("SELECT ref, sum(antall) AS antall FROM rom_logg WHERE hva = 'trakt' AND dag > ? GROUP BY ref", fra),
      // Per lek: spilt ferdig, stoppet underveis, stoppet innen to minutter, og minutter til sammen
      lekSlutt: await alle("SELECT hva, ref, sum(antall) AS antall FROM rom_logg WHERE hva IN ('ferdig', 'stoppet', 'tidlig', 'min') AND dag > ? GROUP BY hva, ref", fra),
      // Hvor mange som er med når første lek starter, om de kom fra appen eller nettsiden, og hvilken lek som var den siste i rommet
      spillere: await alle("SELECT ref, sum(antall) AS antall FROM rom_logg WHERE hva = 'spillere' AND dag > ? GROUP BY ref ORDER BY antall DESC", fra),
      klient: await alle("SELECT ref, sum(antall) AS antall FROM rom_logg WHERE hva = 'klient' AND dag > ? GROUP BY ref ORDER BY antall DESC", fra),
      sisteLek: await alle("SELECT ref, sum(antall) AS antall FROM rom_logg WHERE hva = 'siste' AND dag > ? GROUP BY ref HAVING sum(antall) > 0 ORDER BY antall DESC", fra),
      // Kortene som oftest hoppes over, blant dem som er vist minst fem ganger
      kortHoppet: await alle('SELECT lek, tekst, vist, hoppet FROM kort_stat WHERE vist >= 5 AND hoppet > 0 AND sist > ? ORDER BY hoppet * 1.0 / vist DESC, vist DESC LIMIT 30', fraTid).catch(() => []),
      // Økonomien (eier, 16. des 2026): laget og brent per uke, saldoene, markedsprisene og tingene som er gått ut
      okonomi: {
        uker: await alle('SELECT uke, hva, kr FROM kr_logg WHERE uke >= ? ORDER BY uke, hva', periode(Date.now() - 7 * 7 * DOGN).uke).catch(() => []),
        saldoMedian: await tall('SELECT saldo AS n FROM leilighet ORDER BY saldo LIMIT 1 OFFSET (SELECT count(*) / 2 FROM leilighet)'),
        saldoSnitt: await tall('SELECT coalesce(round(avg(saldo)), 0) AS n FROM leilighet'),
        saldoSum: await tall('SELECT coalesce(sum(saldo), 0) AS n FROM leilighet'),
        marked: await alle('SELECT ting, round(avg(pris)) AS snitt, count(*) AS antall FROM marked WHERE status = 1 AND endret > ? GROUP BY ting ORDER BY antall DESC LIMIT 20', fraTid).catch(() => []),
        utgatt: await (async () => {
          const liste = (Array.isArray(a.p_utgatt) ? a.p_utgatt : []).map(String).slice(0, 200);
          if (!liste.length) return [];
          return alle(`SELECT ting, laget, brent FROM vare_tall WHERE ting IN (${liste.map(() => '?').join(',')}) ORDER BY laget - brent`, ...liste).catch(() => []);
        })(),
      },
    };
  },

  // ---------- Vorsbørsen: hvilke spørsmål som brukes, uten navn ----------
  async bors_stat_logg(db, a) {
    const tall = (v: any, tak: number) => Math.max(0, Math.min(Number(v) || 0, tak)), t = naa();
    const rader = (Array.isArray(a.p_rader) ? a.p_rader : []).slice(0, 60).filter((r: any) => r && /^[hj][0-9]{1,3}$/.test(String(r.n || '')));
    if (!rader.length) return null;
    await db.batch(rader.map((r: any) => db.prepare(`INSERT INTO bors_stat (nokkel, q, kat, type, vist, kjop, kjopere, meldt, avgjort, skjedde, vinnere, oppdatert) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT (nokkel) DO UPDATE SET q = CASE WHEN excluded.q <> '' THEN excluded.q ELSE q END, kat = coalesce(excluded.kat, kat), type = coalesce(excluded.type, type),
        vist = vist + excluded.vist, kjop = kjop + excluded.kjop, kjopere = kjopere + excluded.kjopere, meldt = meldt + excluded.meldt,
        avgjort = avgjort + excluded.avgjort, skjedde = skjedde + excluded.skjedde, vinnere = vinnere + excluded.vinnere, oppdatert = excluded.oppdatert`)
      .bind(String(r.n), String(r.q || '').slice(0, 200), r.kat == null ? null : String(r.kat).slice(0, 20), r.type == null ? null : String(r.type).slice(0, 10),
        tall(r.vist, 1), tall(r.kjop, 500), tall(r.kjopere, 16), tall(r.meldt, 1), 'skjedde' in r ? 1 : 0, tall(r.skjedde, 1), tall(r.vinnere, 16), t)));
    return null;
  },
  async bors_egen_logg(db, a) {
    const tekst = String(a.p_tekst || '').trim().replace(/\s+/g, ' ').slice(0, 100);
    if (tekst.length < 4) return null;
    await db.prepare('INSERT INTO bors_egne (nokkel, tekst, type, sist) VALUES (?, ?, ?, ?) ON CONFLICT (nokkel) DO UPDATE SET antall = antall + 1, sist = excluded.sist')
      .bind(tekst.toLowerCase(), tekst, a.p_type === 'janei' ? 'janei' : 'hvem', naa()).run();
    return null;
  },
  async admin_bors_stat(db) { return (await db.prepare('SELECT * FROM bors_stat ORDER BY vist DESC, nokkel').all<any>()).results; },
  async admin_bors_egne(db) { return (await db.prepare('SELECT tekst, type, antall, sist FROM bors_egne ORDER BY antall DESC, sist DESC LIMIT 500').all<any>()).results; },

  // ---------- telling uten navn ----------
  async registrer_spilt(db, a) {
    await db.prepare('INSERT INTO spilt (dag, type, ref, antall) VALUES (?, ?, ?, 1) ON CONFLICT (dag, type, ref) DO UPDATE SET antall = antall + 1')
      .bind(naa().slice(0, 10), String(a.p_type), String(a.p_ref)).run();
    return null;
  },
  async logg_rom(db, a) {
    // «siste» flytter merket fra forrige lek til den nye, og får derfor trekke fra én
    const n = Math.max(String(a.p_hva) === 'siste' ? -1 : 0, Math.min(1000, Math.round(Number(a.p_antall ?? 1)) || 0));
    await db.prepare('INSERT INTO rom_logg (dag, hva, ref, antall) VALUES (?, ?, ?, ?) ON CONFLICT (dag, hva, ref) DO UPDATE SET antall = antall + excluded.antall')
      .bind(naa().slice(0, 10), String(a.p_hva), String(a.p_ref).slice(0, 40), n).run();
    return null;
  },
  // ---------- private quizrunder (nr_privat): runden til kontoen, om den har en som ikke er utløpt ----------
  async nr_privat_hent(db, a) {
    const konto = String(a.p_user || ''); if (!konto) return null;
    const r = await db.prepare('SELECT id, json FROM nr_privat WHERE konto = ? AND (utloper IS NULL OR utloper > ?) ORDER BY id LIMIT 1').bind(konto, naa()).first<any>();
    if (!r) return null;
    try { const runde = JSON.parse(r.json); return runde && Array.isArray(runde.sporsmal) && runde.sporsmal.length ? { ...runde, id: String(r.id) } : null; } catch { return null; }
  },
  // ---------- innsendt fra gjestene: forslag og «Noe galt?» ----------
  async innsendt_ny(db, a) {
    const type = String(a.p_type || '');
    if (!['kort', 'lek', 'feil', 'utbedre'].includes(type)) return null;
    const data = JSON.stringify(a.p_data || {});
    if (data.length > 16000) return null;
    const r = await db.prepare('INSERT INTO innsendt (type, data, laget) VALUES (?, ?, ?)').bind(type, data, naa()).run();
    const id = Number(r.meta?.last_row_id) || 0;
    // Skjermbildet til en «Trykk og utbedre»-lapp: liten JPEG som data-URL
    const bilde = String(a.p_bilde || '');
    if (id && bilde.startsWith('data:image/jpeg;base64,') && bilde.length < 400000)
      await db.prepare('INSERT INTO innsendt_bilde (id, bilde) VALUES (?, ?)').bind(id, bilde).run();
    return id || true;
  },
  async innsendt_bilde(db, a) {
    const r = await db.prepare('SELECT bilde FROM innsendt_bilde WHERE id = ?').bind(Number(a.p_id)).first<any>();
    return r ? String(r.bilde) : null;
  },
  async innsendt_liste(db) {
    return (await db.prepare('SELECT i.id, i.type, i.data, i.status, i.laget, (b.id IS NOT NULL) AS bilde FROM innsendt i LEFT JOIN innsendt_bilde b ON b.id = i.id ORDER BY i.id DESC LIMIT 500').all<any>()).results.map((r) => ({ ...r, bilde: !!r.bilde, data: json(r.data, {}) }));
  },
  /** Ny status, eller ny tekst på et kortforslag. Svaret er raden slik den er etterpå. */
  async innsendt_sett(db, a) {
    const id = Number(a.p_id), r = await db.prepare('SELECT id, type, data, status, laget FROM innsendt WHERE id = ?').bind(id).first<any>();
    if (!r) return null;
    const data = json(r.data, {} as any);
    let status = r.status;
    if (['ny', 'tatt', 'avvist', 'ordnet', 'onske'].includes(String(a.p_status))) status = String(a.p_status);
    if (typeof a.p_tekst === 'string' && r.type === 'kort') data.tekst = a.p_tekst.slice(0, 300);
    await db.prepare('UPDATE innsendt SET status = ?, data = ? WHERE id = ?').bind(status, JSON.stringify(data), id).run();
    const bilde = !!(await db.prepare('SELECT 1 AS j FROM innsendt_bilde WHERE id = ?').bind(id).first());
    return { ...r, status, data, bilde };
  },
  // ---------- eierens ønskeliste (Eierbordet) ----------
  async onsker_liste(db) {
    return (await db.prepare("SELECT id, tekst, steg, pri, hvor, fra_nr, laget, endret FROM onsker ORDER BY CASE pri WHEN 'hoy' THEN 0 WHEN 'middels' THEN 1 ELSE 2 END, id LIMIT 1000").all<any>()).results;
  },
  async onsker_ny(db, a) {
    const t = naa();
    const r = await db.prepare('INSERT INTO onsker (tekst, steg, pri, hvor, fra_nr, laget, endret) VALUES (?, ?, ?, ?, ?, ?, ?) RETURNING *')
      .bind(String(a.p_tekst), String(a.p_steg || 'ide'), String(a.p_pri || 'middels'), String(a.p_hvor || ''), a.p_fra_nr ? Number(a.p_fra_nr) : null, t, t).first<any>();
    return r || null;
  },
  /** Endrer feltene som er med (tekst, steg, pri, hvor). Svaret er raden etterpå, eller null. */
  async onsker_sett(db, a) {
    const r = await db.prepare('SELECT * FROM onsker WHERE id = ?').bind(Number(a.p_id)).first<any>();
    if (!r) return null;
    const ny = { tekst: a.p_tekst ?? r.tekst, steg: a.p_steg ?? r.steg, pri: a.p_pri ?? r.pri, hvor: a.p_hvor ?? r.hvor };
    return await db.prepare('UPDATE onsker SET tekst = ?, steg = ?, pri = ?, hvor = ?, endret = ? WHERE id = ? RETURNING *')
      .bind(String(ny.tekst), String(ny.steg), String(ny.pri), String(ny.hvor), naa(), r.id).first<any>();
  },
  async onsker_slett(db, a) {
    await db.prepare('DELETE FROM onsker WHERE id = ?').bind(Number(a.p_id)).run();
    return true;
  },
  /** Ett kort er vist i en kortlek, og kanskje hoppet over. Teksten er uten navn (lib/rom.ts kortUtenNavn). */
  async logg_kort(db, a) {
    const lek = String(a.p_lek || '').slice(0, 40), tekst = String(a.p_tekst || '').trim().slice(0, 200);
    if (!lek || !tekst) return null;
    await db.prepare('INSERT INTO kort_stat (lek, tekst, vist, hoppet, sist) VALUES (?, ?, 1, ?, ?) ON CONFLICT (lek, tekst) DO UPDATE SET vist = vist + 1, hoppet = hoppet + excluded.hoppet, sist = excluded.sist')
      .bind(lek, tekst, a.p_hoppet ? 1 : 0, naa()).run();
    return null;
  },

  // ---------- oppdrag: dagens stempel, ukens oppdrag, ukeskista og invitasjoner ----------
  /**
   * Noe har skjedd (p_hva: { leker, seire, quiz, skaal, vert, stor, bytte, besok, lik, gave }). Teller opp dagens og ukens
   * oppdrag som gjelder det, og betaler dem som blir ferdige – hvert oppdrag bare én gang (ett vilkår i samme setning).
   * Svaret er oppdragene som ble ferdige nå.
   */
  async oppdrag_tell(db, a) {
    const u = String(a.p_user || ''), hva = a.p_hva && typeof a.p_hva === 'object' ? a.p_hva : {};
    if (!u) return [];
    const { dag, uke } = periode(), ferdige: string[] = [];
    for (const o of [dagens(dag), ...ukens(uke)]) {
      const n = Math.max(0, Math.min(1000, Math.trunc(Number(hva[o.hva]) || 0)));
      if (!n) continue;
      await db.prepare('INSERT INTO oppdrag (user_id, periode, id, kr) VALUES (?, ?, ?, ?) ON CONFLICT DO NOTHING').bind(u, o.periode, o.id, o.kr).run();
      const r = await db.prepare(`UPDATE oppdrag SET n = min(?1, n + ?2), ferdig = CASE WHEN n + ?2 >= ?1 THEN ?3 ELSE NULL END, sett = CASE WHEN n + ?2 >= ?1 THEN 0 ELSE sett END
        WHERE user_id = ?4 AND periode = ?5 AND id = ?6 AND ferdig IS NULL RETURNING ferdig`).bind(o.mal, n, naa(), u, o.periode, o.id).first<any>();
      if (!r || !r.ferdig) continue;
      await giKr(db, u, o.kr);
      ferdige.push(o.id);
      if (o.dag) await stempel(db, u, dag);
    }
    return ferdige;
  },
  /** Oppdragene nå, med fremdriften til kontoen, og stempelkortet */
  async oppdrag_hent(db, a) {
    const u = String(a.p_user || ''), { dag, uke } = periode(), d = dagens(dag), w = ukens(uke);
    const [rader, s, v] = await Promise.all([
      db.prepare('SELECT periode, id, n, ferdig FROM oppdrag WHERE user_id = ? AND periode IN (?, ?)').bind(u, d.periode, w[0].periode).all<any>(),
      db.prepare('SELECT antall, kister, sist FROM stempler WHERE user_id = ?').bind(u).first<any>(),
      db.prepare('SELECT count(*) AS n FROM vervinger WHERE verver = ? AND kr > ?').bind(u, om(-30 * DOGN)).first<any>(),
    ]);
    const ut = (o: any) => { const r = rader.results.find((x: any) => x.periode === o.periode && x.id === o.id); return { id: o.id, mal: o.mal, n: r ? r.n : 0, kr: o.kr, ferdig: !!(r && r.ferdig) }; };
    return { dag: ut(d), uke: w.map(ut), stempler: s ? s.antall : 0, kister: s ? s.kister : 0, stempelIDag: !!(s && s.sist === dag), maal: OPPDRAG.stempler, kisteKr: OPPDRAG.kisteKr,
      verv: { brukt: v ? v.n : 0, maks: OPPDRAG.vervMaaned, kr: OPPDRAG.vervKr, leker: OPPDRAG.vervLeker } };
  },
  /** Det som er betalt siden telefonen sist spurte (oppdrag, ukeskiste, invitasjon) – og så er det sett */
  async oppdrag_nye(db, a) {
    const r = await db.prepare('UPDATE oppdrag SET sett = 1 WHERE user_id = ? AND sett = 0 RETURNING id, kr').bind(String(a.p_user || '')).all<any>();
    return r.results.map((x: any) => ({ id: x.id, kr: x.kr }));
  },

  // ---------- rapporter og blokker ----------
  async blokk_mellom(db, a) { return erBlokkert(db, String(a.p_user || ''), String(a.p_annen || '')); },
  /** Blokker (eller opphev, p_av). Blokkering fjerner vennskapet og avbryter byttet dere er i. */
  async blokk_sett(db, a) {
    const u = String(a.p_user || ''), v = String(a.p_annen || '');
    if (!u || !v || u === v) return { feil: 'ugyldig' };
    if (a.p_av) { await db.prepare('DELETE FROM blokk WHERE a = ? AND b = ?').bind(u, v).run(); return { ok: true }; }
    const n = await db.prepare('SELECT COUNT(*) AS n FROM blokk WHERE a = ?').bind(u).first<any>();
    if ((n ? n.n : 0) >= 500) return { feil: 'fullt' };
    await db.batch([
      db.prepare('INSERT INTO blokk (a, b, tid) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(u, v, naa()),
      db.prepare('DELETE FROM venner WHERE (a = ?1 AND b = ?2) OR (a = ?2 AND b = ?1)').bind(u, v),
      db.prepare('UPDATE bytter SET status = 2 WHERE status = 0 AND ((a = ?1 AND b = ?2) OR (a = ?2 AND b = ?1))').bind(u, v),
    ]);
    return { ok: true };
  },
  /** De du har blokkert (aldri konto-id-er ut: leilighetsadressen peker dem ut) */
  async blokk_liste(db, a) {
    const r = await db.prepare('SELECT k.tid, l.pid, l.data, p.brukernavn FROM blokk k LEFT JOIN leilighet l ON l.user_id = k.b LEFT JOIN profiler p ON p.user_id = k.b WHERE k.a = ? ORDER BY k.tid DESC LIMIT 500').bind(String(a.p_user || '')).all<any>();
    return r.results.map((x: any) => ({ pid: x.pid || '', navn: x.brukernavn || '', tid: x.tid, fig: (json(x.data, null) || {}).fig || null }));
  },
  /** Kontoene du ikke skal se praten til, og som ikke skal se din: blokkert av deg eller har blokkert deg */
  async blokk_kontoer(db, a) {
    const r = await db.prepare('SELECT b AS k FROM blokk WHERE a = ?1 UNION SELECT a AS k FROM blokk WHERE b = ?1').bind(String(a.p_user || '')).all<any>();
    return r.results.map((x: any) => String(x.k));
  },
  /**
   * Ny rapport. Én per par per døgn (sier du fra igjen, oppdateres den), og høyst 20 om dagen fra samme konto.
   * Har tre ulike kontoer rapportert samme konto på ett døgn, skrus praten dens av til eieren har sett på saken (auto).
   */
  async rapport_ny(db, a) {
    const fra = String(a.p_fra || ''), om = a.p_om ? String(a.p_om) : null;
    const grunn = String(a.p_grunn || '');
    if (!fra || fra === om || !['prat', 'navn', 'juks', 'annet'].includes(grunn)) return { feil: 'ugyldig' };
    const dogn = new Date(Date.now() - 864e5).toISOString();
    const n = await db.prepare('SELECT COUNT(*) AS n FROM rapporter WHERE fra = ? AND laget > ?').bind(fra, dogn).first<any>();
    if ((n ? n.n : 0) >= 20) return { feil: 'for-mange' };
    const tekst = String(a.p_tekst || '').slice(0, 300), meld = JSON.stringify((Array.isArray(a.p_meldinger) ? a.p_meldinger : []).slice(-20)).slice(0, 6000);
    const navn = String(a.p_om_navn || '').slice(0, 30), hvor = String(a.p_hvor || '').slice(0, 40);
    const forrige = om ? await db.prepare("SELECT id FROM rapporter WHERE fra = ? AND om = ? AND status = 'ny' AND laget > ?").bind(fra, om, dogn).first<any>() : null;
    if (forrige) await db.prepare('UPDATE rapporter SET grunn = ?, tekst = ?, meldinger = ?, hvor = ?, laget = ? WHERE id = ?').bind(grunn, tekst, meld, hvor, naa(), forrige.id).run();
    else await db.prepare('INSERT INTO rapporter (fra, om, om_navn, grunn, tekst, meldinger, hvor, laget) VALUES (?, ?, ?, ?, ?, ?, ?, ?)').bind(fra, om, navn, grunn, tekst, meld, hvor, naa()).run();
    let auto = false;
    if (om) {
      const ulike = await db.prepare("SELECT COUNT(DISTINCT fra) AS n FROM rapporter WHERE om = ? AND status = 'ny' AND laget > ?").bind(om, dogn).first<any>();
      if ((ulike ? ulike.n : 0) >= 3) {
        const r = await db.prepare("INSERT INTO tiltak (user_id, prat_av_til, auto, oppdatert) VALUES (?1, '9999', 1, ?2) ON CONFLICT (user_id) DO UPDATE SET prat_av_til = '9999', auto = 1, oppdatert = ?2 WHERE tiltak.stengt = 0 AND (tiltak.prat_av_til IS NULL OR tiltak.prat_av_til < ?2)").bind(om, naa()).run();
        auto = r.meta.changes > 0;
      }
    }
    return { ok: true, auto };
  },
  /** Eierens liste: nye rapporter først, med hvor mange ulike som har sagt fra om kontoen det siste døgnet */
  async rapport_liste(db) {
    const dogn = new Date(Date.now() - 864e5).toISOString();
    const r = await db.prepare(`SELECT r.id, r.om, r.om_navn, r.grunn, r.tekst, r.meldinger, r.hvor, r.laget, r.status, r.tiltak, r.behandlet, p.brukernavn, b.laget AS konto_laget,
      t.prat_av_til, t.auto, t.stengt, t.antall,
      (SELECT COUNT(DISTINCT x.fra) FROM rapporter x WHERE x.om = r.om AND x.status = 'ny' AND x.laget > ?1) AS ulike
      FROM rapporter r LEFT JOIN profiler p ON p.user_id = r.om LEFT JOIN brukere b ON b.id = r.om LEFT JOIN tiltak t ON t.user_id = r.om
      ORDER BY (r.status = 'ny') DESC, r.id DESC LIMIT 200`).bind(dogn).all<any>();
    const t = naa();
    return r.results.map((x: any) => ({ id: x.id, navn: x.brukernavn || x.om_navn || '', gjest: !x.om, grunn: x.grunn, tekst: x.tekst, meldinger: json(x.meldinger, []), hvor: x.hvor, laget: x.laget,
      status: x.status, tiltak: x.tiltak || '', behandlet: x.behandlet || '', ulike: x.ulike || 0, kontoLaget: x.konto_laget || '', tidligere: x.antall || 0,
      pratAv: !!(x.prat_av_til && x.prat_av_til > t), auto: !!x.auto, stengt: !!x.stengt }));
  },
  /**
   * Eierens avgjørelse på en rapport: ingen | advarsel | prat7 | steng. Gjelder kontoen rapporten handler om, og alle
   * nye rapporter om samme konto merkes ferdige. «ingen» og «advarsel» skrur på igjen prat som ble skrudd av automatisk.
   */
  async rapport_tiltak(db, a) {
    const hva = String(a.p_tiltak || '');
    if (!['ingen', 'advarsel', 'prat7', 'steng'].includes(hva)) return null;
    const r = await db.prepare('SELECT id, om FROM rapporter WHERE id = ?').bind(Number(a.p_id) || 0).first<any>();
    if (!r) return null;
    const t = naa(), s: any[] = [];
    if (r.om) {
      s.push(db.prepare("UPDATE rapporter SET status = 'ferdig', tiltak = ?, behandlet = ? WHERE om = ? AND status = 'ny'").bind(hva, t, r.om));
      s.push(db.prepare('INSERT INTO tiltak (user_id, oppdatert) VALUES (?, ?) ON CONFLICT (user_id) DO NOTHING').bind(r.om, t));
      if (hva === 'ingen') s.push(db.prepare('UPDATE tiltak SET prat_av_til = NULL, auto = 0, oppdatert = ? WHERE user_id = ? AND auto = 1').bind(t, r.om));
      if (hva === 'advarsel') s.push(db.prepare('UPDATE tiltak SET prat_av_til = CASE WHEN auto = 1 THEN NULL ELSE prat_av_til END, auto = 0, beskjed = 1, antall = antall + 1, oppdatert = ? WHERE user_id = ?').bind(t, r.om));
      if (hva === 'prat7') s.push(db.prepare('UPDATE tiltak SET prat_av_til = ?, auto = 0, beskjed = 2, antall = antall + 1, oppdatert = ? WHERE user_id = ?').bind(new Date(Date.now() + 7 * 864e5).toISOString(), t, r.om));
      if (hva === 'steng') {
        s.push(db.prepare('UPDATE tiltak SET stengt = 1, auto = 0, antall = antall + 1, oppdatert = ? WHERE user_id = ?').bind(t, r.om));
        s.push(db.prepare('DELETE FROM okter WHERE user_id = ?').bind(r.om));
      }
    } else s.push(db.prepare("UPDATE rapporter SET status = 'ferdig', tiltak = ?, behandlet = ? WHERE id = ?").bind(hva, t, r.id));
    await db.batch(s);
    return true;
  },
  /** Får kontoen skrive i praten nå? { stum, auto, stengt } */
  async tiltak_hent(db, a) {
    const r = await db.prepare('SELECT prat_av_til, auto, stengt FROM tiltak WHERE user_id = ?').bind(String(a.p_user || '')).first<any>();
    const stum = !!(r && (r.stengt || (r.prat_av_til && r.prat_av_til > naa())));
    return { stum, auto: !!(r && r.auto && stum), stengt: !!(r && r.stengt) };
  },
  /** Beskjeden kontoen ikke har sett ennå (1 = advarsel, 2 = praten er skrudd av) – og så er den sett */
  async tiltak_beskjed(db, a) {
    const u = String(a.p_user || '');
    const r = await db.prepare('SELECT beskjed FROM tiltak WHERE user_id = ? AND beskjed != 0').bind(u).first<any>();
    if (!r) return 0;
    await db.prepare('UPDATE tiltak SET beskjed = 0 WHERE user_id = ?').bind(u).run();
    return Number(r.beskjed) || 0;
  },

  // ---------- markedsplassen ----------
  /** Annonsene til salgs (p_ting: bare den tingen), nyeste først, med snittprisen for hver ting */
  async marked_liste(db, a) {
    await avsluttAuksjoner(db);
    const u = String(a.p_user || ''), k = a.p_ting ? String(a.p_ting) : '';
    const r = await db.prepare(`SELECT m.id, m.ting, m.nr, m.pris, m.laget, m.start, m.bud, m.slutt, m.byder = ?1 AS leder, m.selger = ?1 AS min, p.brukernavn FROM marked m LEFT JOIN profiler p ON p.user_id = m.selger
      WHERE m.status = 0 AND m.selger NOT IN (SELECT b FROM blokk WHERE a = ?1 UNION SELECT a FROM blokk WHERE b = ?1)${k ? ' AND m.ting = ?2' : ''} ORDER BY m.id DESC LIMIT 200`).bind(...(k ? [u, k] : [u])).all<any>();
    const snitt = await snittFor(db, r.results.map((x: any) => x.ting).concat(k ? [k] : []));
    return { annonser: r.results.map((x: any) => ({ id: x.id, ting: x.ting, nr: x.nr, pris: x.pris, laget: x.laget, min: !!x.min, selger: x.brukernavn || '',
      ...(x.start != null ? { auksjon: { start: x.start, bud: x.bud || 0, slutt: x.slutt, leder: !!x.leder, minste: minsteBud(x.start, x.bud || 0) } } : {}) })), snitt };
  },
  /** Avslutter auksjoner som har gått ut (beskjedene og leiligheten kaller den, så vinneren får tingen uten å åpne Markedet) */
  async marked_avslutt(db) { await avsluttAuksjoner(db); return true; },
  /** Snittprisen siste dager for disse tingene: { sofa: { snitt, antall } } */
  async marked_snitt(db, a) { return snittFor(db, (Array.isArray(a.p_ting) ? a.p_ting : []).map(String)); },
  /** Kan kontoen selge (alder og leker), og hva er nylig kjøpt i butikken */
  async marked_kan(db, a) { return markedKan(db, String(a.p_user || '')); },
  /** Legger én ting fra Sekken ut for salg. Tingen tas ut av Sekken med en gang (den ligger hos markedet til den selges eller trekkes). */
  async marked_legg(db, a) {
    const u = String(a.p_user || ''), k = String(a.p_ting || ''), pris = Math.trunc(Number(a.p_pris) || 0);
    // Auksjon: startbud og varighet; pris er da «kjøp nå» (0 = ingen)
    const auk = a.p_start != null, start = Math.trunc(Number(a.p_start) || 0), timer = Math.trunc(Number(a.p_timer) || 0);
    if (!u || !vareInfo(k)) return { feil: 'ugyldig' };
    const kan = await markedKan(db, u);
    if (!kan.ok) return { feil: 'krav' };
    const aktive = await db.prepare('SELECT count(*) AS n, sum(start IS NOT NULL) AS a FROM marked WHERE selger = ? AND status = 0').bind(u).first<any>();
    if (aktive && aktive.n >= MARKED.maksAnnonser) return { feil: 'fullt' };
    if (auk && aktive && Number(aktive.a) >= AUKSJON.maks) return { feil: 'fullt-auksjon' };
    const maks = await maksPrisFor(db, k);
    if (auk) {
      if (!AUKSJON.timer.includes(timer)) return { feil: 'ugyldig' };
      if (start < 1 || start > maks) return { feil: 'pris', maks };
      if (pris && (pris <= start || pris > maks)) return { feil: 'pris-kjop', maks };
    } else if (pris < 1 || pris > maks) return { feil: 'pris', maks };
    const dep = auk ? depositum(start, timer) : 0;
    for (let i = 0; i < 4; i++) {
      const l = await lesLeil(db, u);
      if (!l) return { feil: 'har-ikke' };
      const har = ledig(l)[k] || 0;
      if (har < 1) return { feil: 'har-ikke' };
      if (har - (kan.holdt[k] || 0) < 1) return { feil: 'vent' };
      let nr: number | null = null;
      if ((OPPLAG as any)[k]) {
        const egne = (await opplagFor(db, u))[k] || [], vil = Math.trunc(Number(a.p_nr));
        nr = egne.includes(vil) ? vil : egne.length ? egne[egne.length - 1] : null;
      }
      if (l.saldo < dep) return { feil: 'kr-depositum', depositum: dep };
      const eid = JSON.stringify(eieMed(l.eid, k, -1)), t = naa();
      const s = [
        db.prepare('UPDATE leilighet SET eid = ?, saldo = saldo - ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND versjon = ? AND saldo >= ?').bind(eid, dep, t, u, l.versjon, dep),
        db.prepare(`INSERT INTO marked (selger, ting, nr, pris, laget, endret, start, slutt, depositum) SELECT ?, ?, ?, ?, ?, ?, ?, ?, ? WHERE ${SKREVET}`)
          .bind(u, k, nr, pris, t, t, auk ? start : null, auk ? om(timer * 3600 * 1000) : null, dep, u, l.versjon + 1, eid),
      ];
      if (nr != null) s.push(db.prepare(`UPDATE opplag SET eier = 'm' || (SELECT max(id) FROM marked WHERE selger = ?1 AND ting = ?2 AND laget = ?3) WHERE ting = ?2 AND nr = ?4 AND eier = ?1
        AND EXISTS (SELECT 1 FROM marked WHERE selger = ?1 AND ting = ?2 AND laget = ?3)`).bind(u, k, t, nr));
      const r = await db.batch(s);
      if (r[1].meta.changes) return { ok: true, id: r[1].meta.last_row_id, ting: k, depositum: dep };
    }
    return { feil: 'server' };
  },
  /**
   * By på en auksjon. Budet trekkes fra saldoen med en gang; den som hadde det høyeste budet før, får sitt tilbake og en
   * beskjed. Bud de siste minuttene forlenger auksjonen. Et bud på «kjøp nå»-prisen eller mer er et kjøp.
   */
  async marked_by(db, a) {
    const u = String(a.p_user || ''), id = Math.trunc(Number(a.p_id) || 0), bud = Math.trunc(Number(a.p_bud) || 0);
    if (!u || !(await FUNKSJONER.leilighet_hent(db, { p_user: u, p_start: nyLeilighet() }))) return { feil: 'ugyldig' };
    if (!(await markedKan(db, u)).ok) return { feil: 'krav' };
    for (let i = 0; i < 4; i++) {
      const m = await db.prepare('SELECT selger, ting, pris, start, bud, byder, slutt FROM marked WHERE id = ? AND status = 0').bind(id).first<any>();
      const t = naa();
      if (!m || m.start == null || m.slutt <= t) return { feil: 'borte' };
      if (m.selger === u) return { feil: 'egen' };
      const gml = Number(m.bud) || 0, min = minsteBud(m.start, gml);
      if (bud < min || bud > MARKED.maksPris) return { feil: 'bud', min };
      if (m.pris > 0 && bud >= m.pris) return FUNKSJONER.marked_kjop(db, { p_user: u, p_id: id });
      const l = await lesLeil(db, u);
      if (!l) return { feil: 'ugyldig' };
      const trekk = m.byder === u ? bud - gml : bud;
      if (l.saldo < trekk) return { feil: 'kr-saldo' };
      // Bud de siste minuttene: auksjonen forlenges, så ingen kan snike seg inn i siste sekund
      const slutt = Date.parse(m.slutt) - Date.now() < AUKSJON.forleng * 60000 ? om(AUKSJON.forleng * 60000) : m.slutt;
      const lik = 'EXISTS (SELECT 1 FROM marked WHERE id = ? AND status = 0 AND coalesce(bud, 0) = ? AND slutt > ?)';
      // Trekket setter sitt eget merke i eiet (rev + 1). Budet står bare hvis akkurat det merket ligger der etterpå:
      // en annen lagring som rakk imellom, gir samme versjonsnummer, men aldri samme eie.
      const eid = JSON.stringify({ ...l.eid, rev: (Number(l.eid.rev) || 0) + 1 });
      const s = [
        db.prepare(`UPDATE leilighet SET saldo = saldo - ?, eid = ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND versjon = ? AND saldo >= ? AND ${lik}`).bind(trekk, eid, t, u, l.versjon, trekk, id, gml, t),
        db.prepare(`UPDATE marked SET bud = ?, byder = ?, slutt = ?, endret = ? WHERE id = ? AND status = 0 AND coalesce(bud, 0) = ? AND ${SKREVET}`)
          .bind(bud, u, slutt, t, id, gml, u, l.versjon + 1, eid),
      ];
      if (m.byder && m.byder !== u) s.push(db.prepare('UPDATE leilighet SET saldo = saldo + ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND EXISTS (SELECT 1 FROM marked WHERE id = ? AND byder = ? AND bud = ? AND endret = ?)')
        .bind(gml, t, m.byder, id, u, bud, t));
      const r = await db.batch(s);
      if (!r[1].meta.changes) continue;
      if (m.byder && m.byder !== u) await meld(db, m.byder, 'gave', 'bud:' + m.ting + ':' + id + ':' + t, gml);
      return { ok: true, ting: m.ting, bud };
    }
    return { feil: 'server' };
  },
  /** Tar en annonse ned: tingen går tilbake i Sekken */
  async marked_trekk(db, a) {
    const u = String(a.p_user || ''), id = Math.trunc(Number(a.p_id) || 0);
    for (let i = 0; i < 4; i++) {
      const m = await db.prepare('SELECT ting, nr, byder, depositum FROM marked WHERE id = ? AND selger = ? AND status = 0').bind(id, u).first<any>();
      const l = await lesLeil(db, u);
      if (!m || !l) return { feil: 'borte' };
      if (m.byder) return { feil: 'har-bud' };
      const eid = JSON.stringify(eieMed(l.eid, m.ting, 1)), t = naa();
      const s = [
        db.prepare('UPDATE leilighet SET eid = ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND versjon = ? AND EXISTS (SELECT 1 FROM marked WHERE id = ? AND status = 0 AND byder IS NULL)').bind(eid, t, u, l.versjon, id),
        db.prepare(`UPDATE marked SET status = 2, endret = ? WHERE id = ? AND status = 0 AND byder IS NULL AND ${SKREVET}`).bind(t, id, u, l.versjon + 1, eid),
      ];
      if (m.nr != null) s.push(db.prepare('UPDATE opplag SET eier = ? WHERE ting = ? AND nr = ? AND eier = ? AND EXISTS (SELECT 1 FROM marked WHERE id = ? AND status = 2 AND endret = ?)').bind(u, m.ting, m.nr, 'm' + id, id, t));
      const r = await db.batch(s);
      if (r[1].meta.changes) { await krLogg(db, 'avgift', Number(m.depositum) || 0); return { ok: true, ting: m.ting }; }
    }
    return { feil: 'server' };
  },
  /**
   * Kjøper en annonse (eller en auksjon for «kjøp nå»-prisen: den som hadde høyeste bud, får budet tilbake). Alt skjer i én omgang: kjøperen betaler og får tingen, annonsen blir solgt, selgeren får prisen
   * minus avgiften (som forsvinner), og nummeret følger med – eller ingenting skjer.
   */
  async marked_kjop(db, a) {
    const u = String(a.p_user || ''), id = Math.trunc(Number(a.p_id) || 0);
    if (!u || !(await FUNKSJONER.leilighet_hent(db, { p_user: u, p_start: nyLeilighet() }))) return { feil: 'ugyldig' };
    for (let i = 0; i < 4; i++) {
      const m = await db.prepare('SELECT selger, ting, nr, pris, start, bud, byder, slutt, depositum FROM marked WHERE id = ? AND status = 0').bind(id).first<any>();
      if (!m) return { feil: 'borte' };
      if (m.selger === u) return { feil: 'egen' };
      const auk = m.start != null, gml = Number(m.bud) || 0, t = naa();
      if (auk && (!(m.pris > 0) || m.slutt <= t)) return { feil: auk && m.slutt <= t ? 'borte' : 'ugyldig' };
      const l = await lesLeil(db, u);
      if (!l) return { feil: 'ugyldig' };
      // Har du selv høyeste bud, er det alt trukket: du betaler bare resten
      const betal = m.pris - (m.byder === u ? gml : 0);
      if (l.saldo < betal) return { feil: 'kr-saldo' };
      const eid = JSON.stringify(eieMed(l.eid, m.ting, 1)), faar = m.pris - avgiftAv(m.pris, MARKED.avgift) + (Number(m.depositum) || 0);
      const solgt = 'EXISTS (SELECT 1 FROM marked WHERE id = ? AND status = 1 AND kjoper = ? AND endret = ?)';
      const s = [
        db.prepare("UPDATE leilighet SET eid = ?, saldo = saldo - ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND versjon = ? AND saldo >= ? AND EXISTS (SELECT 1 FROM marked WHERE id = ? AND status = 0 AND coalesce(bud, 0) = ?)")
          .bind(eid, betal, t, u, l.versjon, betal, id, gml),
        db.prepare(`UPDATE marked SET status = 1, kjoper = ?, sett = 0, endret = ? WHERE id = ? AND status = 0 AND coalesce(bud, 0) = ? AND ${SKREVET}`).bind(u, t, id, gml, u, l.versjon + 1, eid),
        db.prepare(`UPDATE leilighet SET saldo = saldo + ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND ${solgt}`).bind(faar, t, m.selger, id, u, t),
      ];
      if (m.byder && m.byder !== u) s.push(db.prepare(`UPDATE leilighet SET saldo = saldo + ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND ${solgt}`).bind(gml, t, m.byder, id, u, t));
      if (m.nr != null) s.push(db.prepare(`UPDATE opplag SET eier = ? WHERE ting = ? AND nr = ? AND eier = ? AND ${solgt}`).bind(u, m.ting, m.nr, 'm' + id, id, u, t));
      const r = await db.batch(s);
      if (r[1].meta.changes) {
        await krLogg(db, 'avgift', avgiftAv(m.pris, MARKED.avgift));
        if (m.byder && m.byder !== u) await meld(db, m.byder, 'gave', 'kjopt:' + m.ting + ':' + id, gml);
        return { ok: true, ting: m.ting, pris: m.pris };
      }
    }
    return { feil: 'server' };
  },
  /** Dine annonser: de som er til salgs, og det som er solgt den siste uka */
  async marked_mine(db, a) {
    const u = String(a.p_user || '');
    const r = await db.prepare('SELECT id, ting, nr, pris, status, endret, start, bud, slutt, depositum FROM marked WHERE selger = ? AND (status = 0 OR (status = 1 AND endret > ?)) ORDER BY status, id DESC LIMIT 60').bind(u, om(-7 * DOGN)).all<any>();
    return r.results.map((x: any) => ({ id: x.id, ting: x.ting, nr: x.nr, pris: x.pris, solgt: x.status === 1, faar: x.pris - avgiftAv(x.pris, MARKED.avgift) + (Number(x.depositum) || 0),
      ...(x.start != null ? { auksjon: { start: x.start, bud: x.bud || 0, slutt: x.slutt } } : {}) }));
  },
  /** Auksjonene du har høyeste bud på nå */
  async marked_bud_mine(db, a) {
    const r = await db.prepare('SELECT id, ting, nr, pris, start, bud, slutt FROM marked WHERE byder = ? AND status = 0 ORDER BY slutt LIMIT 40').bind(String(a.p_user || '')).all<any>();
    return r.results.map((x: any) => ({ id: x.id, ting: x.ting, nr: x.nr, pris: x.pris, auksjon: { start: x.start, bud: x.bud, slutt: x.slutt, leder: true, minste: minsteBud(x.start, x.bud) } }));
  },
  /** Salg selgeren ikke har fått beskjed om ennå – og så er de sett */
  async marked_solgt_nye(db, a) {
    const r = await db.prepare('UPDATE marked SET sett = 1 WHERE selger = ? AND status = 1 AND sett = 0 RETURNING ting, pris, depositum').bind(String(a.p_user || '')).all<any>();
    return r.results.map((x: any) => ({ ting: x.ting, pris: x.pris, faar: x.pris - avgiftAv(x.pris, MARKED.avgift) + (Number(x.depositum) || 0) }));
  },
  /** Møbler kjøpt i butikken nå (p_ting: { sofa: 1 }). Eldre rader enn en uke ryddes bort. */
  async kjopt_logg(db, a) {
    const u = String(a.p_user || ''), t = naa();
    const s = Object.entries(a.p_ting && typeof a.p_ting === 'object' ? a.p_ting : {}).slice(0, 50).filter(([, n]) => Number(n) > 0)
      .map(([k, n]) => db.prepare('INSERT INTO kjopt (user_id, ting, antall, tid) VALUES (?, ?, ?, ?)').bind(u, k, Math.trunc(Number(n)), t));
    s.push(db.prepare('DELETE FROM kjopt WHERE user_id = ? AND tid < ?').bind(u, om(-7 * DOGN)));
    await db.batch(s);
    // «Laget» per ting (vare_tall): hvor mange butikken har solgt i alt
    try {
      const t2 = Object.entries(a.p_ting && typeof a.p_ting === 'object' ? a.p_ting : {}).slice(0, 50).filter(([k, n]) => Number(n) > 0 && vareInfo(k))
        .map(([k, n]) => db.prepare('INSERT INTO vare_tall (ting, laget) VALUES (?, ?) ON CONFLICT (ting) DO UPDATE SET laget = laget + excluded.laget').bind(k, Math.trunc(Number(n))));
      if (t2.length) await db.batch(t2);
    } catch (e) { console.warn('vare_tall:', (e as Error).message); }
    return true;
  },
  /**
   * Vorskroner betalt i butikken eller gitt fra leiligheten (nivå, mellomlegg): til tallene i kr_logg. Med p_id får
   * kontoen også en beskjed (samme som for oppdrag – oppdragTekst i src/lib/oppdrag.js).
   */
  async kr_logg(db, a) {
    await krLogg(db, String(a.p_hva || '').slice(0, 12), Number(a.p_kr) || 0);
    if (a.p_user && a.p_id) await meld(db, String(a.p_user), 'gave', String(a.p_id).slice(0, 40), Math.trunc(Number(a.p_kr) || 0));
    return true;
  },
  /** Laget og brent per ting: { sofa: { laget, brent } } (bare tingene i p_ting) */
  async vare_tall_hent(db, a) {
    const liste = [...new Set((Array.isArray(a.p_ting) ? a.p_ting : []).map(String))].slice(0, 200);
    if (!liste.length) return {};
    try {
      const r = await db.prepare(`SELECT ting, laget, brent FROM vare_tall WHERE ting IN (${liste.map(() => '?').join(',')})`).bind(...liste).all<any>();
      return Object.fromEntries(r.results.map((x: any) => [x.ting, { laget: Number(x.laget) || 0, brent: Number(x.brent) || 0 }]));
    } catch { return {}; }
  },
  /**
   * Selg tilbake til butikken (eier, 16. des 2026): én ting fra Sekken for p_pris vorskroner. Tingen forsvinner for godt
   * (vare_tall.brent). Prisen og hva som kan selges tilbake, avgjøres av den som kaller (src/pages/api/marked.ts).
   */
  async butikk_selg(db, a) {
    const u = String(a.p_user || ''), k = String(a.p_ting || ''), pris = Math.max(0, Math.trunc(Number(a.p_pris) || 0));
    if (!u || !vareInfo(k) || (OPPLAG as any)[k] || pris < 1) return { feil: 'ugyldig' };
    for (let i = 0; i < 4; i++) {
      const l = await lesLeil(db, u);
      if (!l || (ledig(l)[k] || 0) < 1) return { feil: 'har-ikke' };
      const eid = eieMed(l.eid, k, -1);
      const r = await db.prepare('UPDATE leilighet SET eid = ?, saldo = saldo + ?, versjon = versjon + 1, oppdatert = ? WHERE user_id = ? AND versjon = ?').bind(JSON.stringify(eid), pris, naa(), u, l.versjon).run();
      if (!r.meta.changes) continue;
      await krLogg(db, 'selg', pris);
      try { await db.prepare('INSERT INTO vare_tall (ting, brent) VALUES (?, 1) ON CONFLICT (ting) DO UPDATE SET brent = brent + 1').bind(k).run(); } catch { /* bare tallene */ }
      return { ok: true, ting: k, pris };
    }
    return { feil: 'server' };
  },
};

/** rpc(navn, args) mot D1 – samme kall som src/lib/spilt.ts gjør mot den gamle databasen. */
export function d1Rpc(db: Db) {
  return async (navn: string, args: Arg = {}) => {
    const f = FUNKSJONER[navn];
    if (!f) throw new Error('Databasefunksjonen finnes ikke hos romverten: ' + navn);
    return f(db, args || {});
  };
}
export const DB_FUNKSJONER = Object.keys(FUNKSJONER);
