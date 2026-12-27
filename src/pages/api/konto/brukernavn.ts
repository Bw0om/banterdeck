// Velg eller endre brukernavn. Serveren sjekker at navnet er ledig.
import type { APIRoute } from 'astro';
import { rpc } from '../../../lib/spilt';
import { json, innloggetBruker, BRUKERNAVN } from '../../../lib/konto';
import { erStygtNavn, STYGT_NAVN } from '../../../lib/rom';
export const prerender = false;

export const POST: APIRoute = async ({ request }) => {
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
  const brukernavn = String(d.brukernavn || '').trim();
  if (!BRUKERNAVN.test(brukernavn)) return json({ feil: 'brukernavn', melding: 'Brukernavnet må være 3–20 tegn: bokstaver, tall, punktum, bindestrek eller understrek.' }, 400);
  if (erStygtNavn(brukernavn)) return json({ feil: 'brukernavn', melding: request.headers.get('x-lang') === 'en' ? STYGT_NAVN.en : STYGT_NAVN.no }, 400);
  try {
    const bruker = await innloggetBruker(request);
    if (!bruker) return json({ feil: 'logg-inn', melding: 'Logg inn på nytt.' }, 401);
    let ok: any;
    try { ok = await rpc('endre_brukernavn', { p_user: bruker.id, p_brukernavn: brukernavn }); }
    catch (e) {
      // Før konto-brukernavn.sql er kjørt finnes bare den gamle funksjonen (kan kun velge første gang)
      if (!/endre_brukernavn|PGRST202|404/.test((e as Error).message)) throw e;
      ok = await rpc('sett_brukernavn', { p_user: bruker.id, p_brukernavn: brukernavn });
    }
    if (!ok) return json({ feil: 'opptatt', melding: 'Brukernavnet er tatt. Prøv et annet.' }, 409);
    return json({ ok: true, brukernavn });
  } catch (e) {
    console.warn('Brukernavn feilet:', (e as Error).message);
    return json({ feil: 'server', melding: 'Det gikk ikke akkurat nå. Prøv igjen.' }, 503);
  }
};
