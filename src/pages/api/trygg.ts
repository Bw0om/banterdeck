// Rapporter og blokker (Cloudflare). Krever innlogging. Telefonene ser aldri konto-id-er: den det gjelder pekes ut med
// leilighetsadresse (pid), brukernavn, eller plassen i rommet dere er i.
//   GET                 de du har blokkert
//   GET  ?rom=KODE      …og hvem i det rommet du ikke skal se praten til (spiller-id-er): blokkert av deg, eller har blokkert deg
//   POST { hva, pid | navn | rom + spiller, ... }
//     blokker           stenger ute: prat, besøk, venner, bytte, gaver og marked. Vennskapet fjernes. Den andre får ikke beskjed.
//     opphev            { pid }
//     rapporter         { grunn: prat|navn|juks|annet, tekst?, blokker?, nr? }  rom + spiller: serveren legger selv ved
//                       det spilleren sist skrev i rommet (nr = meldingen det gjelder). hjem = leiligheten dere er i sammen.
// En gjest uten konto kan rapporteres (navnet og meldingene lagres), men ikke blokkeres på serveren: svaret har gjest: true,
// og telefonen skjuler praten selv så lenge dere er i rommet.
import type { APIRoute } from 'astro';
import { rpc } from '../../lib/spilt';
import { json, innloggetBruker } from '../../lib/konto';
import { hentRom } from '../../lib/rom';
import { RAPPORT_GRUNNER } from '../../lib/trygg';
export const prerender = false;

const erPid = (x: any) => typeof x === 'string' && /^[a-z0-9]{6,20}$/.test(x);
const erKode = (x: any) => typeof x === 'string' && /^[A-Za-z0-9]{4,6}$/.test(x);
const rens = (x: any, n: number) => String(x == null ? '' : x).replace(/[\u0000-\u001f<>]/g, '').replace(/\s+/g, ' ').trim().slice(0, n);
const MELDING: Record<string, [string, string, number]> = {
  'logg-inn': ['Logg inn først.', 'Log in first.', 401],
  ugyldig: ['Det gikk ikke.', 'That didn’t work.', 400],
  'finnes-ikke': ['Fant ikke spilleren.', 'Couldn’t find the player.', 404],
  'deg-selv': ['Det er deg selv.', 'That’s you.', 400],
  fullt: ['Lista over blokkerte er full.', 'Your block list is full.', 409],
  'for-mange': ['Du har sendt mange rapporter i dag. Prøv igjen i morgen.', 'You’ve sent many reports today. Try again tomorrow.', 429],
  server: ['Noe gikk galt. Prøv igjen.', 'Something went wrong. Try again.', 503],
};
function feil(kode: string, request: Request) {
  const m = MELDING[kode] || MELDING.server;
  return json({ feil: kode, melding: request.headers.get('x-lang') === 'en' ? m[1] : m[0] }, m[2]);
}
const kontoTil = (p: any) => (p && (p.konto || p.bruker)) || '';

export const GET: APIRoute = async ({ request }) => {
  try {
    const u = await innloggetBruker(request);
    if (!u) return feil('logg-inn', request);
    const blokkerte = ((await rpc('blokk_liste', { p_user: u.id })) as any[]) || [];
    const kode = new URL(request.url).searchParams.get('rom') || '';
    let skjult: string[] = [];
    if (erKode(kode)) {
      const rom: any = await hentRom(kode.toUpperCase());
      const sp: any[] = rom ? rom.data.spillere : [];
      if (sp.some((p) => kontoTil(p) === u.id)) {
        const kontoer = new Set(((await rpc('blokk_kontoer', { p_user: u.id })) as string[]) || []);
        skjult = sp.filter((p) => kontoer.has(kontoTil(p))).map((p) => String(p.id));
      }
    }
    return json({ blokkerte, skjult });
  } catch (e) {
    console.warn('Trygg feilet:', (e as Error).message);
    return feil('server', request);
  }
};

