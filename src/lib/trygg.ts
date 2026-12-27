// Rapporter og blokker: tekstene og de små reglene som er felles for rommene, «Hjemme sammen» og API-et.
import { rpc } from './spilt';

export const RAPPORT_GRUNNER = ['prat', 'navn', 'juks', 'annet'];
/** Hit kan spillere skrive om en rapport eller en stengt konto */
export const TRYGG_EPOST = 'post@mittvors.no';

/** Beskjeden til den som ikke får skrive akkurat nå, eller null når praten er på. Kontoen slås opp på serveren. */
export async function pratStoppet(konto: string, en: boolean): Promise<string | null> {
  if (!konto) return null;
  let t: any = null;
  try { t = await rpc('tiltak_hent', { p_user: konto }); } catch { return null; }   // databasen svarer ikke: praten går som før
  if (!t || !t.stum) return null;
  if (t.auto) return en ? 'Your chat is paused while we look at a report.' : 'Praten din er satt på pause mens vi ser på en rapport.';
  return en ? 'Your chat is turned off for a while.' : 'Praten din er skrudd av en stund.';
}

/** Beskjeden kontoen får én gang etter en advarsel (1) eller når praten er skrudd av i sju dager (2) */
export function tiltakTekst(hva: number, en: boolean) {
  if (hva === 1) return en ? 'Someone reported what you wrote. Keep it friendly, or your chat can be turned off.' : 'Noen har sagt fra om det du skrev. Hold en hyggelig tone, ellers kan praten bli skrudd av.';
  if (hva === 2) return en ? 'Your chat is turned off for 7 days after reports from other players.' : 'Praten din er skrudd av i 7 dager etter rapporter fra andre spillere.';
  return '';
}
