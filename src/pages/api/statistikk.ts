// Statistikk for eieren. Bare innloggede kontoer med e-post i ADMIN_EPOSTER slipper inn.
import type { APIRoute } from 'astro';
import { rpc } from '../../lib/spilt';
import { json, innloggetBruker, erAdminKonto } from '../../lib/konto';
import { utgatt } from '../../lib/leilighet.js';
import VARER from '../../lib/leilighet-varer.js';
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
    // Økonomien: tingene fra kolleksjonene som er gått ut av butikken (laget og brent per ting), med navn
    const ut = Object.keys((VARER as any).kol || {}).filter((k) => utgatt(k));
    const s: any = await rpc('statistikk', { p_dager: dager, p_utgatt: ut });
    const navn = (k: string) => ((VARER as any).navn || {})[k] || k;
    if (s && s.okonomi) for (const l of ['utgatt', 'marked']) s.okonomi[l] = (s.okonomi[l] || []).map((x: any) => ({ ...x, navn: navn(x.ting) }));
    return json(s);
  } catch (e) {
    console.warn('Statistikk feilet:', (e as Error).message);
    return json({ feil: 'server', melding: 'Fikk ikke hentet statistikken. Har du kjørt konto-supabase.sql?' }, 503);
  }
};
