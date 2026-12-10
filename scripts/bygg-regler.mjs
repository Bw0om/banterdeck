// Lager ios/App/App/ReglerData.swift av REGLER-tabellen i src/klient/rom.js, så appen viser «Slik spiller dere»
// uten å ha nettsiden i seg. Kjør `node scripts/bygg-regler.mjs` når en regel endres.
import { readFileSync, writeFileSync } from 'node:fs';

const kilde = readFileSync(new URL('../src/klient/rom.js', import.meta.url), 'utf8');
const start = kilde.indexOf('var REGLER = {');
const slutt = kilde.indexOf('\n  };', start);
if (start < 0 || slutt < 0) throw new Error('Fant ikke REGLER i rom.js');
// Tabellen er bare tekst: { nøkkel: [[norsk, engelsk], …] }
const REGLER = new Function('return ' + kilde.slice(start + 'var REGLER = '.length, slutt + 4))();

const s = (x) => JSON.stringify(String(x)).replace(/\\u([0-9a-f]{4})/gi, '\\u{$1}');
const linjer = Object.keys(REGLER).map((k) => {
  for (const par of REGLER[k]) if (!Array.isArray(par) || par.length !== 2) throw new Error('Uventet form på ' + k);
  return `        ${s(k)}: [${REGLER[k].map((par) => `[${s(par[0])}, ${s(par[1])}]`).join(', ')}],`;
});
const ut = `// LAGET AV scripts/bygg-regler.mjs – ikke rediger for hånd. Kilden er REGLER i src/klient/rom.js.
enum ReglerData {
    /// Lekens nøkkel (Regler.nokkel) → stegene, hvert som [norsk, engelsk]
    static let regler: [String: [[String]]] = [
${linjer.join('\n')}
    ]
}
`;
writeFileSync(new URL('../ios/App/App/ReglerData.swift', import.meta.url), ut);
console.log('ReglerData.swift skrevet:', linjer.length, 'leker');
