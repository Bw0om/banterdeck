// Lager ios/App/App/HodeData.swift av hodetabellene i src/klient/stua.js, så appen tegner de samme hodene som
// nettsiden uten å ha nettsiden i seg. Kjør `node scripts/bygg-figur.mjs` når et hode, en frisyre eller en farge endres.
import { writeFileSync } from 'node:fs';
import { HODE_DATA as H, utseende, hodeHtml } from '../src/klient/stua.js';

const s = (x) => JSON.stringify(String(x)).replace(/\\u([0-9a-f]{4})/gi, '\\u{$1}');
const ordbok = (o) => '[' + (Object.keys(o).length ? Object.keys(o).map((k) => `\n        ${s(k)}: ${s(o[k])},`).join('') + '\n    ]' : ':]');
const liste = (l) => '[' + l.map(s).join(', ') + ']';
// Aliasene i hodeHtml (frisyrer som deler tegning på hodet)
const ALIAS = { sidebena: 'kort', quiff: 'kort', hanekam: 'kort', midtskill: 'kort', undercut: 'kort', mullet: 'lang', pannelugg: 'lang', langrett: 'lang', fletter: 'lang', tuer: 'bolle', afro: 'krus', langkrus: 'krus' };
// Fasit til selvtesten i appen: ser Swift-utgaven av utseende() likt på de samme id-ene?
const prover = ['a', 'Vert', '747210864d79', 'f4302b288e93', 'æøå', '0'].map((id) => { const u = utseende(id, null); return [id, [u.topp, u.hud, u.h, u.haar, u.munn].join('|')]; });
// Samme id-er som jente og gutt: frisyren kommer da fra kroppHaar
const kroppProver = ['a', 'Vert', '747210864d79'].flatMap((id) => ['jente', 'gutt'].map((k) => [id + '|' + k, utseende(id, { kropp: k }).haar]));

const ut = `// LAGET AV scripts/bygg-figur.mjs – ikke rediger for hånd. Kilden er src/klient/stua.js.
enum HodeData {
    static let blekk: String = ${s(H.blekk)}
    /// Håret bak hodet, på hodet og munnene: SVG-biter med {h} der hårfargen skal inn
    static let bak: [String: String] = ${ordbok(H.bak)}
    static let haar: [String: String] = ${ordbok(H.haar)}
    static let munn: [String: String] = ${ordbok(H.munn)}
    static let alias: [String: String] = ${ordbok(ALIAS)}
    /// Skuldrene per kropp («» = nøytral, jente, gutt) med {t} der fargen på overdelen skal inn; vipper (jente) og bryn (gutt)
    static let skuldre: [String: String] = ${ordbok(H.skuldre)}
    static let vipper: String = ${s(H.vipper)}
    static let bryn: String = ${s(H.bryn)}
    /// Frisyrene en jente eller gutt får uten eget valg (id-en velger blant de åtte)
    static let kroppHaar: [String: [String]] = [${Object.keys(H.kroppHaar).map((k) => `${s(k)}: ${liste(H.kroppHaar[k])}`).join(', ')}]
    static let topp: [String] = ${liste(H.topp)}
    static let hud: [String] = ${liste(H.hud)}
    static let haarfarge: [String] = ${liste(H.haarfarge)}
    static let haartype: [String] = ${liste(H.haartype)}
    static let munntype: [String] = ${liste(H.munntype)}
    /// Frisyrene en spiller kan velge selv (pynt.haar)
    static let valg: Set<String> = ${liste(H.valg)}
    /// id → «topp|hud|hår|frisyre|munn» slik nettsiden regner det ut
    static let prover: [String: String] = ${ordbok(Object.fromEntries(prover))}
    /// «id|kropp» → frisyre
    static let kroppProver: [String: String] = ${ordbok(Object.fromEntries(kroppProver))}
}
`;
writeFileSync(new URL('../ios/App/App/HodeData.swift', import.meta.url), ut);
console.log('HodeData.swift skrevet:', Object.keys(H.haar).length, 'frisyrer,', Object.keys(H.munn).length, 'munner. Prøve:', hodeHtml(utseende('a', null), 'vanlig').length, 'tegn');
