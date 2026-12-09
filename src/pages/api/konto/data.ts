// Kontodata (Cloudflare): favoritter og replikker som følger kontoen. GET gir alt, POST slår en endring sammen med det som ligger der.
import type { APIRoute } from 'astro';
import { rpc } from '../../../lib/spilt';
import { json, innloggetBruker } from '../../../lib/konto';
export const prerender = false;

export const GET: APIRoute = async ({ request }) => {
  try {
    const u = await innloggetBruker(request);
    if (!u) return json({ feil: 'logg-inn' }, 401);
    return json((await rpc('kontodata_hent', { p_user: u.id })) || {});
  } catch (e) {
    console.warn('Kontodata feilet:', (e as Error).message);
    return json({ feil: 'server' }, 503);
  }
};

export const POST: APIRoute = async ({ request }) => {
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
  if (!d || typeof d !== 'object' || Array.isArray(d)) return json({ feil: 'ugyldig' }, 400);
  try {
    const u = await innloggetBruker(request);
    if (!u) return json({ feil: 'logg-inn' }, 401);
    return (await rpc('kontodata_lagre', { p_user: u.id, p_endring: d })) ? json({ ok: true }) : json({ feil: 'for-stort', melding: 'Det ble for mye å lagre.' }, 413);
  } catch (e) {
    console.warn('Kontodata feilet:', (e as Error).message);
    return json({ feil: 'server' }, 503);
  }
};
