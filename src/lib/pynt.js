// Pynt til figuren i stua, og temaer for stua. Felles for server (rom.ts), telefonene og TV-en.
// Alt er gratis og låses opp ved å spille. Sesongting kan bare låses opp og brukes i sesongen – de kommer igjen neste år.

/** Hva figuren kan ha på seg. slot: hode | ansikt | bryst | venn (kjæledyr ved siden av). */
export const PYNT = [
  { id: 'partyhatt', slot: 'hode', navn: ['Partyhatt', 'Party hat'], laas: ['Spill din første kveld', 'Play your first night'], kvelder: 1 },
  { id: 'krone', slot: 'hode', navn: ['Krone', 'Crown'], laas: ['Vinn kvelden', 'Win the night'], kaaring: 'vinner' },
  { id: 'glorie', slot: 'hode', navn: ['Glorie', 'Halo'], laas: ['Slipp unna med færrest slurker', 'Get away with the fewest sips'], kaaring: 'slapp' },
  { id: 'cowboyhatt', slot: 'hode', navn: ['Cowboyhatt', 'Cowboy hat'], laas: ['Bryt ringen i Ring of Fire', 'Break the ring in Ring of Fire'], kaaring: 'ring' },
  { id: 'topphatt', slot: 'hode', navn: ['Flosshatt', 'Top hat'], laas: ['Bli Børskongen', 'Become the Market king'], kaaring: 'bors' },
  { id: 'hjelm', slot: 'hode', navn: ['Hjelm', 'Helmet'], laas: ['Bli Mest mobbet', 'Be the most picked on'], kaaring: 'mobbet' },
  { id: 'lue', slot: 'hode', navn: ['Gjenglue', 'Crew beanie'], laas: ['Spill en kveld med gjengen din', 'Play a night with your crew'], gjeng: true },
  { id: 'nisselue', slot: 'hode', navn: ['Nisselue', 'Santa hat'], laas: ['Spill en kveld i desember', 'Play a night in December'], sesong: 'jul' },
  { id: 'solbriller', slot: 'ansikt', navn: ['Solbriller', 'Sunglasses'], laas: ['Bli Kveldens tørstigste', 'Be thirstiest of the night'], kaaring: 'torst' },
  { id: 'nerdebriller', slot: 'ansikt', navn: ['Quizbriller', 'Quiz glasses'], laas: ['Bli Quizmester', 'Become Quiz master'], kaaring: 'quiz' },
  { id: 'medalje', slot: 'bryst', navn: ['Medalje', 'Medal'], laas: ['Spill ti kvelder', 'Play ten nights'], kvelder: 10 },
  { id: 'sloyfe', slot: 'bryst', navn: ['17. mai-sløyfe', '17 May ribbon'], laas: ['Spill en kveld i mai', 'Play a night in May'], sesong: '17mai' },
  { id: 'hund', slot: 'venn', navn: ['Hund', 'Dog'], laas: ['Bli Mest gavmild', 'Be the most generous'], kaaring: 'gavmild' },
  { id: 'katt', slot: 'venn', navn: ['Katt', 'Cat'], laas: ['Spill tre kvelder', 'Play three nights'], kvelder: 3 },
  { id: 'and', slot: 'venn', navn: ['And', 'Duck'], laas: ['Spill fem kvelder', 'Play five nights'], kvelder: 5 },
  { id: 'sel', slot: 'venn', navn: ['Sel', 'Seal'], laas: ['Spill to kvelder', 'Play two nights'], kvelder: 2 },
  // Flere ting å låse opp ved å spille (okt 2026): hatter, briller, på brystet og kjæledyr
  { id: 'caps', slot: 'hode', navn: ['Caps', 'Cap'], laas: ['Spill fire kvelder', 'Play four nights'], kvelder: 4 },
  { id: 'bottehatt', slot: 'hode', navn: ['Bøttehatt', 'Bucket hat'], laas: ['Spill seks kvelder', 'Play six nights'], kvelder: 6 },
  { id: 'vikinghjelm', slot: 'hode', navn: ['Vikinghjelm', 'Viking helmet'], laas: ['Spill åtte kvelder', 'Play eight nights'], kvelder: 8 },
  { id: 'kokkelue', slot: 'hode', navn: ['Kokkelue', 'Chef’s hat'], laas: ['Spill tolv kvelder', 'Play twelve nights'], kvelder: 12 },
  { id: 'bandana', slot: 'hode', navn: ['Bandana', 'Bandana'], laas: ['Spill femten kvelder', 'Play fifteen nights'], kvelder: 15 },
  { id: 'pirathatt', slot: 'hode', navn: ['Pirathatt', 'Pirate hat'], laas: ['Spill tjue kvelder', 'Play twenty nights'], kvelder: 20 },
  { id: 'hjertebriller', slot: 'ansikt', navn: ['Hjertebriller', 'Heart glasses'], laas: ['Spill tre kvelder', 'Play three nights'], kvelder: 3 },
  { id: 'monokel', slot: 'ansikt', navn: ['Monokel', 'Monocle'], laas: ['Spill sju kvelder', 'Play seven nights'], kvelder: 7 },
  { id: 'tredbriller', slot: 'ansikt', navn: ['3D-briller', '3D glasses'], laas: ['Spill ni kvelder', 'Play nine nights'], kvelder: 9 },
  { id: 'skibriller', slot: 'ansikt', navn: ['Skibriller', 'Ski goggles'], laas: ['Spill tolv kvelder', 'Play twelve nights'], kvelder: 12 },
  { id: 'oyelapp', slot: 'ansikt', navn: ['Øyelapp', 'Eye patch'], laas: ['Spill femten kvelder', 'Play fifteen nights'], kvelder: 15 },
  { id: 'slips', slot: 'bryst', navn: ['Slips', 'Tie'], laas: ['Spill to kvelder', 'Play two nights'], kvelder: 2 },
  { id: 'tversoversloyfe', slot: 'bryst', navn: ['Tversoversløyfe', 'Bow tie'], laas: ['Spill fem kvelder', 'Play five nights'], kvelder: 5 },
  { id: 'blomsterkrans', slot: 'bryst', navn: ['Blomsterkrans', 'Flower lei'], laas: ['Spill åtte kvelder', 'Play eight nights'], kvelder: 8 },
  { id: 'skjerf', slot: 'bryst', navn: ['Skjerf', 'Scarf'], laas: ['Spill elleve kvelder', 'Play eleven nights'], kvelder: 11 },
  { id: 'sheriffstjerne', slot: 'bryst', navn: ['Sheriffstjerne', 'Sheriff star'], laas: ['Spill tjue kvelder', 'Play twenty nights'], kvelder: 20 },
  { id: 'kanin', slot: 'venn', navn: ['Kanin', 'Rabbit'], laas: ['Spill seks kvelder', 'Play six nights'], kvelder: 6 },
  { id: 'pingvin', slot: 'venn', navn: ['Pingvin', 'Penguin'], laas: ['Spill ni kvelder', 'Play nine nights'], kvelder: 9 },
  { id: 'skilpadde', slot: 'venn', navn: ['Skilpadde', 'Turtle'], laas: ['Spill tolv kvelder', 'Play twelve nights'], kvelder: 12 },
  // Eierens egne: deles aldri ut, vises ikke i andres garderobe. Serveren legger dem til for eierkontoen (se konto.ts).
  { id: 'eierkrone', slot: 'hode', navn: ['Eierkrona', 'Owner crown'], laas: ['', ''], eier: true },
  { id: 'axolotl', slot: 'venn', navn: ['Axolotlen', 'The axolotl'], laas: ['', ''], eier: true },
  // Bare til Sondre
  { id: 'mainecoon', slot: 'venn', navn: ['Maine coon', 'Maine coon'], laas: ['', ''], eier: true },
  // Bare til Ida
  { id: 'idakrans', slot: 'hode', navn: ['Idas blomsterkrans', 'Ida’s flower crown'], laas: ['', ''], eier: true },
  { id: 'idapanda', slot: 'venn', navn: ['Idas panda', 'Ida’s panda'], laas: ['', ''], eier: true },
  // Bevegelser: figuren gjør «din» bevegelse når du trykker på deg selv i stua
  { id: 'vink', slot: 'beveg', navn: ['Vink', 'Wave'], laas: ['Spill din første kveld', 'Play your first night'], kvelder: 1 },
  { id: 'dans', slot: 'beveg', navn: ['Dans', 'Dance'], laas: ['Spill tre kvelder', 'Play three nights'], kvelder: 3 },
  { id: 'bukk', slot: 'beveg', navn: ['Bukk', 'Bow'], laas: ['Bli Mest gavmild', 'Be the most generous'], kaaring: 'gavmild' },
  { id: 'snurr', slot: 'beveg', navn: ['Snurr', 'Spin'], laas: ['Vinn kvelden', 'Win the night'], kaaring: 'vinner' },
  { id: 'gitar', slot: 'beveg', navn: ['Luftgitar', 'Air guitar'], laas: ['Spill sju kvelder', 'Play seven nights'], kvelder: 7 },
  { id: 'moon', slot: 'beveg', navn: ['Moonwalk', 'Moonwalk'], laas: ['Spill ti kvelder', 'Play ten nights'], kvelder: 10 },
];
export const SLOTS = ['hode', 'ansikt', 'bryst', 'venn', 'beveg'];
/** Det en konto kan se i garderoben: alt, unntatt eierens egne ting (med mindre kontoen har dem). */
export function synligPynt(laast) { const har = new Set(laast || []); return PYNT.filter((p) => !p.eier || har.has(p.id)); }
/** Bevegelsen alle kan gjøre uten konto. */
export const BEVEG_GRATIS = 'vink';
export function erBeveg(id) { const p = AV_ID[id]; return !!p && p.slot === 'beveg'; }
const AV_ID = Object.fromEntries(PYNT.map((p) => [p.id, p]));

