// Romvertene til Mittvors på Cloudflare (prøve).
// Hvert rom er én liten vert (Durable Object) som holder stillingen og har en åpen linje til hver telefon.
// Spillereglene er de samme som nettsiden bruker: ../../src/lib/rom.ts. Her ligger bare lagringen og linjene.
//
// Romverten snakker samme språk som /api/rom på nettsiden, så appen og nettsiden bare bytter adresse:
//   POST /api/rom                nytt rom (koden har fem tegn – slik ser telefonene at rommet bor her)
//   GET  /api/rom/KODE           rommet slik denne telefonen ser det (x-spiller + x-pollett, ?v= gir 204 uten nytt)
//   POST /api/rom/KODE           bli-med, eller en handling med id + pollett
//   GET  /api/rom/KODE/linje     åpen linje (WebSocket). Første melding: { handling: 'hei', id, pollett }.
//                                Etterpå sender verten rommet hver gang noe endrer seg, og tar imot handlinger.
//   POST /api/konto/apple        Logg inn med Apple: { id_token, nonce } → { access_token, user: { id }, ny, brukernavn }
//   GET  /api/konto/meg          hvem er innlogget, med Pluss og pynt (Authorization: Bearer …)
//   POST /api/konto/ut           logg ut denne telefonen
//   POST /api/konto/slett        slett kontoen og alt som hører til
// Ikke med ennå: gjenger, Pluss og pynt inne i rommene, og TV-kobling med QR.
import { DurableObject } from 'cloudflare:workers';
import { nyttRom, nyKode, gyldigKode, rensNavn, rensLang, lekeliste, blimed, finnSpiller, handling, visning, skjermVisning, skjermPinOk } from '../../src/lib/rom';
import { melding } from '../../src/lib/rommelding';
import { brukRpc } from '../../src/lib/spilt';
import { d1Rpc } from './db';
import { verifiserApple, hentAppleNokler, appleBruker, lagOkt, innlogget, loggUt, slettKonto } from './konto';

type Env = { ROM: DurableObjectNamespace<Romvert>; DB: D1Database };
type Rom = { kode: string; data: any; versjon: number };
/** Det verten husker om en linje mens den sover: hvem som er i andre enden. */
type Linje = { id: string };
/** Svaret på en handling: rommet etterpå, eller en feil. */
type Utfall = { feil: string; melding: string; status: number } | { rom: Rom; meg: any; ny: boolean };

