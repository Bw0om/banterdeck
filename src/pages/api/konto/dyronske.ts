// Unikt kjæledyr: kontoer som har Pluss de to første månedene, sender ett ønske til eieren (som tegner dyret for hånd).
//   GET            → { kan, frist, tekst, gitt }
//   POST { tekst } → lagrer ønsket (kan endres til fristen, eller til dyret er gitt)
import type { APIRoute } from 'astro';
import { rpc } from '../../../lib/spilt';
import { json, innloggetBruker } from '../../../lib/konto';
export const prerender = false;

const MELDING: Record<string, [string, string, number]> = {
  kort: ['Skriv litt mer om dyret du ønsker deg.', 'Write a little more about the pet you want.', 400],
  pluss: ['Ønsket er for dem som har Pluss.', 'The wish is for Plus members.', 403],
  frist: ['Fristen for å ønske seg et unikt kjæledyr er ute.', 'The deadline for wishing for a unique pet has passed.', 403],
  gitt: ['Du har alt fått dyret ditt.', 'You already have your pet.', 409],
};

export const GET: APIRoute = async ({ request }) => {
  try {
    const bruker = await innloggetBruker(request);
    if (!bruker) return json({ feil: 'logg-inn' }, 401);
    return json(await rpc('dyr_onske_hent', { p_user: bruker.id }));
  } catch (e) {
    console.warn('Dyreønske feilet:', (e as Error).message);
    return json({ feil: 'server' }, 503);
  }
};

export const POST: APIRoute = async ({ request }) => {
  const en = request.headers.get('x-lang') === 'en';
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
  try {
    const bruker = await innloggetBruker(request);
    if (!bruker) return json({ feil: 'logg-inn', melding: en ? 'Log in first.' : 'Logg inn først.' }, 401);
    const r: any = await rpc('dyr_onske_sett', { p_user: bruker.id, p_tekst: String(d.tekst || '') });
    if (r && r.feil) { const m = MELDING[r.feil] || ['Det gikk ikke.', 'That didn’t work.', 400]; return json({ feil: r.feil, melding: en ? m[1] : m[0] }, m[2]); }
    return json(r);
  } catch (e) {
    console.warn('Dyreønske feilet:', (e as Error).message);
    return json({ feil: 'server', melding: en ? 'That didn’t work right now. Try again.' : 'Det gikk ikke akkurat nå. Prøv igjen.' }, 503);
  }
};
