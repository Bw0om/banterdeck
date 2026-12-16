// Oppdrag (eier, 16. des 2026): dagens stempel, ukens oppdrag og invitasjoner som gir vorskroner også mellom vorsene.
// Serveren teller (sky/src/db.ts oppdrag_tell) når noe skjer – aldri telefonen. Alle har de samme oppdragene samme dag
// og uke, så gjengen jobber mot det samme. Ny dag og ny uke starter kl. 06 norsk tid, så en vorskveld ikke kuttes
// ved midnatt. Kronene her kommer i tillegg til taket per dag for leker (KRONER.dagstak).

export const OPPDRAG = {
  dagKr: 10,          // dagens stempel
  ukeKr: 40,          // hvert av ukens tre oppdrag
  kisteKr: 40,        // ukeskista: når stempelkortet er fullt
  stempler: 7,        // stempler på kortet (dagene trenger ikke komme etter hverandre)
  vervKr: 100,        // til begge, når vennen har spilt vervLeker leker sammen med deg
  vervLeker: 3,
  vervMaaned: 5,      // invitasjoner med vorskroner per verver per 30 dager
};

/** hva = det som telles (nøklene oppdrag_tell får), mal = hvor mange som trengs */
const DAG = [
  { id: 'besok', hva: 'besok', mal: 1, nb: 'Besøk en annens leilighet', en: 'Visit someone’s apartment' },
  { id: 'lik', hva: 'lik', mal: 1, nb: 'Lik en leilighet du besøker', en: 'Like an apartment you visit' },
  { id: 'gave', hva: 'gave', mal: 1, nb: 'Gi en venn en gave fra Sekken', en: 'Give a friend a gift from your bag' },
  { id: 'lek', hva: 'leker', mal: 1, nb: 'Spill en lek med minst tre', en: 'Play a game with at least three people' },
];
const UKE = [
  { id: 'leker8', hva: 'leker', mal: 8, nb: 'Spill 8 leker', en: 'Play 8 games' },
  { id: 'seire3', hva: 'seire', mal: 3, nb: 'Vinn 3 leker', en: 'Win 3 games' },
  { id: 'quiz', hva: 'quiz', mal: 1, nb: 'Vinn Kategorikongen', en: 'Win Category King' },
  { id: 'skaal', hva: 'skaal', mal: 1, nb: 'Vinn Skålsprinten', en: 'Win the Cheers Sprint' },
  { id: 'vert', hva: 'vert', mal: 1, nb: 'Vær vert for en kveld', en: 'Host a night' },
  { id: 'stor', hva: 'stor', mal: 1, nb: 'Spill en lek med 5 eller flere', en: 'Play a game with 5 or more people' },
  { id: 'bytte', hva: 'bytte', mal: 1, nb: 'Gjennomfør et bytte med en venn', en: 'Complete a trade with a friend' },
  { id: 'besok3', hva: 'besok', mal: 3, nb: 'Besøk 3 andres leiligheter', en: 'Visit 3 other apartments' },
];

const datoFmt = new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/Oslo', year: 'numeric', month: '2-digit', day: '2-digit' });

/** Dagen og uka (mandagen) akkurat nå, regnet fra kl. 06 norsk tid: { dag: '2026-12-16', uke: '2026-12-14' } */
export function periode(ms = Date.now()) {
  const dag = datoFmt.format(new Date(ms - 6 * 60 * 60 * 1000));
  const d = new Date(dag + 'T12:00:00Z');
  d.setUTCDate(d.getUTCDate() - ((d.getUTCDay() + 6) % 7));
  return { dag, uke: d.toISOString().slice(0, 10) };
}

function hash(s) { let h = 2166136261; for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619); return h >>> 0; }

/** Dagens oppdrag (samme for alle). periode = nøkkelen i tabellen oppdrag. */
export function dagens(dag) {
  const o = DAG[hash('d' + dag) % DAG.length];
  return { ...o, periode: 'd' + dag, kr: OPPDRAG.dagKr, dag: true };
}

/** Ukens tre oppdrag: alltid «spill 8 leker», pluss to andre som skifter hver uke */
export function ukens(uke) {
  const rest = UKE.slice(1), valgt = [UKE[0]];
  let h = hash('u' + uke);
  while (valgt.length < 3) { const o = rest[h % rest.length]; if (!valgt.includes(o)) valgt.push(o); h = hash(String(h)); }
  return valgt.map((o) => ({ ...o, periode: 'u' + uke, kr: OPPDRAG.ukeKr, dag: false }));
}

/** Teksten til et oppdrag, et stempelkort eller en invitasjon, på språket til telefonen */
export function oppdragTekst(id, en) {
  const o = [...DAG, ...UKE].find((x) => x.id === id);
  if (o) return en ? o.en : o.nb;
  if (id.startsWith('kiste')) return en ? 'Week chest' : 'Ukeskista';
  if (id.startsWith('v:')) return en ? 'A friend you invited has played 3 games with you' : 'En venn du inviterte har spilt 3 leker med deg';
  if (id.startsWith('i:')) return en ? 'You have played 3 games with the friend who invited you' : 'Du har spilt 3 leker med vennen som inviterte deg';
  if (id.startsWith('niva:')) return en ? `You reached level ${id.slice(5)}` : `Du nådde nivå ${id.slice(5)}`;
  if (id.startsWith('mellomlegg')) return en ? 'Making the apartment bigger now costs less. You get back what you paid extra' : 'Å utvide leiligheten koster mindre nå. Du får tilbake det du betalte ekstra';
  if (id.startsWith('vert:')) return en ? 'Host bonus: friends played a whole game at your place' : 'Vertsbonus: venner spilte en hel lek hos deg';
  return id;
}
