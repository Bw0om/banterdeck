// Innstillinger du redigerer selv.
export const SITE_NAME = 'mittvors';
export const TAGLINE = 'Drikkeleker og vorsmoro – alle spiller fra sin egen telefon.';

// Google AdSense: lim inn client-ID (f.eks. 'ca-pub-1234567890123456') og slot-ID når du er godkjent.
// Tomme strenger = ingen annonser vises.
export const ADSENSE_CLIENT = '';
export const ADSENSE_SLOT = '';

// Kontaktadresse som vises på personvern- og om-siden.
export const CONTACT_EMAIL = 'post@mittvors.no';

// GitHub-repoet som innholdet ligger i (brukes av /admin og av forslag-funksjonen).
export const GITHUB_REPO = 'Bw0om/banterdeck';

const env: any = (typeof process !== 'undefined' && process.env) || {};

// Selgeren, slik det vises i salgsvilkårene (/no/vilkar).
export const SELGER = {
  navn: 'Flaten Kapital',
  orgnr: '931976532',
  adresse: 'Skanseløkka 21, 1383 Asker',
  epost: 'post@mittvors.no',
  telefon: '911 96 359',
};

// «Under utvikling»: sperrer siden bak en kode til alt er klart. Sett paa: false for å åpne siden.
// Sperren er bare et skjermbilde, ikke ekte sikkerhet – koden står i sidens kildekode.
// Vilkår, priser (Pluss), personvern og kvittering er alltid åpne, så Vipps kan se dem.
// Porten før lansering. MV_UTVIKLING=0 ved bygging slår den av (brukes av simulator-sjekken av appen på GitHub).
export const UTVIKLING = { paa: env.MV_UTVIKLING !== '0', kode: '1991' };