export const POST: APIRoute = async ({ request }) => {
  let d: any;
  try { d = await request.json(); } catch { return feil('ugyldig', request); }
  if (!d || typeof d.hva !== 'string') return feil('ugyldig', request);
  try {
    const u = await innloggetBruker(request);
    if (!u) return feil('logg-inn', request);
    const meg = u.id;

    // Hvem det gjelder, og det de sist skrev der dere er
    let annen = '', navn = '', hvor = '', meldinger: any[] = [];
    const sagtAv = (prat: any, fra: string) => (Array.isArray(prat) ? prat : []).filter((m: any) => m && m.fra === fra).slice(-20)
      .map((m: any) => ({ t: rens(m.t, 200), kl: Number(m.kl) || 0, ...(d.nr != null && Number(d.nr) === m.nr ? { den: 1 } : {}) }));
    if (erKode(d.rom) && typeof d.spiller === 'string') {
      const rom: any = await hentRom(d.rom.toUpperCase());
      const sp: any[] = rom ? rom.data.spillere : [];
      if (!sp.some((p) => kontoTil(p) === meg)) return feil('ugyldig', request);
      const p = sp.find((x) => x.id === d.spiller);
      if (!p) return feil('finnes-ikke', request);
      annen = kontoTil(p); navn = rens(p.navn, 30); hvor = 'rom ' + d.rom.toUpperCase();
      meldinger = sagtAv(rom.data.prat, p.id);
    } else if (erPid(d.pid)) {
      annen = String((await rpc('venner_finn', { p_pid: d.pid })) || '');
      if (!annen) return feil('finnes-ikke', request);
      // Hjemme sammen: det de sist skrev i leiligheten dere står i (hjem = eierens adresse)
      if (erPid(d.hjem)) {
        const r: any = await rpc('rom_hent', { p_kode: 'hjem:' + d.hjem }).catch(() => null);
        const rad = Array.isArray(r) ? r[0] : r;
        const folk: any[] = rad && rad.data && Array.isArray(rad.data.folk) ? rad.data.folk : [];
        if (folk.some((p) => p.u === meg)) { meldinger = sagtAv(rad.data.prat, d.pid); hvor = 'hjemme'; }
      }
    } else if (typeof d.navn === 'string' && d.navn.trim()) {
      annen = String((await rpc('venner_finn', { p_navn: d.navn.trim().replace(/^@/, '').slice(0, 30) })) || '');
      if (!annen) return feil('finnes-ikke', request);
    } else return feil('ugyldig', request);
    if (annen === meg) return feil('deg-selv', request);

    if (d.hva === 'opphev') {
      if (!annen) return feil('finnes-ikke', request);
      await rpc('blokk_sett', { p_user: meg, p_annen: annen, p_av: true });
      return json({ ok: true, blokkerte: await rpc('blokk_liste', { p_user: meg }) });
    }
    if (d.hva === 'rapporter') {
      const grunn = String(d.grunn || '');
      if (!RAPPORT_GRUNNER.includes(grunn)) return feil('ugyldig', request);
      const r: any = await rpc('rapport_ny', { p_fra: meg, p_om: annen || null, p_om_navn: navn, p_grunn: grunn, p_tekst: rens(d.tekst, 300), p_meldinger: meldinger, p_hvor: hvor });
      if (r && r.feil) return feil(r.feil, request);
      if (!d.blokker) return json({ ok: true });
    } else if (d.hva !== 'blokker') return feil('ugyldig', request);

    // Blokker (alene, eller sammen med rapporten)
    if (!annen) return json({ ok: true, gjest: true });
    const b: any = await rpc('blokk_sett', { p_user: meg, p_annen: annen });
    if (b && b.feil) return feil(b.feil, request);
    return json({ ok: true, blokkert: true, blokkerte: await rpc('blokk_liste', { p_user: meg }) });
  } catch (e) {
    console.warn('Trygg feilet:', (e as Error).message);
    return feil('server', request);
  }
};