/** Stua kan se annerledes ut. Pluss-temaene velger verten når rommet har Pluss. Julebordstua er gratis i desember. */
export const TEMAER = [
  { id: 'stue', navn: ['Stua', 'The living room'], pluss: false },
  { id: 'hytte', navn: ['Hytta', 'The cabin'], pluss: false },
  { id: 'julebord', navn: ['Julebordet', 'The Christmas party'], pluss: true, gratisI: 'jul' },
];

/** Gulv og lys i rommet. Disko krever Pluss i rommet; lyslenka låses opp som før (fem kvelder). */
export const STIL = { gulv: ['fliser', 'disko'], lys: ['lampe', 'lys', 'diskokule'] };
export const STIL_PLUSS = ['disko', 'diskokule'];
export function rensStil(st) {
  st = st && typeof st === 'object' ? st : {};
  return { gulv: STIL.gulv.includes(st.gulv) ? st.gulv : 'fliser', lys: STIL.lys.includes(st.lys) ? st.lys : 'lampe' };
}
/** Rommet slik verten sist hadde det: lagres sammen med pynten på kontoen. */
export function rensRom(r) {
  if (!r || typeof r !== 'object') return null;
  const st = rensStil(r);
  return { tema: temaFor(r.tema).id, gulv: st.gulv, lys: st.lys, ekstra: (Array.isArray(r.ekstra) ? r.ekstra : []).map(String).filter((id, i, a) => EKSTRA.some((e) => e.id === id) && a.indexOf(id) === i) };
}

