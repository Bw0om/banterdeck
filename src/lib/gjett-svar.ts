/* Gjett året: er det som er skrevet i Artist- eller Sang-feltet riktig, nesten riktig eller feil?
   Samme regler som søkemotorer og quiz-spill bruker: store/små bokstaver, æøå, tegnsetting, «The», «feat. …» og ting i
   parentes teller ikke. Små skrivefeil godtas: 1 i ord på 4–7 bokstaver, 2 i lengre ord, ingen i ord på 3 eller færre.
   For artisten holder etternavnet («Eidsvåg»), og hver artist i et samarbeid teller («Selena Gomez» for «Kygo & Selena Gomez»).
   Sanger med andre vanlige navn har egne skrivemåter i src/data/gjett-alias.json.
   «nesten» betyr litt for mange feil, eller bare en del av svaret – brukes til å si «Nesten!» før svaret låses. */
import ALIAS from '../data/gjett-alias.json';

export type Dom = 'ja' | 'nesten' | 'nei';

// Tall som ord og ord som tall, så «Good 4 U» = «good for you» og «5 fine frøkner» = «fem fine frøkner».
// Gjøres likt på begge sider, så vanlige ord som «to» og «for» ikke skader.
const ORD: Record<string, string> = {
  null: '0', zero: '0', en: '1', ett: '1', ein: '1', one: '1', to: '2', two: '2', too: '2', tre: '3', three: '3', fire: '4', four: '4', for: '4',
  fem: '5', five: '5', seks: '6', six: '6', sju: '7', syv: '7', seven: '7', atte: '8', eight: '8', ni: '9', nine: '9', ti: '10', ten: '10',
  elleve: '11', eleven: '11', tolv: '12', twelve: '12', u: 'you', ur: 'your', r: 'are', n: 'and', no: 'number', nr: 'number', boi: 'boy', mr: 'mister', mrs: 'misses',
};
// Ord som ikke teller i det hele tatt
const BORT = new Set(['the', 'and', 'og']);

/** Ord-liste: små bokstaver, uten aksenter, æøå som e/o/a, uten tegnsetting. Enkeltbokstaver på rad blir ett ord
    («Y.M.C.A.» = «ymca», «R.E.M.» = «rem»). tall = tall som ord og ord som tall (se ORD). */
function ord(s: string, tall = true): string[] {
  const t = String(s || '').toLowerCase().replace(/æ/g, 'e').replace(/ø/g, 'o').replace(/å/g, 'a').replace(/ß/g, 'ss')
    .normalize('NFKD').replace(/[̀-ͯ]/g, '').replace(/aa/g, 'a')
    .replace(/['’`´"“”]/g, '').replace(/&/g, ' and ').replace(/[^a-z0-9]+/g, ' ').trim();
  if (!t) return [];
  const ut: string[] = [];
  let rekke = false;   // siste ord er bygd av enkeltbokstaver
  for (const w of t.split(' ')) {
    const bokstav = /^[a-z]$/.test(w);
    if (bokstav && rekke) { ut[ut.length - 1] += w; continue; }
    ut.push(w); rekke = bokstav;
  }
  return ut.map((w) => (tall && ORD[w]) || w).filter((w) => !BORT.has(w));
}
const kompakt = (w: string[]) => w.join('');

/** Feil som godtas for et svar: summen over ordene, høyst 4 (lange svar av korte ord får minst én per åtte bokstaver) */
function toleranse(w: string[]) {
  let n = 0; for (const x of w) n += x.length <= 3 ? 0 : x.length <= 7 ? 1 : 2;
  return Math.min(4, Math.max(n, Math.floor(kompakt(w).length / 8)));
}

/** Avstand mellom to ord (bytte, mangle, for mye, og to bokstaver som har byttet plass teller som én) */
export function avstand(a: string, b: string): number {
  const m = a.length, n = b.length; if (!m) return n; if (!n) return m;
  const d: number[][] = Array.from({ length: m + 1 }, (_, i) => { const r = new Array(n + 1).fill(0); r[0] = i; return r; });
  for (let j = 0; j <= n; j++) d[0][j] = j;
  for (let i = 1; i <= m; i++) for (let j = 1; j <= n; j++) {
    const k = a[i - 1] === b[j - 1] ? 0 : 1;
    d[i][j] = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + k);
    if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) d[i][j] = Math.min(d[i][j], d[i - 2][j - 2] + 1);
  }
  return d[m][n];
}