const DOGN = 24 * 60 * 60 * 1000;
const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization, x-lang, x-leker, x-spiller, x-pollett, x-skjerm, x-tester',
  'Access-Control-Max-Age': '86400',
};
const json = (d: unknown, status = 200) =>
  new Response(JSON.stringify(d), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', ...CORS } });
const uendret = () => new Response(null, { status: 204, headers: { 'Cache-Control': 'no-store', ...CORS } });
const feil = (kode: string, lang: string, status: number) => json({ feil: kode, melding: melding(kode, rensLang(lang)) }, status);
/** Appen tokenen fra Apple må være laget for */
const APP_ID = 'no.mittvors.app';

/** /api/konto/… */
async function kontoRute(request: Request, env: Env, hva: string, lang: string) {
  const db = env.DB, rpc = d1Rpc(db), en = lang === 'en';
  if (hva === 'apple' && request.method === 'POST') {
    let d: any;
    try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
    let a: Awaited<ReturnType<typeof verifiserApple>>;
    try { a = await verifiserApple(String((d && d.id_token) || ''), String((d && d.nonce) || ''), { aud: APP_ID, nokler: hentAppleNokler }); }
    catch { return json({ feil: 'server', melding: en ? "Couldn't reach Apple. Try again." : 'Fikk ikke kontakt med Apple. Prøv igjen.' }, 503); }
    if (!a) return json({ feil: 'apple', melding: en ? "Apple sign-in didn't go through. Try again." : 'Innloggingen med Apple gikk ikke gjennom. Prøv igjen.' }, 401);
    const b = await appleBruker(db, a.sub, a.epost);
    const pr = await db.prepare('SELECT brukernavn FROM profiler WHERE user_id = ?').bind(b.id).first<any>();
    return json({ access_token: await lagOkt(db, b.id), user: { id: b.id }, ny: b.ny, brukernavn: (pr && pr.brukernavn) || '' });
  }
  const u = await innlogget(db, request);
  if (!u) return json({ feil: 'logg-inn', melding: en ? 'Log in first.' : 'Logg inn først.' }, 401);
  if (hva === 'meg' && request.method === 'GET') {
    const pr = await db.prepare('SELECT brukernavn FROM profiler WHERE user_id = ?').bind(u.id).first<any>();
    return json({ id: u.id, brukernavn: (pr && pr.brukernavn) || '', pluss: await rpc('pluss_status', { p_user: u.id }), pynt: await rpc('pynt_hent', { p_user: u.id }) });
  }
  if (hva === 'ut' && request.method === 'POST') { await loggUt(db, request); return json({ ok: true }); }
  if (hva === 'slett' && request.method === 'POST') { await slettKonto(db, u.id); return json({ ok: true }); }
  return json({ feil: 'finnes-ikke' }, 404);
}

const STATUS: Record<string, number> = { 'finnes-ikke': 404, 'ikke-med': 403, 'opptatt': 409 };

export class Romvert extends DurableObject<Env> {
  private rom: Rom | null | undefined;

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    brukRpc(d1Rpc(env.DB));   // rpc(…) i src/lib går mot databasen her
    // Telefonen kan sjekke at linja lever uten å vekke verten
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong'));
  }

  private async les() {
    if (this.rom === undefined) this.rom = (await this.ctx.storage.get<Rom>('rom')) ?? null;
    return this.rom;
  }
  private async lagre(rom: Rom) { this.rom = rom; await this.ctx.storage.put('rom', rom); }

  /** Nytt rom. Gir null hvis koden er opptatt. */
  async lag(kode: string, navn: string, lek: string, modus: string, lang: string) {
    if (await this.les()) return null;
    const { vert, data } = nyttRom(navn, lek, modus, lang);
    await this.lagre({ kode, data, versjon: 1 });
    await this.ctx.storage.setAlarm(Date.now() + DOGN);   // rom forsvinner etter ett døgn
    return { id: vert.id, pollett: vert.pollett };
  }

  async fetch(request: Request) {
    const url = new URL(request.url);
    const lang = rensLang(request.headers.get('x-lang') || url.searchParams.get('lang'));
    const rom = await this.les();
    if (!rom) return feil('finnes-ikke', lang, 404);

    // Åpen linje. Hvem det er, sier telefonen i første melding (polletten sendes aldri i adressen).
    if (request.headers.get('Upgrade') === 'websocket') {
      const par = new WebSocketPair();
      this.ctx.acceptWebSocket(par[1]);   // sovende linje: koster ingenting mellom trekkene
      return new Response(null, { status: 101, webSocket: par[0] });
    }

    if (request.method === 'GET') {
      const v = Number(url.searchParams.get('v') || 0);
      // Storskjerm (TV/PC): ser bare det alle i rommet skal se
      const pin = request.headers.get('x-skjerm');
      if (pin) {
        if (!skjermPinOk(rom.data, pin)) return json({ feil: 'skjerm-pin', melding: lang === 'en' ? 'Wrong code or PIN. The host finds the PIN under “Big screen”.' : 'Feil kode eller PIN. Verten finner PIN-en under «Storskjerm».' }, 403);
        if (v && v === rom.versjon) return uendret();
        return json({ ...skjermVisning(rom.data, rom.versjon, lang), kode: rom.kode });
      }
      const meg = finnSpiller(rom.data, request.headers.get('x-spiller') || '', request.headers.get('x-pollett') || '');
      if (meg && v && v === rom.versjon) return uendret();
      const vis: any = visning(rom.data, rom.versjon, meg, lang);
      // Den som ikke er med i rommet, får bare se lobbyen – aldri hemmeligheter fra spillet
      if (!meg) {
        const kikk = url.searchParams.get('kikk') === '1';
        return json({ versjon: vis.versjon, vert: vis.vert, meg: null, spillere: kikk ? vis.spillere.map((p: any) => ({ id: p.id, navn: p.navn })) : vis.spillere,
          spill: vis.spill ? { type: vis.spill.type, navn: vis.spill.navn } : null, lang, kode: rom.kode, ...(kikk ? {} : { leker: lekeliste(lang) }) });
      }
      return json(this.svar(rom, meg, request.headers.get('x-leker') !== rensLang(meg.lang)));
    }

    if (request.method === 'POST') {
      let d: any;
      try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
      if (!d || typeof d !== 'object') return json({ feil: 'ugyldig' }, 400);
      if (d.lang !== 'en' && d.lang !== 'no' && d.handling === 'bli-med') d.lang = lang;
      const u = await this.utfor(d, null);
      if ('feil' in u) return json({ feil: u.feil, melding: u.melding }, u.status);
      const ut: any = this.svar(u.rom, u.meg, request.headers.get('x-leker') !== rensLang(u.meg.lang));
      if (u.ny) { ut.id = u.meg.id; ut.pollett = u.meg.pollett; }
      return json(ut);
    }
    return json({ feil: 'ugyldig' }, 400);
  }

  async webSocketMessage(ws: WebSocket, raa: string | ArrayBuffer) {
    let d: any;
    try { d = JSON.parse(typeof raa === 'string' ? raa : new TextDecoder().decode(raa)); } catch { return; }
    if (!d || typeof d !== 'object') return;
    const rom = await this.les();
    if (!rom) { ws.send(JSON.stringify({ feil: 'finnes-ikke' })); return; }

    if (d.handling === 'hei') {
      const meg = finnSpiller(rom.data, String(d.id || ''), String(d.pollett || ''));
      if (!meg) { ws.send(JSON.stringify({ feil: 'ikke-med', melding: melding('ikke-med', rensLang(d.lang)) })); return; }
      ws.serializeAttachment({ id: meg.id } satisfies Linje);
      ws.send(JSON.stringify(this.svar(rom, meg, true)));
      return;
    }
    const linje = ws.deserializeAttachment() as Linje | null;
    const u = await this.utfor(d, linje ? linje.id : null);
    if ('feil' in u) { ws.send(JSON.stringify({ feil: u.feil, melding: u.melding })); return; }
    if (u.ny) {
      ws.serializeAttachment({ id: u.meg.id } satisfies Linje);
      ws.send(JSON.stringify({ ...this.svar(u.rom, u.meg, true), id: u.meg.id, pollett: u.meg.pollett }));
    }
  }

  webSocketClose(ws: WebSocket) { try { ws.close(); } catch { /* alt lukket */ } }

  /** Ett døgn er gått: rommet og linjene ryddes bort. */
  async alarm() {
    for (const ws of this.ctx.getWebSockets()) { try { ws.close(1000, 'rommet er over'); } catch { /* alt lukket */ } }
    this.rom = null;
    await this.ctx.storage.deleteAll();
  }

  /** Én handling i rommet: bli-med, eller noe en spiller gjør. `linjeId` er spilleren på en åpen linje (da trengs ikke polletten på nytt). */
  private async utfor(d: any, linjeId: string | null): Promise<Utfall> {
    const rom = (await this.les())!;
    // Felt som begynner med _ settes bare av serveren (Pluss, gjeng, pynt) – aldri av telefonen
    for (const k of Object.keys(d)) if (k.startsWith('_')) delete d[k];
    const data = structuredClone(rom.data);
    let meg: any, ny = false, svar: any;
    const bLang = rensLang(d.lang);
    if (d.handling === 'bli-med') {
      const navn = rensNavn(d.navn);
      if (!navn) return { feil: 'navn', melding: bLang === 'en' ? 'Enter a name.' : 'Skriv inn et navn.', status: 400 };
      svar = blimed(data, navn, bLang);
      meg = svar.spiller; ny = !svar.feil;
    } else {
      meg = linjeId ? data.spillere.find((p: any) => p.id === linjeId) : finnSpiller(data, String(d.id || ''), String(d.pollett || ''));
      if (!meg) return { feil: 'ikke-med', melding: melding('ikke-med', bLang), status: 403 };
      svar = handling(data, meg, d);
    }
    const harFeil = svar && svar.feil;
    // Noen feil skal likevel lagres (f.eks. at noen prøvde å bli med i et fullt rom, så verten ser det)
    if (!harFeil || svar.lagre) {
      const nytt: Rom = { kode: rom.kode, data, versjon: rom.versjon + 1 };
      await this.lagre(nytt);
      this.kringkast(nytt);
      if (!harFeil) return { rom: nytt, meg, ny };
    }
    return { feil: svar.feil, melding: melding(svar.feil, meg ? rensLang(meg.lang) : bLang, svar), status: STATUS[svar.feil] || 400 };
  }

  /** Hver telefon får sin egen visning – hemmelighetene blir på verten. */
  private kringkast(rom: Rom) {
    for (const ws of this.ctx.getWebSockets()) {
      const linje = ws.deserializeAttachment() as Linje | null;
      const meg = linje && rom.data.spillere.find((p: any) => p.id === linje.id);
      if (!meg) continue;
      try { ws.send(JSON.stringify(this.svar(rom, meg, false))); } catch { /* linja er borte – telefonen kobler til på nytt */ }
    }
  }
  private svar(rom: Rom, meg: any, medLeker: boolean) {
    const ut: any = { ...visning(rom.data, rom.versjon, meg), kode: rom.kode };
    if (medLeker) ut.leker = lekeliste(rensLang(meg.lang));
    return ut;
  }
}

