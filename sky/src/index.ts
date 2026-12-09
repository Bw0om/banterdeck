// Romverten til Mittvors på Cloudflare.
// Den kjører nettsidens egne API-filer (../../src/pages/api) som de er – rom, gjeng, Pluss, pynt og TV-kobling –
// så reglene finnes ett sted. Det som er annerledes her, er bare hvor ting bor:
//   rommene      én liten vert per rom (Durable Object) med åpen linje til hver telefon
//   databasen    D1 (db.ts) i stedet for Supabase
//   innlogging   Logg inn med Apple (konto.ts)
//
//   POST /api/rom, GET/POST /api/rom/KODE      som på nettsiden (koden har fem tegn – slik ser telefonene at rommet bor her)
//   GET  /api/rom/KODE/linje                   åpen linje (WebSocket). Første melding: { handling: 'hei', id, pollett }.
//                                              Etterpå sender verten rommet hver gang noe endrer seg.
//   /api/tv, /api/gjeng, /api/gjeng/vis, /api/konto/pynt, /api/konto/brukernavn,
//   /api/pluss/status, /api/pluss/gratis, /api/pluss/kode, /api/pluss/apple     som på nettsiden
//   POST /api/konto/apple        Logg inn med Apple: { id_token, nonce } → { access_token, user: { id }, ny, brukernavn }
//   GET  /api/konto/meg          hvem er innlogget, med Pluss og pynt (Authorization: Bearer …)
//   POST /api/konto/ut           logg ut denne telefonen
//   POST /api/konto/slett        slett kontoen og alt som hører til
// Ikke med: Vipps, e-post og passord, verving, varsler i nettleseren og egne kortstokker.
import { DurableObject } from 'cloudflare:workers';
import { brukKodelengde, gyldigKode, rensLang, lekelisteFor, finnSpiller, finnVenter, visning } from '../../src/lib/rom';
import { melding } from '../../src/lib/rommelding';
import { brukRpc } from '../../src/lib/spilt';
import { brukInnlogging } from '../../src/lib/konto';
import * as romNytt from '../../src/pages/api/rom/index';
import * as romEtt from '../../src/pages/api/rom/[kode]';
import * as tv from '../../src/pages/api/tv';
import * as gjeng from '../../src/pages/api/gjeng/index';
import * as gjengVis from '../../src/pages/api/gjeng/vis';
import * as pynt from '../../src/pages/api/konto/pynt';
import * as brukernavn from '../../src/pages/api/konto/brukernavn';
import * as plussStatus from '../../src/pages/api/pluss/status';
import * as plussGratis from '../../src/pages/api/pluss/gratis';
import * as plussKode from '../../src/pages/api/pluss/kode';
import * as plussApple from '../../src/pages/api/pluss/apple';
import { d1Rpc } from './db';
import { denne } from './erstatt/vercel';
import { verifiserApple, hentAppleNokler, appleBruker, lagOkt, innlogget, loggUt, slettKonto } from './konto';

type Env = { ROM: DurableObjectNamespace<Romvert>; DB: D1Database };
type Rom = { kode: string; data: any; versjon: number };
/** Det verten husker om en linje mens den sover: hvem som er i andre enden. */
type Linje = { id: string };

