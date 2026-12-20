// Symbolene til romlekene: én enkel ting per lek (glass med lyn, grisetryne, målflagg …), samme ramme
// og strek på alle, og fargen sier hva slags lek det er. Animasjonen av hvordan leken spilles ligger i ⓘ («Se en runde»).
// Samme symboler overalt (eier valgte dette 16. des 2026): scripts/bygg-leker.mjs tegner dem som
// ios/App/App/Leker/symbol-<rom-id>.png til appen, og klistremerker.js bruker dem på nettsiden og TV-en.
const INK = '#16120F', LYS = '#FFF8EE', GUL = '#FFD23F', ORA = '#FF5B1F', MINT = '#63E2A8', ROSA = '#FF9CC2', ROD = '#D7263D';
const st = (w = 2.6) => `stroke="${INK}" stroke-width="${w}" stroke-linejoin="round" stroke-linecap="round"`;
const S = st();

/** Fargen etter slags lek */
const FARGE = { kort: MINT, quiz: GUL, tempo: ORA, flaks: ROSA, folk: ROD };

const hjerte = (x, y, k = 1) => `<path transform="translate(${x} ${y}) scale(${k})" d="M0 6 C-7 1 -6 -5 -2.5 -4.5 C-1 -4.3 0 -3 0 -2 C0 -3 1 -4.3 2.5 -4.5 C6 -5 7 1 0 6Z" fill="${ROD}"/>`;
const prikk = (x, y) => `<circle cx="${x}" cy="${y}" r="2" fill="${INK}"/>`;

