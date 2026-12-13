export type Lang = 'en' | 'no';
export const LANGS: Lang[] = ['en', 'no'];
export const DEFAULT_LANG: Lang = 'en';

/** Legger på /no foran stien for norsk. Engelsk ligger på rota. */
export function path(lang: Lang, p: string): string {
  const clean = p === '/' ? '/' : p.replace(/\/$/, '');
  return lang === 'no' ? (clean === '/' ? '/no/' : '/no' + clean) : clean === '/' ? '/en' : clean;
}

/** Samme side på det andre språket. */
// Sider med ulike navn på norsk og engelsk (norsk sti uten /no → engelsk sti)
const NAVNEPAR: [string, string][] = [
  ['/rom', '/room'], ['/pluss', '/plus'], ['/gjeng', '/crew'],
  ['/vilkar', '/terms'], ['/kortstokk', '/deck'],
];
export function otherLangPath(lang: Lang, pathname: string): string {
  const clean = pathname.replace(/\/$/, '') || '/';
  if (lang === 'no') {
    const stripped = clean.replace(/^\/no(?=\/|$)/, '') || '/';
    const par = NAVNEPAR.find(([no]) => stripped === no);
    if (par) return par[1];
    // Norske sider uten engelsk utgave → engelsk forside
    if (/^\/(nyhetsrunden|statistikk|leker|vorsproven)(\/|$)/.test(stripped)) return '/en';
    return stripped === '/' ? '/en' : stripped;
  }
  if (clean === '/en') return '/no/';
  const par = NAVNEPAR.find(([, en]) => clean === en);
  if (par) return '/no' + par[0];
  return path('no', clean);
}

