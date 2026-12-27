// Felles for kontoene på serveren. Innloggingen (Logg inn med Apple) og databasen bor hos Cloudflare (sky/).

export const json = (d: any, status = 200) =>
  new Response(JSON.stringify(d), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });

type Innlogging = (request: Request) => Promise<any>;
let egenInnlogging: Innlogging | null = null;
/** Cloudflare-delen (sky/) setter inn sjekken av hvem som er innlogget her. */
export function brukInnlogging(f: Innlogging | null) { egenInnlogging = f; }
/** Hvem er innlogget? */
export async function innloggetBruker(request: Request) {
  return egenInnlogging ? egenInnlogging(request) : null;
}

export const BRUKERNAVN = /^[A-Za-z0-9_.-]{3,20}$/;

/** Ting bare én konto får: eieren (Bw0om) og Ida. Kontoen står i miljøvariabelen.
    Eieren (som designer appen) har i tillegg alt som ikke er laget for én bestemt person (alt: true). */
const EKSKLUSIV: { env: string; ting: string[]; alt?: boolean }[] = [
  { env: 'EIER_KONTO', ting: ['eierkrone', 'axolotl'], alt: true },
  { env: 'IDA_KONTO', ting: ['idakrans', 'idapanda'] },
  { env: 'SONDRE_KONTO', ting: ['mainecoon'] },
];
export async function eksklusivFor(userId: string) {
  if (!userId) return [] as string[];
  const env: any = (typeof process !== 'undefined' && process.env) || {};
  const ut: string[] = [];
  for (const e of EKSKLUSIV) {
    const faste = String(env[e.env] || '').split(',').map((x) => x.trim()).filter(Boolean);
    if (faste.includes(userId)) ut.push(...e.ting);
  }
  return ut;
}
export async function erEier(userId: string) { return (await eksklusivFor(userId)).includes('eierkrone'); }
/** Pynten kontoen har låst opp, med de eksklusive tingene lagt til for eieren og Ida. */
export async function laastFor(userId: string, laast: string[]) {
  const ut = Array.isArray(laast) ? laast.slice() : [];
  (await eksklusivFor(userId)).forEach((id) => { if (!ut.includes(id)) ut.push(id); });
  return ut;
}

/** Adressene som får se statistikksiden, fra miljøvariabelen ADMIN_EPOSTER (kommaseparert). */
export function adminEposter() {
  const env: any = (typeof process !== 'undefined' && process.env) || {};
  return String(env.ADMIN_EPOSTER || '').split(',').map((x) => x.trim().toLowerCase()).filter(Boolean);
}

/** Testere ser leker som ikke er sluppet ennå (lib/godkjente.ts): admin-kontoene, og simulatorsjekken på GitHub
    som sender x-tester med den hemmelige TESTER_NOKKEL. */
/** Forespørselen har testnøkkelen (TESTER_NOKKEL) – den automatiske iPhone-sjekken, ikke en konto. */
export function harTesterNokkel(request: Request) {
  const env: any = (typeof process !== 'undefined' && process.env) || {};
  const n = String(env.TESTER_NOKKEL || '');
  return n.length >= 16 && request.headers.get('x-tester') === n;
}
export async function erTester(request: Request) {
  if (harTesterNokkel(request)) return true;
  if (!request.headers.get('authorization')) return false;
  return !!(await adminBruker(request).catch(() => null));
}

/** Konto-id-ene som er admin, fra ADMIN_BRUKERE (kommaseparert). Apple-kontoer har ofte ingen e-post, så id er sikrest. */
export function adminIder() {
  const env: any = (typeof process !== 'undefined' && process.env) || {};
  return String(env.ADMIN_BRUKERE || '').split(',').map((x) => x.trim()).filter(Boolean);
}
/** Er denne kontoen admin: id i ADMIN_BRUKERE, eller bekreftet e-post i ADMIN_EPOSTER */
export function erAdminKonto(u: any) {
  if (!u) return false;
  if (adminIder().includes(String(u.id || ''))) return true;
  // E-posten må være bekreftet, så ingen kan registrere seg med en admin-adresse de ikke eier
  return adminEposter().includes(String(u.email || '').toLowerCase()) && !!(u.email_confirmed_at || u.confirmed_at);
}

/** Eierbordet på eierens PC har ingen innlogging: den sender x-admin-nokkel med den hemmelige ADMIN_NOKKEL. */
export function harAdminNokkel(request: Request) {
  const env: any = (typeof process !== 'undefined' && process.env) || {};
  const n = String(env.ADMIN_NOKKEL || '');
  return n.length >= 32 && request.headers.get('x-admin-nokkel') === n;
}

/** Innlogget admin-konto (ADMIN_BRUKERE eller ADMIN_EPOSTER), ellers null. Eierbordet med ADMIN_NOKKEL gjelder også. */
export async function adminBruker(request: Request) {
  if (harAdminNokkel(request)) return { id: 'eierbordet' } as any;
  const u = await innloggetBruker(request);
  return erAdminKonto(u) ? u : null;
}
