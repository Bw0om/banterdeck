// Andres leiligheter (Cloudflare). Krever innlogging, så besøk og liker er ekte: ett besøk per konto per dag teller.
//   GET  ?id=PID          rommet slik en gjest ser det, med navn, besøk og liker
//   GET  ?rom=KODE        lista over leiligheter å besøke: de som er i rommet (lobbyen) ditt, tilfeldige, populære og
//                         lite besøkte. Uten rom er lobbylista tom.
//   POST { id, lik: true }  lik eller slutt å like
import type { APIRoute } from 'astro';
import { rpc } from '../../lib/spilt';
import { json, innloggetBruker } from '../../lib/konto';
import { tilGjest } from '../../lib/leilighet.js';
import { hentRom } from '../../lib/rom';
export const prerender = false;

const erPid = (x: any) => typeof x === 'string' && /^[a-z0-9]{6,20}$/.test(x);

export const GET: APIRoute = async ({ request }) => {
  try {
    const u = await innloggetBruker(request);
    if (!u) return json({ feil: 'logg-inn' }, 401);
    const q = new URL(request.url).searchParams, id = q.get('id');
    if (id) {
      if (!erPid(id)) return json({ feil: 'ugyldig' }, 400);
      const r: any = await rpc('leilighet_vis', { p_pid: id, p_gjest: u.id });
      if (!r) return json({ feil: 'finnes-ikke' }, 404);
      return json({ pid: r.pid, navn: r.navn, besok: r.besok, liker: r.liker, likt: r.likt, min: r.min, ...tilGjest({ data: r.data }) });
    }
    // De som er i samme rom som deg: kontoene deres slås opp på serveren, så ingen konto-id sendes til telefonene
    let pider: string[] = [];
    const kode = (q.get('rom') || '').toUpperCase();
    if (/^[A-Z0-9]{4,6}$/.test(kode)) {
      try {
        const rom: any = await hentRom(kode);
        const brukere = rom ? rom.data.spillere.map((p: any) => p.konto || p.bruker).filter((x: any) => x && x !== u.id) : [];
        if (brukere.length) pider = Object.values((await rpc('leilighet_pider', { p_brukere: brukere })) || {}) as string[];
      } catch { /* uten lobby */ }
    }
    return json(await rpc('leilighet_liste', { p_user: u.id, p_pider: pider }));
  } catch (e) {
    console.warn('Leilighetene feilet:', (e as Error).message);
    return json({ feil: 'server' }, 503);
  }
};

export const POST: APIRoute = async ({ request }) => {
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
  if (!d || !erPid(d.id) || !d.lik) return json({ feil: 'ugyldig' }, 400);
  try {
    const u = await innloggetBruker(request);
    if (!u) return json({ feil: 'logg-inn' }, 401);
    const r: any = await rpc('leilighet_lik', { p_pid: d.id, p_gjest: u.id });
    return r ? json(r) : json({ feil: 'ugyldig' }, 400);
  } catch (e) {
    console.warn('Liker feilet:', (e as Error).message);
    return json({ feil: 'server' }, 503);
  }
};
