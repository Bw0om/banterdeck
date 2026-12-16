// Gjett året: lagrer Apples lydadresse (30 sek smakebit) for hver sang i src/data/smakebiter.json.
// Serveren spør Apple først, men Apple avviser ofte spørsmål fra serveren vår (delte Cloudflare-adresser). Da brukes lista her.
// Kjøres når låtlista endres, etter hent-smakebiter.mjs:  node scripts/hent-lydadresser.mjs
// Apple tar mange spor i ett oppslag, så hele lista går på noen få spørsmål.
import fs from 'node:fs';

const UT = 'src/data/smakebit-lyd.json', FORAN = 'https://audio-ssl.itunes.apple.com/itunes-assets/';
const ider = [...new Set(Object.values(JSON.parse(fs.readFileSync('src/data/smakebiter.json', 'utf8'))).filter(Boolean).map((x) => x.id))];
const ut = {};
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
  for (const x of res) if (x.trackId && typeof x.previewUrl === 'string' && x.previewUrl.startsWith(FORAN)) ut[x.trackId] = x.previewUrl.slice(FORAN.length);
  await vent(3100);
}
const mangler = ider.filter((id) => !ut[id]);
// Bare stien etter FORAN lagres, så fila blir mindre
fs.writeFileSync(UT, '{\n' + Object.entries(ut).map(([k, v]) => JSON.stringify(k) + ':' + JSON.stringify(v)).join(',\n') + '\n}\n');
console.log(Object.keys(ut).length, 'av', ider.length, 'sanger har lyd', mangler.length ? '– uten lyd: ' + mangler.join(' ') : '');
