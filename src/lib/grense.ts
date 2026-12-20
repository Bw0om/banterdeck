/**
 * Enkel sperre mot misbruk: hvor mange ganger samme adresse får gjøre én ting i et tidsrom.
 * Adressen holdes bare i minnet (per serverinstans) og lagres aldri. Hos Cloudflare er «cf-connecting-ip» satt av
 * nettverket og kan ikke forfalskes av den som spør; «x-forwarded-for» kan det, og brukes bare der den første mangler.
 */
const siste = new Map<string, number[]>();

export function adresseFra(request: Request, clientAddress?: string) {
  return String(request.headers.get('cf-connecting-ip') || clientAddress || request.headers.get('x-forwarded-for') || '?').split(',')[0].trim();
}

/** true = for mange forsøk. `grenser`: [{ ms, maks }] – f.eks. høyst 6 i minuttet og 40 i timen. Forsøket telles bare når det slipper gjennom. */
export function sperret(hva: string, adresse: string, grenser: { ms: number; maks: number }[]) {
  const naa = Date.now(), lengst = Math.max(...grenser.map((g) => g.ms));
  const nokkel = hva + '|' + adresse;
  const liste = (siste.get(nokkel) || []).filter((t) => naa - t < lengst);
  if (grenser.some((g) => liste.filter((t) => naa - t < g.ms).length >= g.maks)) { siste.set(nokkel, liste); return true; }
  liste.push(naa); siste.set(nokkel, liste);
  if (siste.size > 5000) siste.clear();
  return false;
}
