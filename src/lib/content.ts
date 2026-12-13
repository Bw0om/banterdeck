import raw from '../data/content.json';
import type { Lang } from './i18n';
import { REGLER_MED } from './godkjente';
import { romLenkeGodkjent } from './romlenke';

export const sections: any[] = raw as any[];

/**
 * Noe innhold finnes bare på ett språk – gamle norske ord og fornemme vendinger
 * lar seg ikke oversette. Slike seksjoner og grupper merkes med `only: 'no'`
 * og vises kun der.
 */
export function visible(x: any, lang: Lang = 'no'): boolean {
  return !x || !x.only || x.only === lang;
}
export function langSections(lang: Lang = 'no'): any[] {
  return sections.filter((s) => visible(s, lang));
}
export function langGroups(s: any, lang: Lang = 'no'): any[] {
  return (s.groups || []).filter((g: any) => visible(g, lang));
}
/** Oppføringene i en gruppe som vises på dette språket. */
export function itemsOf(g: any, lang: Lang = 'no'): any[] {
  return (g.items || []).filter((it: any) => visible(it, lang));
}

export const spill = sections.find((s) => s.id === 'spill');

/** Tekst fra {no,sv,en}-objekter eller rene strenger, med norsk som reserve. */
export function t(o: any, lang: Lang = 'no'): string {
  if (!o) return '';
  if (typeof o === 'string') return o;
  return o[lang] || o.no || '';
}

/** Ordbokdefinisjon på valgt språk. */
export function tdef(it: any, lang: Lang = 'no'): string {
  if (lang !== 'no' && typeof it[lang] === 'string') return it[lang];
  return it.def || '';
}

/** Regler for en drikkelek på valgt språk. */
export function trules(it: any, lang: Lang = 'no'): string[] {
  return (it.rules && (it.rules[lang] || it.rules.no)) || [];
}

export function slugify(s: string): string {
  return s.toLowerCase()
    .replace(/æ/g, 'ae').replace(/ø/g, 'o').replace(/å/g, 'a')
    .replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
}

export const games: any[] = spill.groups.flatMap((g: any) =>
  // slug i dataene vinner: da kan en lek få nytt navn uten at adressen (og lenkene til den) endres
  g.items.map((it: any) => ({ ...it, slug: it.slug || slugify(t(it.name)), group: g }))
);
/** Er leken med? Romlekene som er sluppet, og regelsidene i REGLER_MED (lib/godkjente.ts). */
export function lekMed(slug: string): boolean { return romLenkeGodkjent(slug) || REGLER_MED.includes(slug); }
/** Lekene som vises på dette språket (noen finnes bare på norsk). */
export function gamesFor(lang: Lang = 'no'): any[] {
  return games.filter((x) => lekMed(x.slug) && visible(x, lang) && visible(x.group, lang));
}
/** Lekene som finnes i dataene, men ikke vises ennå: adressene deres sendes til lekeoversikten. */
export function skjulteLeker(lang: Lang = 'no'): any[] {
  return games.filter((x) => !lekMed(x.slug) && visible(x, lang) && visible(x.group, lang));
}
/** Egen side for en lek på dette språket, hvis den har det. href kan være felles eller per språk. */
export function hrefFor(x: any, lang: Lang = 'no'): string {
  if (!x || !x.href) return '';
  return typeof x.href === 'string' ? x.href : (x.href[lang] || '');
}
// Sider som lages på serveren (prerender = false) er ikke med i app-pakken (scripts/bygg-app.mjs):
// i appen går lenken til leken da til den vanlige regelsiden, som lages ved bygging.
const SERVERSIDER = ['/no/nyhetsrunden'];
const APP = typeof process !== 'undefined' && !!process.env && process.env.MV_APP === '1';
/** Egen side for leken som også finnes der siden vises (i appen: bare sider som er med i pakken). */
export function egenSide(x: any, lang: Lang = 'no'): string {
  const h = hrefFor(x, lang);
  if (h && APP && SERVERSIDER.some((s) => h === s || h.startsWith(s + '/'))) return '';
  return h;
}
/** Lenken til en lek: egen side hvis den har det, ellers den vanlige regelsiden. */
export function gameHref(x: any, pathFn: (p: string) => string, lang: Lang = 'no'): string {
  return egenSide(x, lang) || pathFn(`/drinking-games/${x.slug}`);
}

export function countSection(s: any, lang: Lang = 'no'): number {
  if (!visible(s, lang)) return 0;
  return langGroups(s, lang).reduce((n: number, g: any) => n + itemsOf(g, lang).length, 0);
}

export function totalsFor(lang: Lang = 'no') {
  return {
    games: gamesFor(lang).length,
  };
}

/* Situasjonene replikkene var sortert etter. Replikk-sidene er fjernet fra nettsiden (innholdet ligger igjen i src/data),
   men /admin og statistikken over gamle tall bruker fortsatt navnene. */
import situationsRaw from '../data/situations.json';
export const situationThemes: any[] = situationsRaw as any[];
export const allSituations: any[] = situationThemes.flatMap((th: any) => th.items.map((x: any) => ({ ...x, theme: th })));

/** Veiledningene («leker til vors» osv.) vises bare når minst tre av lekene i dem er med. */
export function guideMed(g: any): boolean { return (g.valg || []).filter((v: any) => lekMed(v[0])).length >= 3; }
