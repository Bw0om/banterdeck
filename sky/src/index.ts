// Romvertene til Mittvors på Cloudflare (prøve).
// Hvert rom er én liten vert (Durable Object) som holder stillingen og har en åpen linje til hver telefon.
// Spillereglene er de samme som nettsiden bruker i dag: ../../src/lib/rom.ts. Her ligger bare det som er nytt:
// lagringen og linjene.
//
// Linja (WebSocket) – alt er JSON:
//   telefon → vert   { handling: 'hei', id, pollett }          «det er meg» (polletten sendes aldri i adressen)
//                    { handling: 'bli-med', navn, lang }        ny spiller
//                    { handling: <alt annet>, … }               samme handlinger som POST /api/rom/KODE i dag
//   vert → telefon   samme svar som GET /api/rom/KODE i dag, hver gang noe endrer seg
//                    { feil, melding }                          når et trykk ikke gikk
// Ikke med i prøven: gjenger, Pluss, pynt og TV-kobling (trenger kontoer og database).
import { DurableObject } from 'cloudflare:workers';
import { nyttRom, nyKode, gyldigKode, rensNavn, rensLang, lekeliste, blimed, finnSpiller, handling, visning } from '../../src/lib/rom';
import { melding } from '../../src/lib/rommelding';

type Env = { ROM: DurableObjectNamespace<Romvert> };
type Rom = { kode: string; data: any; versjon: number };
/** Det verten husker om en linje mens den sover: hvem som er i andre enden. */
type Linje = { id: string };

const DOGN = 24 * 60 * 60 * 1000;
const json = (d: unknown, status = 200) =>
  new Response(JSON.stringify(d), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', 'Access-Control-Allow-Origin': '*' } });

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
  private async lagre(rom: Rom) { this.rom = rom; await this.ctx.storage.put('rom', rom); }

  /** Nytt rom. Gir null hvis koden er opptatt. */
  async lag(kode: string, navn: string, lek: string, modus: string, lang: string) {
    if (await this.les()) return null;
    const { vert, data } = nyttRom(navn, lek, modus, lang);
    await this.lagre({ kode, data, versjon: 1 });
    await this.ctx.storage.setAlarm(Date.now() + DOGN);   // rom forsvinner etter ett døgn
    return { id: vert.id, pollett: vert.pollett };
  }

  /** Åpner linja. Hvem det er, sier telefonen i første melding. */
  async fetch(request: Request) {
    if (request.headers.get('Upgrade') !== 'websocket') return json({ feil: 'ugyldig' }, 400);
    if (!(await this.les())) return json({ feil: 'finnes-ikke' }, 404);
    const par = new WebSocketPair();
    this.ctx.acceptWebSocket(par[1]);   // sovende linje: koster ingenting mellom trekkene
    return new Response(null, { status: 101, webSocket: par[0] });
  }

  async webSocketMessage(ws: WebSocket, raa: string | ArrayBuffer) {
    let d: any;
    try { d = JSON.parse(typeof raa === 'string' ? raa : new TextDecoder().decode(raa)); } catch { return; }
    if (!d || typeof d !== 'object') return;
    const rom = await this.les();
    if (!rom) { ws.send(JSON.stringify({ feil: 'finnes-ikke' })); return; }
    // Felt som begynner med _ settes bare av serveren (Pluss, gjeng, pynt) – aldri av telefonen
    for (const k of Object.keys(d)) if (k.startsWith('_')) delete d[k];

    if (d.handling === 'hei') {
      const meg = finnSpiller(rom.data, String(d.id || ''), String(d.pollett || ''));
      if (!meg) { ws.send(JSON.stringify({ feil: 'ikke-med' })); return; }
      ws.serializeAttachment({ id: meg.id } satisfies Linje);
      this.send(ws, rom, meg, true);
      return;
    }

    const data = structuredClone(rom.data);
    let meg: any, ny = false, svar: any;
    if (d.handling === 'bli-med') {
      const navn = rensNavn(d.navn);
      if (!navn) { ws.send(JSON.stringify({ feil: 'navn' })); return; }
      svar = blimed(data, navn, rensLang(d.lang));
      meg = svar.spiller; ny = !svar.feil;
    } else {
      const linje = ws.deserializeAttachment() as Linje | null;
      meg = linje && data.spillere.find((p: any) => p.id === linje.id);
      if (!meg) { ws.send(JSON.stringify({ feil: 'ikke-med' })); return; }
      svar = handling(data, meg, d);
    }
    // Noen feil skal likevel lagres (f.eks. at noen prøvde å bli med i et fullt rom, så verten ser det)
    if (svar && svar.feil) {
      ws.send(JSON.stringify({ feil: svar.feil, melding: melding(svar.feil, rensLang(meg ? meg.lang : d.lang), svar) }));
      if (!svar.lagre) return;
    }
    const nytt: Rom = { kode: rom.kode, data, versjon: rom.versjon + 1 };
    await this.lagre(nytt);
    if (ny && meg) {
      ws.serializeAttachment({ id: meg.id } satisfies Linje);
      ws.send(JSON.stringify({ id: meg.id, pollett: meg.pollett }));
    }
    this.kringkast(nytt);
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
    for (const ws of this.ctx.getWebSockets()) {
      const linje = ws.deserializeAttachment() as Linje | null;
      const meg = linje && rom.data.spillere.find((p: any) => p.id === linje.id);
      if (meg) this.send(ws, rom, meg, false);
    }
  }
  private send(ws: WebSocket, rom: Rom, meg: any, medLeker: boolean) {
    const ut: any = { ...visning(rom.data, rom.versjon, meg), kode: rom.kode };
    if (medLeker) ut.leker = lekeliste(rensLang(meg.lang));
    try { ws.send(JSON.stringify(ut)); } catch { /* linja er borte – telefonen kobler til på nytt */ }
  }
}

export default {
  async fetch(request: Request, env: Env) {
    const deler = new URL(request.url).pathname.split('/').filter(Boolean);
    if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers: { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'Content-Type', 'Access-Control-Allow-Methods': 'POST, GET' } });
    // POST /rom → nytt rom
    if (deler.length === 1 && deler[0] === 'rom' && request.method === 'POST') {
      let d: any;
      try { d = await request.json(); } catch { return json({ feil: 'ugyldig' }, 400); }
      const lang = rensLang(d && d.lang), navn = rensNavn(d && d.navn);
      if (!navn) return json({ feil: 'navn' }, 400);
      for (let i = 0; i < 6; i++) {
        const kode = nyKode();
        const r = await env.ROM.get(env.ROM.idFromName(kode)).lag(kode, navn, String(d.lek || '').slice(0, 30), String(d.modus || ''), lang);
        if (r) return json({ kode, ...r, lang, leker: lekeliste(lang) });
      }
      return json({ feil: 'server' }, 503);
    }
    // GET /rom/KODE/linje → åpen linje til rommet
    if (deler.length === 3 && deler[0] === 'rom' && deler[2] === 'linje') {
      const kode = deler[1].toUpperCase();
      if (!gyldigKode(kode)) return json({ feil: 'finnes-ikke' }, 404);
      return env.ROM.get(env.ROM.idFromName(kode)).fetch(request);
    }
    return json({ feil: 'finnes-ikke' }, 404);
  },
} satisfies ExportedHandler<Env>;
