// Kontoer hos romverten: Logg inn med Apple, og innlogginger (økter) i databasen.
// Appen får Apples id-token fra iOS og sender den hit sammen med den rå noncen. Vi sjekker signaturen mot Apples
// offentlige nøkler, at tokenen er laget for denne appen, at den ikke er utløpt og at noncen stemmer.

type Db = D1Database;
export type AppleNokkel = JsonWebKey & { kid?: string };
const APPLE = 'https://appleid.apple.com';
const naa = () => new Date().toISOString();

const b64url = (s: string) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/').padEnd(Math.ceil(s.length / 4) * 4, '=')), (c) => c.charCodeAt(0));
const hex = (b: ArrayBuffer) => Array.from(new Uint8Array(b), (x) => x.toString(16).padStart(2, '0')).join('');
const sha256 = async (s: string) => hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s)));
function lesJson(del: string): any { try { return JSON.parse(new TextDecoder().decode(b64url(del))); } catch { return null; } }

/** Sjekker Apples id-token. Gir Apples faste id for kontoen (sub), eller null hvis noe ikke stemmer. */
export async function verifiserApple(idToken: string, raaNonce: string, o: { aud: string; nokler: () => Promise<AppleNokkel[]>; tid?: number }) {
  const deler = String(idToken || '').split('.');
  if (deler.length !== 3 || !raaNonce) return null;
  const hode = lesJson(deler[0]), p = lesJson(deler[1]);
  if (!hode || !p || hode.alg !== 'RS256' || !hode.kid) return null;
  const jwk = (await o.nokler()).find((k) => k.kid === hode.kid);
  if (!jwk) return null;
  let ok = false;
  try {
    const nokkel = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
    ok = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', nokkel, b64url(deler[2]), new TextEncoder().encode(deler[0] + '.' + deler[1]));
  } catch { ok = false; }
  if (!ok) return null;
  const sek = Math.floor((o.tid ?? Date.now()) / 1000);
  const aud = Array.isArray(p.aud) ? p.aud : [p.aud];
  if (p.iss !== APPLE || !aud.includes(o.aud)) return null;
  if (typeof p.exp !== 'number' || p.exp <= sek || (typeof p.iat === 'number' && p.iat > sek + 300)) return null;
  if (typeof p.sub !== 'string' || !p.sub) return null;
  if (p.nonce !== (await sha256(raaNonce))) return null;   // Apple fikk SHA-256 av noncen, vi får den rå
  return { sub: p.sub as string, epost: typeof p.email === 'string' ? (p.email as string).toLowerCase() : null };
}

let appleNokler: { tid: number; keys: AppleNokkel[] } | null = null;
/** Apples offentlige nøkler (huskes en time). */
export async function hentAppleNokler() {
  if (appleNokler && Date.now() - appleNokler.tid < 3600_000) return appleNokler.keys;
  const r = await fetch(APPLE + '/auth/keys');
  if (!r.ok) throw new Error('Fikk ikke hentet Apples nøkler');
  const d: any = await r.json();
  appleNokler = { tid: Date.now(), keys: Array.isArray(d.keys) ? d.keys : [] };
  return appleNokler.keys;
}

/** Kontoen for en Apple-id: den som finnes, eller en ny. */
export async function appleBruker(db: Db, sub: string, epost: string | null) {
  const fra = await db.prepare('SELECT id FROM brukere WHERE apple = ?').bind(sub).first<any>();
  if (fra) return { id: fra.id as string, ny: false };
  const id = crypto.randomUUID();
  await db.prepare('INSERT INTO brukere (id, apple, epost, laget) VALUES (?, ?, ?, ?) ON CONFLICT (apple) DO NOTHING').bind(id, sub, epost, naa()).run();
  // To innlogginger samtidig: den som kom først, gjelder
  const r = await db.prepare('SELECT id FROM brukere WHERE apple = ?').bind(sub).first<any>();
  const ny = r.id === id;
  // Samme Apple-ID har hatt en konto som brukte gratiskvelden: den nye kontoen starter med den brukt
  if (ny) {
    try {
      const husket = await db.prepare('SELECT 1 AS ja FROM gratis_husk WHERE hash = ?').bind(await gratisHash(sub)).first<any>();
      if (husket) await db.prepare('INSERT INTO pluss (user_id, gratis_brukt, oppdatert) VALUES (?, 1, ?) ON CONFLICT (user_id) DO UPDATE SET gratis_brukt = 1').bind(id, naa()).run();
    } catch (e) { console.warn('Gratis-husk kunne ikke leses:', (e as Error).message); }
  }
  return { id: r.id as string, ny };
}
/** Fingeravtrykket av en Apple-id som har brukt gratiskvelden (gratis_husk). Kan ikke leses tilbake til id-en. */
const gratisHash = (sub: string) => sha256('gratis-pluss:' + sub);

/** Er kontoen stengt av eieren etter rapporter? */
export async function erStengt(db: Db, userId: string) {
  return !!(await db.prepare('SELECT 1 AS j FROM tiltak WHERE user_id = ? AND stengt = 1').bind(userId).first());
}

