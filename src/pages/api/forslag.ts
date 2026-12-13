// Tar imot forslag fra /no/suggest og lagrer dem i vår egen database. Eieren leser dem i Admin i appen.
import type { APIRoute } from 'astro';
import { lagreInnsendt, rensInn as rens } from '../../lib/forslag';
export const prerender = false;

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

// Enkel sperre mot spam: ett forslag per 20 sekunder og maks 30 i timen per IP (per serverinstans).
// Adressen holdes bare i minnet og lagres aldri.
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

  try {
    // Forslag til en ny drikkelek
    if (d.type === 'lek') {
      const navn = rens(d.lekNavn, 60), regler = rens(d.regler, 3000);
      if (navn.length < 2) return json({ ok: false, error: 'Gi leken et navn.' }, 400);
      if (regler.length < 30) return json({ ok: false, error: 'Skriv reglene litt mer utfyllende (minst 30 tegn).' }, 400);
      await lagreInnsendt('lek', { navn, pl: rens(d.pl, 12), utstyr: rens(d.utstyr, 120), regler, n: rens(d.navn, 60) });
      return json({ ok: true });
    }
    // Forslag til et kort i en lek som finnes
    const tekst = rens(d.line, 300);
    if (tekst.length < 3) return json({ ok: false, error: 'Kortet må være 3–300 tegn' }, 400);
    await lagreInnsendt('kort', { lek: rens(d.kategori, 80).replace(/^Kort til lek:\s*/, ''), tekst, n: rens(d.navn, 60) });
    return json({ ok: true });
  } catch (e) {
    console.warn('Forslag kunne ikke lagres:', (e as Error).message);
    return json({ ok: false, error: 'Fikk ikke sendt forslaget. Prøv igjen om litt.' }, 502);
  }
};
