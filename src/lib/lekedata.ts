// Innholdet i lekelista og på lekesidene, samlet på ett sted.
// Nettsiden bruker det (GamesIndex.astro, Game.astro), og appen får det samme med seg som fil (scripts/bygg-leker.mjs → ios/App/App/Leker).
import DECKS from '../data/decks.json';
import { PLUSS_SLUGS } from './plussleker';
import { romLenke, romLenkeGodkjent, ROMLEK } from './romlenke';
import { niva, provIAppen, HOOK, spillere } from './niva';
import { BARE_REGLER } from './godkjente';
import { spill, gamesFor, gameHref, langGroups, t, trules } from './content';
import { ui, path, type Lang } from './i18n';

/** Lekesider med «Spill i rommet» (når leken er sluppet – lib/godkjente.ts). */
export const ROMSIDER = ['pekeleken', 'jeg-har-aldri', 'enten-eller', 'kategorier', 'nodt-eller-sannhet', 'rygg-mot-rygg', 'ring-of-fire', 'forraeder', 'drikke-bingo', 'regelfabrikken', 'to-sannheter-og-en-logn', 'sannhet-eller-drikk', 'tanken-bak-sangen', 'over-eller-under', 'veddelopet', 'pyramiden', 'president', 'gris', 'bussruta', 'drikke-yatzy', 'nyhetsrunden', 'hvem-skrev-det', 'bloffquizen', 'samme-svar', 'spionen', 'hvem-er-jeg', 'skal-refleksen', 'hemmelig-oppdrag'];
/** Lekesider med et digitalt verktøy (DigitalLek.astro) i tillegg til kortstokkene i decks.json. */
export const DIGITAL = ['power-hour', 'snurr-flasken', 'drikke-yatzy', 'to-sannheter-og-en-logn', 'over-eller-under', 'fuck-the-dealer', 'krig', 'veddelopet', 'bussruta', 'terningen-bestemmer', '21-med-terninger', 'opus', 'regelfabrikken', 'pyramiden', 'president', 'gris'];
export const NIVA_TEKST: Record<string, [string, string]> = { rom: ['Spilles fra hver sin telefon', 'Played from your own phones'], app: ['Telefonen er kortstokken', 'The phone is the deck'], regler: ['Bare regler', 'Just the rules'] };

/** Hva lekesiden tilbyr på dette språket: rom, verktøy og Pluss (ikke for rent norske leker på engelsk side). */
export function lekFlagg(game: any, lang: Lang) {
  const verktoySprak = lang === 'no' || (lang === 'en' && !game.only && !(game.group && game.group.only));
  const iRom = verktoySprak && ROMSIDER.includes(game.slug) && romLenkeGodkjent(game.slug);
  const harVerktoy = verktoySprak && (!!(DECKS as any)[game.slug] || game.slug === 'drikke-bingo' || DIGITAL.includes(game.slug));
  const plussLek = verktoySprak && PLUSS_SLUGS.includes(game.slug);
  return { verktoySprak, iRom, harVerktoy, plussLek };
}

/** Reglene som avsnitt og punktlister («b|» foran en linje = punkt). */
export function regelBlokker(rules: string[]) {
  const blocks: { type: 'p' | 'ul'; items: string[] }[] = [];
  for (const r of rules) {
    if (r.startsWith('b|')) {
      const last = blocks[blocks.length - 1];
      if (last && last.type === 'ul') last.items.push(r.slice(2));
      else blocks.push({ type: 'ul', items: [r.slice(2)] });
    } else blocks.push({ type: 'p', items: [r] });
  }
  return blocks;
}

/** Alt den native lekesiden viser (LekesideSkjerm.swift) – uten bildene. */
export function lekeside(game: any, lang: Lang) {
  const L = ui(lang);
  const no = lang === 'no';
  const name = t(game.name, lang);
  const { iRom, harVerktoy, plussLek } = lekFlagg(game, lang);
  const rules: string[] = trules(game, lang);
  const lekNiva = niva(game.slug);
  const forslag = lekNiva === 'regler' ? provIAppen(game, gamesFor(lang)) : [];
  // Samme gruppe først – en liste over alle blir bare støy
  const others = gamesFor(lang).filter((x) => x.slug !== game.slug && x.group.id === game.group.id);
  const href = (x: any) => gameHref(x, (p) => path(lang, p), lang);
  const flere = `${L.moreGames}: ${t(game.group.title, lang).toLowerCase()}`;
  return {
    skjerm: 'lekeside', slug: game.slug, navn: name, fra: game.fra || '', niva: lekNiva, nivaTekst: NIVA_TEKST[lekNiva][no ? 0 : 1],
    pl: `${game.pl} ${no ? 'spillere' : 'players'}`, utstyr: t(game.gear, lang), gruppe: t(game.group.title, lang),
    iRom, romHref: iRom ? romLenke(game.slug, '', lang) : '', harVerktoy, pluss: plussLek,
    link: game.link ? { href: game.link.href, label: game.link.label } : null,
    kopier: name + '\n' + rules.map((r) => r.replace(/^b\|/, '• ')).join('\n'),
    regler: regelBlokker(rules),
    forslag: forslag.map((x: any) => ({ href: href(x), navn: t(x.name, lang), hook: HOOK[x.slug] ? HOOK[x.slug][no ? 0 : 1] : '' })),
    flere: others.map((x) => ({ href: href(x), navn: t(x.name, lang), pl: `${x.pl} ${no ? 'spillere' : 'players'}` })),
    tekst: no ? {
      tilbake: 'Tilbake', sendtInn: 'Sendt inn av', alkfri: 'Alkoholfri modus', rom: 'Spill i rommet', enTelefon: 'Bare én telefon', start: 'Start leken',
      slik: 'Slik spiller dere', kopier: L.copyRules, kopiert: L.copied, likerDere: 'Liker dere denne?', provEn: 'Prøv en dere spiller fra hver deres telefon', lagRom: 'Lag et rom – det er gratis',
      flere, alle: L.allGames, pluss: 'Pluss', plussTekst: `Spill ${name} på mobilen med mittvors pluss. Reglene er gratis.`,
    } : {
      tilbake: 'Back', sendtInn: 'Submitted by', alkfri: 'Alcohol-free mode', rom: 'Play in the room', enTelefon: 'Just one phone', start: 'Start the game',
      slik: 'How to play', kopier: L.copyRules, kopiert: L.copied, likerDere: 'Like this game?', provEn: 'Try one you play from your own phones', lagRom: 'Create a room – it’s free',
      flere, alle: L.allGames, pluss: 'Pluss', plussTekst: `Play ${name} on your phone with mittvors pluss. The rules are free.`,
    },
  };
}

