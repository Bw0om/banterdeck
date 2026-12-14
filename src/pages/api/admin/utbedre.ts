// «Trykk og utbedre»: eieren trykker på noe i appen og skriver hva som skal bli bedre. Lappen havner i innboksen
// (innsendt, type utbedre), med hva som ble trykket på, hvilken skjerm og et lite skjermbilde. Bare admin.
import type { APIRoute } from 'astro';
import { json, adminBruker } from '../../../lib/konto';
import { lagreInnsendt, rensInn } from '../../../lib/forslag';
export const prerender = false;

export const POST: APIRoute = async ({ request }) => {
  if (!(await adminBruker(request).catch(() => null))) return json({ feil: 'nei', melding: 'Logg inn med admin-kontoen.' }, 403);
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig', melding: 'Ugyldig forespørsel.' }, 400); }
  const tekst = rensInn(d.tekst, 1500);
  if (tekst.length < 2) return json({ feil: 'ugyldig', melding: 'Skriv hva som skal bli bedre.' }, 400);
  const t = d.ting || {};
  const ting = { id: rensInn(t.id, 80), navn: rensInn(t.navn, 120), type: rensInn(t.type, 30), x: Math.round(Number(t.x) || 0), y: Math.round(Number(t.y) || 0) };
  const bilde = typeof d.bilde === 'string' && d.bilde.startsWith('data:image/jpeg;base64,') && d.bilde.length < 400000 ? d.bilde : undefined;
  try {
    const nr = await lagreInnsendt('utbedre', { tekst, ting, skjerm: rensInn(d.skjerm, 80), versjon: rensInn(d.versjon, 20) }, bilde);
    return json({ ok: true, nr: typeof nr === 'number' ? nr : null });
  } catch { return json({ feil: 'server', melding: 'Fikk ikke lagret lappen. Prøv igjen.' }, 503); }
};