/** Tittelens skrivemåter: hele, uten det i parentes, og det i parentes alene (når det er et eget navn på sangen) */
function titler(t: string): string[] {
  const uten = t.replace(/\s*\b(feat\.?|ft\.?|featuring)\s.*$/i, '');
  const ut = [uten.replace(/[()[\]]/g, ' '), uten.replace(/\([^)]*\)|\[[^\]]*\]/g, ' ')];
  // Det i parentes er ofte det folk kaller sangen («Aserejé», «Da Ba Dee», «Tipsy»): godtas når det er mer enn et kort ord
  for (const m of uten.matchAll(/\(([^)]*)\)/g)) if (!/remix|mix|version|edit|live|remaster/i.test(m[1]) && (ord(m[1]).length >= 2 || kompakt(ord(m[1])).length >= 5)) ut.push(m[1]);
  return ut;
}
/** Artistens skrivemåter: hele navnet, hver enkelt i et samarbeid, og etternavnet når navnet er to ord */
function artister(a: string): string[] {
  const ut = [a];
  a = a.replace(/\s*\([^)]*\)/g, ' ').trim();   // «Encanto (cast)» = «Encanto»
  ut.push(a); const deler = a.split(/\s+(?:ft\.?|feat\.?|featuring|&|and|og|with|\+)\s+|,\s*/i).map((x) => x.trim()).filter(Boolean);
  // Hovedartisten alene holder alltid; de andre i samarbeidet når navnet ikke er et vanlig kort ord
  if (deler.length > 1) deler.forEach((d, i) => { const w = ord(d); if (!i || w.length >= 2 || kompakt(w).length >= 5) ut.push(d); });
  for (const d of deler) { const w = ord(d); if (w.length === 2 && w[1].length >= 4) ut.push(w[1]); }
  return ut;
}

/** Ett svar mot én skrivemåte */
function mot(gjett: string[], svar: string[]): Dom {
  const g = kompakt(gjett), s = kompakt(svar); if (!g || !s) return 'nei';
  const tol = toleranse(svar), d = avstand(g, s);
  if (d <= tol) return 'ja';
  // Et lite ord for mye eller for lite («Mysteriet med deg»): sammenlign de lange ordene, så lenge nesten hele svaret er med
  const lg = kompakt(gjett.filter((w) => w.length > 3)), ls = kompakt(svar.filter((w) => w.length > 3));
  if (lg && ls && g.length >= s.length * 0.8 && avstand(lg, ls) <= tol) return 'ja';
  // Nesten: litt for mange feil, eller bare en del av svaret. Korte gjetninger får ikke «nesten» (ellers blir det en gjettelek).
  if (g.length >= 4 && s.length >= 4 && d <= tol + (s.length <= 6 ? 1 : 2) && d <= Math.ceil(s.length / 3)) return 'nesten';
  if (g.length >= 4 && (s.includes(g) || g.includes(s)) && g.length >= s.length * 0.4) return 'nesten';
  return 'nei';
}

const RANG: Record<Dom, number> = { ja: 2, nesten: 1, nei: 0 };
/** Sjekk et felt. hva = 'a' (artist) eller 't' (sang). */
export function sjekk(gjett: string, artist: string, tittel: string, hva: 'a' | 't'): Dom {
  if (!ord(gjett).length) return 'nei';
  const ekstra = ((ALIAS as any)[artist + '|' + tittel] || {})[hva] || [];
  const former = (hva === 'a' ? artister(artist) : titler(tittel)).concat(ekstra);
  let best: Dom = 'nei';
  // Med tall som ord og uten («Good 4 U» = «good for you», men «there» skrevet «three» er ikke tallet 3)
  for (const tall of [true, false]) for (const f of former) {
    const d = mot(ord(gjett, tall), ord(f, tall)); if (RANG[d] > RANG[best]) best = d; if (best === 'ja') return best;
  }
  return best;
}
