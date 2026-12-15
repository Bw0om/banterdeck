// Oppdragene dine (Cloudflare): dagens stempel, ukens oppdrag, stempelkortet og invitasjonene. Krever innlogging.
//   GET   { dag, uke, stempler, maal, kisteKr, verv: { kode, brukt, maks, kr, leker } }
// Selve tellingen skjer på serveren når noe skjer (sky/src/db.ts oppdrag_tell). Beskjeder om det som er betalt,
// kommer med i /api/venner (varsler), som appen spør jevnlig.
import type { APIRoute } from 'astro';
import { rpc } from '../../lib/spilt';
import { json, innloggetBruker } from '../../lib/konto';
import { oppdragTekst } from '../../lib/oppdrag.js';
export const prerender = false;

export const GET: APIRoute = async ({ request }) => {
  try {
    const u = await innloggetBruker(request);
    if (!u) return json({ feil: 'logg-inn', melding: 'Logg inn først.' }, 401);
    const en = request.headers.get('x-lang') === 'en';
    const [o, v]: any[] = await Promise.all([rpc('oppdrag_hent', { p_user: u.id }), rpc('verv_min', { p_user: u.id })]);
    const tekst = (x: any) => ({ ...x, tekst: oppdragTekst(x.id, en) });
    return json({ ...o, dag: tekst(o.dag), uke: o.uke.map(tekst), verv: { ...o.verv, kode: (v && v.kode) || '' } });
  } catch (e) {
    console.warn('Oppdrag feilet:', (e as Error).message);
    return json({ feil: 'server', melding: 'Fikk ikke hentet oppdragene. Prøv igjen.' }, 503);
  }
};
