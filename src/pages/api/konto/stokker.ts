// Egne kortstokker på kontoen (Cloudflare). GET gir lista. POST: { handling: 'lagre' | 'del' | 'slett', … }.
import type { APIRoute } from 'astro';
import { rpc } from '../../../lib/spilt';
import { json, innloggetBruker } from '../../../lib/konto';
export const prerender = false;
const ID = /^[0-9a-f-]{36}$/i;

export const GET: APIRoute = async ({ request }) => {
  try {
    const u = await innloggetBruker(request);
    if (!u) return json({ feil: 'logg-inn', melding: 'Logg inn først.' }, 401);
    return json((await rpc('kortstokker_liste', { p_user: u.id })) || []);
  } catch (e) {
    console.warn('Kortstokker feilet:', (e as Error).message);
    return json({ feil: 'server', melding: 'Fikk ikke hentet kortstokkene.' }, 503);
  }
};

export const POST: APIRoute = async ({ request }) => {
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
  const id = d.id == null || d.id === '' ? '' : String(d.id);
  if (id && !ID.test(id)) return json({ feil: 'ugyldig' }, 400);
  try {
    const u = await innloggetBruker(request);
    if (!u) return json({ feil: 'logg-inn', melding: 'Logg inn først.' }, 401);
    if (d.handling === 'lagre') {
      const navn = String(d.navn || 'Uten navn').trim().slice(0, 40) || 'Uten navn';
      const kort = (Array.isArray(d.kort) ? d.kort : []).slice(0, 300).map((t: any) => String(t).slice(0, 140));
      const s = await rpc('kortstokk_lagre', { p_user: u.id, p_id: id || null, p_navn: navn, p_kort: kort });
      if (!s) return json({ feil: 'finnes-ikke', melding: 'Fant ikke kortstokken.' }, 404);
      if (s.feil === 'tak') return json({ feil: 'tak', melding: 'Du kan ha maks 100 kortstokker.' }, 409);
      return json(s);
    }
    if (!id) return json({ feil: 'ugyldig' }, 400);
    if (d.handling === 'del') return (await rpc('kortstokk_del', { p_user: u.id, p_id: id, p_delt: !!d.delt })) ? json({ ok: true }) : json({ feil: 'finnes-ikke' }, 404);
    if (d.handling === 'slett') return (await rpc('kortstokk_slett', { p_user: u.id, p_id: id })) ? json({ ok: true }) : json({ feil: 'finnes-ikke' }, 404);
    return json({ feil: 'ugyldig' }, 400);
  } catch (e) {
    console.warn('Kortstokk feilet:', (e as Error).message);
    return json({ feil: 'server', melding: 'Det gikk ikke akkurat nå. Prøv igjen.' }, 503);
  }
};
