// Ett rom: hente tilstanden (GET) eller gjøre noe i det (POST).
// Telefonen identifiserer seg med spiller-id og pollett i egne felt, aldri i adressen.
import type { APIRoute } from 'astro';
import { kobleTv, hentRom, endreRom, visning, skjermVisning, skjermPinOk, handling, blimed, startSaldoFor, venteInn, finnVenter, finnSpiller, gyldigKode, rensNavn, erStygtNavn, STYGT_NAVN, erUtestengt, UTESTENGT, uteSvar, lekelisteFor, loggRom, erPlussLek, rensLang, maalFor, maalEtter, klientFra, loggTellinger, type Telling } from '../../../lib/rom';
import { rpc } from '../../../lib/spilt';
import { melding } from '../../../lib/rommelding';
import { etterpaa } from '../../../lib/etterpaa';
import { pratStoppet } from '../../../lib/trygg';
import { innloggetBruker, laastFor, erTester, harTesterNokkel } from '../../../lib/konto';
import { romLekGodkjent } from '../../../lib/godkjente';
import { plussStatus } from '../../../lib/pluss';
import { GRATIS_PLASSER } from '../../../lib/plussleker';
import { rensPynt } from '../../../lib/pynt.js';
import { rensFig, rensRom } from '../../../lib/leilighet.js';
import { figMedProf } from '../../../lib/fremgang.js';
import { kveldInn, vinnerValg, reglerForRom, startSaldo } from '../../../lib/lovbok';
import { etterAvslutt, endreBok, kveldData, kveldId, kronerVenter, delUtKroner } from '../../../lib/kveldslutt';
export const prerender = false;

const json = (d: any, status = 200) =>
  new Response(JSON.stringify(d), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });
type Sprak = 'no' | 'en';
/** Lekelista er lik hele kvelden – telefonen sier fra hvilket språk den allerede har, så slipper vi å sende den hver gang. */
const trengerLeker = (request: Request, lang: Sprak) => request.headers.get('x-leker') !== lang;
/** Språket forespørselen ber om: x-lang-header eller ?lang= (brukes før vi vet hvem spilleren er). */
function forespurtLang(request: Request): Sprak {
  const h = request.headers.get('x-lang');
  if (h === 'en' || h === 'no') return h;
  return rensLang(new URL(request.url).searchParams.get('lang'));
}

