// Venner, gaver og bytte mellom kontoer (Cloudflare). Krever innlogging. Telefonene ser aldri konto-id-er:
// andre pekes ut med brukernavn, leilighetsadresse (pid) eller plassen i rommet dere er i.
//   GET                     vennene dine, forespørsler, nye gaver (meldes én gang) og byttet du er i
//   GET  ?bytte=ID          akkurat det byttet, også etter at det er over
//   GET  ?sekk=1            det som ligger i Sekken din og kan gis bort
//   POST { hva, ... }
//     spor   { navn } | { pid } | { rom, spiller }   spør om å bli venner (eller godta, hvis den andre alt har spurt)
//     godta  { pid }      fjern { pid }   (avslå, trekke tilbake eller slutte å være venner)
//     gi     { pid, ting }                 gi én ting fra Sekken til en venn
//     bytte-start { pid }   bytte-legg { ting: { id: antall } }   bytte-ok { ok }   bytte-avbryt
// Bare ting fra Sekken kan gis og byttes – ikke vorskroner, så ingen kan samle opp kroner fra falske kontoer.
import type { APIRoute } from 'astro';
import { rpc } from '../../lib/spilt';
import { json, innloggetBruker } from '../../lib/konto';
import { nyLeilighet, tilEier, medNavn } from '../../lib/leilighet.js';
import { hentRom } from '../../lib/rom';
export const prerender = false;

const erPid = (x: any) => typeof x === 'string' && /^[a-z0-9]{6,20}$/.test(x);
const MELDING: Record<string, [string, string, number]> = {
  'logg-inn': ['Logg inn først.', 'Log in first.', 401],
  ugyldig: ['Det gikk ikke.', 'That didn’t work.', 400],
  'finnes-ikke': ['Fant ingen med det navnet.', 'Couldn’t find anyone by that name.', 404],
  'deg-selv': ['Det er deg selv.', 'That’s you.', 400],
  'ikke-venn': ['Dere må være venner først.', 'You need to be friends first.', 403],
  'har-ikke': ['Tingen ligger ikke i Sekken lenger.', 'That item is no longer in your bag.', 409],
  opptatt: ['En av dere er alt i et bytte.', 'One of you is already in a trade.', 409],
  tomt: ['Legg noe i byttet først.', 'Add something to the trade first.', 400],
  fullt: ['Vennelista er full.', 'Your friends list is full.', 409],
  server: ['Noe gikk galt. Prøv igjen.', 'Something went wrong. Try again.', 503],
};
function feil(kode: string, request: Request) {
  const m = MELDING[kode] || MELDING.server;
  return json({ feil: kode, melding: request.headers.get('x-lang') === 'en' ? m[1] : m[0] }, m[2]);
}

/** Byttet slik appen viser det: tingene med navn */
function bytteUt(b: any) {
  return b ? { id: b.id, status: b.status, pid: b.pid, navn: b.navn, mitt: medNavn(b.mitt), deres: medNavn(b.deres), okMeg: b.okMeg, okDem: b.okDem, sekk: medNavn(b.sekk) } : null;
}
const minLeilighet = async (u: string) => { const rad: any = await rpc('leilighet_hent', { p_user: u, p_start: nyLeilighet() }); return rad ? tilEier(rad) : null; };

