// Hvilke leker alle kan starte. Resten er skjult til de er ferdige i appen og godkjent – legg id-en til her for å slippe en lek.
// Testere (kontoer i ADMIN_EPOSTER, og simulatorsjekken med TESTER_NOKKEL) ser alle, med «Test»-merke på de som ikke er sluppet.
/** Leker i rom (id i lekelista i rom.ts). */
export const GODKJENTE_ROM = ['skal', 'overunder', 'gris', 'nyhetsrunden', 'quiz', 'veddelopet', 'ring-of-fire', 'dealer', 'forraeder', 'gjettaret', 'powerhour', 'tjueen'];
export function romLekGodkjent(id: string) { return GODKJENTE_ROM.includes(String(id || '')); }
