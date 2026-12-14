// Kategorikongen: spørsmålsbanken ligger som JSON i src/data/quiz/ (én fil per kategori, f.eks. musikk.json).
// Hver fil: { id, navn, droy, sporsmal: [...] }. Drøye kategorier (droy: true) koster to slurker for feil svar i stedet for én.
// Nye kategorier legges til ved å legge en fil i mappa. Spørsmålsformene (type, uten type = valg):
//   valg:    { q, alt: [4], svar: 0–3 }                 fire alternativer
//   utenfor: { q, alt: [4], svar: 0–3, info }           hvem hører ikke hjemme (info forklarer sammenhengen)
//   sant:    { q, svar: true|false }                    sant eller usant
//   tall:    { q, svar: tall, enhet, min, max, steg }   nærmest vinner, lengst unna drikker
//   rekke:   { q, alt: [4 i riktig rekkefølge] }        sett i rekkefølge (spillet stokker)
//   fritt:   { q, svar: tekst, godtas: [...] }          skriv svaret (små skrivefeil godtas)
// Alle har i tillegg niva 1–3 og info.
const filer = import.meta.glob('../data/quiz/*.json', { eager: true }) as Record<string, any>;

export type QuizType = 'valg' | 'utenfor' | 'sant' | 'tall' | 'rekke' | 'fritt';
export type QuizSporsmal = { type?: QuizType; q: string; alt?: string[]; svar: any; niva?: number; info?: string; enhet?: string; min?: number; max?: number; steg?: number; godtas?: string[] };
export type QuizKategori = { id: string; navn: string; droy: boolean; sporsmal: QuizSporsmal[] };

export function quizType(s: any): QuizType { return s && s.type ? s.type : 'valg'; }
function gyldig(s: any): boolean {
  if (!s || !s.q) return false;
  const t = quizType(s), fire = Array.isArray(s.alt) && s.alt.length === 4 && new Set(s.alt).size === 4;
  if (t === 'valg' || t === 'utenfor') return fire && s.svar >= 0 && s.svar < 4;
  if (t === 'sant') return typeof s.svar === 'boolean';
  if (t === 'tall') return isFinite(s.svar) && isFinite(s.min) && isFinite(s.max) && s.min < s.svar && s.svar < s.max;
  if (t === 'rekke') return fire;
  if (t === 'fritt') return typeof s.svar === 'string' && s.svar.trim().length > 0;
  return false;
}

export const KATEGORIER: QuizKategori[] = Object.values(filer)
  .map((m: any) => m.default || m)
  .filter((k: any) => k && typeof k.id === 'string' && Array.isArray(k.sporsmal) && k.sporsmal.length)
  .map((k: any) => ({ id: k.id, navn: String(k.navn || k.id), droy: !!k.droy, sporsmal: k.sporsmal.filter(gyldig) }))
  .sort((a: QuizKategori, b: QuizKategori) => a.navn.localeCompare(b.navn, 'nb'));

/** Fritt svar: små bokstaver, uten tegn og doble mellomrom; én skrivefeil godtas på ord fra fire bokstaver (to fra ni). */
export function rensSvar(v: string): string {
  return String(v || '').toLowerCase().normalize('NFC').replace(/[^\p{L}\p{N} ]+/gu, ' ').replace(/\s+/g, ' ').trim();
}
function avstand(a: string, b: string): number {
  const m = a.length, n = b.length; if (Math.abs(m - n) > 2) return 3;
  let f = Array.from({ length: n + 1 }, (_, j) => j);
  for (let i = 1; i <= m; i++) {
    const r = [i];
    for (let j = 1; j <= n; j++) r[j] = Math.min(f[j] + 1, r[j - 1] + 1, f[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
    f = r;
  }
  return f[n];
}
export function frittRett(v: string, svar: string, godtas: string[] = []): boolean {
  const g = rensSvar(v); if (!g) return false;
  return [svar].concat(godtas || []).some((s) => {
    const f = rensSvar(s); if (!f) return false;
    if (g === f || g.replace(/ /g, '') === f.replace(/ /g, '')) return true;
    const lov = f.length >= 9 ? 2 : f.length >= 4 ? 1 : 0;
    return lov > 0 && avstand(g, f) <= lov;
  });
}

export function kategori(id: string): QuizKategori | undefined { return KATEGORIER.find((k) => k.id === id); }
export const ANTALL_SPORSMAL = KATEGORIER.reduce((n, k) => n + k.sporsmal.length, 0);