export const UI = {
  en: {
    locale: 'en',
    htmlLang: 'en',
    tagline: 'Drinking games and pre-party fun – everyone plays from their own phone.',
    nav: { home: 'Home', games: 'Drinking games', suggest: 'Suggest a game', about: 'About', privacy: 'Privacy', account: 'Profile' },
    openApp: 'Open the app',
    takeItWithYou: 'Put the party on your home screen',
    takeItBody:
      'The app is free, opens straight into the games and keeps the rules available offline.',
    copied: 'Copied',
    copyHint: 'Click to copy',
    copyRules: 'Copy the rules',
    moreGames: 'More drinking games',
    allGames: 'All drinking games',
    equipment: 'Equipment',
    players: 'players',
    breadcrumbHome: 'Home',
    gamesTitle: 'Drinking games',
    gamesLead: 'Clear rules for tonight – with cards, music, dice or nothing at all.',
    gamesDesc: (n: number) =>
      `Rules for ${n} drinking games: Ring of Fire, Fuck the Dealer, Ride the Bus, Horse Race, Opus, Thunderstruck and more.`,
    gateTitle: 'Are you over 18?',
    gateBody: 'The drinking games are for adults. Drink sensibly – and never drive after.',
    gateYes: 'Yes, I am over 18',
    gateNo: 'No, take me back',
    // Skjema
    suggestTitle: 'Suggest a game or a card',
    suggestLead: 'Know a game we are missing, or a card that belongs in one of ours? Send it in.',
    fName: 'Name or nickname',
    fNamePh: 'So we know who to thank',
    optional: 'optional',
    send: 'Submit',
    sending: 'Sending…',
    sentOk: 'Thanks! Your suggestion has been sent. Feel free to send another.',
    errGeneric: 'Something went wrong. Please try again.',
    errNetwork: 'Could not reach the server. Try again shortly.',
    suggestNotice: 'Suggestions are read through before anything goes live.',
    // Enhet
    getApp: 'Get it on your phone',
    iosSteps: 'In Safari: tap the Share button, then “Add to Home Screen”.',
    androidSteps: 'In Chrome: tap the menu, then “Install app” or “Add to Home screen”.',
    desktopSteps: 'You are on a computer. Open mittvors.no on your phone to add it to your home screen.',
    standalone: 'You are running the installed app. Nice.',
    // Konto
    accountTitle: 'Profile',
    accountLead: 'Sign in to keep your figure, your crews and your card decks on every device.',
    email: 'Email address',
    sendLink: 'Send me a sign-in link',
    linkSent: 'Check your inbox – the sign-in link is on its way.',
    linkBad: 'That sign-in link did not work. Request a new one below.',
    signOut: 'Sign out',
    signedInAs: 'Signed in as',
    save: 'Save',
    cancel: 'Cancel',
    delete: 'Delete',
    notConfigured:
      'Accounts are not set up yet. See the README for how to connect a free Supabase project.',
    // Toppnivå
    dictTitle: 'Slang dictionary',
    dictTab: 'Dictionary',
    ordTitle: 'Words',
    ordLead: 'Norwegian slang and old words worth reviving.',
    ordSearch: 'Search for a word…',
    uttrykkTitle: 'Expressions',
    uttrykkLead: 'Set phrases and proverbs.',
    uttrykkSearch: 'Search for an expression…',
    dictLead: 'Norwegian slang and expressions worth knowing, with what they actually mean.',
    dictSearch: 'Search the dictionary…',
    pickMode: 'What are you after?',
    search: 'Search',
    searchPh: 'Search the games…',
    searchHint: 'Type at least two letters.',
    noResults: 'Nothing found. Try another word.',
    results: 'results',
    close: 'Close',
    install: 'Add to home screen',
    langName: 'English',
    switchTo: 'Les på norsk',
    bannerNo: 'Denne siden finnes på norsk.',
    bannerGo: 'Bytt til norsk',
    bannerClose: 'Dismiss',
  },
  no: {
    locale: 'nb_NO',
    htmlLang: 'no',
    tagline: 'Drikkeleker og vorsmoro – alle spiller fra sin egen telefon.',
    nav: { home: 'Forside', games: 'Drikkeleker', suggest: 'Foreslå en lek', about: 'Om', privacy: 'Personvern', account: 'Profil' },
    openApp: 'Åpne appen',
    takeItWithYou: 'Ha vorset på hjemskjermen',
    takeItBody:
      'Appen er gratis, åpner rett i lekene, virker uten nett for reglene – og kan si fra når ukas Nyhetsrunde er ute.',
    copied: 'Kopiert',
    copyHint: 'Klikk for å kopiere',
    copyRules: 'Kopier reglene',
    moreGames: 'Flere drikkeleker',
    allGames: 'Alle drikkeleker',
    equipment: 'Utstyr',
    players: 'spillere',
    breadcrumbHome: 'Forside',
    gamesTitle: 'Drikkeleker',
    gamesLead: 'Klare regler til kveldens leker – med kortstokk, musikk, terninger eller helt uten utstyr.',
    gamesDesc: (n: number) =>
      `Regler til ${n} drikkeleker: Ring of Fire, Fuck the Dealer, Bussruta, Veddeløpet, Opus, Thunderstruck og flere.`,
    gateTitle: 'Er du over 18?',
    gateBody: 'Drikkelekene er for voksne. Drikk med vett – og aldri kjør etterpå.',
    gateYes: 'Ja, jeg er over 18',
    gateNo: 'Nei, ta meg tilbake',
    suggestTitle: 'Foreslå en lek eller et kort',
    suggestLead: 'Har dere en lek vi mangler, eller et kort som burde vært med i en av lekene? Send det inn.',
    fName: 'Navn eller kallenavn',
    fNamePh: 'Så vi vet hvem vi skal takke',
    optional: 'valgfritt',
    send: 'Send inn',
    sending: 'Sender…',
    sentOk: 'Takk! Forslaget er sendt inn. Send gjerne en til.',
    errGeneric: 'Noe gikk galt. Prøv igjen.',
    errNetwork: 'Fikk ikke kontakt med serveren. Prøv igjen om litt.',
    suggestNotice: 'Forslagene leses gjennom før noe legges ut.',
    getApp: 'Få den på telefonen',
    iosSteps: 'I Safari: trykk Del-knappen, så «Legg til på Hjem-skjerm».',
    androidSteps: 'I Chrome: trykk menyen, så «Installer app» eller «Legg til på startskjerm».',
    desktopSteps: 'Du er på en datamaskin. Åpne mittvors.no på telefonen for å legge den til på hjem-skjermen.',
    standalone: 'Du kjører den installerte appen. Fint.',
    accountTitle: 'Profil',
    accountLead: 'Logg inn for å ha figuren, gjengene og kortstokkene dine på alle enheter.',
    email: 'E-postadresse',
    sendLink: 'Send meg en innloggingslenke',
    linkSent: 'Sjekk innboksen – innloggingslenken er på vei.',
    linkBad: 'Innloggingslenken virket ikke. Be om en ny under.',
    signOut: 'Logg ut',
    signedInAs: 'Innlogget som',
    save: 'Lagre',
    cancel: 'Avbryt',
    delete: 'Slett',
    notConfigured: 'Kontoer er ikke satt opp ennå. Se README for hvordan du kobler til et gratis Supabase-prosjekt.',
    dictTitle: 'Ord & uttrykk',
    dictTab: 'Ordbok',
    ordTitle: 'Ord',
    ordLead: 'Slengord og gamle ord som fortjener et comeback – med hva de faktisk betyr.',
    ordSearch: 'Søk etter et ord …',
    uttrykkTitle: 'Uttrykk',
    uttrykkLead: 'Faste vendinger og ordtak – hva de betyr, og når du kan bruke dem.',
    uttrykkSearch: 'Søk etter et uttrykk eller ordtak …',
    dictLead: 'Slengord, faste vendinger, ordtak og gamle ord som fortjener et comeback – med hva de faktisk betyr.',
    dictSearch: 'Søk etter ord, uttrykk eller ordtak…',
    pickMode: 'Hva er du ute etter?',
    search: 'Søk',
    searchPh: 'Søk i leker, ord og uttrykk…',
    searchHint: 'Skriv minst to bokstaver.',
    noResults: 'Ingen treff. Prøv et annet ord.',
    results: 'treff',
    close: 'Lukk',
    install: 'Legg til på Hjem-skjerm',
    langName: 'Norsk',
    switchTo: 'Read in English',
    bannerNo: '',
    bannerGo: '',
    bannerClose: '',
  },
} as const;

export function ui(lang: Lang) {
  return UI[lang];
}
