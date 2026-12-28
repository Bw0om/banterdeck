// Hjemme sammen (Cloudflare): flere i samme leilighet utenom fest. Bare eieren og eierens venner – ikke fremmede,
// og ingen når døra er låst. Hver leilighet har sin egen lille tilstand hos romverten (samme lager som rommene):
// hvem som er inne, hvor de står, og det som blir sagt. Den som ikke melder seg på 40 sekunder, er gått.
// Telefonene ser aldri konto-id-er: folk pekes ut med leilighetsadressen (pid).
//   POST { hva, pid? }      pid = leiligheten du er i (tom = din egen)
//     inn                   kom inn: svaret har også rommet (for gjester) – brukes igjen når eieren har innredet (romNr)
//     puls                  jeg er her ennå
//     gaa { x, y }          ruta du går til
//     si  { tekst }         sagt høyt: boble over figuren hos de andre
//     ny                    eieren har lagret leiligheten: gjestene henter rommet på nytt
//     ut                    gikk
import type { APIRoute } from 'astro';
import { rpc } from '../../lib/spilt';
import { json, innloggetBruker } from '../../lib/konto';
import { rensFig, rensRom, ROM_RUTER } from '../../lib/leilighet.js';
import { figMedProf } from '../../lib/fremgang.js';
import { erSlurkeord, pratBrems, PRAT_TEGN } from '../../lib/rom';
import { pratStoppet } from '../../lib/trygg';
export const prerender = false;

const erPid = (x: any) => typeof x === 'string' && /^[a-z0-9]{6,20}$/.test(x);
const BORTE = 40000, MAKS = 8, STEMPEL = 60000;
const MELDING: Record<string, [string, string, number]> = {
  'logg-inn': ['Logg inn først.', 'Log in first.', 401],
  ugyldig: ['Det gikk ikke.', 'That didn’t work.', 400],
  'finnes-ikke': ['Fant ikke leiligheten.', 'Couldn’t find the apartment.', 404],
  'ikke-venn': ['Dere må være venner først.', 'You need to be friends first.', 403],
  last: ['Døra er låst.', 'The door is locked.', 403],
  fullt: ['Det er fullt der inne.', 'It’s full in there.', 409],
  ute: ['Du er ikke inne.', 'You’re not inside.', 409],
  'for-fort': ['Rolig nå 😄', 'Easy there 😄', 429],
  server: ['Noe gikk galt. Prøv igjen.', 'Something went wrong. Try again.', 503],
};
function feil(kode: string, request: Request) {
  const m = MELDING[kode] || MELDING.server;
  return json({ feil: kode, melding: request.headers.get('x-lang') === 'en' ? m[1] : m[0] }, m[2]);
}
const rens = (x: any, n: number) => String(x == null ? '' : x).replace(/[\u0000-\u001f<>]/g, '').replace(/\s+/g, ' ').trim().slice(0, n);
const kode = (pid: string) => 'hjem:' + pid;

/**
 * Endrer tilstanden til leiligheten (lages når den første kommer). `endring` svarer { feil } eller { uendret } for å
 * la være å lagre. Prøver igjen hvis noen andre rakk å endre først.
 */
async function endre(pid: string, lagHvisTom: boolean, endring: (d: any) => any) {
  for (let i = 0; i < 5; i++) {
    const r: any = await rpc('rom_hent', { p_kode: kode(pid) });
    const rad = Array.isArray(r) ? r[0] : r;
    const data = rad ? structuredClone(rad.data) : { hjem: 1, folk: [], prat: [], pratNr: 0, romNr: 0, stempel: 0 };
    if (!rad && !lagHvisTom) return { feil: 'ute' };
    const svar = endring(data) || {};
    if (svar.feil || (rad && svar.uendret)) return { ...svar, data };
    const ok = rad ? await rpc('rom_lagre', { p_kode: kode(pid), p_versjon: rad.versjon, p_data: data }) : await rpc('rom_lag', { p_kode: kode(pid), p_data: data });
    if (ok !== null && ok !== undefined && ok !== false) return { ...svar, data };
  }
  return { feil: 'server' };
}
/** De som ikke har meldt seg på en stund, er gått. true hvis noen ble borte. */
function rydd(d: any, naa: number) {
  const n = d.folk.length;
  d.folk = d.folk.filter((p: any) => naa - p.sist < BORTE);
  return d.folk.length !== n;
}
/** Det telefonen får se: aldri konto-id-er */
function vis(d: any, u: string) {
  const pos: Record<string, number[]> = {};
  for (const p of d.folk) if (p.x != null) pos[p.id] = [p.x, p.y];
  return { folk: d.folk.map((p: any) => ({ id: p.id, navn: p.navn, fig: p.fig, ...(p.u === u ? { meg: true } : {}), ...(p.eier ? { eier: true } : {}) })), pos, prat: d.prat, romNr: d.romNr };
}

