// Leiligheten din (Cloudflare): det kontoen eier, vorskronene og selve rommet.
// GET gir det appen leser inn. POST tar imot leiligheten slik appen har den nå: serveren regner selv ut hva som er
// kjøpt siden sist, trekker det fra saldoen og avviser det som ikke er betalt for. Svaret er alltid det som gjelder.
import type { APIRoute } from 'astro';
import { rpc } from '../../../lib/spilt';
import { json, innloggetBruker } from '../../../lib/konto';
import { nyLeilighet, lagre, tilEier as svar } from '../../../lib/leilighet.js';
export const prerender = false;

const hent = (u: string) => rpc('leilighet_hent', { p_user: u, p_start: nyLeilighet() }) as Promise<any>;

export const GET: APIRoute = async ({ request }) => {
  try {
    const u = await innloggetBruker(request);
    if (!u) return json({ feil: 'logg-inn' }, 401);
    const rad = await hent(u.id);
    return rad ? json(svar(rad)) : json({ feil: 'server' }, 503);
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
      const r: any = lagre(rad, d);
      // Avvist (ikke råd, kan ikke kjøpes, ugyldig): appen får det som gjelder og leser det inn igjen
      if (r.feil) return json({ feil: r.feil, leilighet: svar(rad) }, r.feil === 'ugyldig' ? 400 : 409);
      // «rev» hører til eiet og følger med videre (lagre() bygger eiet fra det som lå der)
      
      if (await rpc('leilighet_skriv', { p_user: u.id, p_saldo: r.rad.saldo, p_eid: r.rad.eid, p_data: r.rad.data, p_versjon: rad.versjon })) {
        return json({ ok: true, betalt: r.pris, leilighet: svar({ ...rad, ...r.rad }) });
      }
    }
    return json({ feil: 'server' }, 503);
  } catch (e) {
    console.warn('Leiligheten feilet:', (e as Error).message);
    return json({ feil: 'server' }, 503);
  }
};
