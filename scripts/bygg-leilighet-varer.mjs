// Lager src/lib/leilighet-varer.js: prisene serveren trenger for å kontrollere kjøp i leiligheten (møbler, klær,
// dansetrinn, kjæledyr). De leses ut av kjernen (ios/App/App/Etasje/motor.js), så butikken i appen og kontrollen på
// serveren aldri kan være uenige. Kjør etter `node scripts/bygg-etasje.mjs` når katalogen er endret.
import { readFileSync, writeFileSync } from 'node:fs';
import vm from 'node:vm';

const ctx = vm.createContext({ console, APPDEMO: 1 });
vm.runInContext(readFileSync(new URL('../ios/App/App/Etasje/motor.js', import.meta.url), 'utf8'), ctx, { filename: 'motor.js' });
const ut = JSON.parse(vm.runInContext(`JSON.stringify({
  // [pris, sjeldenhet] – sjeldenhet 2 kan aldri kjøpes, 3 er skjult fra butikken (kan ikke kjøpes, men er ikke sjelden)
  mobler: Object.fromEntries([...Object.values(kat), ...Object.values(vkat)].map((k) => [k.id, [k.pris || 0, k.sj || 0]])),
  plagg: Object.fromEntries(Object.entries(GARD).filter(([, g]) => !g.bryter).flatMap(([slot, g]) => g.ting.map((t) => [slot + ':' + t.id, [t.pris || 0, t.sj || 0]]))),
  // pris for dansetrinn som kan kjøpes, 0 for dem alle har, -1 for dem som må låses opp
  dans: DANSER.map((d, i) => i < 2 ? 0 : d[3] ? d[3] : -1),
  // unike dyr (unik: 1) er ikke med: de kan ikke kjøpes, bare deles ut til kontoen (eid.dyr)
  dyr: Object.fromEntries(Object.entries(DYRDEF).filter(([, d]) => !d.unik).map(([id, d]) => [id, d.pris || 0])),
  utvid: UTVID, maks: ROMMAKS,
  // kolleksjonen hver ting hører til (de andre står alltid i butikken), og navnene på kolleksjonene
  kol: Object.fromEntries([...Object.values(kat), ...Object.values(vkat)].filter((k) => kollAv(k)).map((k) => [k.id, kollAv(k)])),
  kolNavn: Object.fromEntries(Object.entries(KOLL).filter(([id]) => id !== 'jungel')),
  // titlene, merkene og dansetrinnene i kjernens rekkefølge (serveren avgjør hvem som har dem, se src/lib/fremgang.js)
  titler: TITLER.map((t) => t[0]), merker: MERKER.map((m) => m[0]), dansNavn: DANSER.map((d) => d[0]),
  // navnene, så serveren kan si hva en gave eller et bytte gjelder
  navn: Object.fromEntries([...Object.values(kat), ...Object.values(vkat)].map((k) => [k.id, k.navn])),
})`, ctx));
writeFileSync(new URL('../src/lib/leilighet-varer.js', import.meta.url), '// LAGET AV scripts/bygg-leilighet-varer.mjs – ikke rediger for hånd.\nexport default ' + JSON.stringify(ut) + ';\n');
console.log('leilighet-varer.js:', Object.keys(ut.mobler).length, 'møbler,', Object.keys(ut.plagg).length, 'plagg,', ut.dans.length, 'dansetrinn,', Object.keys(ut.dyr).length, 'dyr');
