// Velg eller endre brukernavn. Serveren sjekker at navnet er ledig.
import type { APIRoute } from 'astro';
import { rpc } from '../../../lib/spilt';
import { json, innloggetBruker, erAdminKonto, BRUKERNAVN } from '../../../lib/konto';
import { erStygtNavn, STYGT_NAVN } from '../../../lib/rom';
export const prerender = false;

/** Navn som ser ut som de kommer fra oss: ingen andre enn eieren får ta dem (tall og tegn telles ikke med, 0→o, 1→i, 3→e, 4→a) */
const RESERVERT_INNI = ['admin', 'mittvors', 'moderator', 'kundeservice', 'kundestotte'];
const RESERVERT_HELT = ['mod', 'support', 'eier', 'owner', 'system', 'staff', 'ansatt', 'hjelp', 'help', 'offisiell', 'official', 'apple', 'root', 'vert', 'host', 'gjest', 'guest'];
export function erReservertNavn(navn: string) {
  const liten = String(navn || '').toLowerCase().replace(/ø/g, 'o');
  // To lesninger: tallene som bokstaver («adm1n»), og tallene strøket («eier99»)
  const lest = [liten.replace(/0/g, 'o').replace(/[1!]/g, 'i').replace(/3/g, 'e').replace(/4/g, 'a'), liten].map((x) => x.replace(/[^a-zæå]/g, ''));
  return lest.some((n) => RESERVERT_INNI.some((r) => n.includes(r)) || RESERVERT_HELT.includes(n));
}

export const POST: APIRoute = async ({ request }) => {
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
  const brukernavn = String(d.brukernavn || '').trim();
  const en = /^en/.test(request.headers.get('x-lang') || '');
  if (!BRUKERNAVN.test(brukernavn)) return json({ feil: 'brukernavn', melding: 'Brukernavnet må være 3–20 tegn: bokstaver, tall, punktum, bindestrek eller understrek.' }, 400);
  if (erStygtNavn(brukernavn)) return json({ feil: 'brukernavn', melding: en ? STYGT_NAVN.en : STYGT_NAVN.no }, 400);
  try {
    const bruker = await innloggetBruker(request);
    if (!bruker) return json({ feil: 'logg-inn', melding: 'Logg inn på nytt.' }, 401);
    if (erReservertNavn(brukernavn) && !erAdminKonto(bruker)) return json({ feil: 'brukernavn', melding: en ? 'That username is reserved. Pick another.' : 'Det brukernavnet er reservert. Velg et annet.' }, 400);
    const ok: any = await rpc('endre_brukernavn', { p_user: bruker.id, p_brukernavn: brukernavn });
    if (ok && ok.vent) {
      const d = new Date(ok.vent), dato = d.toLocaleDateString(en ? 'en-GB' : 'nb-NO', { day: 'numeric', month: 'long', timeZone: 'Europe/Oslo' });
      return json({ feil: 'vent', melding: en ? 'You can change your username once a week. Next time: ' + dato + '.' : 'Du kan bytte brukernavn én gang i uka. Neste gang: ' + dato + '.' }, 429);
    }
    if (!ok) return json({ feil: 'opptatt', melding: 'Brukernavnet er tatt. Prøv et annet.' }, 409);
    return json({ ok: true, brukernavn });
  } catch (e) {
    console.warn('Brukernavn feilet:', (e as Error).message);
    return json({ feil: 'server', melding: 'Det gikk ikke akkurat nå. Prøv igjen.' }, 503);
  }
};
