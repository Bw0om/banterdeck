// Leiligheten din (Cloudflare): det kontoen eier, vorskronene og selve rommet.
// GET gir det appen leser inn. POST tar imot leiligheten slik appen har den nå: serveren regner selv ut hva som er
// kjøpt siden sist, trekker det fra saldoen og avviser det som ikke er betalt for. Svaret er alltid det som gjelder.
import type { APIRoute } from 'astro';
import { rpc } from '../../../lib/spilt';
import { json, innloggetBruker } from '../../../lib/konto';
import { nyLeilighet, lagre, tilEier, engangs, OPPLAG, KOLLEKSJON_SLUTT } from '../../../lib/leilighet.js';
import { fremgang } from '../../../lib/fremgang.js';
import VARER from '../../../lib/leilighet-varer.js';
export const prerender = false;

const hent = (u: string) => rpc('leilighet_hent', { p_user: u, p_start: nyLeilighet() }) as Promise<any>;
/** Vorskroner gitt én gang (mellomlegg, nivå): til tallene, og en beskjed til kontoen */
async function loggGave(u: string, poster: any[]) {
  for (const [hva, kr, id] of poster || []) try { await rpc('kr_logg', { p_user: u, p_hva: hva, p_kr: kr, p_id: id }); } catch { /* bare tallene og beskjeden */ }
}
/** Laget og brent for tingene i kolleksjonene: { dj: [120, 4] } */
async function vareTall() {
  try { const r: any = await rpc('vare_tall_hent', { p_ting: Object.keys((VARER as any).kol || {}) }); return Object.fromEntries(Object.entries(r || {}).map(([k, v]: any) => [k, [v.laget, v.brent]])); }
  catch { return {}; }
}
/**
 * Nivå, merker og titler for kontoen. Dansetrinn den har låst opp, legges i eiet (så de kan velges og lagres).
 * Sjeldne ting den har gjort seg fortjent til, legges i Sekken – én gang per konto (eid.gitt husker hvilke).
 */
async function frem(u: string, rad: any) {
  let f: any = null;
  try { f = fremgang(await rpc('fremgang_hent', { p_user: u }), rad); } catch { return null; }
  const nye = f.dans.filter((i: number) => !rad.eid.dans.includes(i));
  const gitt: string[] = Array.isArray(rad.eid.gitt) ? rad.eid.gitt : [], premier = f.sjeldne.filter((k: string) => !gitt.includes(k));
  // Én gang: mellomlegget for utvidelser til gammel pris, og nivåbelønningene (hvert 5. nivå)
  const e = engangs(rad.eid, f.niva);
  if (nye.length || premier.length || e) {
    const eid = { ...rad.eid, ...(e ? e.eid : {}), dans: [...rad.eid.dans, ...nye] }, saldo = rad.saldo + (e ? e.kr : 0);
    if (premier.length) {
      eid.mobler = { ...(eid.mobler || {}) };
      for (const k of premier) eid.mobler[k] = (Number(eid.mobler[k]) || 0) + 1;
      eid.gitt = [...gitt, ...premier];
      eid.rev = (eid.rev || 0) + 1;   // Sekken er endret: en telefon med gammel Sekk må lese på nytt før den lagrer
    }
    if (await rpc('leilighet_skriv', { p_user: u, p_saldo: saldo, p_eid: eid, p_data: rad.data, p_versjon: rad.versjon })) {
      rad.eid = eid; rad.saldo = saldo; rad.versjon++;
      if (e) await loggGave(u, e.poster);
      if (premier.length) try { await rpc('premie_meld', { p_user: u, p_ting: premier }); } catch { /* tingen er gitt; beskjeden er bare pynt */ }
    }
  }
  // Numrene på opplagstingene kontoen har (spørres bare når den har noen)
  if (Object.keys(OPPLAG).some((k) => rad.eid.mobler && rad.eid.mobler[k] > 0)) {
    try { const nr: any = await rpc('opplag_mine', { p_user: u }); f.opplag = Object.fromEntries(Object.entries(nr || {}).filter(([k]) => (OPPLAG as any)[k]).map(([k, liste]) => [k, { nr: liste, av: (OPPLAG as any)[k] }])); } catch { /* uten numre vises bare antallet */ }
  }
  return f;
}
const svar = (rad: any, f: any, vare: any = {}) => ({ ...tilEier(rad), kol: KOLLEKSJON_SLUTT, vare, ...(f ?{ frem: { niva: f.niva, xp: f.xp, fra: f.fra, til: f.til, kvelder: f.kvelder, seire: f.seire, titler: f.titler, merker: f.merker, ...(f.opplag ? { opplag: f.opplag } : {}) } } : {}) });

export const GET: APIRoute = async ({ request }) => {
  try {
    const u = await innloggetBruker(request);
    if (!u) return json({ feil: 'logg-inn' }, 401);
    // Auksjoner som har gått ut, avsluttes først, så en vunnet ting ligger i Sekken
    try { await rpc('marked_avslutt', {}); } catch { /* neste gang */ }
    const rad = await hent(u.id);
    return rad ? json(svar(rad, await frem(u.id, rad), await vareTall())) : json({ feil: 'server' }, 503);
  } catch (e) {
    console.warn('Leiligheten feilet:', (e as Error).message);
    return json({ feil: 'server' }, 503);
  }
};

export const POST: APIRoute = async ({ request }) => {
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
  try {
    const u = await innloggetBruker(request);
    if (!u) return json({ feil: 'logg-inn' }, 401);
    for (let forsok = 0; forsok < 4; forsok++) {
      const rad = await hent(u.id);
      if (!rad) break;
      const f = await frem(u.id, rad);
      const r: any = lagre(rad, d, f ? f.titler : undefined);
      // Avvist (ikke råd, kan ikke kjøpes, ugyldig): appen får det som gjelder og leser det inn igjen
      if (r.feil) return json({ feil: r.feil, leilighet: svar(rad, f) }, r.feil === 'ugyldig' ? 400 : 409);
      // «rev» hører til eiet og følger med videre (lagre() bygger eiet fra det som lå der)
      
      if (await rpc('leilighet_skriv', { p_user: u.id, p_saldo: r.rad.saldo, p_eid: r.rad.eid, p_data: r.rad.data, p_versjon: rad.versjon })) {
        // Møbler kjøpt i butikken kan selges på markedet først etter noen dager (MARKED.holdDager)
        if (Object.keys(r.kjopt || {}).length) try { await rpc('kjopt_logg', { p_user: u.id, p_ting: r.kjopt }); } catch { /* bare hos Cloudflare */ }
        if (r.pris > 0) try { await rpc('kr_logg', { p_hva: 'butikk', p_kr: r.pris }); } catch { /* bare tallene */ }
        await loggGave(u.id, r.gave);
        return json({ ok: true, betalt: r.pris, leilighet: svar({ ...rad, ...r.rad }, f, await vareTall()) });
      }
    }
    return json({ feil: 'server' }, 503);
  } catch (e) {
    console.warn('Leiligheten feilet:', (e as Error).message);
    return json({ feil: 'server' }, 503);
  }
};