/** Hvilken sesong det er nå (norsk tid): 'jul' fra 24. november ut året, '17mai' 1.–17. mai, ellers null. */
export function sesong(naa) {
  const d = new Date(naa || Date.now());
  const o = new Date(d.toLocaleString('en-US', { timeZone: 'Europe/Oslo' }));
  const m = o.getMonth() + 1, dag = o.getDate();
  if ((m === 11 && dag >= 24) || m === 12) return 'jul';
  if (m === 5 && dag <= 17) return '17mai';
  return null;
}
/** Kan pynten brukes nå? Sesongpynt bare i sesongen. */
export function kanBrukes(id, naa) { const p = AV_ID[id]; return !!p && (!p.sesong || p.sesong === sesong(naa)); }

/* Frisyre og farger: gratis fra start, ingenting å låse opp. Bare appens egne farger pluss naturlige hår- og hudtoner,
   så ingen figur ser fremmed ut i stua. Lagres i samme valg som pynten: haar, fh (hår), fhud, ftopp (genser), fhode (hatten). */
export const FRISYRER = ['kort', 'sidebena', 'midtskill', 'quiff', 'undercut', 'hanekam', 'krus', 'snau', 'mullet', 'pannelugg', 'langrett', 'lang', 'fletter', 'tuer', 'hestehale', 'bolle', 'afro', 'langkrus'];
/** Kroppen: jente eller gutt. Uten valg er figuren nøytral (verken kjole eller brede skuldre) – det er også valget
    for den som ikke vil ha noen av delene. Gratis som frisyren. */
