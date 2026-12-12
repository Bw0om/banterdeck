// Lekelista og lekesidene som iPhone-appen har med seg: ios/App/App/Leker/leker.json + bildene som PNG.
// Appen leser fila når Leker-fanen åpnes (LekeData.swift), så lista og lekesidene vises uten nettsiden.
// Innholdet bygges av det samme som nettsiden bruker (src/lib/lekedata.ts → content.json, niva, plussleker, romlenke),
// og bildene er de samme SVG-ene (public/illustrasjoner) – tegnet som PNG, for iPhonen tegner ikke SVG selv.
//
// Kjør fra prosjektmappa når en lek, en regel eller et bilde er endret:  node scripts/bygg-leker.mjs
import { createServer } from 'vite';
import sharp from 'sharp';
import { readFileSync, writeFileSync, mkdirSync, existsSync, readdirSync, rmSync, statSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROT = join(dirname(fileURLToPath(import.meta.url)), '..');
const UT = join(ROT, 'ios', 'App', 'App', 'Leker');
const BREDDE = 720;   // toppbildet på lekesiden er det største: 360 pt bredt på en stor telefon

// Lenkene skal være de appen har sider for (content.ts: sider som lages på serveren er ikke med i app-pakken)
process.env.MV_APP = '1';
// Vite leser TypeScript-filene (og import.meta.glob i illustrasjon.ts) akkurat som når nettsiden bygges
const vite = await createServer({ root: ROT, configFile: false, appType: 'custom', logLevel: 'error', server: { middlewareMode: true, hmr: false, watch: null }, optimizeDeps: { noDiscovery: true, include: [] } });
let D, I, P;
try {
  D = await vite.ssrLoadModule('/src/lib/lekedata.ts');
  I = await vite.ssrLoadModule('/src/lib/illustrasjon.ts');
  P = await vite.ssrLoadModule('/src/lib/i18n.ts');
} finally { await vite.close(); }

/** «/illustrasjoner/lek/gris.svg» → «lek-gris», «/illustrasjoner/kort.svg» → «motiv-kort» */
const bildeNavn = (sti) => { const m = sti.match(/^\/illustrasjoner\/(lek\/)?([a-z0-9-]+)\.svg$/); return m ? (m[1] ? 'lek-' : 'motiv-') + m[2] : ''; };
const bilder = new Map();   // navn → fila
function bildeFor(g) {
  const sti = I.illustrasjon(g), navn = bildeNavn(sti), fil = join(ROT, 'public', sti);
  if (!navn || !existsSync(fil)) return '';
  bilder.set(navn, fil);
  return navn;
}

// Regelsidene som er med i appen (romlekene er alltid med). Alt annet er ute (se plans/leker-arkiv.md).
const MED = new Set([
  // «Uten rom» er tatt ut av appen (eier, 12. des 2026): lekene kommer tilbake én og én som romleker.
  // Rygg mot rygg står under Regler som inspirasjon.
  'rygg-mot-rygg',
  // Regler: klassikerne
  'beer-pong', 'flip-cup', 'rage-cage', 'flunkyball', 'chandelier', 'buffalo', 'mynt-i-glasset', 'thunderstruck',
]);

// Står under Regler i appen (som inspirasjon), selv om nettsiden har dem som telefonlek
const BARE_REGLER = new Set(['rygg-mot-rygg']);

const ut = {};
for (const lang of ['no', 'en']) {
  const { rom, app, regler } = D.lekeliste(lang);
  // Appen har fokus på rommet (eier, 12. des 2026): romlekene er alltid med, og av resten bare de som står i MED.
  // Lekene som er tatt ut, finnes fortsatt på nettsiden – hele lista står i plans/leker-arkiv.md.
  const UTE = new Set([...rom, ...app, ...regler].filter((x) => x.niva !== 'rom' && !MED.has(x.slug)).map((x) => x.slug));
  const uteHref = new Set([...rom, ...app, ...regler].filter((x) => UTE.has(x.slug)).map((x) => x.href));
  const alle = [...rom, ...app, ...regler].filter((x) => !UTE.has(x.slug));
  const medHref = new Map(alle.map((x) => [x.href, x]));
  // Kategorikongen (romleken «quiz») har ingen lekeside: lekvelgeren i festen låner bildet til Kategorier
  const kat = [...rom, ...app, ...regler].find((x) => x.slug === 'kategorier'); if (kat) bildeFor(kat.g);
  // Leker med egen side på nettet (ikke den vanlige regelsiden) åpnes fortsatt der
  const vanlig = (x) => x.href === P.path(lang, `/drinking-games/${x.slug}`);
  const sider = {};
  for (const x of alle) {
    if (!vanlig(x)) continue;
    const { skjerm, ...s } = D.lekeside(x.g, lang);
    const lenket = (l) => { const y = medHref.get(l.href); return { ...l, slug: y && vanlig(y) ? y.slug : '', bilde: y ? bildeFor(y.g) : '' }; };
    sider[x.slug] = { ...s, href: x.href, bilde: bildeFor(x.g), romLek: s.iRom ? D.romLek(x.slug) : '', forslag: s.forslag.filter((l) => !uteHref.has(l.href)).map(lenket), flere: s.flere.filter((l) => !uteHref.has(l.href)).map(lenket) };
  }
  ut[lang] = {
    tekst: D.lekerTekst(lang),
    leker: alle.map((x) => ({ slug: x.slug, href: x.href, side: vanlig(x), navn: x.navn, niva: BARE_REGLER.has(x.slug) ? 'regler' : x.niva, min: x.min, maks: x.maks, pl: x.pl,
      gruppe: x.gruppeNavn, utstyr: x.utstyr, q: x.q, pluss: x.pluss, bilde: bildeFor(x.g) })),
    sider,
  };
}

mkdirSync(UT, { recursive: true });
for (const f of readdirSync(UT)) if (f.endsWith('.png')) rmSync(join(UT, f));
let bildeBytes = 0;
for (const [navn, fil] of [...bilder].sort()) {
  const svg = readFileSync(fil);
  const m = svg.toString('utf8').match(/viewBox="[\d.]+[\s,]+[\d.]+[\s,]+([\d.]+)[\s,]+([\d.]+)"/);
  const [w, h] = m ? [Number(m[1]), Number(m[2])] : [240, 126];
  const png = await sharp(svg, { density: Math.ceil(72 * BREDDE / w) }).resize(BREDDE, Math.round(BREDDE * h / w)).png({ palette: true, compressionLevel: 9, effort: 10 }).toBuffer();
  writeFileSync(join(UT, navn + '.png'), png);
  bildeBytes += png.length;
}
const json = JSON.stringify(ut);
writeFileSync(join(UT, 'leker.json'), json + '\n');

const kb = (n) => (n / 1024).toFixed(0) + ' kB';
console.log(`Leker/leker.json: ${ut.no.leker.length} leker på norsk, ${ut.en.leker.length} på engelsk (${kb(statSync(join(UT, 'leker.json')).size)})`);
console.log(`Leker/*.png: ${bilder.size} bilder (${kb(bildeBytes)})`);
const nett = ut.no.leker.filter((l) => !l.side).map((l) => l.slug);
if (nett.length) console.log('Åpnes fortsatt på nettsiden (egen side): ' + nett.join(', '));
