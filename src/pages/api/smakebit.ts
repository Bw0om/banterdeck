// Gjett året: adressen til Apples smakebit (30 sekunder) av sangen som spilles.
// Apple svarer ikke nettlesere direkte (ingen CORS på itunes.apple.com/lookup), så nettsiden spør her.
//   GET /api/smakebit?id=SPOR       verten og TV-en, som kjenner sporet  →  { url }
//   GET /api/smakebit?rom=KODE      de som er med over nett (x-spiller + x-pollett): sangen som spilles i rommet nå.
//                                   Sporet sendes aldri til dem, for da kunne fasiten slås opp. De får bare lydadressen.
// Selve lydfila spilles rett fra Apple. Ingenting om den som spør lagres.
import type { APIRoute } from 'astro';
import { json } from '../../lib/konto';
import { hentRom, finnSpiller, gyldigKode } from '../../lib/rom';
export const prerender = false;

async function adresse(id: string) {
  const r = await fetch('https://itunes.apple.com/lookup?country=NO&id=' + id);
  const j: any = r.ok ? await r.json() : null;
  const u = j && j.results && j.results[0] && j.results[0].previewUrl;
  // Bare Apples egne lydadresser sendes videre
  return typeof u === 'string' && /^https:\/\/[a-z0-9.-]+\.apple\.com\//.test(u) ? u : null;
}

export const GET: APIRoute = async ({ url, request }) => {
  let id = String(url.searchParams.get('id') || '');
  const kode = String(url.searchParams.get('rom') || '').toUpperCase();
  try {
    if (kode) {
      if (!gyldigKode(kode)) return json({ feil: 'ugyldig' }, 400);
      const rom = await hentRom(kode);
      const meg = rom && finnSpiller(rom.data, request.headers.get('x-spiller') || '', request.headers.get('x-pollett') || '');
      if (!rom || !meg) return json({ feil: 'ikke-med' }, 403);
      const s = rom.data.spill;
      if (!s || s.type !== 'gjettaret' || s.fase === 'klar' || !s.sang) return json({ feil: 'mangler' }, 404);
      id = String(s.sang.id);
    }
    if (!/^\d{1,15}$/.test(id)) return json({ feil: 'ugyldig' }, 400);
    const u = await adresse(id);
    return u ? json({ url: u }) : json({ feil: 'mangler' }, 404);
  } catch {
    return json({ feil: 'mangler' }, 502);
  }
};
