// Hvilken lek i rommet hører til hvilken lekeside. Brukes til «Spill fra hver sin telefon»-knappene,
// så rommet lages med riktig lek valgt på forhånd.
import { romLekGodkjent } from './godkjente';
export const ROMLEK: Record<string, string> = {
  'kategorikongen': 'quiz', 'nyhetsrunden': 'nyhetsrunden', 'bussruta': 'bussruta', 'drikke-yatzy': 'yatzy', 'over-eller-under': 'overunder',
  'veddelopet': 'veddelopet', 'pyramiden': 'pyramiden', 'president': 'president', 'gris': 'gris', 'fuck-the-dealer': 'dealer',
  'to-sannheter-og-en-logn': 'tosannheter', 'regelfabrikken': 'regelfabrikken', 'forraeder': 'forraeder',
  'drikke-bingo': 'bingo', 'ring-of-fire': 'ring-of-fire', 'pekeleken': 'pekeleken', 'jeg-har-aldri': 'jeg-har-aldri',
  'enten-eller': 'enten-eller', 'kategorier': 'kategorier', 'nodt-eller-sannhet': 'nodt-eller-sannhet',
  'rygg-mot-rygg': 'rygg-mot-rygg', 'duoleken': 'pekeleken', '50-50': 'pekeleken', 'sannhet-eller-drikk': 'nodt-eller-sannhet',
  'tanken-bak-sangen': 'tanken-bak-sangen', 'hvem-skrev-det': 'hvemskrev', 'bloffquizen': 'bloff', 'samme-svar': 'samme',
  'gjett-aret': 'gjettaret', 'power-hour': 'powerhour', '21-med-terninger': 'tjueen', 'spionen': 'spion', 'hvem-er-jeg': 'pannekort', 'skal-refleksen': 'skal',
};
/** Lekesiden har en lek i rom som er sluppet (lib/godkjente.ts) – ellers vises ingen «Spill i rommet»-knapp. */
export function romLenkeGodkjent(slug: string) { const l = ROMLEK[slug]; return !!l && romLekGodkjent(l); }
/** Lenke til rommet med leken valgt. Norsk: /no/rom, engelsk: /room – samme spørreparametre. */
export function romLenke(slug: string, modus = '', lang: string = 'no') {
  const lek = ROMLEK[slug];
  const base = lang === 'en' ? '/room' : '/no/rom';
  return lek ? `${base}?lek=${encodeURIComponent(lek)}${modus ? '&modus=' + encodeURIComponent(modus) : ''}` : base;
}
