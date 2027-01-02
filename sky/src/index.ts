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
//   GET/POST /api/konto/leilighet   leiligheten din: det du eier, vorskronene og rommet (serveren kontrollerer kjøpene)
//   GET/POST /api/leilighet         besøk en annens leilighet (?id=), lista over leiligheter å besøke, og liker
//   GET/POST /api/venner            venner, gaver og bytte mellom kontoer
//   POST     /api/hjem              hjemme sammen: eieren og vennene i samme leilighet utenom fest
//   GET      /api/oppdrag           dagens stempel, ukens oppdrag, stempelkortet og invitasjonene
//   GET/POST /api/marked            markedsplassen: legg ut, ta ned og kjøp ting for vorskroner
//   GET/POST /api/trygg             rapporter og blokker andre spillere
//   GET      /api/smakebit          Gjett året: lydadressen til sangen (?id= for verten, ?rom= for dem som er med over nett)
//   POST /api/konto/apple        Logg inn med Apple: { id_token, nonce } → { access_token, user: { id }, ny, brukernavn }
//   GET  /api/konto/meg          hvem er innlogget, med Pluss og pynt (Authorization: Bearer …)
//   POST /api/konto/ut           logg ut denne telefonen
//   POST /api/konto/slett        slett kontoen og alt som hører til
// Ikke med: Vipps, e-post og passord, verving, varsler i nettleseren og egne kortstokker.
import { DurableObject } from 'cloudflare:workers';
import { gyldigKode, rensLang, lekelisteFor, finnSpiller, finnVenter, visning, romFrist, romFristUte, skjermPinOk } from '../../src/lib/rom';
import { melding } from '../../src/lib/rommelding';
import * as romNytt from '../../src/pages/api/rom/index';
import * as romEtt from '../../src/pages/api/rom/[kode]';
import * as tv from '../../src/pages/api/tv';
import * as gjeng from '../../src/pages/api/gjeng/index';
import * as gjengVis from '../../src/pages/api/gjeng/vis';
import * as pynt from '../../src/pages/api/konto/pynt';
import * as brukernavn from '../../src/pages/api/konto/brukernavn';
import * as dyronske from '../../src/pages/api/konto/dyronske';
import * as plussStatus from '../../src/pages/api/pluss/status';
import * as versjon from '../../src/pages/api/versjon';
import * as plussGratis from '../../src/pages/api/pluss/gratis';
import * as plussKode from '../../src/pages/api/pluss/kode';
import * as plussApple from '../../src/pages/api/pluss/apple';
import * as stokker from '../../src/pages/api/konto/stokker';
import * as kontodata from '../../src/pages/api/konto/data';
import * as kontoSamlet from '../../src/pages/api/konto/samlet';
import * as kontoLeilighet from '../../src/pages/api/konto/leilighet';
import * as leilighet from '../../src/pages/api/leilighet';
import * as venner from '../../src/pages/api/venner';
import * as hjem from '../../src/pages/api/hjem';
import * as oppdrag from '../../src/pages/api/oppdrag';
import * as marked from '../../src/pages/api/marked';
import * as smakebit from '../../src/pages/api/smakebit';
import * as verv from '../../src/pages/api/verv/index';
import * as vervFullfor from '../../src/pages/api/verv/fullfor';
import * as statistikk from '../../src/pages/api/statistikk';
import * as adminPluss from '../../src/pages/api/admin/pluss';
import * as adminForslag from '../../src/pages/api/admin/forslag';
import * as adminOnsker from '../../src/pages/api/admin/onsker';
import * as adminUtbedre from '../../src/pages/api/admin/utbedre';
import * as adminBilde from '../../src/pages/api/admin/bilde';
import * as forslag from '../../src/pages/api/forslag';
import * as trygg from '../../src/pages/api/trygg';
import * as adminRapporter from '../../src/pages/api/admin/rapporter';
import { CORS, json, feil, kontoRute, kobleTil } from './kobling';
import { denne } from './erstatt/vercel';
import { forMange, type Vern } from './vern';