/** Ny innlogging. Nøkkelen vises bare her – databasen lagrer fingeravtrykket. */
export async function lagOkt(db: Db, userId: string) {
  const a = new Uint8Array(32); crypto.getRandomValues(a);
  const token = btoa(String.fromCharCode(...a)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  const t = naa();
  await db.prepare('INSERT INTO okter (hash, user_id, laget, sist) VALUES (?, ?, ?, ?)').bind(await sha256(token), userId, t, t).run();
  return token;
}
function bearer(request: Request) {
  const h = request.headers.get('authorization') || '';
  return h.startsWith('Bearer ') ? h.slice(7).trim() : '';
}
/** Hvem er innlogget? Samme svar som innloggetBruker() i src/lib/konto.ts ({ id }), eller null. */
export async function innlogget(db: Db, request: Request) {
  const token = bearer(request);
  if (token.length < 20) return null;
  const r = await db.prepare('SELECT o.user_id, o.sist, t.stengt FROM okter o LEFT JOIN tiltak t ON t.user_id = o.user_id WHERE o.hash = ?').bind(await sha256(token)).first<any>();
  if (!r || r.stengt) return null;   // en stengt konto er ikke innlogget noe sted
  // «Sist brukt» oppdateres høyst én gang i døgnet, så vanlig bruk ikke skriver til databasen
  if (r.sist < new Date(Date.now() - 864e5).toISOString()) await db.prepare('UPDATE okter SET sist = ? WHERE hash = ?').bind(naa(), await sha256(token)).run();
  return { id: r.user_id as string };
}
export async function loggUt(db: Db, request: Request) {
  const token = bearer(request);
  if (token) await db.prepare('DELETE FROM okter WHERE hash = ?').bind(await sha256(token)).run();
}
/**
 * Sletter kontoen og alt som hører til den (Apple krever at det kan gjøres i appen). Gjenger kontoen eier, slettes med.
 * Ingenting flyttes til andre kontoer:
 * - Annonser uten bud og gamle annonser slettes. En auksjon noen andre har bydd på, går sin gang: vinneren får tingen
 *   (budet er alt trukket), og selgerens andel forsvinner med kontoen.
 * - Bud kontoen har på andres auksjoner, nullstilles (auksjonen fortsetter uten bud), ellers ble den stående for alltid.
 * - Nummererte ting kontoen eide, beholder nummeret sitt uten eier, så det aldri lages på nytt.
 * - Betalinger beholdes for regnskapet, uten kobling til kontoen.
 */
export async function slettKonto(db: Db, u: string) {
  const egne = await db.prepare('SELECT id FROM gjenger WHERE eier = ?').bind(u).all<any>();
  const s: D1PreparedStatement[] = [];
  const t = new Date().toISOString();
  // Har kontoen brukt gratiskvelden, huskes det på Apple-id-ens fingeravtrykk (se appleBruker)
  const g = await db.prepare('SELECT b.apple, p.gratis_brukt FROM brukere b LEFT JOIN pluss p ON p.user_id = b.id WHERE b.id = ?').bind(u).first<any>();
  if (g && g.apple && g.gratis_brukt) s.push(db.prepare('INSERT INTO gratis_husk (hash, mnd) VALUES (?, ?) ON CONFLICT DO NOTHING').bind(await gratisHash(String(g.apple)), t.slice(0, 7)));
  s.push(db.prepare('UPDATE marked SET bud = NULL, byder = NULL, endret = ? WHERE byder = ? AND status = 0').bind(t, u));
  s.push(db.prepare("UPDATE opplag SET eier = '' WHERE eier = ?1 OR eier IN (SELECT 'm' || id FROM marked WHERE selger = ?1 AND status = 0 AND byder IS NULL)").bind(u));
  s.push(db.prepare('DELETE FROM marked WHERE selger = ? AND (status != 0 OR byder IS NULL)').bind(u));
  s.push(db.prepare('UPDATE marked SET kjoper = NULL WHERE kjoper = ?').bind(u));
  s.push(db.prepare('DELETE FROM venner WHERE a = ? OR b = ?').bind(u, u));
  s.push(db.prepare('DELETE FROM blokk WHERE a = ? OR b = ?').bind(u, u));
  // Rapportene om kontoen forsvinner med den. De kontoen selv har sendt, står igjen uten avsender.
  s.push(db.prepare('DELETE FROM rapporter WHERE om = ?').bind(u));
  s.push(db.prepare("UPDATE rapporter SET fra = '' WHERE fra = ?").bind(u));
  s.push(db.prepare('DELETE FROM tiltak WHERE user_id = ?').bind(u));
  s.push(db.prepare('DELETE FROM gaver WHERE fra = ? OR til = ?').bind(u, u));
  s.push(db.prepare('DELETE FROM bytter WHERE a = ? OR b = ?').bind(u, u));
  s.push(db.prepare('UPDATE betalinger SET user_id = NULL WHERE user_id = ?').bind(u));
  for (const tab of ['fremgang', 'kroner_sendt', 'dyr_onske', 'oppdrag', 'stempler', 'kjopt']) s.push(db.prepare(`DELETE FROM ${tab} WHERE user_id = ?`).bind(u));
  for (const g of egne.results) s.push(db.prepare('DELETE FROM gjeng_medlem WHERE gjeng_id = ?').bind(g.id), db.prepare('DELETE FROM gjeng_kvelder WHERE gjeng_id = ?').bind(g.id));
  s.push(db.prepare('DELETE FROM gjenger WHERE eier = ?').bind(u));
  s.push(db.prepare('DELETE FROM vervinger WHERE vervet = ? OR verver = ?').bind(u, u));
  for (const t of ['leilighet_besok', 'leilighet_liker']) s.push(db.prepare(`DELETE FROM ${t} WHERE eier = ? OR gjest = ?`).bind(u, u));
  for (const t of ['gjeng_medlem', 'pynt', 'pluss', 'profiler', 'rom_spilt', 'gavekode_bruk', 'kortstokker', 'kontodata', 'vervekoder', 'leilighet', 'vorskroner_dag', 'okter']) s.push(db.prepare(`DELETE FROM ${t} WHERE user_id = ?`).bind(u));
  s.push(db.prepare('DELETE FROM brukere WHERE id = ?').bind(u));
  await db.batch(s);
}
