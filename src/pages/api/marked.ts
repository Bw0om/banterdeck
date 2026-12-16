// Markedsplassen (Cloudflare): spillere selger ting fra Sekken til hverandre for vorskroner. Krever innlogging.
// Telefonene ser aldri konto-id-er: selgeren vises med brukernavn.
//   GET                               annonsene, dine annonser, det du kan selge fra Sekken, saldoen og kravene
//   POST { hva: 'legg', ting, pris, nr? }   legg ut én ting (den tas ut av Sekken til den selges eller trekkes)
//        { hva: 'legg', ting, start, timer, pris? }  auksjon: startbud, 12/24/48 timer, valgfri «kjøp nå» (pris)
//        { hva: 'by', id, bud }             by på en auksjon (budet holdes av fra saldoen)
//        { hva: 'trekk', id }               ta ned en annonse (tingen går tilbake i Sekken)
//        { hva: 'kjop', id }                kjøp: du betaler prisen, selgeren får prisen minus avgiften
//        { hva: 'tilbake', ting }           selg tilbake til butikken for halv pris (tingen forsvinner for godt)
// Svaret på POST er det samme som GET, pluss leiligheten din slik den er nå (så appen kan lese inn Sekk og saldo).
import type { APIRoute } from 'astro';
import { rpc } from '../../lib/spilt';
import { json, innloggetBruker } from '../../lib/konto';
import { nyLeilighet, tilEier, kanGis, medNavn, vareInfo, tilbakePris, MARKED, AUKSJON, OPPLAG } from '../../lib/leilighet.js';
export const prerender = false;

const MELDING: Record<string, [string, string, number]> = {
  'logg-inn': ['Logg inn først.', 'Log in first.', 401],
  ugyldig: ['Det gikk ikke.', 'That didn’t work.', 400],
  krav: [`For å selge må kontoen være ${MARKED.minDager} dager gammel og ha spilt ${MARKED.minLeker} leker.`, `To sell, your account must be ${MARKED.minDager} days old and have played ${MARKED.minLeker} games.`, 403],
  fullt: [`Du kan ha ${MARKED.maksAnnonser} ting til salgs om gangen.`, `You can have ${MARKED.maksAnnonser} items for sale at a time.`, 409],
  pris: ['Den prisen går ikke.', 'That price isn’t allowed.', 400],
  'har-ikke': ['Tingen ligger ikke i Sekken lenger.', 'That item is no longer in your bag.', 409],
  vent: [`Det du har kjøpt i butikken, kan selges etter ${MARKED.holdDager} dager.`, `Items bought in the shop can be sold after ${MARKED.holdDager} days.`, 409],
  borte: ['Den er solgt eller tatt ned.', 'It has been sold or taken down.', 409],
  egen: ['Det er din egen annonse.', 'That’s your own listing.', 400],
  'kr-saldo': ['Du har ikke nok vorskroner.', 'You don’t have enough vorskroner.', 409],
  'kr-depositum': ['Du har ikke nok vorskroner til depositumet.', 'You don’t have enough vorskroner for the deposit.', 409],
  'fullt-auksjon': [`Du kan ha ${AUKSJON.maks} auksjoner om gangen.`, `You can have ${AUKSJON.maks} auctions at a time.`, 409],
  'pris-kjop': ['«Kjøp nå» må være høyere enn startbudet.', '“Buy now” must be higher than the starting bid.', 400],
  'har-bud': ['Noen har budt på den, så den kan ikke tas ned.', 'Someone has bid on it, so it can’t be taken down.', 409],
  bud: ['Budet er for lavt.', 'The bid is too low.', 400],
  server: ['Noe gikk galt. Prøv igjen.', 'Something went wrong. Try again.', 503],
};
function feil(kode: string, request: Request, ekstra: any = {}) {
  const m = MELDING[kode] || MELDING.server, en = request.headers.get('x-lang') === 'en';
  const tekst = kode === 'bud' && ekstra.min ? (en ? `The bid must be at least ${ekstra.min}.` : `Budet må være minst ${ekstra.min}.`) : kode === 'pris' && ekstra.maks ? (en ? `The price must be between 1 and ${ekstra.maks}.` : `Prisen må være mellom 1 og ${ekstra.maks}.`) : en ? m[1] : m[0];
  return json({ feil: kode, melding: tekst }, m[2]);
}
const navnPaa = (k: string) => (medNavn({ [k]: 1 })[0] || { navn: k }).navn;
/** Høyeste pris: 10 × snittet, ellers 10 × butikkprisen, ellers maksPris (samme regel som marked_legg) */
const maksFor = (k: string, s: any) => { const v = vareInfo(k); return s ? s.snitt * MARKED.ganger : v && v.pris > 0 ? v.pris * MARKED.ganger : MARKED.maksPris; };

