// Tar imot forslag fra /no/suggest og oppretter en sak i GitHub-repoet. Eieren leser dem på /no/forslag-inn.
// Trenger GITHUB_TOKEN (fine-grained, Issues: read & write) i miljøet. Repoet står i src/config.ts.
import type { APIRoute } from 'astro';
import { github, kortKropp } from '../../lib/forslag';
export const prerender = false;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
const rens = (x: any, n: number) => String(x || '').replace(/[\u0000-\u0008\u000b-\u001f<>]/g, '').trim().slice(0, n);

/** Oppretter saken. Svaret sier ikke mer til gjesten enn at det gikk eller ikke gikk. */
async function lagSak(title: string, body: string) {
  const r = await github('/issues', { method: 'POST', body: { title, body, labels: ['forslag'] } });
  if (!r) return json({ ok: false, error: 'Forslag er ikke satt opp ennå.' }, 500);
  if (!r.ok) { console.warn('Forslag: GitHub svarte', r.status); return json({ ok: false, error: 'Fikk ikke sendt forslaget. Prøv igjen om litt.' }, 502); }
  return json({ ok: true });
}

// Enkel sperre mot spam: ett forslag per 20 sekunder og maks 30 i timen per IP (per serverinstans)
const siste = new Map<string, number[]>();
export const POST: APIRoute = async ({ request, clientAddress }) => {
  let d: any;
  try { d = await request.json(); } catch { return json({ ok: false, error: 'Ugyldig forespørsel' }, 400); }

  // Honeypot: feltet «website» skal alltid være tomt for mennesker.
  if (d.website) return json({ ok: true });

  const ip = String(clientAddress || request.headers.get('x-forwarded-for') || '?');
  const naa = Date.now(), liste = (siste.get(ip) || []).filter((t) => naa - t < 3600000);
  if ((liste.length && naa - liste[liste.length - 1] < 20000) || liste.length >= 30) return json({ ok: false, error: 'Vent litt før du sender en ny.' }, 429);
  liste.push(naa); siste.set(ip, liste);
  if (siste.size > 5000) siste.clear();

  // Forslag til en ny drikkelek
  if (d.type === 'lek') {
    const navn = rens(d.lekNavn, 60), pl = rens(d.pl, 12), utstyr = rens(d.utstyr, 120), regler = rens(d.regler, 3000), fra = rens(d.navn, 60);
    if (navn.length < 2) return json({ ok: false, error: 'Gi leken et navn.' }, 400);
    if (regler.length < 30) return json({ ok: false, error: 'Skriv reglene litt mer utfyllende (minst 30 tegn).' }, 400);
    const meta = JSON.stringify({ t: 'lek', navn, pl, utstyr, regler, n: fra });
    const body = [
      `**Ny drikkelek:** ${navn}`, pl ? `**Spillere:** ${pl}` : '', utstyr ? `**Utstyr:** ${utstyr}` : '',
      '', '**Regler:**', regler, '', fra ? `**Fra:** ${fra}` : '', '', `<!-- ${meta.replace(/-->/g, '—>')} -->`,
    ].filter((x, i, a) => x !== '' || a[i - 1] !== '').join('\n');
    return lagSak(`Forslag (lek): ${navn}`, body);
  }

  // Forslag til et kort i en lek som finnes
  const line = rens(d.line, 300);
  if (line.length < 3) return json({ ok: false, error: 'Kortet må være 3–300 tegn' }, 400);
  return lagSak(`Forslag: ${line.slice(0, 60)}`, kortKropp({ k: rens(d.kategori, 80), c: rens(d.ctx, 120), l: line, n: rens(d.navn, 60) }));
};