export const GET: APIRoute = async ({ params, request }) => {
  const kode = String(params.kode || '').toUpperCase();
  const qLang = forespurtLang(request);
  if (!gyldigKode(kode)) return json({ feil: 'finnes-ikke', melding: melding('finnes-ikke', qLang) }, 404);
  try {
    const rom = await hentRom(kode);
    if (!rom) return json({ feil: 'finnes-ikke', melding: melding('finnes-ikke', qLang) }, 404);
    const v = Number(new URL(request.url).searchParams.get('v') || 0);
    // Storskjerm (TV/PC): verten har gitt den en PIN. Den ser bare det alle i rommet skal se.
    const pin = request.headers.get('x-skjerm');
    if (pin) {
      if (!skjermPinOk(rom.data, pin)) return json({ feil: 'skjerm-pin', melding: qLang === 'en' ? 'Wrong code or PIN. The host finds the PIN under “Big screen”.' : 'Feil kode eller PIN. Verten finner PIN-en under «Storskjerm».' }, 403);
      if (v && v === rom.versjon) return new Response(null, { status: 204, headers: { 'Cache-Control': 'no-store' } });
      return json({ ...skjermVisning(rom.data, rom.versjon, qLang), kode });
    }
    const meg = finnSpiller(rom.data, request.headers.get('x-spiller') || '', request.headers.get('x-pollett') || '');
    // Venter på å bli sluppet inn i en gjengkveld: vis bare venterommet
    if (!meg) {
      const vt = finnVenter(rom.data, request.headers.get('x-spiller') || '', request.headers.get('x-pollett') || '');
      if (vt) return json(venterSvar(rom.data, rom.versjon, vt, kode));
    }
    if (v && v === rom.versjon && meg) return new Response(null, { status: 204, headers: { 'Cache-Control': 'no-store' } });
    const lang: Sprak = meg ? rensLang(meg.lang) : qLang;
    const vis: any = visning(rom.data, rom.versjon, meg, lang);
    // Den som ikke er med i rommet, får bare se lobbyen – aldri hemmeligheter fra spillet (spionens sted, ord osv.)
    // ?kikk=1: bli med-skjermen vil bare vise hvem som er her og hva som spilles – ingen lekeliste
    const kikk = new URL(request.url).searchParams.get('kikk') === '1';
    // Tok verten deg ut? Da sier svaret hvilken av de to det var (ute: «kastet» | «utestengt»), så telefonen kan forklare det
    const ute = meg || kikk ? {} : uteSvar(rom.data, request.headers.get('x-spiller') || '', request.headers.get('x-pollett') || '', qLang);
    if (!meg) return json({ ...ute, versjon: vis.versjon, vert: vis.vert, meg: null, spillere: kikk ? vis.spillere.map((p: any) => ({ id: p.id, navn: p.navn })) : vis.spillere, spill: vis.spill ? { type: vis.spill.type, navn: vis.spill.navn } : null, lang, kode, ...(kikk ? {} : { leker: lekelisteFor(lang, !!rom.data.tester) }) });
    const ut: any = { ...vis, kode };
    if (trengerLeker(request, lang)) ut.leker = lekelisteFor(lang, !!rom.data.tester, rom.data.nrPrivat);
    return json(ut);
  } catch (e) {
    console.warn('Rom kunne ikke hentes:', (e as Error).message);
    return json({ feil: 'server', melding: qLang === 'en' ? 'Lost connection. Retrying …' : 'Mistet kontakten. Prøver igjen …' }, 503);
  }
};

