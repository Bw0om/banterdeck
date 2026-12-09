// Bygger nettsiden for Cloudflare (se astro.config.mjs og sky/nett.jsonc). Vanlig «npm run build» er fortsatt Vercel.
import { spawnSync } from 'node:child_process';
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
const r = spawnSync('npx', ['astro', 'build'], { stdio: 'inherit', shell: true, env: { ...process.env, MV_SKY: '1' } });
if (r.status) process.exit(r.status);

/** Legger linjer til en fil Cloudflare leser (beholder det byggingen allerede har skrevet der). */
function leggTil(fil, linjer) {
  const fra = existsSync(fil) ? readFileSync(fil, 'utf8').trimEnd() + '\n' : '';
  writeFileSync(fil, fra + linjer.join('\n') + '\n');
}

// Videresendingene fra vercel.json, så gamle adresser virker som før. Cloudflare leser dem fra _redirects.
// Bare de enkle (fast adresse → fast adresse) kan stå der. Romkoden rett etter skråstreken (mittvors.no/AB12)
// tas i sky/src/nett.ts. De andre domenene (banterdeck.com m.fl.) må få egne regler hos Cloudflare når de flyttes.
const v = JSON.parse(readFileSync('vercel.json', 'utf8'));
const videre = v.redirects.filter((x) => !x.has && !/[:*(]/.test(x.source)).map((x) => `${x.source} ${x.destination} ${x.permanent ? 301 : 302}`);
videre.push('/ /no/ 302');   // forsiden er den norske
leggTil('dist/client/_redirects', videre);
console.log(`[bygg-sky] ${videre.length} videresendinger skrevet til dist/client/_redirects`);

// Appen åpner lenker til mittvors.no selv – da må denne fila leveres som JSON
leggTil('dist/client/_headers', ['/.well-known/apple-app-site-association', '  Content-Type: application/json', '  Cache-Control: public, max-age=3600']);
