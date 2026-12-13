// Søkeindeksen til søket i menyen (src/components/Tools.astro): lekene og ordboka, per språk.
import type { APIRoute } from 'astro';
import { gamesFor, gameHref, dictSection, visible, langGroups, itemsOf, tdef, t } from '../lib/content';
import { path, LANGS, type Lang } from '../lib/i18n';

function indeks(lang: Lang) {
  const leker = gamesFor(lang).map((x: any) => ({
    kind: 'game', name: t(x.name, lang), cat: t(x.group.title, lang), href: gameHref(x, (p) => path(lang, p), lang),
  }));
  const ord = !visible(dictSection, lang) ? [] : langGroups(dictSection, lang).flatMap((g: any) =>
    itemsOf(g, lang).map((it: any) => ({ kind: 'dict', word: it.word, def: tdef(it, lang), cat: t(g.title, lang) })));
  return [...leker, ...ord];
}

export const GET: APIRoute = () =>
  new Response(JSON.stringify(Object.fromEntries(LANGS.map((l) => [l, indeks(l)]))), {
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