export const POST: APIRoute = async ({ params, request }) => {
  const kode = String(params.kode || '').toUpperCase();
  const hLang = forespurtLang(request);
  if (!gyldigKode(kode)) return json({ feil: 'finnes-ikke', melding: melding('finnes-ikke', hLang) }, 404);
  let d: any;
  try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
  if (!d || typeof d !== 'object') return json({ feil: 'ugyldig' }, 400);
  // Språk før vi vet hvem spilleren er: body.lang (bli-med), ellers x-lang-headeren
  const bLang: Sprak = d.lang === 'en' || d.lang === 'no' ? d.lang : hLang;
  // Pluss sjekkes her på serveren – aldri på det nettleseren påstår
  delete d._plussTil; delete d._vertPlussTil; delete d._fig; delete d._leil; delete d._gjeng; delete d._konto; delete d._lov; delete d._ble; delete d._borsFri; delete d._venter; delete d._medlem; delete d._regler; delete d._start; delete d._startKr; delete d._pynt; delete d._bruker; delete d._kvelder; delete d._laast; delete d._tester;
  // Gjengen sjekkes også her: verten må være innlogget og med i gjengen
  if (d.handling === 'gjeng' && d.gjengId) {
    try {
      const u = await innloggetBruker(request);
      const g = u && /^[0-9a-f-]{36}$/i.test(String(d.gjengId)) ? await rpc('gjeng_tilgang', { p_user: u.id, p_id: String(d.gjengId) }) : null;
      if (!g) return json({ feil: 'gjeng', melding: bLang === 'en' ? 'Log in with an account that belongs to the crew.' : 'Logg inn med en konto som er med i gjengen.' }, 403);
      d._gjeng = g; d._konto = u!.id;
      try { const l = await rpc('gjeng_lov_hent', { p_gjeng: g.id }); d._regler = l ? reglerForRom(l.lov) : []; } catch { d._regler = []; }
    } catch { return json({ feil: 'server', melding: bLang === 'en' ? "Couldn't check the crew. Try again." : 'Fikk ikke sjekket gjengen. Prøv igjen.' }, 503); }
  }
  // Innlogget? Da tar figuren med seg pynten sin inn i rommet (det kontoen har låst opp og valgt)
  if ((d.handling === 'bli-med' || d.handling === 'min-pynt' || d.handling === 'gjeng-meg' || d.handling === 'gjeng') && request.headers.get('authorization')) {
    try {
      const u = await innloggetBruker(request);
      if (u) { d._bruker = u.id; const ph: any = await rpc('pynt_hent', { p_user: u.id }); if (ph) { const laast = await laastFor(u.id, Array.isArray(ph.laast) ? ph.laast : []); d._pynt = rensPynt(ph.valgt, laast); d._kvelder = Number(ph.kvelder) || 0; d._laast = laast; }
        // …og den nye figuren (klær, hår, hatt) fra leiligheten sin
        try { const le: any = await rpc('leilighet_hent', { p_user: u.id }); const f = le && le.data ? await figMedProf(rpc, rensFig, u.id, le) : null; if (f) d._fig = f; const lr = le && le.data ? rensRom(le.data.rom, le.data.prof && le.data.prof.dyr) : null; if (lr) d._leil = lr; } catch { /* leilighetene bor bare hos Cloudflare */ }
      }
    } catch { /* uten pynt */ }
  }
  // Praten skrudd av etter rapporter: kontoen bak figuren slås opp her, så det ikke hjelper å la være å sende innloggingen
  if (d.handling === 'si') {
    try {
      const rom = await hentRom(kode);
      const p: any = rom && finnSpiller(rom.data, String(d.id || ''), String(d.pollett || ''));
      const stopp = p ? await pratStoppet(String(p.konto || p.bruker || ''), bLang === 'en') : null;
      if (stopp) return json({ feil: 'stum', melding: stopp }, 403);
    } catch { /* praten går som før */ }
  }
  // Gjengkveld: medlemmer kommer rett inn, alle andre venter på å bli sluppet inn
  if (d.handling === 'bli-med') {
    try {
      const rom = await hentRom(kode);
      const gj = rom && rom.data && rom.data.gjengKveld && rom.data.gjeng;
      if (gj) {
        const u = await innloggetBruker(request).catch(() => null);
        const g = u ? await rpc('gjeng_tilgang', { p_user: u.id, p_id: gj.id }) : null;
        if (g && u) {
          d._medlem = true; d._konto = u.id;
          // Blir med midt i børsen: ta med formuen fra gjengens lommebok
          if (rom.data.bors) { try { const l = await rpc('gjeng_lov_hent', { p_gjeng: gj.id }); if (l) d._startKr = startSaldo(l.lov, u.id); } catch { /* standard */ } }
        } else d._venter = true;
      }
    } catch { /* vanlig rom */ }
  }
  // Koble spilleren til kontoen sin i gjengen (og bli medlem hvis man er invitert)
  if (d.handling === 'gjeng-meg') {
    try {
      const u = await innloggetBruker(request);
      if (!u) return json({ feil: 'logg-inn', melding: bLang === 'en' ? 'Log in to vote on laws.' : 'Logg inn for å stemme over lover.' }, 401);
      const rom = await hentRom(kode);
      const gj = rom && rom.data && rom.data.gjeng;
      if (!gj) return json({ feil: 'gjeng', melding: bLang === 'en' ? 'The room isn’t linked to a crew.' : 'Rommet er ikke koblet til en gjeng.' }, 400);
      let g = await rpc('gjeng_tilgang', { p_user: u.id, p_id: gj.id });
      // Bli medlem krever invitasjon (sluppet inn «som medlem») – eller at du er verten
      const jeg = finnSpiller(rom.data, String(d.id || ''), String(d.pollett || ''));
      if (!g && d.bli === true && jeg && (jeg.invitert || rom.data.vert === jeg.id)) { const r = await rpc('gjeng_bli_med', { p_user: u.id, p_kode: gj.kode }); if (r && !r.feil) { g = r; d._ble = true; } }
      if (!g) return json({ feil: 'ikke-medlem', melding: bLang === 'en' ? 'You’re not in the crew yet.' : 'Du er ikke med i gjengen ennå.' }, 403);
      d._konto = u.id;
    } catch { return json({ feil: 'server', melding: bLang === 'en' ? "Couldn't check the crew. Try again." : 'Fikk ikke sjekket gjengen. Prøv igjen.' }, 503); }
  }
  // Vorsbørsen i en gjeng: medlemmene tar med seg formuen sin (+ kveldens lønn) inn i kvelden
  if (d.handling === 'bs-start') {
    try {
      const rom = await hentRom(kode);
      const gj = rom && rom.data && rom.data.gjeng;
      if (gj) {
        const l = await rpc('gjeng_lov_hent', { p_gjeng: gj.id });
        if (l) { const st: any = {}; rom.data.spillere.forEach((p: any) => { if (p.konto) st[p.id] = startSaldo(l.lov, p.konto); }); d._start = st; }
      }
    } catch { /* alle starter med 1000 */ }
  }
  // En lek som ikke er sluppet ennå: bare testere får starte den (lib/godkjente.ts)
  if ((d.handling === 'start' || d.handling === 'en-start') && d.lek !== 'egen' && !romLekGodkjent(String(d.lek || ''))) {
    if (await erTester(request).catch(() => false)) d._tester = true;
  }
  if (d.handling === 'pluss-aktiver' || (d.handling === 'start' && erPlussLek(d.lek))) {
    try {
      const u = await innloggetBruker(request);
      if (u) { const st = await plussStatus(u.id); if (st.aktiv && st.til) d._plussTil = Date.parse(st.til); }
    } catch { /* uten Pluss */ }
    // Den automatiske iPhone-sjekken har ingen konto: testnøkkelen låser opp Pluss-lekene i testrommet i to timer
    if (!d._plussTil && d.handling === 'start' && harTesterNokkel(request)) d._plussTil = Date.now() + 2 * 3600 * 1000;
  }
  // Rommet er fullt i gratisversjonen og noen vil inn: har verten Pluss på kontoen, låses rommet opp her.
  // (Appen sender aldri «pluss-aktiver», så før fikk rommet bare Pluss når verten startet en Pluss-lek.)
  if (d.handling === 'bli-med' || d.handling === 'slipp-inn') {
    try {
      const rom = await hentRom(kode), rd = rom && rom.data;
      if (rd && !(rd.pluss && rd.pluss.til > Date.now()) && (rd.spillere || []).length >= GRATIS_PLASSER) {
        const vert = rd.spillere.find((p: any) => p.id === rd.vert), konto = vert && (vert.konto || vert.bruker);
        if (konto) { const st = await plussStatus(konto); if (st.aktiv && st.til) d._vertPlussTil = Date.parse(st.til); }
      }
    } catch { /* uten Pluss */ }
  }
  try {
    let meg: any = null, ny: any = null, vent: any = null, tell: Telling[] = [];
    const res: any = await endreRom(kode, (data) => {
      if (d._vertPlussTil > Date.now() && !(data.pluss && data.pluss.til > Date.now())) data.pluss = { til: Math.min(d._vertPlussTil, Date.now() + 24 * 3600 * 1000) };
      if (d.handling === 'bli-med') {
        const navn = rensNavn(d.navn);
        if (!navn) return { feil: 'navn', melding: 'Skriv inn et navn.', en: 'Enter a name.' };
        if (erStygtNavn(navn)) return { feil: 'navn', melding: STYGT_NAVN.no, en: STYGT_NAVN.en };
        if (erUtestengt(data, d._konto || d._bruker, navn)) return { feil: 'utestengt', melding: UTESTENGT.no, en: UTESTENGT.en };
        if (d._venter) { const v: any = venteInn(data, navn, bLang); vent = v.spiller; return { ok: true }; }
        // Medlem som allerede er i rommet (f.eks. på en annen telefon): samme plass igjen
        // Innlogget og falt ut (appen ble lukket, nettet borte): samme figur, samme plass og samme slurker igjen
        const fra = d._konto ? data.spillere.find((p: any) => p.konto === d._konto)
          : d._bruker ? data.spillere.find((p: any) => p.bruker === d._bruker) : null;
        if (fra) { meg = fra; ny = fra; if (d._pynt) fra.pynt = d._pynt; if (d._fig) fra.fig = d._fig; return { ok: true }; }
        const r: any = blimed(data, navn, bLang);
        if (!r.feil && d._konto) { r.spiller.konto = d._konto; startSaldoFor(data, r.spiller.id, d._startKr); }
        if (!r.feil && d._pynt) r.spiller.pynt = d._pynt;
        if (!r.feil && d._fig) r.spiller.fig = d._fig;
        if (!r.feil && d._bruker) { r.spiller.bruker = d._bruker; r.spiller.kvelder = d._kvelder || 0; r.spiller.laast = d._laast || []; }
        if (r.feil) return r;
        meg = r.spiller; ny = r.spiller;
        tell = maalEtter(data, d, null, klientFra(request));
        return { ok: true };
      }
      meg = finnSpiller(data, String(d.id || ''), String(d.pollett || ''));
      if (!meg) {
        // Tok verten deg ut? Samme feilkode som før (eldre telefoner glemmer rommet), men med beskjeden som sier hva som skjedde
        const u: any = uteSvar(data, String(d.id || ''), String(d.pollett || ''), 'no'), uEn: any = u.ute ? uteSvar(data, String(d.id || ''), String(d.pollett || ''), 'en') : {};
        return u.ute ? { feil: 'ikke-med', ute: u.ute, melding: u.uteMelding, en: uEn.uteMelding } : { feil: 'ikke-med' };
      }
      const foer = maalFor(data, d), ut: any = handling(data, meg, d);
      tell = ut && ut.feil ? [] : maalEtter(data, d, foer);
      return ut;
    });
    // Verten skannet QR-koden på TV-en: legg romkode + PIN på TV-koblingen
    if (!res.feil && d.handling === 'skjerm-kobl') {
      const tv = String(d.tv || '').toUpperCase();
      const koblet = gyldigKode(tv) && res.data && res.data.skjerm ? await kobleTv(tv, kode, res.data.skjerm.pin) : false;
      if (!koblet) return json({ feil: 'tv-utlopt', melding: 'Fant ikke TV-en. Last siden på TV-en på nytt og skann igjen.', en: 'Couldn’t find the TV. Reload the page on the TV and scan again.' }, 404);
    }
    if (vent && !res.feil) { return json(venterSvar(res.data, res.versjon, vent, kode)); }   // verten får se at noen prøvde å bli med
    if (res.feil) {
      const status = res.feil === 'finnes-ikke' ? 404 : res.feil === 'ikke-med' ? 403 : res.feil === 'opptatt' ? 409 : 400;
      // Feilen vises på språket til den som trykket (bli-med: body.lang / x-lang)
      const lang: Sprak = meg ? rensLang(meg.lang) : bLang;
      return json({ feil: res.feil, melding: melding(res.feil, lang, res), ...(res.ute ? { ute: res.ute } : {}) }, status);
    }
    // Si fra til de andre telefonene, og tell hvilke leker som startes (uten navn).
    // Et skritt i leiligheten: telefonen som gikk, får bare skrittet tilbake (den har resten av rommet fra før)
    if (d.handling === 'leil-gaa' && d.lett === true && res.lett && res.svar && res.svar.steg) return json({ steg: res.svar.steg, versjon: res.versjon, kode });
    if (tell.length) etterpaa(loggTellinger(tell));
    if (d.handling === 'start' && res.data.spill) etterpaa(loggRom('lek', d.lek === 'egen' ? 'egen-kortstokk' : String(d.lek || '')));
    // Verving: husk at en innlogget konto faktisk har spilt i et rom med andre (sjekkes før vervebelønning)
    if ((d.handling === 'bli-med' || d.handling === 'start') && res.data.spillere.length >= 2 && request.headers.get('authorization')) {
      etterpaa(innloggetBruker(request).then((u) => (u ? rpc('konto_rom_spilt', { p_user: u.id }) : null)));
    }
    // En lek er ferdig: vorskroner til de som var med, uten å vente på at verten avslutter kvelden
    if ((d.handling === 'avslutt' || d.handling === 'start') && kronerVenter(res.data)) etterpaa(delUtKroner(kode));
    // Kvelden er over: sesongtabellen, lovboka, gjengen frigjøres og pynt deles ut (lib/kveldslutt.ts)
    if (d.handling === 'avslutt-kvelden') await etterAvslutt(kode, res.data);
    // Kveldens vinner har valgt regel: skriv den inn i lovboka
    if (d.handling === 'lov-valg' && res.data.gjeng && res.data.kveld && res.data.kveld.lovValg && !res.data.kveld.lovValg.lagret) {
      const ok = await lagreLovValg(res.data, kode);
      if (ok) { const r2: any = await endreRom(kode, (data) => { if (data.kveld && data.kveld.lovValg) data.kveld.lovValg.lagret = true; if (data.gjeng) data.gjeng.regler = ok; return { ok: true }; }); if (!r2.feil) { res.data = r2.data; res.versjon = r2.versjon; } }
    }
    // Vorsbørsen: anonym statistikk over hvilke aksjer som blir kjøpt og skjer
    if (res.svar && Array.isArray(res.svar.stat) && res.svar.stat.length) etterpaa(rpc('bors_stat_logg', { p_rader: res.svar.stat }));
    // Egne aksjer folk har laget: lagres anonymt, så de beste kan bli faste aksjer senere
    if (res.svar && Array.isArray(res.svar.egne)) {
      for (const x of res.svar.egne.slice(0, 3)) etterpaa(rpc('bors_egen_logg', { p_tekst: String(x.tekst || '').slice(0, 100), p_type: x.type === 'janei' ? 'janei' : 'hvem' }));
    }
    const lang: Sprak = meg ? rensLang(meg.lang) : bLang;
    const svar: any = { ...visning(res.data, res.versjon, meg, lang), kode };
    if (trengerLeker(request, lang)) svar.leker = lekelisteFor(lang, !!res.data.tester, res.data.nrPrivat);
    if (ny) { svar.id = ny.id; svar.pollett = ny.pollett; }
    return json(svar);
  } catch (e) {
    console.warn('Rom-handling feilet:', (e as Error).message);
    return json({ feil: 'server', melding: bLang === 'en' ? 'Lost connection. Try again.' : 'Mistet kontakten. Prøv igjen.' }, 503);
  }
};

