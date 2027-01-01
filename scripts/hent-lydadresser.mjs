// Gjett året og Drikke-bingo: lagrer Apples lydadresse (30 sek smakebit) for hver sang i src/data/smakebiter.json.
// Serveren spør Apple først, men Apple avviser ofte spørsmål fra serveren vår (delte Cloudflare-adresser). Da brukes lista her.
// Skriver også src/data/smakebit-sjanger.json: sjangeren for sangen, samlet i bøtter (kategoriene i Drikke-bingo og Gjett året).
// Sjangeren er vår egen der vi har satt en (src/data/smakebit-egensjanger.json), ellers Apples.
// Kjøres når låtlista endres, etter hent-smakebiter.mjs:  node scripts/hent-lydadresser.mjs
// Apple tar mange spor i ett oppslag, så hele lista går på noen få spørsmål.
import fs from 'node:fs';

const UT = 'src/data/smakebit-lyd.json', FORAN = 'https://audio-ssl.itunes.apple.com/itunes-assets/';
const SMAKEBITER = JSON.parse(fs.readFileSync('src/data/smakebiter.json', 'utf8'));
const ider = [...new Set(Object.values(SMAKEBITER).filter(Boolean).map((x) => x.id))];
const ut = {}, sjanger = {};
// Apples sjangernavn → våre kategorier. Det som ikke passer noe sted, er bare med når alle sjangre er valgt.
// country, latin og reggae lå før i «annet». De har egne bøtter nå, så verten kan velge dem når rom.ts får dem i sjangerlista.
const BOTTE = [['latin', /latin|pop in spanish|reggaeton|urbano|salsa|brazilian/i], ['reggae', /reggae|dancehall/i], ['country', /country|americana|bluegrass/i], ['hiphop', /hip-hop|rap|afrobeats/i], ['dans', /dance|electronic|house|techno/i], ['soul', /r&b|soul|funk|disco/i], ['rock', /rock|alternative|metal|punk|britpop|new wave/i], ['pop', /pop/i]];
// Vår egen sjanger går foran Apples (Apple kaller ABBA, Bee Gees og Run-DMC-samlinger «Pop»). Finere merker slås sammen her:
// bytt f.eks. metal: 'rock' til metal: 'metal' den dagen rom.ts har en egen kategori for det.
const FINERE = { metal: 'rock', indie: 'rock', disco: 'soul' };
const EGNE = JSON.parse(fs.readFileSync('src/data/smakebit-egensjanger.json', 'utf8')).sjanger;
const vent = (ms) => new Promise((r) => setTimeout(r, ms));
for (let i = 0; i < ider.length; i += 150) {
  const del = ider.slice(i, i + 150);
  let res = null;
  for (let forsok = 0; forsok < 4 && !res; forsok++) {
    const r = await fetch('https://itunes.apple.com/lookup?country=NO&id=' + del.join(',')).catch(() => null);
    if (r && r.ok) res = (await r.json()).results || [];
    else await vent(30000);
  }
  if (!res) { console.log('GA OPP ved', i); process.exit(1); }
  for (const x of res) if (x.trackId && typeof x.previewUrl === 'string' && x.previewUrl.startsWith(FORAN)) {
    ut[x.trackId] = x.previewUrl.slice(FORAN.length);
    const b = BOTTE.find((y) => y[1].test(x.primaryGenreName || ''));
    sjanger[x.trackId] = b ? b[0] : 'annet';   // alle med lyd står her: rom.ts bruker lista til å vite hvilke sanger som kan spilles
  }
  await vent(3100);
}
const mangler = ider.filter((id) => !ut[id]);
// Bare stien etter FORAN lagres, så fila blir mindre
fs.writeFileSync(UT, '{\n' + Object.entries(ut).map(([k, v]) => JSON.stringify(k) + ':' + JSON.stringify(v)).join(',\n') + '\n}\n');
for (const [nokkel, g] of Object.entries(EGNE)) { const sm = SMAKEBITER[nokkel]; if (sm && sjanger[sm.id]) sjanger[sm.id] = FINERE[g] || g; }
fs.writeFileSync('src/data/smakebit-sjanger.json', JSON.stringify(sjanger).replace(/,/g, ',\n') + '\n');
console.log(Object.keys(ut).length, 'av', ider.length, 'sanger har lyd', mangler.length ? '– uten lyd: ' + mangler.join(' ') : '');
