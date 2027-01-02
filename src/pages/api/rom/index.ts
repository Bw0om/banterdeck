// Lager et nytt rom. Svarer med koden og en hemmelig pollett som bare denne telefonen får.
import type { APIRoute } from 'astro';
import { lagRom, visning, rensNavn, erStygtNavn, STYGT_NAVN, lekelisteFor, loggRom, rensLang, klientFra } from '../../../lib/rom';
import { etterpaa } from '../../../lib/etterpaa';
import { rpc } from '../../../lib/spilt';
import { innloggetBruker, laastFor, erTester, harTesterNokkel } from '../../../lib/konto';
import { sperret, adresseFra } from '../../../lib/grense';
import { plussStatus } from '../../../lib/pluss';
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
  if (erStygtNavn(navn)) return json({ feil: 'navn', melding: en ? STYGT_NAVN.en : STYGT_NAVN.no }, 400);
  // Ingen trenger mange nye rom på kort tid: høyst 6 i minuttet og 40 i timen fra samme adresse
  if (!harTesterNokkel(request) && sperret('rom', adresseFra(request), [{ ms: 60000, maks: 6 }, { ms: 3600000, maks: 40 }])) {
    return json({ feil: 'for-mange', melding: en ? 'Too many new rooms. Wait a minute and try again.' : 'For mange nye rom. Vent et minutt og prøv igjen.' }, 429);
  }
  try {
    // Testere (admin-kontoene og simulatorsjekken) ser også lekene som ikke er sluppet ennå
    // Innlogget vert: figuren tar med seg pynten sin, og kvelden teller på kontoen. Alt hentes samtidig, før rommet
    // lages – så lagres rommet én gang, med alt på plass.
    const medKonto = async () => {
      if (!request.headers.get('authorization')) return null;
      try {
        const u = await innloggetBruker(request);
        if (!u) return null;
        const [ph, le, privat]: any[] = await Promise.all([
          rpc('pynt_hent', { p_user: u.id }),
          rpc('leilighet_hent', { p_user: u.id }).catch(() => null),   // leilighetene bor bare hos Cloudflare
          rpc('nr_privat_hent', { p_user: u.id }).catch(() => null),   // privat quizrunde som bare denne kontoen har
        ]);
        const laast = await laastFor(u.id, ph && Array.isArray(ph.laast) ? ph.laast : []);
        const pynt = ph ? rensPynt(ph.valgt, laast) : {};
        let fig: any = null, leil: any = null;
        try { fig = le && le.data ? await figMedProf(rpc, rensFig, u.id, le) : null; leil = le && le.data ? rensRom(le.data.rom, le.data.prof && le.data.prof.dyr) : null; } catch { /* uten figur */ }
        const pl = await plussStatus(u.id).catch(() => null);
        return { id: u.id, privat: privat && privat.sporsmal ? privat : null, pynt, fig, leil, laast, kvelder: Number(ph && ph.kvelder) || 0, plussTil: pl && pl.aktiv && pl.til ? Date.parse(pl.til) : 0 };
      } catch { return null; /* rommet virker uten */ }
    };
    const [tester, konto] = await Promise.all([erTester(request).catch(() => false), medKonto()]);
    const { kode, spiller, data } = await lagRom(navn, String(d.lek || '').slice(0, 30), String(d.modus || ''), lang, tester, (data) => {
      const v = data.spillere[0];
      if (!konto || !v) return;
      if (konto.leil) data.leil = konto.leil;
      // Privat quizrunde: følger med inn i rommet, så bare dette rommet har den i lekelista
      if (konto.privat) data.nrPrivat = { runde: konto.privat };
      // Verten har Pluss: rommet er låst opp fra start (flere enn fire, alle lekene)
      if (konto.plussTil > Date.now()) data.pluss = { til: Math.min(konto.plussTil, Date.now() + 24 * 3600 * 1000) };
      v.bruker = konto.id; v.pynt = konto.pynt; if (konto.fig) v.fig = konto.fig; v.kvelder = konto.kvelder; v.laast = konto.laast;
    });
    // Tellingen skjer etter at svaret er sendt (verten telles også som app eller nettside)
    etterpaa(loggRom('lag', 'rom').then(() => loggRom('klient', klientFra(request))));
    // Rommet følger med i svaret, så telefonen slipper å hente det etterpå
    return json({ ...visning(data, 1, spiller, lang), kode, id: spiller.id, pollett: spiller.pollett, lang, leker: lekelisteFor(lang, tester, data.nrPrivat) });
  } catch (e) {
    console.warn('Rom kunne ikke lages:', (e as Error).message);
    return json({ feil: 'server', melding: en ? "Couldn't create the room right now. Try again in a bit." : 'Fikk ikke laget rommet akkurat nå. Prøv igjen om litt.' }, 503);
  }
};
