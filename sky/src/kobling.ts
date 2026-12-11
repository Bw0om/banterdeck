// Det romverten og nettsiden på Cloudflare har felles: hvor databasen og rommene bor, hvem som er innlogget,
// og kontoadressene som bare finnes her (Logg inn med Apple).
import { rensLang } from '../../src/lib/rom';
import { melding } from '../../src/lib/rommelding';
import { brukRpc } from '../../src/lib/spilt';
import { brukInnlogging, erAdminKonto } from '../../src/lib/konto';
import { brukKodelengde } from '../../src/lib/rom';
import { d1Rpc } from './db';
import { verifiserApple, hentAppleNokler, appleBruker, lagOkt, innlogget, loggUt, slettKonto } from './konto';

/** Rommene: metodene på verten (index.ts), slik de ser ut utenfra */
type Vert = { hent(): Promise<any>; lag(kode: string, data: any): Promise<boolean>; lagre(versjon: number, data: any): Promise<number | null>; fetch(request: Request): Promise<Response> };
export type Env = { ROM: { idFromName(navn: string): any; get(id: any): Vert }; DB: D1Database };

export const CORS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization, x-lang, x-leker, x-spiller, x-pollett, x-skjerm, x-tester',
  'Access-Control-Max-Age': '86400',
};
export const json = (d: unknown, status = 200) =>
  new Response(JSON.stringify(d), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', ...CORS } });
export const feil = (kode: string, lang: string, status: number) => json({ feil: kode, melding: melding(kode, rensLang(lang)) }, status);
/** Appen tokenen fra Apple må være laget for */
const APP_ID = 'no.mittvors.app';

/** /api/konto/… */
export async function kontoRute(request: Request, env: Env, hva: string, lang: string) {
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
  // Admin-knappen i appen: en egen innlogging til nettleseren, så adminsiden åpner ferdig innlogget. Tokenen ligger etter # og sendes aldri til serveren.
  if (hva === 'adminlenke' && request.method === 'POST') {
    if (!erAdminKonto(await skyInnlogging(env)(request))) return json({ feil: 'nei', melding: 'Denne kontoen har ikke tilgang.' }, 403);
    return json({ lenke: 'https://www.mittvors.no/no/statistikk/#s=' + (await lagOkt(db, u.id)) });
  }
  return json({ feil: 'finnes-ikke' }, 404);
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
  const b = await env.DB.prepare('SELECT epost, laget FROM brukere WHERE id = ?').bind(u.id).first<any>();
  return { id: u.id, email: (b && b.epost) || '', email_confirmed_at: 'apple', created_at: (b && b.laget) || '' };
};

/** src/lib kobles til Cloudflare: databasen, rommene, innloggingen og romkoder med fem tegn (fire tegn = de gamle rommene på Vercel). */
export function kobleTil(env: Env) {
  brukRpc(skyRpc(env));
  brukInnlogging(skyInnlogging(env));
  brukKodelengde(5);
}
