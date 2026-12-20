// Finner Apple-sporet (30 sek smakebit) til hver låt i src/data/bingo.json, til romleken Gjett året.
// Lagrer bare spor-id og lenka til Apple Music; selve lydadressen hentes fersk av telefonen/TV-en når sangen spilles.
// Kjøres på nytt når låtlista endres: node scripts/hent-smakebiter.mjs   (ca. 20 oppslag i minuttet er grensa hos Apple)
import fs from 'node:fs';

const UT = 'src/data/smakebiter.json';
const eras = JSON.parse(fs.readFileSync('src/data/bingo.json', 'utf8')).eras;
const ut = fs.existsSync(UT) ? JSON.parse(fs.readFileSync(UT, 'utf8')) : {};
const norm = (s) => s.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/&/g, 'and').replace(/\(.*?\)|\[.*?\]/g, ' ').replace(/[^a-z0-9]+/g, ' ').trim();
const STOY = /\b(live|karaoke|tribute|instrumental|remix|cover|re-?recorded|acoustic|demo|medley|edit)\b/i;
const vent = (ms) => new Promise((r) => setTimeout(r, ms));

async function sok(artist, tittel) {
  const u = 'https://itunes.apple.com/search?media=music&entity=song&limit=15&country=NO&term=' + encodeURIComponent(artist + ' ' + tittel);
  for (let forsok = 0; forsok < 4; forsok++) {
    const r = await fetch(u).catch(() => null);
    if (r && r.ok) return (await r.json()).results || [];
    await vent(60000);
  }
  return null;
}

// Temalistene (Eurovision osv.) ligger i en egen fil, så de ikke havner på den gamle bingosiden
const ekstra = JSON.parse(fs.readFileSync('src/data/smakebit-ekstra.json', 'utf8')).lister;
const alle = eras.flatMap((e) => e.songs).concat(ekstra.flatMap((e) => e.songs));
let nye = 0, bom = 0;
for (const [helArtist, tittel] of alle) {
  const nokkel = helArtist + '|' + tittel;
  if (ut[nokkel]) continue;
  // Søk på hovedartisten: «Drake ft. Wizkid & Kyla» står som «Drake» hos Apple
  const artist = helArtist.split(/ ft\. |, | & /)[0];
  const res = await sok(artist, tittel);
  if (!res) { console.log('GA OPP', nokkel); break; }
  const a = norm(artist).split(' ')[0] === 'the' ? norm(artist).slice(4) : norm(artist), t = norm(tittel);
  const treff = res.filter((x) => x.previewUrl && x.trackId && norm(x.artistName).includes(a.split(' and ')[0]) && (norm(x.trackName) === t || norm(x.trackName).startsWith(t + ' ')));
  const valgt = treff.find((x) => norm(x.trackName) === t && !STOY.test(x.trackName) && !STOY.test(x.collectionName || '')) || treff.find((x) => !STOY.test(x.trackName)) || null;
  ut[nokkel] = valgt ? { id: valgt.trackId, url: (valgt.trackViewUrl || '').replace(/&uo=\d+$/, '') } : null;
  if (!valgt) { bom++; console.log('ingen treff:', nokkel); }
  nye++;
  if (nye % 10 === 0) fs.writeFileSync(UT, JSON.stringify(ut, null, 0).replace(/("[^"]+\|[^"]+":)/g, '\n$1') + '\n');
  await vent(3100);
}
fs.writeFileSync(UT, JSON.stringify(ut, null, 0).replace(/("[^"]+\|[^"]+":)/g, '\n$1') + '\n');
const med = Object.values(ut).filter(Boolean).length;
console.log(`ferdig: ${med} av ${Object.keys(ut).length} låter har smakebit (${bom} nye uten treff)`);
