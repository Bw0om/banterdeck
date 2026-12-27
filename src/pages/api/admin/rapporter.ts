// Eierens rapporter: det spillerne har sagt fra om, og avgjørelsen. Bare admin-kontoen slipper inn.
//   GET                          rapportene, nye først
//   POST { id, tiltak }          ingen | advarsel | prat7 | steng – gjelder kontoen rapporten handler om
import type { APIRoute } from 'astro';
import { json, adminBruker } from '../../../lib/konto';
import { rpc } from '../../../lib/spilt';
export const prerender = false;

const NEI = () => json({ feil: 'nei', melding: 'Logg inn med admin-kontoen.' }, 403);

export const GET: APIRoute = async ({ request }) => {
  if (!(await adminBruker(request).catch(() => null))) return NEI();
  try { return json({ rapporter: await rpc('rapport_liste', {}) }); }
  catch { return json({ feil: 'server', melding: 'Fikk ikke hentet rapportene.' }, 503); }
};

export const POST: APIRoute = async ({ request }) => {
  if (!(await adminBruker(request).catch(() => null))) return NEI();
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig', melding: 'Ugyldig forespørsel.' }, 400); }
  const id = Number(d && d.id), tiltak = String((d && d.tiltak) || '');
  if (!Number.isInteger(id) || id < 1 || !['ingen', 'advarsel', 'prat7', 'steng'].includes(tiltak)) return json({ feil: 'ugyldig', melding: 'Mangler rapporten eller tiltaket.' }, 400);
  try {
    const ok = await rpc('rapport_tiltak', { p_id: id, p_tiltak: tiltak });
    if (!ok) return json({ feil: 'finnes-ikke', melding: 'Fant ikke rapporten.' }, 404);
    return json({ ok: true, rapporter: await rpc('rapport_liste', {}) });
  } catch { return json({ feil: 'server', melding: 'Det gikk ikke. Prøv igjen.' }, 503); }
};