async function alt(u: string) {
  const liste: any = await rpc('marked_liste', { p_user: u });   // avslutter også auksjoner som har gått ut
  const [mine, budMine, kan, rad]: any[] = await Promise.all([
    rpc('marked_mine', { p_user: u }), rpc('marked_bud_mine', { p_user: u }).catch(() => []), rpc('marked_kan', { p_user: u }),
    rpc('leilighet_hent', { p_user: u, p_start: nyLeilighet() }),
  ]);
  const nr: any = rad ? await rpc('opplag_mine', { p_user: u }) : {};
  const sekk = rad && rad.data ? medNavn(kanGis(rad), nr) : [];
  const snitt: any = { ...(liste.snitt || {}), ...((await rpc('marked_snitt', { p_ting: sekk.map((t: any) => t.id).filter((k: string) => !(liste.snitt || {})[k]) })) || {}) };
  const info = (k: string) => { const v = vareInfo(k); return { navn: navnPaa(k), sjelden: v ? v.sjelden : 0, butikk: v ? v.pris : 0, snitt: snitt[k] ? snitt[k].snitt : 0, solgt7: snitt[k] ? snitt[k].antall : 0 }; };
  return {
    annonser: liste.annonser.map((x: any) => ({ ...x, ...info(x.ting), ...((OPPLAG as any)[x.ting] && x.nr != null ? { av: (OPPLAG as any)[x.ting] } : {}) })),
    mine: mine.map((x: any) => ({ ...x, ...info(x.ting) })),
    bud: (budMine || []).map((x: any) => ({ ...x, ...info(x.ting) })),
    sekk: sekk.map((t: any) => ({ ...t, ...info(t.id), kan: Math.max(0, t.n - (kan.holdt[t.id] || 0)), maks: maksFor(t.id, snitt[t.id]), tilbake: tilbakePris(t.id) })),
    saldo: rad ? rad.saldo : 0,
    kan: { ok: kan.ok, dager: kan.dager, leker: kan.leker, minDager: MARKED.minDager, minLeker: MARKED.minLeker },
    avgift: MARKED.avgift, holdDager: MARKED.holdDager, auksjon: AUKSJON,
    leilighet: rad ? tilEier(rad) : null,
  };
}

export const GET: APIRoute = async ({ request }) => {
  try {
    const u = await innloggetBruker(request);
    if (!u) return feil('logg-inn', request);
    return json(await alt(u.id));
  } catch (e) {
    console.warn('Markedet feilet:', (e as Error).message);
    return feil('server', request);
  }
};

export const POST: APIRoute = async ({ request }) => {
  let d: any;
  try { d = await request.json(); } catch { return feil('ugyldig', request); }
  if (!d || typeof d.hva !== 'string') return feil('ugyldig', request);
  try {
    const u = await innloggetBruker(request);
    if (!u) return feil('logg-inn', request);
    const r: any = d.hva === 'legg' ? await rpc('marked_legg', { p_user: u.id, p_ting: String(d.ting || ''), p_pris: d.pris, p_nr: d.nr, ...(d.start != null ? { p_start: d.start, p_timer: d.timer } : {}) })
      : d.hva === 'by' ? await rpc('marked_by', { p_user: u.id, p_id: d.id, p_bud: d.bud })
      : d.hva === 'trekk' ? await rpc('marked_trekk', { p_user: u.id, p_id: d.id })
      : d.hva === 'kjop' ? await rpc('marked_kjop', { p_user: u.id, p_id: d.id })
      : d.hva === 'tilbake' ? (tilbakePris(String(d.ting || '')) ? await rpc('butikk_selg', { p_user: u.id, p_ting: String(d.ting), p_pris: tilbakePris(String(d.ting)) }) : { feil: 'ugyldig' })
      : { feil: 'ugyldig' };
    if (!r || r.feil) return feil((r && r.feil) || 'server', request, r || {});
    return json({ ok: true, ...(r.ting ? { navn: navnPaa(r.ting) } : {}), ...(d.hva === 'tilbake' ? { fikk: r.pris } : {}), ...(await alt(u.id)) });
  } catch (e) {
    console.warn('Markedet feilet:', (e as Error).message);
    return feil('server', request);
  }
};
