// «Legg ut» i eierbordet: viser hva som går ut, og legger det ut når eieren trykker (trykket er eierens ja).
// Gjør det samme som Claude gjør for hånd: lagrer endringene i GitHub (main), bygger og legger ut nettsiden
// (mittvors-nett) og romverten (mittvors-rom), sjekker at de svarer, og starter et TestFlight-bygg hvis eieren krysser av.
// Stopper før noe skjer hvis arbeidsmappa har annet enn kort, katalog og leker som ikke er lagret, hvis vi ikke står på main,
// eller hvis det er en ny databaseendring (den legger Claude ut for hånd).
// EIERBORD_TORRKJOR=1 eller --lokal: alt kjøres som en prøve (ingen git, ingen bygging, ingenting legges ut).
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { execFileSync, spawn } from 'node:child_process';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import * as kort from './kort.mjs';
import * as katalog from './katalog.mjs';
import * as leker from './leker.mjs';

const her = dirname(fileURLToPath(import.meta.url));
const ROT = join(her, '..', '..');
const LOGG = join(her, '.utlagt.json');
const TORR = process.env.EIERBORD_TORRKJOR === '1' || process.argv.includes('--lokal');
// Sist utlagt før knappen fantes: 7be4841b (begge workers, 14. des), siste TestFlight-bygg: e1cec1f1 (14. des 13.14)
const START_LOGG = { sha: '7be4841b', tid: '2026-12-14T15:57:00Z', testflightSha: 'e1cec1f1' };
// Filene eierbordet selv skriver (kortene, katalogen og lekene). Bare disse lagres i GitHub av knappen.
const EGNE = [/^src\/data\/decks(\.en)?\.json$/, /^src\/data\/quiz\/[\w-]+\.json$/, /^scripts\/etasje\/prototype\.html$/, /^ios\/App\/App\/Etasje\/motor\.js$/,
  /^public\/etasje\/arbeider\.js$/, /^src\/lib\/(etasje-versjon|figur-ny|leilighet-varer|leilighet)\.js$/, /^src\/lib\/godkjente\.ts$/];

const git = (...a) => execFileSync('git', a, { cwd: ROT, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] }).trim();
const gitOk = (...a) => { try { return git(...a); } catch { return null; } };
export const lesLogg = () => (existsSync(LOGG) ? { ...START_LOGG, ...JSON.parse(readFileSync(LOGG, 'utf8')) } : START_LOGG);