const DOGN = 24 * 60 * 60 * 1000;
const MAKS_BODY = 512 * 1024;
const CORS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization, x-lang, x-leker, x-spiller, x-pollett, x-skjerm, x-tester',
  'Access-Control-Max-Age': '86400',
};
const json = (d: unknown, status = 200) =>
  new Response(JSON.stringify(d), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', ...CORS } });
const feil = (kode: string, lang: string, status: number) => json({ feil: kode, melding: melding(kode, rensLang(lang)) }, status);
/** Appen tokenen fra Apple må være laget for */
const APP_ID = 'no.mittvors.app';
/** Nettsidens API-filer, på samme adresser som der */
const RUTER: Record<string, any> = {
  rom: romNytt, tv, gjeng, 'gjeng/vis': gjengVis, 'konto/pynt': pynt, 'konto/brukernavn': brukernavn,
  'pluss/status': plussStatus, 'pluss/gratis': plussGratis, 'pluss/kode': plussKode, 'pluss/apple': plussApple,
};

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

/** Ett rom (eller én TV-kobling): stillingen og de åpne linjene. Reglene kjøres av API-filene, ikke her. */
export class Romvert extends DurableObject<Env> {
  private rom: Rom | null | undefined;

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    // Telefonen kan sjekke at linja lever uten å vekke verten
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong'));
  }

  private async les() {
    if (this.rom === undefined) this.rom = (await this.ctx.storage.get<Rom>('rom')) ?? null;
    return this.rom;
  }

  /** rom_hent */
  async hent() { const r = await this.les(); return r ? { data: r.data, versjon: r.versjon } : null; }
  /** rom_lag: false hvis koden er opptatt */
  async lag(kode: string, data: any) {
    if (await this.les()) return false;
    this.rom = { kode, data, versjon: 1 };
    await this.ctx.storage.put('rom', this.rom);
    await this.ctx.storage.setAlarm(Date.now() + DOGN);   // rom forsvinner etter ett døgn
    return true;
  }
  /** rom_lagre: ny versjon, eller null hvis noen andre rakk å endre rommet først */
  async lagre(versjon: number, data: any) {
    const r = await this.les();
    if (!r || r.versjon !== versjon) return null;
    this.rom = { kode: r.kode, data, versjon: versjon + 1 };
    await this.ctx.storage.put('rom', this.rom);
    this.kringkast(this.rom);
    return this.rom.versjon;
  }

  /** Åpen linje. Hvem det er, sier telefonen i første melding (polletten sendes aldri i adressen). */
  async fetch(request: Request) {
    const rom = await this.les();
    if (!rom || !Array.isArray(rom.data.spillere)) return feil('finnes-ikke', request.headers.get('x-lang') || '', 404);
    if (request.headers.get('Upgrade') !== 'websocket') return json({ feil: 'ugyldig' }, 400);
    const par = new WebSocketPair();
    this.ctx.acceptWebSocket(par[1]);   // sovende linje: koster ingenting mellom trekkene
    return new Response(null, { status: 101, webSocket: par[0] });
  }

  async webSocketMessage(ws: WebSocket, raa: string | ArrayBuffer) {
    let d: any;
    try { d = JSON.parse(typeof raa === 'string' ? raa : new TextDecoder().decode(raa)); } catch { return; }
    if (!d || typeof d !== 'object' || d.handling !== 'hei') return;   // alt annet enn «hei» går over HTTP
    const rom = await this.les();
    if (!rom) { ws.send(JSON.stringify({ feil: 'finnes-ikke' })); return; }
    const id = String(d.id || ''), pollett = String(d.pollett || '');
    const meg = finnSpiller(rom.data, id, pollett);
    // Den som venter på å bli sluppet inn, får også en linje – den sier bare fra at noe har skjedd
    const venter = !meg && finnVenter(rom.data, id, pollett);
    if (!meg && !venter) { ws.send(JSON.stringify({ feil: 'ikke-med', melding: melding('ikke-med', rensLang(d.lang)) })); return; }
    ws.serializeAttachment({ id } satisfies Linje);
    if (meg) ws.send(JSON.stringify(this.svar(rom, meg, true)));
  }

  webSocketClose(ws: WebSocket) { try { ws.close(); } catch { /* alt lukket */ } }

  /** Ett døgn er gått: rommet og linjene ryddes bort. */
  async alarm() {
    for (const ws of this.ctx.getWebSockets()) { try { ws.close(1000, 'rommet er over'); } catch { /* alt lukket */ } }
    this.rom = null;
    await this.ctx.storage.deleteAll();
  }

  /** Hver telefon får sin egen visning – hemmelighetene blir på verten. */
  private kringkast(rom: Rom) {
    if (!Array.isArray(rom.data.spillere)) return;   // TV-kobling
    for (const ws of this.ctx.getWebSockets()) {
      const linje = ws.deserializeAttachment() as Linje | null;
      if (!linje) continue;
      const meg = rom.data.spillere.find((p: any) => p.id === linje.id);
      // Ikke (lenger) med i rommet – venter, eller kastet ut: telefonen spør selv og får riktig beskjed
      try { ws.send(JSON.stringify(meg ? this.svar(rom, meg, false) : { feil: 'ikke-med' })); } catch { /* linja er borte – telefonen kobler til på nytt */ }
    }
  }
  private svar(rom: Rom, meg: any, medLeker: boolean) {
    const lang = rensLang(meg.lang);
    const ut: any = { ...visning(rom.data, rom.versjon, meg, lang), kode: rom.kode };
    if (medLeker) ut.leker = lekelisteFor(lang, !!rom.data.tester);
    return ut;
  }
}

