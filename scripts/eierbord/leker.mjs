// «Lekene» i eierbordet: hvilke romleker alle kan starte (GODKJENTE_ROM i src/lib/godkjente.ts).
// Lista med navn og beskrivelse hentes fra serverens egen lekeliste (src/lib/rom.ts), slik at eierbordet viser
// akkurat de lekene som finnes. Bryteren skriver bare GODKJENTE_ROM-linja; den går ut med «Legg ut» (bare server,
// ingen TestFlight trengs – appen spør serveren hvilke leker som er sluppet).
import { readFileSync, writeFileSync, readdirSync, statSync, mkdtempSync, existsSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { dirname, join } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath, pathToFileURL } from 'node:url';

const her = dirname(fileURLToPath(import.meta.url));
const ROT = join(her, '..', '..');
const FIL = join(ROT, 'src', 'lib', 'godkjente.ts');
const ROM = join(ROT, 'src', 'lib', 'rom.ts');
const RX = /export const GODKJENTE_ROM = \[([^\]]*)\];/;

/** Id-ene i GODKJENTE_ROM, i rekkefølge */
export function godkjente(tekst = readFileSync(FIL, 'utf8')) {
  const m = tekst.match(RX);
  if (!m) throw new Error('Fant ikke GODKJENTE_ROM i src/lib/godkjente.ts.');
  return m[1].split(',').map((s) => s.trim().replace(/^'|'$/g, '')).filter(Boolean);
}
/** GODKJENTE_ROM slik den var i en tidligere versjon (for «Legg ut») */
export function godkjenteVed(sha) {
  try { return godkjente(execFileSync('git', ['show', `${sha}:src/lib/godkjente.ts`], { cwd: ROT, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] })); } catch { return null; }
}

// Serverens lekeliste: rom.ts pakkes med esbuild og kjøres her. import.meta.glob (Vite) erstattes med en enkel
// filsøker, så lekene som bygger på datafiler (som Nyhetsrunden) også kommer med.
let cache = null;
async function lekeliste() {
  const mt = statSync(ROM).mtimeMs;
  if (cache && cache.mt === mt) return cache.l;
  const { build } = await import(pathToFileURL(join(ROT, 'node_modules', 'esbuild', 'lib', 'main.js')).href);
  const ut = join(mkdtempSync(join(tmpdir(), 'eierbord-')), 'rom.mjs');
  await build({ entryPoints: [ROM], bundle: true, platform: 'node', format: 'esm', outfile: ut, logLevel: 'error',
    define: { 'import.meta.glob': 'globalThis.__eierbordGlob', 'import.meta.env': '{}' }, external: ['cloudflare:*', 'astro:*'] });
  globalThis.__eierbordGlob = (monster) => {
    const mappe = join(ROT, 'src', 'lib', dirname(monster)), slutt = monster.split('*').pop();
    if (!existsSync(mappe)) return {};
    return Object.fromEntries(readdirSync(mappe).filter((f) => f.endsWith(slutt)).map((f) => {
      const d = JSON.parse(readFileSync(join(mappe, f), 'utf8'));
      return [dirname(monster) + '/' + f, { default: d, ...d }];
    }));
  };
  const m = await import(pathToFileURL(ut).href);
  const l = m.lekeliste('no').map((x) => ({ id: x.id, navn: x.navn, om: x.om || '', pluss: !!x.pluss, pakke: String(x.id).startsWith('pakke-') }));
  cache = { mt, l };
  return l;
}
/** Navnene vi kjenner (fra siste lekeliste), for «Legg ut» */
export const navn = (id) => ((cache && cache.l.find((x) => x.id === id)) || {}).navn || id;

/** Alle romlekene, med om de er sluppet nå og om det er endret siden sist utlagt (`base`) */
export async function liste(base) {
  const l = await lekeliste(), g = godkjente(), ute = (base && godkjenteVed(base)) || g;
  const ids = new Set(l.map((x) => x.id));
  // En sluppet id som ikke står i lekelista (skal ikke skje), vises likevel så den kan slås av
  const ekstra = g.filter((id) => !ids.has(id)).map((id) => ({ id, navn: id, om: 'Står som sluppet, men finnes ikke i lekelista.', pluss: false, pakke: false }));
  return { leker: [...l, ...ekstra].map((x) => ({ ...x, pa: g.includes(x.id), ute: ute.includes(x.id) })) };
}

/** Slår en lek på eller av: { id, pa } */
export async function lagre(b) {
  const id = String(b.id || ''), pa = !!b.pa;
  const l = await lekeliste(), g = godkjente();
  if (pa && !l.some((x) => x.id === id)) return { feil: 'Fant ikke den leken.' };
  if (!pa && !g.includes(id)) return { ok: true, godkjente: g };
  const ny = pa ? (g.includes(id) ? g : [...g, id]) : g.filter((x) => x !== id);
  const tekst = readFileSync(FIL, 'utf8');
  const nyTekst = tekst.replace(RX, `export const GODKJENTE_ROM = [${ny.map((x) => `'${x}'`).join(', ')}];`);
  if (godkjente(nyTekst).join() !== ny.join()) return { feil: 'Klarte ikke å skrive lista trygt. Ingenting er endret.' };
  writeFileSync(FIL, nyTekst);
  return { ok: true, godkjente: ny };
}
