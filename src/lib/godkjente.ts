// Hvilke leker alle kan starte. Resten er skjult til de er ferdige i appen og godkjent – legg id-en til her for å slippe en lek.
// Testere (kontoer i ADMIN_EPOSTER, og simulatorsjekken med TESTER_NOKKEL) ser alle, med «Test»-merke på de som ikke er sluppet.
/** Leker i rom (id i lekelista i rom.ts). */
export const GODKJENTE_ROM = ['skal', 'overunder', 'gris', 'nyhetsrunden', 'aaret', 'quiz', 'veddelopet', 'ring-of-fire', 'dealer', 'forraeder', 'gjettaret', 'powerhour', 'tjueen', 'bingo', 'seksmin', 'spion'];
export function romLekGodkjent(id: string) { return GODKJENTE_ROM.includes(String(id || '')); }

/** Regelsidene som er med på nettsiden og i appen (romlekene som er sluppet, er alltid med).
 *  Alt annet er skjult begge steder til leken er sluppet i rom (eier, 14. des 2026) – hele lista står i plans/leker-arkiv.md. */
export const REGLER_MED = [
  // Rygg mot rygg står under Regler som inspirasjon
  'rygg-mot-rygg',
  // Klassikerne
  'beer-pong', 'flip-cup', 'rage-cage', 'flunkyball', 'chandelier', 'buffalo', 'mynt-i-glasset', 'thunderstruck',
  'jug', 'lambo', 'rattlin-bog', 'roxanne', 'pisk-mig-hardt', 'korken', '14-sporsmal', 'tommelen', 'bossen-sier', 'ja-eller-nei',
  'stilleleken', 'beerio-kart', 'drikke-uno', 'sjakkdrikk', 'rask-fakta',
];
/** Står under Regler i lista (som inspirasjon), selv om lekesiden har en kortstokk på telefonen. */
export const BARE_REGLER = ['rygg-mot-rygg'];