export default {
  async fetch(request: Request, env: Env) {
    brukRpc(d1Rpc(env.DB));
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
    const deler = new URL(request.url).pathname.split('/').filter(Boolean);
    const hLang = rensLang(request.headers.get('x-lang'));
    if (deler[0] === 'api' && deler[1] === 'konto' && deler.length === 3) return kontoRute(request, env, deler[2], hLang);
    if (deler[0] !== 'api' || deler[1] !== 'rom' || deler.length > 4) return json({ feil: 'finnes-ikke' }, 404);
    // POST /api/rom → nytt rom
    if (deler.length === 2) {
      if (request.method !== 'POST') return json({ feil: 'ugyldig' }, 400);
      let d: any;
      try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
      const lang = d && (d.lang === 'en' || d.lang === 'no') ? d.lang : hLang, navn = rensNavn(d && d.navn);
      if (!navn) return json({ feil: 'navn', melding: lang === 'en' ? 'Enter a name.' : 'Skriv inn et navn.' }, 400);
      for (let i = 0; i < 6; i++) {
        const kode = nyKode() + nyKode()[0];   // fem tegn: rommet bor hos romverten (fire tegn = nettsidens gamle rom)
        const r = await env.ROM.get(env.ROM.idFromName(kode)).lag(kode, navn, String(d.lek || '').slice(0, 30), String(d.modus || ''), lang);
        if (r) return json({ kode, ...r, lang, leker: lekeliste(lang) });
      }
      return json({ feil: 'server', melding: lang === 'en' ? "Couldn't create the room right now. Try again in a bit." : 'Fikk ikke laget rommet akkurat nå. Prøv igjen om litt.' }, 503);
    }
    // /api/rom/KODE og /api/rom/KODE/linje → romverten for den koden
    const kode = deler[2].toUpperCase();
    if (!gyldigKode(kode) || kode.length !== 5 || (deler.length === 4 && deler[3] !== 'linje')) return feil('finnes-ikke', hLang, 404);
    return env.ROM.get(env.ROM.idFromName(kode)).fetch(request);
  },
} satisfies ExportedHandler<Env>;
