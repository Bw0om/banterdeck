// Eierens innboks: forslagene og «Noe galt?»-meldingene gjestene har sendt inn. Bare admin-kontoen slipper inn.
import type { APIRoute } from 'astro';
import { json, adminBruker } from '../../../lib/konto';
import { rpc } from '../../../lib/spilt';
import { lesForslag, rensInn } from '../../../lib/forslag';
export const prerender = false;

const NEI = () => json({ feil: 'nei', melding: 'Logg inn med admin-kontoen.' }, 403);

export const GET: APIRoute = async ({ request }) => {
  if (!(await adminBruker(request).catch(() => null))) return NEI();
  try {
    const alle = ((await rpc('innsendt_liste', {})) as any[]).map(lesForslag);
    return json({ forslag: alle.filter((f) => f.type === 'kort' || f.type === 'lek'), meldt: alle.filter((f) => f.type === 'feil'), utbedre: alle.filter((f) => f.type === 'utbedre') });
  } catch { return json({ feil: 'server', melding: 'Fikk ikke hentet forslagene.' }, 503); }
};

const STATUS: Record<string, string> = { 'ta-med': 'tatt', avvis: 'avvist', angre: 'ny', ordnet: 'ordnet' };
/** Hva ønsket heter når en innsending flyttes til ønskelista */
function onskeTekst(f: any) {
  if (f.type === 'lek') return 'Ny lek: ' + f.navn;
  if (f.type === 'kort') return 'Nytt kort i ' + (f.lek || 'en lek') + ': ' + f.tekst;
  if (f.type === 'utbedre') return (f.ting && f.ting.navn ? f.ting.navn + ': ' : '') + f.tekst;
  return f.tekst;
}
export const POST: APIRoute = async ({ request }) => {
  if (!(await adminBruker(request).catch(() => null))) return NEI();
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig', melding: 'Ugyldig forespørsel.' }, 400); }
  const nr = Number(d.nr);
  if (!Number.isInteger(nr) || nr < 1) return json({ feil: 'ugyldig', melding: 'Mangler forslaget.' }, 400);
  let args: any;
  if (STATUS[d.handling]) args = { p_id: nr, p_status: STATUS[d.handling] };
  else if (d.handling === 'rett') {
    const tekst = rensInn(d.tekst, 300);
    if (tekst.length < 3) return json({ feil: 'ugyldig', melding: 'Kortet må være 3–300 tegn.' }, 400);
    args = { p_id: nr, p_tekst: tekst };
  } else if (d.handling === 'onske') {
    // Til ønskelista: et nytt ønske med teksten fra innsendingen, og innsendingen merkes «på ønskelista»
    try {
      const rad = ((await rpc('innsendt_liste', {})) as any[]).find((x) => Number(x.id) === nr);
      if (!rad) return json({ feil: 'finnes-ikke', melding: 'Fant ikke forslaget.' }, 404);
      const f: any = lesForslag(rad);
      const hvor = rensInn(f.lek || (f.type === 'utbedre' ? f.skjerm : '') || (f.kontekst && f.kontekst.lek) || '', 40);
      await rpc('onsker_ny', { p_tekst: rensInn(onskeTekst(f), 300) || 'Ønske', p_hvor: hvor, p_fra_nr: nr });
    } catch { return json({ feil: 'server', melding: 'Det gikk ikke. Prøv igjen.' }, 503); }
    args = { p_id: nr, p_status: 'onske' };
  } else return json({ feil: 'ugyldig', melding: 'Ukjent handling.' }, 400);
  try {
    const rad = await rpc('innsendt_sett', args);
    if (!rad) return json({ feil: 'finnes-ikke', melding: 'Fant ikke forslaget.' }, 404);
    return json({ ok: true, forslag: lesForslag(rad) });
  } catch { return json({ feil: 'server', melding: 'Det gikk ikke. Prøv igjen.' }, 503); }
};
