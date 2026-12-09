// Prøver Apple-sjekken (med en egen testnøkkel – Apples ekte nøkler brukes bare i skyen) og innloggingene i den lokale testdatabasen.
import { getPlatformProxy } from 'wrangler';
import { verifiserApple, appleBruker, lagOkt, innlogget, loggUt, slettKonto } from './src/konto.ts';
import { d1Rpc } from './src/db.ts';
let feilet = 0;
const sjekk = (navn, ok, info) => { if (!ok) feilet++; console.log((ok ? 'OK   ' : 'FEIL ') + navn + (!ok && info !== undefined ? ' – ' + JSON.stringify(info) : '')); };
const b64 = (b) => Buffer.from(b).toString('base64url');
const sha = async (s) => Buffer.from(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s))).toString('hex');
const par = await crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']);
const annet = await crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']);
const jwk = { ...(await crypto.subtle.exportKey('jwk', par.publicKey)), kid: 'test1' };
const nokler = async () => [jwk];
const AUD = 'no.mittvors.app', nonce = 'raa-nonce-123', sek = Math.floor(Date.now() / 1000);
async function token(p = {}, hode = {}, nokkel = par.privateKey) {
  const h = b64(JSON.stringify({ alg: 'RS256', kid: 'test1', ...hode }));
  const kropp = b64(JSON.stringify({ iss: 'https://appleid.apple.com', aud: AUD, exp: sek + 600, iat: sek, sub: 'apple-sub-1', nonce: await sha(nonce), email: 'Skjult@privaterelay.appleid.com', ...p }));
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', nokkel, new TextEncoder().encode(h + '.' + kropp));
  return h + '.' + kropp + '.' + b64(sig);
}
const v = (t, n = nonce) => verifiserApple(t, n, { aud: AUD, nokler });
let x = await v(await token());
sjekk('gyldig token godtas', x && x.sub === 'apple-sub-1' && x.epost === 'skjult@privaterelay.appleid.com', x);
sjekk('laget for en annen app avvises', (await v(await token({ aud: 'no.annen.app' }))) === null);
sjekk('feil utsteder avvises', (await v(await token({ iss: 'https://ond.example' }))) === null);
sjekk('utløpt avvises', (await v(await token({ exp: sek - 10 }))) === null);
sjekk('feil nonce avvises', (await v(await token(), 'en-annen-nonce')) === null);
sjekk('uten nonce avvises', (await v(await token(), '')) === null);
sjekk('signert med en annen nøkkel avvises', (await v(await token({}, {}, annet.privateKey))) === null);
sjekk('ukjent nøkkel-id avvises', (await v(await token({}, { kid: 'ukjent' }))) === null);
const [h, k, s] = (await token()).split('.');
const fusk = b64(JSON.stringify({ ...JSON.parse(Buffer.from(k, 'base64url')), sub: 'en-annen' }));
sjekk('endret innhold avvises', (await v(h + '.' + fusk + '.' + s)) === null);
sjekk('«alg: none» avvises', (await v(b64(JSON.stringify({ alg: 'none', kid: 'test1' })) + '.' + k + '.')) === null);
sjekk('tull avvises', (await v('ikke-en-token')) === null);

const p = await getPlatformProxy(); const db = p.env.DB; const rpc = d1Rpc(db);
const sub = 'apple-' + crypto.randomUUID();
const b1 = await appleBruker(db, sub, null), b2 = await appleBruker(db, sub, null);
sjekk('første innlogging lager kontoen, neste finner den', b1.ny === true && b2.ny === false && b1.id === b2.id);
const t = await lagOkt(db, b1.id);
const medToken = (tok) => new Request('https://x/', { headers: tok ? { authorization: 'Bearer ' + tok } : {} });
sjekk('innlogget med nøkkelen', (await innlogget(db, medToken(t)))?.id === b1.id);
sjekk('uten eller med feil nøkkel: ikke innlogget', (await innlogget(db, medToken(''))) === null && (await innlogget(db, medToken(t.slice(0, -2) + 'xx'))) === null);
sjekk('databasen har ikke selve nøkkelen', !(await db.prepare('SELECT 1 FROM okter WHERE hash = ?').bind(t).first()));
const t2 = await lagOkt(db, b1.id);
await loggUt(db, medToken(t));
sjekk('logg ut gjelder bare den telefonen', (await innlogget(db, medToken(t))) === null && (await innlogget(db, medToken(t2)))?.id === b1.id);
await rpc('pynt_laas_opp', { p_user: b1.id, p_ider: ['hatt'] }); await rpc('pluss_gi', { p_user: b1.id, p_dager: 1 });
const g = await rpc('gjeng_lag', { p_user: b1.id, p_navn: 'Slettes' });
await slettKonto(db, b1.id);
sjekk('slett konto: innlogging, pynt, Pluss og egne gjenger er borte', (await innlogget(db, medToken(t2))) === null && (await rpc('pynt_hent', { p_user: b1.id })).laast.length === 0
  && (await rpc('pluss_status', { p_user: b1.id })).aktiv === false && (await rpc('gjeng_hent', { p_kode: g.kode })) === null && (await appleBruker(db, sub, null)).ny === true);
console.log(feilet ? feilet + ' FEILET' : 'Alt gikk.');
await p.dispose();
process.exit(feilet ? 1 : 0);
