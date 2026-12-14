// Skjermbildet til en «Trykk og utbedre»-lapp i innboksen. Bare admin.
import type { APIRoute } from 'astro';
import { json, adminBruker } from '../../../lib/konto';
import { rpc } from '../../../lib/spilt';
export const prerender = false;

export const GET: APIRoute = async ({ request }) => {
  if (!(await adminBruker(request).catch(() => null))) return json({ feil: 'nei', melding: 'Logg inn med admin-kontoen.' }, 403);
  const nr = Number(new URL(request.url).searchParams.get('nr'));
  if (!Number.isInteger(nr) || nr < 1) return json({ feil: 'ugyldig' }, 400);
  try {
    const bilde = await rpc('innsendt_bilde', { p_id: nr });
    return bilde ? json({ bilde }) : json({ feil: 'finnes-ikke' }, 404);
  } catch { return json({ feil: 'server' }, 503); }
};