export const KROPPER = ['jente', 'gutt'];
/** Skjegg: gratis som frisyren. Tegnes i hårfargen. */
export const SKJEGG = ['ingen', 'bart', 'stubb', 'fullskjegg'];
export const FARGER = {
  fh: ['#16120F', '#7A4A2A', '#E8C15C', '#FF5B1F', '#FF9CC2', '#63E2A8', '#5A8DEE'],
  fhud: ['#F2C6A0', '#E9B48F', '#C98D63', '#8D5A3B', '#5E3A24'],
  ftopp: ['#FF5B1F', '#FFD23F', '#63E2A8', '#FF9CC2', '#5A8DEE', '#1C1B1F', '#FFF8EE'],
  fhode: ['#B9773F', '#1C1B1F', '#5A8DEE', '#FF5B1F', '#FF9CC2', '#63E2A8', '#FFD23F', '#E2363B'],
};
/** Hatter som kan farges, og fargen de er tegnet med (den byttes ut). Krone og glorie er alltid gull. */
export const FARGBAR = { cowboyhatt: '#B9773F', topphatt: '#1C1B1F', hjelm: '#FFD23F', lue: '#63E2A8', partyhatt: '#FF5B1F', nisselue: '#E2363B', caps: '#5A8DEE', bottehatt: '#63E2A8', bandana: '#E2363B' };

/** Rens et valg {hode, ansikt, bryst, venn, beveg, haar, kropp, fh, fhud, ftopp, fhode}: kjente id-er, i riktig slot, låst opp,
    i sesong – og frisyre og farger bare fra listene over. */
export function rensPynt(valg, laast, naa) {
  const ut = {};
  if (!valg || typeof valg !== 'object') return ut;
  const har = new Set(laast || []);
  SLOTS.forEach((s) => {
    const id = valg[s]; const p = typeof id === 'string' ? AV_ID[id] : null;
    if (p && p.slot === s && har.has(id) && kanBrukes(id, naa)) ut[s] = id;
  });
  if (FRISYRER.includes(valg.haar)) ut.haar = valg.haar;
  if (KROPPER.includes(valg.kropp)) ut.kropp = valg.kropp;
  if (SKJEGG.includes(valg.skjegg) && valg.skjegg !== 'ingen') ut.skjegg = valg.skjegg;
  Object.keys(FARGER).forEach((k) => { if (FARGER[k].includes(valg[k])) ut[k] = valg[k]; });
  const rom = rensRom(valg.rom); if (rom) ut.rom = rom;
  return ut;
}