type Env = { ROM: DurableObjectNamespace<Romvert>; DB: D1Database } & Vern;
type Rom = { kode: string; data: any; versjon: number };
/** Det verten husker om en linje mens den sover: hvem som er i andre enden, og når de meldte seg. */
type Linje = { id: string; t?: number; d?: 1; s?: 1 };   // s: TV-en (ingen spiller – får skritt og «noe er nytt», og henter resten selv med PIN-en)
/** Et skritt i leiligheten: hvem som gikk, og ruta ([x, y] eller [x, y, retning]) */
type Steg = { id: string; pos: number[] };
/** Telefonene pinger hvert 25. sekund. Den som ikke har gjort det på 70 sekunder, har mistet linja. */
const BORTE_ETTER = 70_000;
/** En linje som lukkes, gir noen sekunder til å koble til igjen før figuren går ut (nettet hakker, appen bytter nett) */
const NAADE = 12_000;
/** Så ofte verten ser etter døde linjer mens noen er koblet til */
const SJEKK = 30_000;

/** Flest åpne linjer til ett rom (hver telefon har én; en som kobler til på nytt, har to et øyeblikk) */
const MAKS_LINJER = 80;

const DOGN = 24 * 60 * 60 * 1000;
const MAKS_BODY = 512 * 1024;
/** Nettsidens API-filer, på samme adresser som der */
const RUTER: Record<string, any> = {
  rom: romNytt, tv, gjeng, 'gjeng/vis': gjengVis, 'konto/pynt': pynt, 'konto/brukernavn': brukernavn, 'konto/dyronske': dyronske, 'konto/stokker': stokker, 'konto/data': kontodata, 'konto/samlet': kontoSamlet, 'konto/leilighet': kontoLeilighet, leilighet, venner, hjem, oppdrag, marked, smakebit,
  verv, 'verv/fullfor': vervFullfor, statistikk, 'admin/pluss': adminPluss, 'admin/forslag': adminForslag, 'admin/onsker': adminOnsker, 'admin/utbedre': adminUtbedre, 'admin/bilde': adminBilde, 'admin/rapporter': adminRapporter, forslag, trygg,
  versjon,
  'pluss/status': plussStatus, 'pluss/gratis': plussGratis, 'pluss/kode': plussKode, 'pluss/apple': plussApple,
};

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
    await this.ctx.storage.put('slutt', Date.now() + DOGN);
    await this.ctx.storage.setAlarm(Date.now() + DOGN);   // rom forsvinner etter ett døgn
    return true;
  }
  /** rom_lagre: ny versjon, eller null hvis noen andre rakk å endre rommet først */
  async lagre(versjon: number, data: any, steg?: Steg) {
    const r = await this.les();
    if (!r || r.versjon !== versjon) return null;
    this.rom = { kode: r.kode, data, versjon: versjon + 1 };
    await this.ctx.storage.put('rom', this.rom);
    this.kringkast(this.rom, steg && typeof steg.id === 'string' && Array.isArray(steg.pos) ? { id: steg.id, pos: steg.pos.slice(0, 3).map(Number) } : undefined);
    // En lek med skjult klokke (Seks minutter): verten vekkes når den ringer, også om alle telefonene sover
    const frist = romFrist(data);
    if (frist) await this.planlegg(frist + 50);
    return this.rom.versjon;
  }

  /** Lekens klokke har ringt: reglene kjøres her, og alle får den nye stillingen. Ellers: vekk igjen når den ringer. */
  private async klokke() {
    const rom = await this.les();
    if (!rom || !romFrist(rom.data)) return;
    const data = structuredClone(rom.data);
    if (!romFristUte(data)) { await this.planlegg(romFrist(rom.data) + 50); return; }
    this.rom = { kode: rom.kode, data, versjon: rom.versjon + 1 };
    await this.ctx.storage.put('rom', this.rom);
    this.kringkast(this.rom);
  }

  /** Åpen linje. Hvem det er, sier telefonen i første melding (polletten sendes aldri i adressen). */
  async fetch(request: Request) {
    const rom = await this.les();
    if (!rom || !Array.isArray(rom.data.spillere)) return feil('finnes-ikke', request.headers.get('x-lang') || '', 404);
    if (request.headers.get('Upgrade') !== 'websocket') return json({ feil: 'ugyldig' }, 400);
    // Et rom har noen titalls telefoner. Mange flere åpne linjer enn det er ikke en fest.
    if (this.ctx.getWebSockets().length >= MAKS_LINJER) return json({ feil: 'for-mange' }, 429);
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
    // TV-en: PIN-en fra verten i stedet for en spiller. Den får skrittene i leiligheten med en gang, og et vink når noe annet er nytt.
    if (typeof d.skjerm === 'string') {
      if (!Array.isArray(rom.data.spillere) || !skjermPinOk(rom.data, d.skjerm)) { ws.send(JSON.stringify({ feil: 'skjerm-pin' })); return; }
      ws.serializeAttachment({ id: '', s: 1 } satisfies Linje);
      ws.send(JSON.stringify({ ny: rom.versjon }));
      return;
    }
    const id = String(d.id || ''), pollett = String(d.pollett || '');
    const meg = finnSpiller(rom.data, id, pollett);
    // Den som venter på å bli sluppet inn, får også en linje – den sier bare fra at noe har skjedd
    const venter = !meg && finnVenter(rom.data, id, pollett);
    if (!meg && !venter) { ws.send(JSON.stringify({ feil: 'ikke-med', melding: melding('ikke-med', rensLang(d.lang)) })); return; }
    // d: telefonen forstår den lette skrittmeldingen (ellers får den hele rommet, som før)
    ws.serializeAttachment({ id, t: Date.now(), ...(d.d ? { d: 1 as const } : {}) } satisfies Linje);
    if (!meg) return;
    // Tilbake etter å ha falt ut: figuren kommer inn døra igjen og går dit den sto
    await this.endreBorte([], [id]);
    const naa = await this.les();
    if (naa) ws.send(JSON.stringify(this.svar(naa, meg, true)));
    await this.planlegg(Date.now() + SJEKK);
  }

  async webSocketClose(ws: WebSocket) { try { ws.close(); } catch { /* alt lukket */ } await this.lukket(ws); }
  async webSocketError(ws: WebSocket) { await this.lukket(ws); }

  /** En linje ble borte. Kobler de ikke til igjen innen NAADE, går figuren ut av festen (se alarm). */
  private async lukket(ws: WebSocket) {
    const l = ws.deserializeAttachment() as Linje | null;
    if (!l || !l.id) return;
    const liste = ((await this.ctx.storage.get<{ id: string; t: number }[]>('lukket')) || []).filter((x) => x.id !== l.id);
    liste.push({ id: l.id, t: Date.now() });
    await this.ctx.storage.put('lukket', liste.slice(-50));
    await this.planlegg(Date.now() + NAADE);
  }

  /** Når rommet forsvinner. Rom laget før dette fantes, har bare alarmen: den huskes før den flyttes. */
  private async slutt() {
    let s = await this.ctx.storage.get<number>('slutt');
    if (!s) { const a = await this.ctx.storage.getAlarm(); if (a) { s = a; await this.ctx.storage.put('slutt', s); } }
    return s || 0;
  }
  /** Vekk verten senest ved `naar` (aldri etter at rommet er over) */
  private async planlegg(naar: number) {
    const slutt = await this.slutt();
    if (!slutt) return;
    const neste = Math.min(slutt, naar), na = await this.ctx.storage.getAlarm();
    if (!na || na > neste) await this.ctx.storage.setAlarm(neste);
  }

  /** Hvem som har en levende linje: meldt seg eller pinget nylig */
  private tilstede() {
    const naa = Date.now(), paa = new Set<string>(), doede: WebSocket[] = [];
    for (const ws of this.ctx.getWebSockets()) {
      const l = ws.deserializeAttachment() as Linje | null;
      if (!l || !l.id) continue;
      const ping = this.ctx.getWebSocketAutoResponseTimestamp(ws);
      const sist = Math.max(l.t || 0, ping ? ping.getTime() : 0);
      if (naa - sist < BORTE_ETTER) paa.add(l.id); else doede.push(ws);
    }
    return { paa, doede };
  }

  /** Figurene til dem som har mistet linja, går ut av festen. Plassen deres (stua.lpos) står igjen til de er tilbake. */
  private async endreBorte(inn: string[], ut: string[]) {
    const rom = await this.les();
    if (!rom || !Array.isArray(rom.data.spillere)) return;
    const { paa } = this.tilstede(), kjent = new Set(rom.data.spillere.map((p: any) => p.id));
    const foer: string[] = Array.isArray(rom.data.borte) ? rom.data.borte : [];
    const ny = [...new Set(foer.concat(inn.filter((id) => !paa.has(id))))].filter((id) => kjent.has(id) && !ut.includes(id));
    if (ny.length === foer.length && ny.every((id) => foer.includes(id))) return;
    this.rom = { kode: rom.kode, data: { ...rom.data, borte: ny }, versjon: rom.versjon + 1 };
    await this.ctx.storage.put('rom', this.rom);
    this.kringkast(this.rom);
  }

  /** Ett døgn er gått: rommet og linjene ryddes bort. Før det: se etter linjer som er døde. */
  async alarm() {
    const slutt = await this.ctx.storage.get<number>('slutt');
    if (slutt && Date.now() < slutt - 1000) {
      await this.klokke();
      const naa = Date.now(), { doede } = this.tilstede();
      const ut = doede.map((ws) => { const l = ws.deserializeAttachment() as Linje; try { ws.close(1001, 'borte'); } catch { /* alt lukket */ } return l.id; });
      const liste = (await this.ctx.storage.get<{ id: string; t: number }[]>('lukket')) || [];
      const moden = liste.filter((x) => naa - x.t >= NAADE - 500);
      await this.ctx.storage.put('lukket', liste.filter((x) => !moden.includes(x)));
      await this.endreBorte(ut.concat(moden.map((x) => x.id)), []);
      const igjen = liste.length > moden.length;
      await this.ctx.storage.setAlarm(Math.min(slutt, naa + (igjen ? NAADE : SJEKK)));
      if (!igjen && !this.ctx.getWebSockets().length) await this.ctx.storage.setAlarm(slutt);
      const frist = romFrist((await this.les())?.data);
      if (frist) await this.planlegg(frist + 50);
      return;
    }
    for (const ws of this.ctx.getWebSockets()) { try { ws.close(1000, 'rommet er over'); } catch { /* alt lukket */ } }
    this.rom = null;
    await this.ctx.storage.deleteAll();
  }

  /** Hver telefon får sin egen visning – hemmelighetene blir på verten.
      `steg`: bare et skritt i leiligheten er nytt. Telefonene som forstår det, får skrittet og versjonen – ikke hele rommet. */
  private kringkast(rom: Rom, steg?: Steg) {
    if (!Array.isArray(rom.data.spillere)) return;   // TV-kobling
    const lett = steg ? JSON.stringify({ steg, versjon: rom.versjon, kode: rom.kode }) : '';
    for (const ws of this.ctx.getWebSockets()) {
      const linje = ws.deserializeAttachment() as Linje | null;
      if (!linje) continue;
      if (linje.s) { try { ws.send(lett || JSON.stringify({ ny: rom.versjon })); } catch { /* linja er borte */ } continue; }
      const meg = rom.data.spillere.find((p: any) => p.id === linje.id);
      if (lett && linje.d && meg) { try { ws.send(lett); } catch { /* linja er borte */ } continue; }
      // Ikke (lenger) med i rommet – venter, eller kastet ut: telefonen spør selv og får riktig beskjed
      try { ws.send(JSON.stringify(meg ? this.svar(rom, meg, false) : { feil: 'ikke-med' })); } catch { /* linja er borte – telefonen kobler til på nytt */ }
    }
  }
  private svar(rom: Rom, meg: any, medLeker: boolean) {
    const lang = rensLang(meg.lang);
    const ut: any = { ...visning(rom.data, rom.versjon, meg, lang), kode: rom.kode };
    if (medLeker) ut.leker = lekelisteFor(lang, !!rom.data.tester, rom.data.nrPrivat);
    return ut;
  }
}

async function svar(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const deler = url.pathname.split('/').filter(Boolean);
  const hLang = rensLang(request.headers.get('x-lang'));
  if (deler[0] !== 'api' || deler.length < 2 || deler.length > 4) return json({ feil: 'finnes-ikke' }, 404);
  const stopp = await forMange(request, env, deler);
  if (stopp) return stopp;
  if (Number(request.headers.get('content-length') || 0) > MAKS_BODY) return json({ feil: 'for-stor' }, 413);
  const sti = deler.slice(1).join('/');
  if (deler[1] === 'konto' && deler.length === 3 && !RUTER[sti]) return kontoRute(request, env as any, deler[2], hLang);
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
    kobleTil(env as any);
    // etterpaa() i src/lib får gjøre seg ferdig etter at svaret er sendt
    return denne.run(ctx, () => svar(request, env));
  },
} satisfies ExportedHandler<Env>;