/** Databasen slik src/lib ser den: rommene bor hos hver sin vert, resten i D1. */
function skyRpc(env: Env) {
  const db = d1Rpc(env.DB);
  const vert = (kode: any) => env.ROM.get(env.ROM.idFromName(String(kode)));
  return async (navn: string, a: any = {}) => {
    if (navn === 'rom_hent') return vert(a.p_kode).hent();
    if (navn === 'rom_lag') return vert(a.p_kode).lag(String(a.p_kode), a.p_data);
    if (navn === 'rom_lagre') return vert(a.p_kode).lagre(Number(a.p_versjon), a.p_data);
    return db(navn, a);
  };
}
/** Innlogget konto slik src/lib venter den. E-posten kommer fra Apple og er bekreftet der. */
const skyInnlogging = (env: Env) => async (request: Request) => {
  const u = await innlogget(env.DB, request);
  if (!u) return null;
  const b = await env.DB.prepare('SELECT epost FROM brukere WHERE id = ?').bind(u.id).first<any>();
  return { id: u.id, email: (b && b.epost) || '', email_confirmed_at: 'apple' };
};

async function svar(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const deler = url.pathname.split('/').filter(Boolean);
  const hLang = rensLang(request.headers.get('x-lang'));
  if (deler[0] !== 'api' || deler.length < 2 || deler.length > 4) return json({ feil: 'finnes-ikke' }, 404);
  if (Number(request.headers.get('content-length') || 0) > MAKS_BODY) return json({ feil: 'for-stor' }, 413);
  const sti = deler.slice(1).join('/');
  if (deler[1] === 'konto' && deler.length === 3 && !RUTER[sti]) return kontoRute(request, env, deler[2], hLang);
  let rute = RUTER[sti], params: Record<string, string> = {};
  if (!rute && deler[1] === 'rom') {
    const kode = deler[2].toUpperCase();
    if (!gyldigKode(kode) || (deler.length === 4 && deler[3] !== 'linje')) return feil('finnes-ikke', hLang, 404);
    if (deler.length === 4) return env.ROM.get(env.ROM.idFromName(kode)).fetch(request);
    rute = romEtt; params = { kode };
  }
  const h = rute && rute[request.method];
  if (!h) return json({ feil: 'finnes-ikke' }, 404);
  const r: Response = await h({ request, params, url });
  const ut = new Response(r.body, r);
  for (const k in CORS) ut.headers.set(k, CORS[k]);
  return ut;
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext) {
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: CORS });
    brukRpc(skyRpc(env));
    brukInnlogging(skyInnlogging(env));
    brukKodelengde(5);   // fem tegn: rommet bor hos romverten (fire tegn = nettsidens gamle rom)
    // etterpaa() i src/lib får gjøre seg ferdig etter at svaret er sendt
    return denne.run(ctx, () => svar(request, env));
  },
} satisfies ExportedHandler<Env>;
