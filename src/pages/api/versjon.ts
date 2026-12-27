// Versjonssjekken: appen spør når den åpnes, og en app som er eldre enn MINSTE_BYGG får beskjed om å oppdatere
// før den slipper videre. Byggnummeret er tallet i parentes nederst på Deg-fanen (det samme som i TestFlight).
//   GET → { min, lenke }
import type { APIRoute } from 'astro';
import { json } from '../../lib/konto';
export const prerender = false;

/** Eldste bygg som fortsatt får bruke appen. 0 = ingen stoppes. Heves bare når serveren ikke lenger virker med gamle apper. */
export const MINSTE_BYGG = 0;
/** Dit «Oppdater» går. TestFlight nå – byttes til App Store-lenka når appen ligger der. */
export const OPPDATER_LENKE = 'itms-beta://';

export const GET: APIRoute = async () => json({ min: MINSTE_BYGG, lenke: OPPDATER_LENKE });