// Rekkefølgen i toppen av lista: de som får folk hekta først
const TOPP = ['spionen', 'hvem-skrev-det', 'bloffquizen', 'pekeleken', 'nyhetsrunden', 'ring-of-fire', 'forraeder', 'regelfabrikken', 'samme-svar',
  'pyramiden', 'bussruta', 'hvem-er-jeg', 'to-sannheter-og-en-logn', 'drikke-bingo', 'skal-refleksen', 'jeg-har-aldri', 'president', 'gris'];
const rang = (s: string) => { const i = TOPP.indexOf(s); return i === -1 ? 99 : i; };

/** Lekelista, delt i de tre nivåene og sortert slik den vises. `g` er selve leken (til bildet). */
export function lekeliste(lang: Lang) {
  const no = lang === 'no';
  const PL = new Set(PLUSS_SLUGS);
  const synlige = gamesFor(lang);
  const gruppeNavn: Record<string, string> = Object.fromEntries(langGroups(spill, lang).map((g: any) => [g.id, t(g.title, lang)]));
  /** Første setning av reglene, som kort beskrivelse. */
  function kort(g: any) {
    const r = (g.rules && (g.rules[lang] || g.rules.no)) || [];
    const f = String((r.find((x: string) => !x.startsWith('b|')) || r[0] || '')).replace(/^b\|/, '');
    const s = f.split(/(?<=[.!?])\s/)[0] || f;
    return s.length > 110 ? s.slice(0, 107).trimEnd() + '…' : s;
  }
  const leker = synlige.map((g: any) => {
    const [min, maks] = spillere(g.pl);
    const utstyr = t(g.gear, lang), gn = gruppeNavn[g.group.id] || '';
    return { g, slug: g.slug as string, navn: t(g.name, lang), niva: BARE_REGLER.includes(g.slug) ? 'regler' as const : niva(g.slug), href: gameHref(g, (p) => path(lang, p), lang),
      om: HOOK[g.slug] ? HOOK[g.slug][no ? 0 : 1] : kort(g), utstyr, pl: g.pl as string, min, maks, gruppe: g.group.id as string,
      gruppeNavn: gn, pluss: PL.has(g.slug), q: `${t(g.name, 'no')} ${t(g.name, 'en')} ${utstyr} ${gn}`.toLowerCase() };
  });
  const rom = leker.filter((x) => x.niva === 'rom').sort((a, b) => rang(a.slug) - rang(b.slug));
  const app = leker.filter((x) => x.niva === 'app').sort((a, b) => rang(a.slug) - rang(b.slug) || a.navn.localeCompare(b.navn, 'nb'));
  const regler = leker.filter((x) => x.niva === 'regler').sort((a, b) => a.navn.localeCompare(b.navn, 'nb'));
  return { synlige, rom, app, regler };
}

/** Tekstene i den native lekelista (LekerSkjerm.swift). */
export function lekerTekst(lang: Lang) {
  const L = ui(lang);
  const no = lang === 'no';
  return {
    tittel: L.gamesTitle, sok: no ? 'Søk etter lek eller utstyr …' : 'Search games or equipment…', alle: no ? 'Alle' : 'All', rom: no ? 'I appen' : 'In the app', app: no ? 'Telefonen hjelper' : 'Phone helps', regler: no ? 'Bare regler' : 'Just rules',
    forTo: no ? 'For to' : 'For two', seks: no ? '6 eller flere' : '6 or more', bareGratis: no ? 'Bare gratis' : 'Free only', alkfri: no ? 'Alkoholfri' : 'Alcohol-free',
    romH2: no ? 'Spill fra hver sin telefon' : 'Play from your own phones', romP: no ? 'Én lager et rom, resten blir med på koden.' : 'One person creates a room, everyone else joins with the code.',
    appH2: no ? 'Telefonen er kortstokken' : 'The phone is the deck', appP: no ? 'Én telefon på bordet – dere trenger ikke noe annet.' : 'One phone on the table – you don’t need anything else.',
    reglerH2: no ? 'Klassikere – bare regler' : 'Classics – just the rules', reglerP: no ? 'Kopper, baller og konkurranseinstinkt.' : 'Cups, balls and competitive spirit.',
    ingen: L.noResults, pluss: 'Pluss', gratis: no ? 'Gratis' : 'Free', alderTittel: L.gateTitle, alderTekst: L.gateBody, alderJa: L.gateYes, alderNei: L.gateNo,
  };
}

/** Leken i rommet som hører til lekesiden (id i lekelista i rom.ts), eller «». */
export function romLek(slug: string): string { return ROMLEK[slug] || ''; }