export const POST: APIRoute = async ({ request }) => {
  let h: any;
  try { h = await request.json(); } catch { return feil('ugyldig', request); }
  if (!h || typeof h !== 'object' || (h.pid && !erPid(h.pid))) return feil('ugyldig', request);
  try {
    const u = await innloggetBruker(request);
    if (!u) return feil('logg-inn', request);
    const naa = Date.now(), hva = String(h.hva || '');

    if (hva === 'inn') {
      const t: any = await rpc('hjem_inn', { p_user: u.id, p_pid: h.pid || '' });
      if (!t || t.feil) return feil((t && t.feil) || 'server', request);
      const ed = t.eier.data || {}, md = t.meg.data || {};
      if (!t.erEier && ed.rom && ed.rom.dorL === 'last') return feil('last', request);
      const jeg = { u: u.id, id: t.meg.pid, navn: rens(t.meg.navn, 20) || '?', fig: await figMedProf(rpc, rensFig, u.id, { eid: {}, data: md }), sist: naa, ...(t.erEier ? { eier: 1 } : {}) };
      let stemple = false;
      const r: any = await endre(t.eier.pid, true, (d) => {
        rydd(d, naa);
        const gammel = d.folk.find((p: any) => p.u === u.id);
        if (!gammel && d.folk.length >= MAKS) return { feil: 'fullt' };
        d.folk = d.folk.filter((p: any) => p.u !== u.id).concat([gammel ? { ...jeg, x: gammel.x, y: gammel.y, sistS: gammel.sistS } : jeg]);
        if (t.erEier && naa - (d.stempel || 0) > STEMPEL) { d.stempel = naa; stemple = true; }
      });
      if (r.feil) return feil(r.feil, request);
      if (stemple) await rpc('hjem_stempel', { p_user: u.id });
      return json({ ...vis(r.data, u.id), pid: t.eier.pid, navn: t.eier.navn, erEier: t.erEier,
        ...(t.erEier ? {} : { rom: rensRom(ed.rom, ed.prof && ed.prof.dyr), romV: t.eier.versjon }) });
    }

    // Resten gjelder en leilighet du alt er inne i: tilgangen ble sjekket da du kom inn
    if (!erPid(h.pid)) return feil('ugyldig', request);
    // Praten skrudd av etter rapporter: meldingen går ikke ut, og du får vite hvorfor
    if (hva === 'si') { const stopp = await pratStoppet(u.id, request.headers.get('x-lang') === 'en'); if (stopp) return json({ feil: 'stum', melding: stopp }, 403); }
    let stemple = false, borte = false;
    const r: any = await endre(h.pid, false, (d) => {
      const ryddet = rydd(d, naa), jeg = d.folk.find((p: any) => p.u === u.id);
      if (!jeg) return ryddet ? { feil: 'ute', lagre: true } : { feil: 'ute' };
      if (hva === 'ut') { d.folk = d.folk.filter((p: any) => p !== jeg); if (jeg.eier) { d.stempel = 0; borte = true; } return {}; }
      const gammel = naa - jeg.sist > 8000;
      if (gammel) jeg.sist = naa;
      if (jeg.eier && naa - (d.stempel || 0) > STEMPEL) { d.stempel = naa; stemple = true; }
      if (hva === 'gaa') {
        const x = Math.trunc(+h.x), y = Math.trunc(+h.y);
        if (!(x >= 0 && x < ROM_RUTER && y >= 0 && y < ROM_RUTER)) return { feil: 'ugyldig' };
        if (jeg.x === x && jeg.y === y && !gammel && !ryddet && !stemple) return { uendret: true };
        jeg.x = x; jeg.y = y; jeg.sist = naa; return {};
      }
      if (hva === 'si') {
        if (jeg.sistS && naa - jeg.sistS < 900) return { feil: 'for-fort' };
        const tekst = rens(h.tekst, PRAT_TEGN);
        if (!tekst) return { uendret: true };
        if (pratBrems(jeg, naa)) return { feil: 'for-fort' };
        jeg.sistS = naa; jeg.sist = naa;
        // Hatefulle ord vises ikke (som i festen) – her uten slurk, det er ingen lek i gang
        if (erSlurkeord(tekst)) return { stille: true };
        d.pratNr = (d.pratNr || 0) + 1;
        d.prat = (d.prat || []).concat([{ nr: d.pratNr, fra: jeg.id, navn: jeg.navn, t: tekst, kl: naa }]).slice(-40);
        return {};
      }
      if (hva === 'ny') { if (!jeg.eier) return { feil: 'ugyldig' }; d.romNr = (d.romNr || 0) + 1; return {}; }
      if (hva !== 'puls') return { feil: 'ugyldig' };
      return gammel || ryddet || stemple ? {} : { uendret: true };
    });
    if (r.feil) return feil(r.feil, request);
    if (stemple || borte) await rpc('hjem_stempel', { p_user: u.id, p_borte: borte });
    return json({ ...vis(r.data, u.id), ...(r.stille ? { stille: true } : {}) });
  } catch (e) {
    console.warn('Hjemme sammen feilet:', (e as Error).message);
    return feil('server', request);
  }
};
