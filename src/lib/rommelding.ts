// Feilmeldingene rommet gir, på spillerens språk. Brukes av /api/rom og av romverten i sky/.
const MELDINGER: Record<string, string> = {
  'finnes-ikke': 'Fant ikke rommet. Sjekk koden – rom forsvinner etter ett døgn.',
  'fullt': 'Rommet er fullt.',
  'bare-vert': 'Bare den som laget rommet kan gjøre det.',
  'ikke-med': 'Du er ikke med i dette rommet lenger.',
  'opptatt': 'Mange trykket samtidig. Prøv igjen.',
};
const MELDINGER_EN: Record<string, string> = {
  'finnes-ikke': "Couldn't find the room. Check the code – rooms disappear after 24 hours.",
  'fullt': 'The room is full.',
  'bare-vert': 'Only the person who created the room can do that.',
  'ikke-med': "You're no longer in this room.",
  'opptatt': 'Lots of people tapped at once. Try again.',
};
type Sprak = 'no' | 'en';
/** Melding på riktig språk: engelsk variant fra rom.ts (res.en) eller fra kartet over. */
export function melding(kode: string, lang: Sprak, egen?: { melding?: string; en?: string }) {
  if (lang === 'en') return (egen && egen.en) || MELDINGER_EN[kode] || (egen && egen.melding) || "That didn't work.";
  return (egen && egen.melding) || MELDINGER[kode] || 'Det gikk ikke.';
}
