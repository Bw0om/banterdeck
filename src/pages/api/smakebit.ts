// Gjett året og Drikke-bingo: adressen til Apples smakebit (30 sekunder) av sangen som spilles.
// Apple svarer ikke nettlesere direkte (ingen CORS på itunes.apple.com/lookup), så nettsiden spør her.
//   GET /api/smakebit?id=SPOR       verten og TV-en, som kjenner sporet  →  { url }
//   GET /api/smakebit?rom=KODE      de som er med over nett (x-spiller + x-pollett): sangen som spilles i rommet nå.
//                                   Sporet sendes aldri til dem, for da kunne fasiten slås opp. De får bare lydadressen.
//        &neste=1                   sangen som kommer etterpå (bingo og Seks minutter), så den kan hentes på forhånd
//        &nr=N                      svar bare hvis sangen er nummer N i runden (rommet kan ha gått videre i mellomtiden)
// Selve lydfila spilles rett fra Apple. Ingenting om den som spør lagres.
import type { APIRoute } from 'astro';
import { json } from '../../lib/konto';
import { hentRom, finnSpiller, gyldigKode } from '../../lib/rom';
import LAGRET from '../../data/smakebit-lyd.json';   // node scripts/hent-lydadresser.mjs
export const prerender = false;

async function adresse(id: string) {
  // Apple avviser ofte serveren vår (delte Cloudflare-adresser): da brukes adressen vi har lagret
  const ferskt = await fetch('https://itunes.apple.com/lookup?country=NO&id=' + id, { signal: AbortSignal.timeout(2500) })
    .then((r) => (r.ok ? r.json() : null)).catch(() => null) as any;
  const u = ferskt && ferskt.results && ferskt.results[0] && ferskt.results[0].previewUrl;
  // Bare Apples egne lydadresser sendes videre
  if (typeof u === 'string' && /^https:\/\/[a-z0-9.-]+\.apple\.com\//.test(u)) return u;
  const lagret = (LAGRET as Record<string, string>)[id];
  return lagret ? 'https://audio-ssl.itunes.apple.com/itunes-assets/' + lagret : null;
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
      // Gjett året og Drikke-bingo har begge «sang» for den som spilles nå
      if (!s || !['gjettaret', 'bingo', 'seksmin'].includes(s.type) || s.fase === 'klar' || s.ferdig) return json({ feil: 'mangler' }, 404);
      const neste = url.searchParams.get('neste') === '1', nr = Number(url.searchParams.get('nr') || 0);
      const sang = !neste ? s.sang : s.type === 'bingo' ? (s.liste || [])[s.pos + 1] : s.type === 'seksmin' ? s.nesteSang : null;
      if (!sang || (nr && nr !== (s.nr || 0) + (neste ? 1 : 0))) return json({ feil: 'mangler' }, 404);
      id = String(sang.id);
    }
    if (!/^\d{1,15}$/.test(id)) return json({ feil: 'ugyldig' }, 400);
    const u = await adresse(id);
    return u ? json({ url: u }) : json({ feil: 'mangler' }, 404);
  } catch {
    return json({ feil: 'mangler' }, 502);
  }
};
