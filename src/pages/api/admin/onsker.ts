// Eierens ønskeliste (Eierbordet): idé → planlagt → bygget → lagt ut. Bare admin, fra appen eller eierbordet på PC-en.
import type { APIRoute } from 'astro';
import { json, adminBruker } from '../../../lib/konto';
import { rpc } from '../../../lib/spilt';
import { rensInn } from '../../../lib/forslag';
export const prerender = false;

const NEI = () => json({ feil: 'nei', melding: 'Logg inn med admin-kontoen.' }, 403);
const STEG = ['ide', 'planlagt', 'bygget', 'ute'];
const PRI = ['hoy', 'middels', 'lav'];

const les = (r: any) => ({
  nr: Number(r.id), tekst: String(r.tekst || ''), steg: String(r.steg || 'ide'), pri: String(r.pri || 'middels'),
  hvor: String(r.hvor || ''), fra: r.fra_nr ? Number(r.fra_nr) : null, laget: String(r.laget || ''), endret: String(r.endret || ''),
});

export const GET: APIRoute = async ({ request }) => {
  if (!(await adminBruker(request).catch(() => null))) return NEI();
  try { return json({ onsker: ((await rpc('onsker_liste', {})) as any[]).map(les) }); }
  catch { return json({ feil: 'server', melding: 'Fikk ikke hentet ønskelista.' }, 503); }
};

export const POST: APIRoute = async ({ request }) => {
  if (!(await adminBruker(request).catch(() => null))) return NEI();
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig', melding: 'Ugyldig forespørsel.' }, 400); }
  const tekst = d.tekst === undefined ? undefined : rensInn(d.tekst, 300);
  if (tekst !== undefined && tekst.length < 2) return json({ feil: 'ugyldig', melding: 'Skriv ønsket (2–300 tegn).' }, 400);
  if (d.steg !== undefined && !STEG.includes(d.steg)) return json({ feil: 'ugyldig', melding: 'Ukjent steg.' }, 400);
  if (d.pri !== undefined && !PRI.includes(d.pri)) return json({ feil: 'ugyldig', melding: 'Ukjent prioritet.' }, 400);
  const hvor = d.hvor === undefined ? undefined : rensInn(d.hvor, 40);
  try {
    if (d.handling === 'ny') {
      if (!tekst) return json({ feil: 'ugyldig', melding: 'Skriv ønsket.' }, 400);
      return json({ ok: true, onske: les(await rpc('onsker_ny', { p_tekst: tekst, p_steg: d.steg, p_pri: d.pri, p_hvor: hvor })) });
    }
    const nr = Number(d.nr);
    if (!Number.isInteger(nr) || nr < 1) return json({ feil: 'ugyldig', melding: 'Mangler ønsket.' }, 400);
    if (d.handling === 'slett') { await rpc('onsker_slett', { p_id: nr }); return json({ ok: true }); }
    if (d.handling !== 'endre') return json({ feil: 'ugyldig', melding: 'Ukjent handling.' }, 400);
    const rad = await rpc('onsker_sett', { p_id: nr, p_tekst: tekst, p_steg: d.steg, p_pri: d.pri, p_hvor: hvor });
    if (!rad) return json({ feil: 'finnes-ikke', melding: 'Fant ikke ønsket.' }, 404);
    return json({ ok: true, onske: les(rad) });
  } catch { return json({ feil: 'server', melding: 'Det gikk ikke. Prøv igjen.' }, 503); }
};
