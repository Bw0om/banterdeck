// Statistikk for eieren. Bare innloggede kontoer med e-post i ADMIN_EPOSTER slipper inn.
import type { APIRoute } from 'astro';
import { rpc } from '../../lib/spilt';
import { json, innloggetBruker, erAdminKonto } from '../../lib/konto';
export const prerender = false;

export const GET: APIRoute = async ({ request }) => {
  try {
    const bruker = await innloggetBruker(request);
    if (!bruker) return json({ feil: 'logg-inn', melding: 'Logg inn først.' }, 401);
    const ok = erAdminKonto(bruker);
    const q = new URL(request.url).searchParams;
    // Kontosiden spør bare om lenken skal vises
    if (q.get('sjekk')) return json({ ok });
    if (!ok) return json({ feil: 'nei', melding: 'Denne kontoen har ikke tilgang.' }, 403);
    const dager = Math.min(90, Math.max(7, Number(q.get('dager')) || 30));
    return json(await rpc('statistikk', { p_dager: dager }));
  } catch (e) {
    console.warn('Statistikk feilet:', (e as Error).message);
    return json({ feil: 'server', melding: 'Fikk ikke hentet statistikken. Har du kjørt konto-supabase.sql?' }, 503);
  }
};
