// Lager et nytt rom. Svarer med koden og en hemmelig pollett som bare denne telefonen får.
import type { APIRoute } from 'astro';
import { lagRom, endreRom, rensNavn, lekelisteFor, loggRom, rensLang, klientFra } from '../../../lib/rom';
import { rpc } from '../../../lib/spilt';
import { innloggetBruker, laastFor, erTester } from '../../../lib/konto';
import { rensPynt } from '../../../lib/pynt.js';
import { rensFig, rensRom } from '../../../lib/leilighet.js';
import { figMedProf } from '../../../lib/fremgang.js';
export const prerender = false;

const json = (d: any, status = 200) =>
  new Response(JSON.stringify(d), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });

export const POST: APIRoute = async ({ request }) => {
  const hLang = rensLang(request.headers.get('x-lang'));
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
  // Språket til den som lager rommet: body.lang, ellers x-lang-headeren
  const lang = d && (d.lang === 'en' || d.lang === 'no') ? rensLang(d.lang) : hLang;
  const en = lang === 'en';
  const navn = rensNavn(d.navn);
  if (!navn) return json({ feil: 'navn', melding: en ? 'Enter a name.' : 'Skriv inn et navn.' }, 400);
  try {
    // Testere (admin-kontoene og simulatorsjekken) ser også lekene som ikke er sluppet ennå
    const tester = await erTester(request).catch(() => false);
    const { kode, spiller } = await lagRom(navn, String(d.lek || '').slice(0, 30), String(d.modus || ''), lang, tester);
    // Innlogget vert: figuren tar med seg pynten sin, og kvelden teller på kontoen
    if (request.headers.get('authorization')) {
      try {
        const u = await innloggetBruker(request);
        if (u) {
          const ph: any = await rpc('pynt_hent', { p_user: u.id });
          const laast = await laastFor(u.id, ph && Array.isArray(ph.laast) ? ph.laast : []);
          const pynt = ph ? rensPynt(ph.valgt, laast) : {};
          let fig: any = null, leil: any = null;
          try { const le: any = await rpc('leilighet_hent', { p_user: u.id }); fig = le && le.data ? await figMedProf(rpc, rensFig, u.id, le) : null; leil = le && le.data ? rensRom(le.data.rom, le.data.prof && le.data.prof.dyr) : null; } catch { /* leilighetene bor bare hos Cloudflare */ }
          await endreRom(kode, (data) => { const v = data.spillere[0]; if (leil) data.leil = leil; if (v) { v.bruker = u.id; v.pynt = pynt; if (fig) v.fig = fig; v.kvelder = Number(ph && ph.kvelder) || 0; v.laast = laast; } return { ok: true }; });
        }
      } catch { /* rommet virker uten */ }
    }
    await loggRom('lag', 'rom');
    await loggRom('klient', klientFra(request));   // verten telles også som app eller nettside
    return json({ kode, id: spiller.id, pollett: spiller.pollett, lang, leker: lekelisteFor(lang, tester) });
  } catch (e) {
    console.warn('Rom kunne ikke lages:', (e as Error).message);
    return json({ feil: 'server', melding: en ? "Couldn't create the room right now. Try again in a bit." : 'Fikk ikke laget rommet akkurat nå. Prøv igjen om litt.' }, 503);
  }
};