export const GET: APIRoute = async ({ request }) => {
  try {
    const u = await innloggetBruker(request);
    if (!u) return feil('logg-inn', request);
    const q = new URL(request.url).searchParams, id = q.get('bytte');
    if (id) return json({ bytte: bytteUt(await rpc('bytte_hent', { p_user: u.id, p_id: Number(id) || 0 })) });
    // Det som ligger i Sekken og kan gis bort (ingenting før leiligheten er lagret første gang: da står startmøblene ute)
    if (q.get('sekk')) { const rad: any = await rpc('leilighet_hent', { p_user: u.id, p_start: nyLeilighet() }); return json({ sekk: medNavn(rad && rad.data ? tilEier(rad).sekk : {}) }); }
    const [liste, gaver, bytte]: any[] = await Promise.all([rpc('venner_liste', { p_user: u.id }), rpc('gaver_nye', { p_user: u.id }), rpc('bytte_hent', { p_user: u.id })]);
    return json({ ...liste, gaver: (gaver || []).map((g: any) => ({ fra: g.fra, ...(g.fra ? {} : { premie: true }), ...(medNavn({ [g.ting]: 1 })[0] || { id: g.ting, navn: g.ting, n: 1 }) })), bytte: bytteUt(bytte) });
  } catch (e) {
    console.warn('Venner feilet:', (e as Error).message);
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
    const meg = u.id;

    // Byttet du alt er i, trenger ingen å peke ut
    if (d.hva === 'bytte-legg' || d.hva === 'bytte-ok' || d.hva === 'bytte-avbryt') {
      const forst: any = await rpc('bytte_hent', { p_user: meg });
      if (!forst) return feil('finnes-ikke', request);
      const r: any = d.hva === 'bytte-legg' ? await rpc('bytte_legg', { p_user: meg, p_ting: d.ting })
        : d.hva === 'bytte-ok' ? await rpc('bytte_ok', { p_user: meg, p_ok: !!d.ok })
        : await rpc('bytte_avbryt', { p_user: meg });
      if (r && r.feil) return feil(r.feil, request);
      const bytte = bytteUt(await rpc('bytte_hent', { p_user: meg, p_id: forst.id }));
      return json({ ok: true, bytte, ...(r && r.ferdig ? { leilighet: await minLeilighet(meg) } : {}) });
    }

    // Hvem det gjelder: brukernavn, leilighetsadresse, eller plassen i rommet dere er i
    let annen: string | null = null;
    if (erPid(d.pid)) annen = await rpc('venner_finn', { p_pid: d.pid }) as any;
    else if (typeof d.navn === 'string' && d.navn.trim()) annen = await rpc('venner_finn', { p_navn: d.navn.trim().replace(/^@/, '').slice(0, 30) }) as any;
    else if (typeof d.rom === 'string' && typeof d.spiller === 'string') {
      const rom: any = await hentRom(d.rom.toUpperCase());
      const sp = rom ? rom.data.spillere : [];
      if (!sp.some((p: any) => (p.konto || p.bruker) === meg)) return feil('ugyldig', request);
      const p = sp.find((x: any) => x.id === d.spiller), konto = p && (p.konto || p.bruker);
      if (!konto) return json({ feil: 'gjest', melding: request.headers.get('x-lang') === 'en' ? 'They’re playing without an account.' : 'De spiller uten konto.' }, 404);
      // Den andre trenger en leilighet for å stå på vennelista
      await rpc('leilighet_hent', { p_user: konto, p_start: nyLeilighet() });
      annen = konto;
    }
    if (!annen) return feil('finnes-ikke', request);
    if (annen === meg) return feil('deg-selv', request);

    if (d.hva === 'spor' || d.hva === 'godta' || d.hva === 'fjern') {
      const r: any = await rpc('venner_sett', { p_user: meg, p_annen: annen, p_hva: d.hva });
      if (r && r.feil) return feil(r.feil, request);
      return json({ ok: true, venn: !!(r && r.venn), ...(await rpc('venner_liste', { p_user: meg }) as any) });
    }
    if (!(await rpc('venner_er', { p_user: meg, p_annen: annen }))) return feil('ikke-venn', request);
    if (d.hva === 'gi') {
      if (!medNavn({ [String(d.ting)]: 1 }).length) return feil('ugyldig', request);
      const r: any = await rpc('gave_gi', { p_fra: meg, p_til: annen, p_ting: String(d.ting) });
      if (r && r.feil) return feil(r.feil, request);
      return json({ ok: true, leilighet: await minLeilighet(meg) });
    }
    if (d.hva === 'bytte-start') {
      const r: any = await rpc('bytte_start', { p_user: meg, p_annen: annen });
      if (r && r.feil) return feil(r.feil, request);
      return json({ ok: true, bytte: bytteUt(await rpc('bytte_hent', { p_user: meg, p_id: r.id })) });
    }
    return feil('ugyldig', request);
  } catch (e) {
    console.warn('Venner feilet:', (e as Error).message);
    return feil('server', request);
  }
};
