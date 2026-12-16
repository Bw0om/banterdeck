// Gjett året på nettsiden: adressen til Apples smakebit (30 sekunder) av ett spor.
// Apple svarer ikke nettlesere direkte (ingen CORS på itunes.apple.com/lookup), så nettsiden spør her.
// Selve lydfila spilles rett fra Apple. Ingenting om den som spør lagres.
//   GET /api/smakebit?id=SPOR  →  { url } eller { feil: 'mangler' }
import type { APIRoute } from 'astro';
import { json } from '../../lib/konto';
export const prerender = false;

export const GET: APIRoute = async ({ url }) => {
  const id = String(url.searchParams.get('id') || '');
  if (!/^\d{1,15}$/.test(id)) return json({ feil: 'ugyldig' }, 400);
  try {
    const r = await fetch('https://itunes.apple.com/lookup?country=NO&id=' + id);
    const j: any = r.ok ? await r.json() : null;
    const u = j && j.results && j.results[0] && j.results[0].previewUrl;
    // Bare Apples egne lydadresser sendes videre
    if (typeof u !== 'string' || !/^https:\/\/[a-z0-9.-]+\.apple\.com\//.test(u)) return json({ feil: 'mangler' }, 404);
    return json({ url: u });
  } catch {
    return json({ feil: 'mangler' }, 502);
  }
};