/** Venterommet: bare navnet ditt, gjengen og verten – ingenting fra spillet. */
function venterSvar(data: any, versjon: number, v: any, kode: string) {
  const vert = data.spillere.find((p: any) => p.id === data.vert);
  return { venter: true, versjon, meg: v.id, id: v.id, pollett: v.pollett, navn: v.navn, kode, lang: rensLang(v.lang), naa: Date.now(),
    gjeng: data.gjeng ? { navn: data.gjeng.navn } : null, vertNavn: vert ? vert.navn : '', spillere: data.spillere.map((p: any) => ({ id: p.id, navn: p.navn })) };
}
/** Skriver vinnerens valg inn i lovboka. Gir de nye reglene for rommet, eller null. */
async function lagreLovValg(data: any, kode: string) {
  const k = data.kveld, v = k.lovValg, p = data.spillere.find((x: any) => x.id === k.vinner);
  const bk = data.bors && data.bors.slutt && data.bors.slutt.konge ? data.spillere.find((x: any) => x.id === data.bors.slutt.konge) : null;
  try {
    const bok = await endreBok(data.gjeng.id, (b0) => {
      const b1 = kveldInn(b0, kveldId(data, kode), kveldData(data, kode, p, bk));
      const r: any = vinnerValg(b1, kveldId(data, kode), { navn: v.navn, fraRom: true }, { type: v.type, tekst: v.tekst, regel: v.regel });
      return r.bok || null;
    });
    return bok ? reglerForRom(bok) : null;
  } catch (e) { console.warn('Regelen ble ikke lagret:', (e as Error).message); return null; }
}