/** Filene som er endret i arbeidsmappa: [sti, untracked?] */
function endredeFiler() {
  // Uten trim: første linje begynner ofte med mellomrom (« M fil»)
  return execFileSync('git', ['status', '--porcelain', '-uall'], { cwd: ROT, encoding: 'utf8' }).split('\n').filter(Boolean).map((l) => [l.slice(3).replace(/^"|"$/g, '').split(' -> ').pop(), l.startsWith('??')]);
}
function sjekkMappa() {
  const egne = [], hindrer = [];
  for (const [f, ny] of endredeFiler()) {
    if (EGNE.some((r) => r.test(f)) && !ny) egne.push(f);
    else if (!ny || /^(src|sky|ios|public)\//.test(f)) hindrer.push(f);
  }
  return { egne, hindrer };
}

/** Kortene som er lagt til eller tatt bort siden `base`, per lek */
function kortEndringer(base) {
  const navn = Object.fromEntries(kort.leker().leker.map((l) => [l.id, l.navn]));
  const ut = [];
  const diff = (a, b, tekst) => {
    const telle = (l) => l.reduce((m, x) => m.set(JSON.stringify(x), (m.get(JSON.stringify(x)) || 0) + 1), new Map());
    const ta = telle(a), tb = telle(b), inn = [], bort = [];
    for (const [k, n] of tb) for (let i = 0; i < n - (ta.get(k) || 0); i++) inn.push(tekst(JSON.parse(k)));
    for (const [k, n] of ta) for (let i = 0; i < n - (tb.get(k) || 0); i++) bort.push(tekst(JSON.parse(k)));
    return { inn, bort };
  };
  const vis = (s) => (typeof s === 'string' ? s : s.t || s.q || '');
  for (const fil of ['decks.json', 'decks.en.json']) {
    const gml = JSON.parse(gitOk('show', `${base}:src/data/${fil}`) || '{}'), ny = JSON.parse(readFileSync(join(ROT, 'src', 'data', fil), 'utf8'));
    for (const slug of new Set([...Object.keys(gml), ...Object.keys(ny)])) {
      const a = (gml[slug] && gml[slug].items) || [], b = (ny[slug] && ny[slug].items) || [];
      if (!Array.isArray(a) || !Array.isArray(b)) continue;
      const d = diff(a, b, vis);
      if (d.inn.length || d.bort.length) ut.push({ lek: (navn['deck:' + slug] || slug) + (fil.includes('.en') ? ' (engelsk)' : ''), ...d });
    }
  }
  const quizFiler = new Set([...(gitOk('ls-tree', '--name-only', base, 'src/data/quiz/') || '').split('\n').filter(Boolean).map((f) => f.split('/').pop()),
    ...git('ls-files', 'src/data/quiz').split('\n').filter(Boolean).map((f) => f.split('/').pop())]);
  for (const f of quizFiler) {
    const gml = JSON.parse(gitOk('show', `${base}:src/data/quiz/${f}`) || '{"sporsmal":[]}');
    const ny = existsSync(join(ROT, 'src', 'data', 'quiz', f)) ? JSON.parse(readFileSync(join(ROT, 'src', 'data', 'quiz', f), 'utf8')) : { sporsmal: [] };
    const d = diff(gml.sporsmal, ny.sporsmal, vis);
    if (d.inn.length || d.bort.length) ut.push({ lek: 'Kategorikongen: ' + (ny.navn || gml.navn || f), ...d });
  }
  return ut;
}

/** Lekene som er sluppet eller tatt bort siden `base` */
function lekEndringer(base) {
  const for_ = leker.godkjenteVed(base) || [], na = leker.godkjente();
  return [...na.filter((id) => !for_.includes(id)).map((id) => ({ navn: leker.navn(id), pa: true })),
    ...for_.filter((id) => !na.includes(id)).map((id) => ({ navn: leker.navn(id), pa: false }))];
}

/** Hva som går ut hvis eieren trykker nå */
export function status() {
  const logg = lesLogg(), gren = git('branch', '--show-current');
  if (!TORR) gitOk('fetch', '-q', 'origin', 'main');
  const bak = Number(gitOk('rev-list', '--count', 'HEAD..origin/main') || 0), foran = Number(gitOk('rev-list', '--count', 'origin/main..HEAD') || 0);
  const { egne, hindrer } = sjekkMappa();
  const commits = (gitOk('log', '--format=%h%x09%s', `${logg.sha}..HEAD`) || '').split('\n').filter(Boolean).map((l) => { const [sha, ...m] = l.split('\t'); return { sha, tekst: m.join(' ').slice(0, 140) }; });
  const migrasjoner = (gitOk('diff', '--name-only', logg.sha, '--', 'sky/migrations') || '').split('\n').filter(Boolean)
    .concat(endredeFiler().filter(([f]) => f.startsWith('sky/migrations/')).map(([f]) => f));
  const appSiden = gitOk('diff', '--name-only', logg.testflightSha, '--', 'ios', 'capacitor.config.json') || '';
  const appEndret = !!appSiden.trim() || egne.some((f) => f.startsWith('ios/'));
  const hindringer = [];
  if (gren !== 'main') hindringer.push(`Arbeidsmappa står på grenen «${gren}», ikke main. Bytt til main i GitHub Desktop.`);
  if (hindrer.length) hindringer.push('Det ligger endringer i arbeidsmappa som ikke kommer fra eierbordet: ' + hindrer.slice(0, 6).join(', ') + (hindrer.length > 6 ? ' …' : '') + '. Lagre eller forkast dem i GitHub Desktop, eller spør Claude.');
  if (migrasjoner.length) hindringer.push('Det er en ny databaseendring (' + [...new Set(migrasjoner)].join(', ') + '). Den legger Claude ut for hånd først.');
  return {
    sist: logg, gren, bak, foran, egne, hindringer, torr: TORR,
    kort: kortEndringer(logg.sha), leker: lekEndringer(logg.sha), okonomi: katalog.okonomi(logg.sha).endringer, commits, appEndret,
    nytt: !!(egne.length || commits.length || foran),
  };
}

// ---------------- selve utleggingen ----------------
let jobb = null;
export const jobbStatus = () => jobb || { steg: [] };

function kjor(kommando, cwd = ROT) {
  if (TORR) return new Promise((ok) => setTimeout(() => ok({ kode: 0, ut: '(prøve) ' + kommando + '\nCurrent Version ID: 00000000-prove' }), 400));
  return new Promise((ok) => {
    const p = spawn(kommando, { cwd, shell: true, env: process.env });
    let ut = '';
    const ta = (d) => { ut = (ut + d).slice(-6000); };
    p.stdout.on('data', ta); p.stderr.on('data', ta);
    p.on('close', (kode) => ok({ kode, ut }));
    p.on('error', (e) => ok({ kode: 1, ut: e.message }));
  });
}
const versjon = (ut) => (ut.match(/Current Version ID: ([0-9a-f-]+)/) || [])[1] || '';
const naa = () => new Date().toLocaleString('nb-NO', { timeZone: 'Europe/Oslo', day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });

export function start(b, nokkel) {
  if (jobb && !jobb.ferdig) return { feil: 'Utleggingen er allerede i gang.' };
  const s = status();
  if (s.hindringer.length) return { feil: s.hindringer.join(' ') };
  if (!s.nytt && !b.testflight) return { feil: 'Det er ingenting nytt å legge ut.' };
  const navn = ['Sjekker at alt er klart', 'Lagrer endringene i GitHub', 'Bygger nettsiden', 'Legger ut nettsiden', 'Legger ut romverten', 'Sjekker at alt svarer'];
  if (b.testflight) navn.push('Starter TestFlight-bygget');
  jobb = { steg: navn.map((n) => ({ navn: n, status: 'venter', tekst: '' })), ferdig: false, feil: '', start: new Date().toISOString(), torr: TORR };
  kjorJobb(s, !!b.testflight, nokkel);
  return { ok: true };
}

async function kjorJobb(s, testflight, nokkel) {
  let i = -1, nett = '', rom = '', tag = '';
  const steg = async (fn) => {
    i++; const st = jobb.steg[i]; st.status = 'kjorer';
    try { const t = await fn(); st.status = t === 'hoppet' ? 'hoppet' : 'ok'; if (t && t !== 'hoppet') st.tekst = t; }
    catch (e) { st.status = 'feil'; st.tekst = e.message; throw e; }
  };
  const maa = async (kommando, cwd) => { const r = await kjor(kommando, cwd); if (r.kode !== 0) throw new Error(r.ut.split('\n').filter((l) => l.trim()).slice(-6).join('\n') || 'feilet'); return r.ut; };
  try {
    await steg(async () => {
      if (TORR) return 'Prøve: ingenting sjekkes mot GitHub.';
      if (s.bak) { const r = await kjor('git pull --ff-only -q origin main'); if (r.kode !== 0) throw new Error('GitHub har nyere endringer som ikke kan hentes automatisk. Hent dem i GitHub Desktop først.'); }
      const t = status();
      if (t.hindringer.length) throw new Error(t.hindringer.join(' '));
      return '';
    });
    await steg(async () => {
      const { egne } = TORR ? { egne: s.egne } : sjekkMappa();
      if (!egne.length && !s.foran && !TORR) return 'hoppet';
      if (egne.length) {
        await maa('git add -- ' + egne.map((f) => `"${f}"`).join(' '));
        await maa(`git commit -q -m "Eierbordet: kort, katalog og leker lagt ut ${naa()}"`);
      }
      await maa('git push -q origin main');
      return egne.length ? egne.length + ' filer lagret' : '';
    });
    await steg(async () => { await maa('npm run build:sky'); return ''; });
    await steg(async () => { nett = versjon(await maa('npx wrangler deploy -c dist/server/wrangler.json')); return nett ? 'versjon ' + nett.slice(0, 8) : ''; });
    await steg(async () => { rom = versjon(await maa('npm run deploy', join(ROT, 'sky'))); return rom ? 'versjon ' + rom.slice(0, 8) : ''; });
    await steg(async () => {
      if (TORR) return 'Prøve: ingenting sjekket.';
      const side = await fetch('https://www.mittvors.no/no/');
      if (!side.ok) throw new Error('Nettsiden svarer ' + side.status + '.');
      const api = await fetch('https://www.mittvors.no/api/admin/onsker', { headers: { 'x-admin-nokkel': nokkel } });
      if (!api.ok) throw new Error('Serveren svarer ' + api.status + ' på eierbordets egne kall.');
      return 'nettsiden og serveren svarer';
    });
    if (testflight) await steg(async () => {
      const dato = new Date().toISOString().slice(0, 10);
      const finnes = new Set((gitOk('tag', '-l', `testflight-${dato}-*`) || '').split('\n').concat((gitOk('ls-remote', '--tags', 'origin', `testflight-${dato}-*`) || '').split('\n').map((l) => l.split('refs/tags/')[1])));
      let n = 1; while (finnes.has(`testflight-${dato}-${n}`)) n++;
      tag = `testflight-${dato}-${n}`;
      await maa(`git tag ${tag}`); await maa(`git push -q origin ${tag}`);
      return tag + ' – bygget tar rundt en halvtime';
    });
    if (!TORR) writeFileSync(LOGG, JSON.stringify({ sha: git('rev-parse', '--short', 'HEAD'), tid: new Date().toISOString(), nett, rom,
      testflightSha: testflight ? git('rev-parse', '--short', 'HEAD') : lesLogg().testflightSha, ...(tag ? { testflight: tag } : {}) }, null, 1));
  } catch (e) {
    jobb.feil = e.message;
    for (const st of jobb.steg) if (st.status === 'venter') st.status = 'hoppet';
  }
  jobb.ferdig = true;
}
