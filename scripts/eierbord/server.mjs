// Eierbordet: eierens egen side for innboksen og ønskelista, som bare kjører på eierens PC.
// Start: dobbeltklikk Eierbordet.cmd i samme mappe (eller: node scripts/eierbord/server.mjs).
// Siden snakker med serveren gjennom denne lille tjeneren, som legger på admin-nøkkelen (ADMIN_NOKKEL på serveren).
// Nøkkelen ligger i scripts/eierbord/.nokkel – den sjekkes aldri inn (se .gitignore) og vises aldri i nettleseren.
// --lokal: snakker med den lokale testserveren (wrangler dev på port 8807) i stedet for mittvors.no.
import http from 'node:http';
import { readFileSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { exec } from 'node:child_process';

const her = dirname(fileURLToPath(import.meta.url));
const lokal = process.argv.includes('--lokal');
const SERVER = lokal ? 'http://127.0.0.1:8807' : 'https://www.mittvors.no';
const PORT = 4747;
const nokkelFil = join(her, lokal ? '.nokkel-lokal' : '.nokkel');
const NOKKEL = (process.env.EIERBORD_NOKKEL || (existsSync(nokkelFil) ? readFileSync(nokkelFil, 'utf8') : '')).trim();
if (!NOKKEL) {
  console.log('Fant ikke admin-nøkkelen. Den skal ligge i ' + nokkelFil);
  process.exit(1);
}
// Bare disse adressene slippes videre til serveren
const TILLATT = new Set(['forslag', 'onsker', 'bilde']);

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  // Bare denne maskinen: siden og nøkkelen skal aldri nås fra nettverket
  if (req.socket.remoteAddress !== '127.0.0.1' && req.socket.remoteAddress !== '::1' && req.socket.remoteAddress !== '::ffff:127.0.0.1') {
    res.writeHead(403); return res.end();
  }
  if (url.pathname === '/' || url.pathname === '/index.html') {
    res.writeHead(200, { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store' });
    return res.end(readFileSync(join(her, 'index.html')));
  }
  const m = url.pathname.match(/^\/api\/([a-z]+)$/);
  if (!m || !TILLATT.has(m[1])) { res.writeHead(404); return res.end(); }
  let kropp = '';
  for await (const bit of req) kropp += bit;
  try {
    const svar = await fetch(SERVER + '/api/admin/' + m[1] + url.search, {
      method: req.method,
      headers: { 'content-type': 'application/json', 'x-admin-nokkel': NOKKEL, 'x-lang': 'no' },
      body: req.method === 'POST' ? kropp : undefined,
    });
    res.writeHead(svar.status, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
    res.end(await svar.text());
  } catch {
    res.writeHead(502, { 'content-type': 'application/json; charset=utf-8' });
    res.end(JSON.stringify({ feil: 'nett', melding: 'Fikk ikke kontakt med serveren. Er du på nett?' }));
  }
});

server.listen(PORT, '127.0.0.1', () => {
  const adr = 'http://localhost:' + PORT;
  console.log('Eierbordet kjører på ' + adr + (lokal ? ' (lokal testserver)' : '') + '. Lukk dette vinduet for å stoppe det.');
  if (!process.argv.includes('--ikke-apne')) exec((process.platform === 'win32' ? 'start "" ' : 'open ') + adr);
});
server.on('error', (e) => {
  if (e.code === 'EADDRINUSE') {
    console.log('Eierbordet kjører allerede. Åpner det.');
    exec((process.platform === 'win32' ? 'start "" ' : 'open ') + 'http://localhost:' + PORT);
  } else console.log('Feil: ' + e.message);
});