/** Det en gjest uten konto kan velge når hen blir med: bare det som er gratis (kropp, frisyre, skjegg, farger). */
export function gjestPynt(valg) { const ut = rensPynt(valg, []); delete ut.rom; return ut; }

/**
 * Hva som låses opp når kvelden er over. kaaringer: [{kode, id}] (kode = vinner/torst/slapp/ring/bors/quiz/gavmild/mobbet),
 * spillere: [{id, konto}], kvelder: {konto: antall kvelder etter denne}. Gir {konto: [pynt-id …]}.
 */
export function laasOppForKveld({ kaaringer, spillere, kvelder, gjengKveld, naa }) {
  const ut = {};
  const gi = (konto, id) => { if (!konto || !id) return; (ut[konto] = ut[konto] || []).includes(id) || ut[konto].push(id); };
  const s = sesong(naa);
  (spillere || []).forEach((p) => {
    if (!p.konto) return;
    const n = (kvelder && kvelder[p.konto]) || 0;
    PYNT.forEach((x) => {
      if (x.kvelder && n >= x.kvelder) gi(p.konto, x.id);
      if (x.gjeng && gjengKveld) gi(p.konto, x.id);
      if (x.sesong && x.sesong === s) gi(p.konto, x.id);
    });
  });
  (kaaringer || []).forEach((k) => {
    const x = PYNT.find((p) => p.kaaring === k.kode); if (!x) return;
    const p = (spillere || []).find((sp) => sp.id === k.id);
    if (p) gi(p.konto, x.id);
  });
  return ut;
}

export function pyntNavn(id, lang) { const p = AV_ID[id]; return p ? p.navn[lang === 'en' ? 1 : 0] : id; }
export function temaFor(id) { return TEMAER.find((t) => t.id === id) || TEMAER[0]; }
/** Kan rommet bruke temaet? Pluss-temaer krever Pluss i rommet, unntatt i sesongen der temaet er gratis. */
export function temaLov(id, harPluss, naa) { const t = temaFor(id); return !t.pluss || !!harPluss || (t.gratisI && t.gratisI === sesong(naa)); }

/** Figuren ser lik ut hver kveld for en konto: en kort nøkkel laget av konto-id-en (aldri selve id-en). */
export function figurNokkel(konto) {
  let h = 2166136261; const t = String(konto);
  for (let i = 0; i < t.length; i++) { h ^= t.charCodeAt(i); h = Math.imul(h, 16777619); }
  return 'k' + (h >>> 0).toString(36);
}

/** Små ting i rommet. Verten låser dem opp – med kontoen sin, eller ved det som skjer i rommet. */
export const EKSTRA = [
  { id: 'plante', navn: ['Plante', 'Plant'], laas: ['Tre kvelder på kontoen din', 'Three nights on your account'], kvelder: 3 },
  { id: 'lys', navn: ['Lyslenke', 'String lights'], laas: ['Fem kvelder på kontoen din', 'Five nights on your account'], kvelder: 5 },
  { id: 'plakat', navn: ['Nyhetsplakat', 'News poster'], laas: ['Bli Quizmester', 'Become Quiz master'], pynt: 'nerdebriller' },
  { id: 'platespiller', navn: ['Platespiller', 'Record player'], laas: ['Spill Låtbekjennelsen i rommet', 'Play Låtbekjennelsen in this room'], lek: 'tanken-bak-sangen' },
];
/** Kan verten slå på denne tingen? vert: {kvelder, laast}, historikk: lekene som er spilt i rommet. */
export function ekstraLov(id, vert, historikk) {
  const e = EKSTRA.find((x) => x.id === id); if (!e) return false;
  const v = vert || {};
  if (e.kvelder) return (v.kvelder || 0) >= e.kvelder;
  if (e.pynt) return (v.laast || []).includes(e.pynt);
  if (e.lek) return JSON.stringify(historikk || []).includes(e.lek);
  return false;
}
