// Søkeindeksen til søket i menyen (src/components/Tools.astro): lekene, per språk.
import type { APIRoute } from 'astro';
import { gamesFor, gameHref, t } from '../lib/content';
import { path, LANGS, type Lang } from '../lib/i18n';

function indeks(lang: Lang) {
  return gamesFor(lang).map((x: any) => ({
    kind: 'game', name: t(x.name, lang), cat: t(x.group.title, lang), href: gameHref(x, (p) => path(lang, p), lang),
  }));
}

export const GET: APIRoute = () =>
  new Response(JSON.stringify(Object.fromEntries(LANGS.map((l) => [l, indeks(l)]))), {
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
