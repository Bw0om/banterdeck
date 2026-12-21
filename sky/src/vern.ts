// Vern mot misbruk: Cloudflare teller forespørsler til API-et per adresse (bindingene GRENSE_ALT og GRENSE_VAR i
// wrangler.jsonc og nett.jsonc – de to workerne deler tellerne). Tellingen skjer hos Cloudflare og lagres ikke hos oss.
//   alt:  alt under /api. Romslig, for en hel fest deler ofte én adresse (samme wifi) – stopper bare flom.
//   var:  det som er verdt å misbruke: innlogging, nye kontoer, nye rom, TV-kobling og innsendinger.
// src/lib/grense.ts har i tillegg strammere grenser for noen få ting, men teller bare i minnet til én serverinstans.
import { json } from './kobling';

type Teller = { limit(o: { key: string }): Promise<{ success: boolean }> };
export type Vern = { GRENSE_ALT?: Teller; GRENSE_VAR?: Teller };

const VAR = new Set(['konto/logginn', 'konto/registrer', 'konto/apple', 'konto/slett', 'rom', 'tv', 'forslag']);

/** Svaret «for mange forespørsler» når adressen er over grensen, ellers null. `deler` er adressen delt på «/». */
export async function forMange(request: Request, env: Vern, deler: string[]): Promise<Response | null> {
  if (deler[0] !== 'api' || request.method === 'OPTIONS') return null;
  // Satt av Cloudflares nettverk og kan ikke forfalskes. Mangler den (lokal test), telles ingenting.
  const adresse = request.headers.get('cf-connecting-ip');
  if (!adresse) return null;
  try {
    const sart = request.method !== 'GET' && VAR.has(deler.slice(1).join('/'));
    const over = (sart && env.GRENSE_VAR && !(await env.GRENSE_VAR.limit({ key: adresse })).success)
      || (env.GRENSE_ALT && !(await env.GRENSE_ALT.limit({ key: adresse })).success);
    if (!over) return null;
  } catch { return null; }   // tellingen er nede: slipp gjennom heller enn å stenge festen ute
  const en = (request.headers.get('x-lang') || '').toLowerCase().startsWith('en');
  const svar = json({ feil: 'for-mange', melding: en ? 'Too many requests. Wait a minute and try again.' : 'For mange forespørsler. Vent et minutt og prøv igjen.' }, 429);
  svar.headers.set('Retry-After', '60');
  return svar;
}