/** Kortene i Ring of Fire: spillkort med rute i en bue rundt foten av glasset */
function kortring() {
  return [200, 245, 290, 335, 20, 65, 110, 155].map((g) => {
    const t = g * Math.PI / 180, x = 24 + 17.5 * Math.cos(t), y = 27 + 15.5 * Math.sin(t), r = g + 90;
    return `<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)}) rotate(${r})"><rect x="-4.5" y="-6" width="9" height="12" rx="1.6" fill="${LYS}" ${st(2)}/><path d="M0 -2.6 L2 0 L0 2.6 L-2 0 Z" fill="${ROD}"/></g>`;
  }).join('');
}
// [gruppe, tegning i 48×48]
const TEGNING = {
  // Glass med lyn: drikk – og vær raskest
  skal: ['tempo', `<path d="M8 15 L10.5 40 Q10.8 42 13 42 L25 42 Q27.2 42 27.5 40 L30 15 Z" fill="${GUL}" ${S}/>
    <path d="M7 15 Q6.5 9 12 9.5 Q15 5 20 7.5 Q26 5.5 29 10 Q32 11 31 15 Z" fill="${LYS}" ${S}/>
    <path d="M39 8 L32 24 L37 24 L33 40 L44 19 L39 19 L42 8 Z" fill="${GUL}" ${S}/>`],
  // Kort med pil opp og ned: gjett høyere eller lavere
  overunder: ['kort', `<rect x="5" y="9" width="23" height="31" rx="4" fill="${LYS}" ${S}/>${hjerte(16.5, 24.5, 1.1)}
    <path d="M37 21 V7 M31 13 L37 7 L43 13" fill="none" ${S}/>
    <path d="M37 27 V41 M31 35 L37 41 L43 35" fill="none" ${S}/>`],
  // Grisetryne: trykk på trynet
  gris: ['kort', `<ellipse cx="24" cy="25" rx="18" ry="14" fill="${ROSA}" ${S}/>
    <ellipse cx="17" cy="25" rx="3.4" ry="5.6" fill="${INK}"/><ellipse cx="31" cy="25" rx="3.4" ry="5.6" fill="${INK}"/>`],
  // Avis: ukas nyheter
  nyhetsrunden: ['quiz', `<rect x="6" y="8" width="36" height="32" rx="3" fill="${LYS}" ${S}/>
    <rect x="11" y="13" width="26" height="5" rx="1" fill="${INK}"/>
    <path d="M11 25 H21 M11 30 H21 M11 35 H21" fill="none" ${st(2.2)}/>
    <rect x="25.5" y="23" width="11.5" height="12.5" rx="1.5" fill="${ORA}" ${st(2.2)}/>`],
  // Krone: bli konge av kategorien
  quiz: ['quiz', `<path d="M8 35 L5 14 L16 22 L24 9 L32 22 L43 14 L40 35 Z" fill="${LYS}" ${S}/>
    <rect x="8" y="35" width="32" height="6" rx="1.5" fill="${LYS}" ${S}/>
    <circle cx="24" cy="27" r="3" fill="${ROD}"/><circle cx="15" cy="29" r="2.2" fill="${ORA}"/><circle cx="33" cy="29" r="2.2" fill="${ORA}"/>`],
  // Målflagg: løpet
  veddelopet: ['flaks', `<path d="M11 43 V5" fill="none" ${S}/>
    <rect x="11" y="7" width="30" height="21" fill="${LYS}" ${S}/>
    ${[0, 1, 2].map((r) => [0, 1, 2, 3, 4].filter((c) => (r + c) % 2 === 0).map((c) => `<rect x="${11 + c * 6}" y="${7 + r * 7}" width="6" height="7" fill="${INK}"/>`).join('')).join('')}
    <rect x="11" y="7" width="30" height="21" fill="none" ${S}/>`],
  // Ølglass midt i en ring av kort
  'ring-of-fire': ['kort', `${kortring()}
    <path d="M17 15 L18.5 35 Q18.7 36.5 20.5 36.5 H27.5 Q29.3 36.5 29.5 35 L31 15 Z" fill="${GUL}" ${S}/>
    <path d="M16 16 Q15 11 19.5 11.5 Q21.5 8.5 25 10 Q28.5 8.5 30.5 11.5 Q33.5 12 32 16 Z" fill="${LYS}" ${S}/>`],
  // Kortstokk med spørsmålstegn: gjett kortet
  dealer: ['kort', `<rect x="14" y="5" width="23" height="31" rx="4" fill="${LYS}" ${S}/>
    <rect x="10" y="9" width="23" height="31" rx="4" fill="${LYS}" ${S}/>
    <path d="M16.5 19 Q16.5 14 21.5 14 Q26.5 14 26.5 19 Q26.5 22.5 21.5 24 V27" fill="none" ${st(3.2)}/><circle cx="21.5" cy="33" r="2" fill="${INK}"/>`],
  // Maske: én lyver
  forraeder: ['folk', `<path d="M5 17 Q24 10 43 17 Q44 33 32 33 Q27 33 24 28 Q21 33 16 33 Q4 33 5 17 Z" fill="${LYS}" ${S}/>
    <path d="M10 22 Q15 18 20 22 Q15 26 10 22 Z M28 22 Q33 18 38 22 Q33 26 28 22 Z" fill="${INK}"/>`],
  // Plate: sangen spilles
  gjettaret: ['quiz', `<circle cx="24" cy="24" r="19" fill="${INK}" ${S}/>
    <circle cx="24" cy="24" r="14.5" fill="none" stroke="#4a403a" stroke-width="1.2"/><circle cx="24" cy="24" r="11" fill="none" stroke="#4a403a" stroke-width="1.2"/>
    <circle cx="24" cy="24" r="6.5" fill="${ORA}"/><circle cx="24" cy="24" r="1.6" fill="${LYS}"/>`],
  // Plata er en stoppeklokke: sangen spilles mens den skjulte klokka går
  seksmin: ['quiz', `<rect x="20" y="3" width="8" height="5" rx="1.5" fill="${ORA}" ${S}/><path d="M24 8 V11" ${S}/>
    <circle cx="24" cy="27" r="16" fill="${INK}" ${S}/><circle cx="24" cy="27" r="11" fill="none" stroke="#4a403a" stroke-width="1.2"/>
    <circle cx="24" cy="27" r="6" fill="${ORA}"/><path d="M24 27 V17" stroke="${LYS}" stroke-width="2.6" stroke-linecap="round"/>`],
  // Stoppeklokke: ett minutt om gangen
  powerhour: ['tempo', `<rect x="20" y="3" width="8" height="5" rx="1.5" fill="${LYS}" ${S}/><path d="M24 8 V11" ${S}/>
    <circle cx="24" cy="27" r="16" fill="${LYS}" ${S}/>
    <path d="M24 27 V17 M24 27 L31 30" fill="none" ${S}/><circle cx="24" cy="27" r="2" fill="${INK}"/>
    <path d="M36.5 12.5 L39.5 9.5" ${S}/>`],
  // To terninger
  tjueen: ['flaks', `<g transform="rotate(-12 16 22)"><rect x="5" y="11" width="22" height="22" rx="5" fill="${LYS}" ${S}/>${prikk(11, 17)}${prikk(21, 27)}${prikk(16, 22)}</g>
    <g transform="rotate(10 32 30)"><rect x="21" y="19" width="22" height="22" rx="5" fill="${LYS}" ${S}/>${prikk(27, 25)}${prikk(37, 25)}${prikk(27, 35)}${prikk(37, 35)}</g>`],
  // Pekefinger
  pekeleken: ['folk', `<path d="M5 20 Q5 13 12 13 H21 V41 H12 Q5 41 5 34 Z" fill="${LYS}" ${S}/>
    <rect x="17" y="21" width="13" height="7" rx="3.5" fill="${LYS}" ${S}/>
    <rect x="17" y="28" width="12" height="7" rx="3.5" fill="${LYS}" ${S}/>
    <rect x="17" y="34.5" width="10.5" height="6.5" rx="3.2" fill="${LYS}" ${S}/>
    <rect x="15" y="13" width="29" height="8" rx="4" fill="${LYS}" ${S}/>
    <path d="M9 22 Q13 24 13 29" fill="none" ${st(2.2)}/>`],
  // Løftet hånd: «jeg har» – den som har gjort det, drikker
  'jeg-har-aldri': ['folk', `<rect x="12.5" y="9" width="6" height="22" rx="3" fill="${LYS}" ${S}/>
    <rect x="19" y="5" width="6" height="24" rx="3" fill="${LYS}" ${S}/>
    <rect x="25.5" y="6.5" width="6" height="23" rx="3" fill="${LYS}" ${S}/>
    <rect x="32" y="11" width="5.5" height="19" rx="2.75" fill="${LYS}" ${S}/>
    <rect x="5" y="23" width="6" height="15" rx="3" fill="${LYS}" ${S} transform="rotate(-35 8 30)"/>
    <path d="M12 26 H37.5 V34 Q37.5 44 27 44 H21 Q12 44 12 35 Z" fill="${LYS}" ${S}/>`],
  // Veiskilt med to piler: velg side
  'enten-eller': ['folk', `<rect x="21.5" y="6" width="5" height="37" rx="1.5" fill="${LYS}" ${S}/>
    <path d="M8 9 H31 V19 H8 L3 14 Z" fill="${GUL}" ${S}/>
    <path d="M17 23 H40 L45 28 L40 33 H17 Z" fill="${MINT}" ${S}/>
    <path d="M14 43 H34" fill="none" ${S}/>`],
  // Flamme: den varme stolen – nødt eller sannhet
  'nodt-eller-sannhet': ['folk', `<path d="M24 44 C13 44 8 37 8 29 C8 19 17 15 18 4 C25 9 25 16 25 16 C27 13 28 10 28 7 C36 13 40 21 40 29 C40 37 35 44 24 44 Z" fill="${ORA}" ${S}/>
    <path d="M24 41 C19 41 16 38 16 34 C16 28 21 26 22 20 C28 25 32 29 32 34 C32 38 29 41 24 41 Z" fill="${GUL}" ${S}/>`],
  // Bombe med lunte: bomba går rundt mens dere sier noe i kategorien
  kategorier: ['tempo', `<rect x="25" y="11" width="9" height="8" rx="1.5" fill="${INK}" ${S} transform="rotate(45 29.5 15)"/>
    <circle cx="21" cy="29" r="14" fill="${INK}" ${S}/>
    <path d="M13 27 Q14 21 19.5 19" fill="none" stroke="${LYS}" stroke-width="2.6" stroke-linecap="round"/>
    <path d="M33 11 Q36 5 41 7" fill="none" ${S}/>
    <path d="M42 1.5 L43.6 5.4 L47.5 7 L43.6 8.6 L42 12.5 L40.4 8.6 L36.5 7 L40.4 5.4 Z" fill="${GUL}" ${st(2)}/>`],
  // Snakkeboble med note: låta di – og historien bak
  'tanken-bak-sangen': ['folk', `<path d="M9 7 H39 Q43 7 43 11 V30 Q43 34 39 34 H21 L12 42 V34 H9 Q5 34 5 30 V11 Q5 7 9 7 Z" fill="${LYS}" ${S}/>
    <path d="M27 27 V13 L35 15.5" fill="none" ${S}/>
    <ellipse cx="23" cy="27.5" rx="4.5" ry="3.6" fill="${INK}" ${S} transform="rotate(-18 23 27.5)"/>`],
  // Konvolutt med spørsmålstegn: hvem skrev dette?
  hvemskrev: ['folk', `<rect x="4" y="11" width="38" height="27" rx="3" fill="${LYS}" ${S}/>
    <path d="M5 13 L23 27 L41 13" fill="none" ${S}/>
    <circle cx="36" cy="34" r="9" fill="${GUL}" ${S}/>
    <path d="M32.8 31.5 Q32.8 28 36 28 Q39.2 28 39.2 31 Q39.2 33 36 34 V35.5" fill="none" ${st(2.4)}/><circle cx="36" cy="39" r="1.4" fill="${INK}"/>`],
  // Oppslagsbok: én betydning ringet inn som ekte, resten er skrøner
  bloff: ['folk', `<path d="M24 12 Q14 7 4 10 V39 Q14 36 24 41 Z" fill="${LYS}" ${S}/>
    <path d="M24 12 Q34 7 44 10 V39 Q34 36 24 41 Z" fill="${LYS}" ${S}/>
    <path d="M8.5 17 H19.5 M8.5 23 H19.5 M8.5 29 H16" fill="none" ${st(2.2)}/>
    <ellipse cx="34" cy="20" rx="8" ry="4.6" fill="${MINT}" ${st(2)}/>
    <path d="M29.5 20 H38.5 M28.5 29 H39.5" fill="none" ${st(2.2)}/>`],
};

