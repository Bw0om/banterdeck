// Eierens innboks for forslag: les det gjestene har sendt inn, ta med, avvis eller rett på teksten.
// Forslagene er saker i GitHub. «Ta med» lukker saken som ferdig, «Avvis» lukker den som ikke aktuell.
import type { APIRoute } from 'astro';
import { json, adminBruker } from '../../../lib/konto';
import { github, kortKropp, lesForslag } from '../../../lib/forslag';
export const prerender = false;

const NEI = () => json({ feil: 'nei', melding: 'Logg inn på Profil med admin-kontoen.' }, 403);

export const GET: APIRoute = async ({ request }) => {
  if (!(await adminBruker(request).catch(() => null))) return NEI();
  const alle: any[] = [];
  // Nyeste først, inntil 300 saker. Det holder lenge, og eldre avgjorte forslag trengs ikke i oversikten.
  for (let side = 1; side <= 3; side++) {
    const r = await github(`/issues?state=all&per_page=100&page=${side}`);
    if (!r) return json({ feil: 'oppsett', melding: 'GITHUB_TOKEN mangler på serveren.' }, 500);
    if (!r.ok) return json({ feil: 'github', melding: `GitHub svarte ${r.status}.` }, 502);
    const l = (await r.json()) as any[];
    alle.push(...l);
    if (l.length < 100) break;
  }
  return json({ forslag: alle.map(lesForslag).filter(Boolean) });
};

export const POST: APIRoute = async ({ request }) => {
  if (!(await adminBruker(request).catch(() => null))) return NEI();
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig', melding: 'Ugyldig forespørsel.' }, 400); }
  const nr = Number(d.nr);
  if (!Number.isInteger(nr) || nr < 1) return json({ feil: 'ugyldig', melding: 'Mangler forslaget.' }, 400);
  let body: any;
  if (d.handling === 'ta-med') body = { state: 'closed', state_reason: 'completed' };
  else if (d.handling === 'avvis') body = { state: 'closed', state_reason: 'not_planned' };
  else if (d.handling === 'angre') body = { state: 'open' };
  else if (d.handling === 'rett') {
    const tekst = String(d.tekst || '').replace(/[\u0000-\u0008\u000b-\u001f<>]/g, '').trim();
    if (tekst.length < 3 || tekst.length > 300) return json({ feil: 'ugyldig', melding: 'Kortet må være 3–300 tegn.' }, 400);
    const r0 = await github(`/issues/${nr}`);
    if (!r0 || !r0.ok) return json({ feil: 'github', melding: 'Fant ikke forslaget.' }, 502);
    const f: any = lesForslag(await r0.json());
    if (!f || f.type !== 'kort') return json({ feil: 'ugyldig', melding: 'Bare kort kan rettes her.' }, 400);
    body = { title: `Forslag: ${tekst.slice(0, 60)}`, body: kortKropp({ k: String(f.meta.k || ''), c: String(f.meta.c || ''), l: tekst, n: f.fra }) };
  } else return json({ feil: 'ugyldig', melding: 'Ukjent handling.' }, 400);
  const r = await github(`/issues/${nr}`, { method: 'PATCH', body });
  if (!r) return json({ feil: 'oppsett', melding: 'GITHUB_TOKEN mangler på serveren.' }, 500);
  if (!r.ok) return json({ feil: 'github', melding: `GitHub svarte ${r.status}.` }, 502);
  return json({ ok: true, forslag: lesForslag(await r.json()) });
};