/** Lekesiden (slug) → rommets id, der de ikke heter det samme */
const FRA_SLUG = { 'skal-refleksen': 'skal', 'over-eller-under': 'overunder', 'fuck-the-dealer': 'dealer', 'gjett-aret': 'gjettaret', 'power-hour': 'powerhour', '21-med-terninger': 'tjueen', kategorikongen: 'quiz' };

/** Rommets id for en lek med symbol (tar også lekens slug), ellers '' */
export function symbolId(idEllerSlug) {
  const id = FRA_SLUG[idEllerSlug] || idEllerSlug;
  return TEGNING[id] ? id : '';
}

/** Innholdet i <svg viewBox="0 0 56 56">: farget flis med strek, tegningen inni */
export function symbolInnhold(id) {
  const [gruppe, tegning] = TEGNING[id];
  return `<rect x="1.3" y="1.3" width="53.4" height="53.4" rx="14" fill="${FARGE[gruppe]}" stroke="${INK}" stroke-width="2.6"/><g transform="translate(4 4)">${tegning}</g>`;
}

/** Rom-id → hele symbolet som frittstående SVG */
export const SYMBOLER = Object.fromEntries(Object.keys(TEGNING).map((id) => [id,
  `<svg viewBox="0 0 56 56" xmlns="http://www.w3.org/2000/svg">${symbolInnhold(id)}</svg>`]));
