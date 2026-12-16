// Prøver databasefunksjonene mot den lokale testdatabasen: «npx wrangler d1 migrations apply mittvors --local», så «node prov-db.mjs».
import { getPlatformProxy } from 'wrangler';
import { d1Rpc } from './src/db.ts';
const p = await getPlatformProxy();
const rpc = d1Rpc(p.env.DB);
let feilet = 0;
const sjekk = (navn, ok, info) => { if (!ok) feilet++; console.log((ok ? 'OK   ' : 'FEIL ') + navn + (!ok && info !== undefined ? ' – ' + JSON.stringify(info) : '')); };
const A = 'bruker-' + crypto.randomUUID(), B = 'bruker-' + crypto.randomUUID();

// profil og pynt
let x = await rpc('pynt_hent', { p_user: A });
sjekk('pynt_hent: tom konto', x.laast.length === 0 && x.kvelder === 0 && JSON.stringify(x.valgt) === '{}', x);
sjekk('pynt_laas_opp: to nye', (await rpc('pynt_laas_opp', { p_user: A, p_ider: ['hatt', 'krone'] })).length === 2);
x = await rpc('pynt_laas_opp', { p_user: A, p_ider: ['hatt', 'sløyfe'] });
sjekk('pynt_laas_opp: bare det nye kommer tilbake', x.length === 1 && x[0] === 'sløyfe', x);
await rpc('pynt_velg', { p_user: A, p_valg: { hode: 'krone' } });
sjekk('kveld_tell', (await rpc('kveld_tell', { p_user: A })) === 1 && (await rpc('kveld_tell', { p_user: A })) === 2);
x = await rpc('pynt_hent', { p_user: A });
sjekk('pynt_hent: alt husket', x.laast.length === 3 && x.valgt.hode === 'krone' && x.kvelder === 2, x);
const navn = 'Test' + Math.floor(Math.random() * 1e9);
sjekk('brukernavn: ledig → satt → opptatt', (await rpc('brukernavn_ledig', { p_brukernavn: navn })) === true && (await rpc('sett_brukernavn', { p_user: B, p_brukernavn: navn })) === true
  && (await rpc('brukernavn_ledig', { p_brukernavn: navn.toLowerCase() })) === false);

// Pluss
x = await rpc('pluss_status', { p_user: A });
sjekk('pluss_status: ingen Pluss', x.aktiv === false && x.til === null && x.gratisBrukt === false && x.kveldspass === 0, x);
x = await rpc('pluss_gratis', { p_user: A });
const forste = Date.parse(x.til);
sjekk('pluss_gratis: ett døgn', x.aktiv && x.gratisBrukt && Math.abs(forste - Date.now() - 864e5) < 5000, x);
x = await rpc('pluss_gratis', { p_user: A });
sjekk('pluss_gratis: bare én gang', x.aktiv === false && x.grunn === 'brukt' && Date.parse((await rpc('pluss_status', { p_user: A })).til) === forste, x);
x = await rpc('pluss_gi', { p_user: A, p_dager: 30 });
sjekk('pluss_gi: legges oppå det som er', Math.abs(Date.parse(x.til) - forste - 30 * 864e5) < 5000, x);
sjekk('kveldspass_bruk: ingen pass', (await rpc('kveldspass_bruk', { p_user: A })).ok === false);
const kode = 'GAVE' + Math.floor(Math.random() * 1e9);
await p.env.DB.prepare('INSERT INTO gavekoder (kode, dager, maks, laget) VALUES (?, 7, 1, ?)').bind(kode, new Date().toISOString()).run();
x = await rpc('gavekode_los', { p_kode: ' ' + kode.toLowerCase() + ' ', p_user: B });
sjekk('gavekode_los: virker', x.ok === true && x.dager === 7 && x.status.aktiv, x);
sjekk('gavekode_los: samme konto igjen', (await rpc('gavekode_los', { p_kode: kode, p_user: B })).ok === false);
x = await rpc('gavekode_los', { p_kode: kode, p_user: A });
sjekk('gavekode_los: brukt opp for andre', x.ok === false && /brukt opp/.test(x.melding), x);
sjekk('gavekode_los: ukjent kode', (await rpc('gavekode_los', { p_kode: 'FINNESIKKE', p_user: A })).ok === false);

// gjenger
const g = await rpc('gjeng_lag', { p_user: A, p_navn: '  Testgjengen ' });
sjekk('gjeng_lag', g.navn === 'Testgjengen' && g.kode.length === 8 && g.eier === true, g);
sjekk('gjeng_tilgang: eier ja, fremmed nei', (await rpc('gjeng_tilgang', { p_user: A, p_id: g.id })).eier === true && (await rpc('gjeng_tilgang', { p_user: B, p_id: g.id })) === null);
sjekk('gjeng_bli_med: ukjent kode', (await rpc('gjeng_bli_med', { p_user: B, p_kode: 'XXXXXXXX' })).feil === 'ukjent');
x = await rpc('gjeng_bli_med', { p_user: B, p_kode: g.kode.toLowerCase() });
sjekk('gjeng_bli_med', x.id === g.id && (await rpc('gjeng_tilgang', { p_user: B, p_id: g.id })).eier === false && (await rpc('gjeng_antall', { p_gjeng: g.id })) === 2, x);
x = await rpc('gjeng_lov_hent', { p_gjeng: g.id });
sjekk('gjeng_lov_hent: tom lovbok', x.versjon === 0 && JSON.stringify(x.lov) === '{}', x);
sjekk('gjeng_lov_lagre: riktig versjon', (await rpc('gjeng_lov_lagre', { p_gjeng: g.id, p_lov: { regler: ['a'] }, p_versjon: 0 })) === 1);
sjekk('gjeng_lov_lagre: gammel versjon avvises', (await rpc('gjeng_lov_lagre', { p_gjeng: g.id, p_lov: { regler: ['b'] }, p_versjon: 0 })) === null);
sjekk('gjeng_lov_hent: lagret', (await rpc('gjeng_lov_hent', { p_gjeng: g.id })).lov.regler[0] === 'a');
sjekk('gjeng_kveld_aktiv: ingen', (await rpc('gjeng_kveld_aktiv', { p_gjeng: g.id })) === null);
await rpc('gjeng_kveld_aktiv_sett', { p_gjeng: g.id, p_rom: 'ABCDE' });
sjekk('gjeng_kveld_aktiv: satt', (await rpc('gjeng_kveld_aktiv', { p_gjeng: g.id })) === 'ABCDE');
await rpc('gjeng_kveld_aktiv_sett', { p_gjeng: g.id, p_rom: null });
sjekk('gjeng_kveld_aktiv: frigjort', (await rpc('gjeng_kveld_aktiv', { p_gjeng: g.id })) === null);
await rpc('gjeng_kveld_lagre', { p_gjeng: g.id, p_rom: 'ABCDE', p_data: { vinner: 'A' } });
await rpc('gjeng_kveld_lagre', { p_gjeng: g.id, p_rom: 'ABCDE', p_data: { vinner: 'B' } });
x = await rpc('gjeng_hent', { p_kode: g.kode });
sjekk('gjeng_kveld_lagre + gjeng_hent: én kveld per rom, siste gjelder', x.kvelder.length === 1 && x.kvelder[0].data.vinner === 'B' && x.eier === A, x);
x = await rpc('gjeng_mine', { p_user: B });
sjekk('gjeng_mine', x.length === 1 && x[0].eier === false && x[0].kvelder === 1 && !!x[0].sist, x);
const kveld = (await rpc('gjeng_hent', { p_kode: g.kode })).kvelder[0].id;
sjekk('gjeng_kveld_slett: bare eieren', (await rpc('gjeng_kveld_slett', { p_user: B, p_gjeng: g.id, p_kveld: kveld })) === false && (await rpc('gjeng_kveld_slett', { p_user: A, p_gjeng: g.id, p_kveld: kveld })) === true);
sjekk('gjeng_endre: bare eieren', (await rpc('gjeng_endre', { p_user: B, p_id: g.id, p_navn: 'Nei' })) === false && (await rpc('gjeng_endre', { p_user: A, p_id: g.id, p_navn: 'Nytt navn' })) === true);
sjekk('gjeng_forlat: eieren kan ikke, medlem kan', (await rpc('gjeng_forlat', { p_user: A, p_id: g.id })) === false && (await rpc('gjeng_forlat', { p_user: B, p_id: g.id })) === true);
sjekk('gjeng_slett: bare eieren, og alt ryddes', (await rpc('gjeng_slett', { p_user: B, p_id: g.id })) === false && (await rpc('gjeng_slett', { p_user: A, p_id: g.id })) === true
  && (await rpc('gjeng_antall', { p_gjeng: g.id })) === 0 && (await rpc('gjeng_hent', { p_kode: g.kode })) === null);
await rpc('logg_rom', { p_hva: 'lek', p_ref: 'prøve' }); await rpc('logg_rom', { p_hva: 'lek', p_ref: 'prøve' });
x = await p.env.DB.prepare("SELECT antall FROM rom_logg WHERE ref = 'prøve' AND dag = ?").bind(new Date().toISOString().slice(0, 10)).first();
sjekk('logg_rom teller', x && x.antall >= 2, x);
// egne kortstokker og kontodata
x = await rpc('kortstokk_lagre', { p_user: A, p_id: null, p_navn: 'Min stokk', p_kort: ['en', 'to'] });
const stokk = x.id;
sjekk('kortstokk_lagre: ny', /^[0-9a-f-]{36}$/.test(stokk) && x.kort.length === 2 && x.delt === false, x);
x = await rpc('kortstokk_lagre', { p_user: A, p_id: stokk, p_navn: 'Nytt navn', p_kort: ['en'] });
sjekk('kortstokk_lagre: endret', x.navn === 'Nytt navn' && x.kort.length === 1, x);
sjekk('kortstokk_lagre: andres stokk avvises', (await rpc('kortstokk_lagre', { p_user: B, p_id: stokk, p_navn: 'Tyv', p_kort: [] })) === null);
sjekk('delt_kortstokk: ikke delt', (await rpc('delt_kortstokk', { p_id: stokk })) === null);
sjekk('kortstokk_del: bare eieren', (await rpc('kortstokk_del', { p_user: B, p_id: stokk, p_delt: true })) === false && (await rpc('kortstokk_del', { p_user: A, p_id: stokk, p_delt: true })) === true);
x = await rpc('delt_kortstokk', { p_id: stokk });
sjekk('delt_kortstokk: navn og kort, ikke eier', x.navn === 'Nytt navn' && x.kort[0] === 'en' && Object.keys(x).length === 2, x);
x = await rpc('kortstokker_liste', { p_user: A });
sjekk('kortstokker_liste', x.length === 1 && x[0].delt === true && (await rpc('kortstokker_liste', { p_user: B })).length === 0, x);
sjekk('kortstokk_slett: bare eieren', (await rpc('kortstokk_slett', { p_user: B, p_id: stokk })) === false && (await rpc('kortstokk_slett', { p_user: A, p_id: stokk })) === true);
sjekk('kontodata: tom', JSON.stringify(await rpc('kontodata_hent', { p_user: A })) === '{}');
await rpc('kontodata_lagre', { p_user: A, p_endring: { favoritter: ['a'] } }); await rpc('kontodata_lagre', { p_user: A, p_endring: { replikker: { x: 1 } } });
x = await rpc('kontodata_hent', { p_user: A });
sjekk('kontodata: endringer slås sammen', x.favoritter[0] === 'a' && x.replikker.x === 1, x);

// verving
x = await rpc('verv_min', { p_user: A });
const vervekode = x.kode;
sjekk('verv_min: fast kode', /^[A-Z0-9]{6}$/.test(vervekode) && (await rpc('verv_min', { p_user: A })).kode === vervekode && x.antall === 0, x);
sjekk('verv_fullfor: ukjent kode', (await rpc('verv_fullfor', { p_user: B, p_kode: 'ZZZZZ0' })).grunn === 'ukjent-kode');
sjekk('verv_fullfor: seg selv', (await rpc('verv_fullfor', { p_user: A, p_kode: vervekode })).grunn === 'seg-selv');
const C = 'bruker-' + crypto.randomUUID();
sjekk('verv_fullfor: ikke spilt ennå', (await rpc('verv_fullfor', { p_user: C, p_kode: vervekode })).grunn === 'ikke-spilt');
await p.env.DB.prepare('INSERT INTO rom_spilt (user_id, tid) VALUES (?, ?)').bind(C, new Date().toISOString()).run();
const passFor = (await rpc('pluss_status', { p_user: A })).kveldspass;
sjekk('verv_fullfor: ok', (await rpc('verv_fullfor', { p_user: C, p_kode: vervekode.toLowerCase() })).ok === true);
sjekk('verv_fullfor: bare én gang', (await rpc('verv_fullfor', { p_user: C, p_kode: vervekode })).grunn === 'allerede');
x = await rpc('verv_min', { p_user: A });
sjekk('verving: begge fikk kveldspass', x.antall === 1 && x.kveldspass === passFor + 1 && (await rpc('pluss_status', { p_user: C })).kveldspass === 1, x);

// admin, feillogg, telling
const gk = 'BD-' + Math.random().toString(36).slice(2, 8).toUpperCase();
x = await rpc('gavekode_lag', { p_kode: gk.toLowerCase(), p_dager: 7, p_maks: 2, p_utloper: null, p_notat: 'prøve' });
sjekk('gavekode_lag', x.kode === gk && x.dager === 7 && x.maks === 2, x);
sjekk('gavekoder_liste', (await rpc('gavekoder_liste')).some((g) => g.kode === gk));
await rpc('gavekode_slett', { p_kode: gk });
sjekk('gavekode_slett', !(await rpc('gavekoder_liste')).some((g) => g.kode === gk));
sjekk('admin_finn_bruker: brukernavn', (await rpc('admin_finn_bruker', { p_sok: navn.toUpperCase() })).length === 0);   // B finnes ikke i brukere-tabellen i denne prøven
const fn = 'feil-' + crypto.randomUUID();
await rpc('registrer_feil', { p_nokkel: fn, p_melding: 'Noe gikk galt', p_kilde: 'a.js', p_side: '/no/', p_stakk: 'x', p_nettleser: 'Chrome', p_versjon: '1', p_kontekst: '' });
await rpc('registrer_feil', { p_nokkel: fn, p_melding: 'Noe gikk galt', p_side: '/en/' });
x = (await rpc('feillogg_liste', { p_dager: 1 })).find((f) => f.nokkel === fn);
sjekk('registrer_feil: telles, siste side huskes', x && x.antall === 2 && x.side === '/en/' && x.kilde === 'a.js', x);
await rpc('feillogg_fjern', { p_nokkel: fn });
sjekk('feillogg_fjern', !(await rpc('feillogg_liste', { p_dager: 1 })).some((f) => f.nokkel === fn));
await rpc('registrer_spilt', { p_type: 'lek', p_ref: 'prove-pop' }); await rpc('registrer_spilt', { p_type: 'lek', p_ref: 'prove-pop' });
x = await rpc('populaert', { p_dager: 7, p_antall: 50 });
sjekk('populaert', x.some((r) => r.type === 'lek' && r.ref === 'prove-pop' && r.antall >= 2), x.slice(0, 3));
x = await rpc('statistikk', { p_dager: 30 });
sjekk('statistikk: alle feltene', Array.isArray(x.spilt) && Array.isArray(x.perDag) && Array.isArray(x.romPerDag) && Array.isArray(x.romLeker) && typeof x.kontoer === 'number' && typeof x.salgKr === 'number' && x.spilt.length > 0, Object.keys(x));
await rpc('bors_stat_logg', { p_rader: [{ n: 'h7', q: 'Hvem?', kat: 'x', type: 'hvem', vist: 1, kjop: 3, kjopere: 2 }, { n: 'ugyldig', vist: 1 }] });
await rpc('bors_stat_logg', { p_rader: [{ n: 'h7', vist: 1, skjedde: 1, vinnere: 2 }] });
x = (await rpc('admin_bors_stat')).find((r) => r.nokkel === 'h7');
sjekk('bors_stat_logg: legges sammen', x && x.vist >= 2 && x.kjop >= 3 && x.avgjort >= 1 && x.q === 'Hvem?' && !(await rpc('admin_bors_stat')).some((r) => r.nokkel === 'ugyldig'), x);
const egen = 'Hvem prøver ' + Math.floor(Math.random() * 1e9);
await rpc('bors_egen_logg', { p_tekst: egen, p_type: 'hvem' }); await rpc('bors_egen_logg', { p_tekst: egen.toUpperCase(), p_type: 'hvem' });
x = (await rpc('admin_bors_egne')).filter((r) => r.tekst.toLowerCase() === egen.toLowerCase());
sjekk('bors_egen_logg: samme tekst telles én rad', x.length === 1 && x[0].antall === 2, x);
// leiligheten: startpakke, kjøp kontrollert av serveren, besøk og liker som teller én gang, vorskroner med dagstak
{
  const L = await import('../src/lib/leilighet.js');
  sjekk('leilighet_hent: uten startpakke finnes den ikke', (await rpc('leilighet_hent', { p_user: A })) === null);
  let rad = await rpc('leilighet_hent', { p_user: A, p_start: L.nyLeilighet() });
  sjekk('leilighet_hent: startpakke', rad.saldo === 0 && rad.eid.mobler.sofa === 1 && rad.data === null && rad.pid.length === 12 && rad.besok === 0, rad);
  const fig = { haar: { t: 'kort', f: '#1C1B1F' }, skjegg: '', hatt: { t: 'ingen' }, briller: '', hals: { t: 'ingen' }, over: { t: 'tee', f: '#FFFFFF' }, under: { t: 'shorts' }, sko: { t: 'sko' } };
  const inn = { fig, rom: { nx: 5, ny: 5, ting: [{ k: 'sofa', x: 0, y: 1, rot: 1 }, { k: 'bord', x: 2, y: 2 }], vegger: [] }, sekk: {}, eier: [], dans: [1, 1], prof: {} };
  let r = L.lagre(rad, inn);
  sjekk('leilighet_skriv: første lagring', !r.feil && (await rpc('leilighet_skriv', { p_user: A, p_saldo: r.rad.saldo, p_eid: r.rad.eid, p_data: r.rad.data, p_versjon: rad.versjon })) === true);
  sjekk('leilighet_skriv: gammel versjon avvises', (await rpc('leilighet_skriv', { p_user: A, p_saldo: 9999, p_eid: r.rad.eid, p_data: r.rad.data, p_versjon: rad.versjon })) === false);
  sjekk('vorskroner_gi: under taket', (await rpc('vorskroner_gi', { p_user: A, p_sum: 100, p_tak: 150, p_start: L.nyLeilighet() })) === 100);
  sjekk('vorskroner_gi: taket stopper resten', (await rpc('vorskroner_gi', { p_user: A, p_sum: 100, p_tak: 150 })) === 50 && (await rpc('vorskroner_gi', { p_user: A, p_sum: 100, p_tak: 150 })) === 0);
  sjekk('vorskroner_gi: lager leilighet for den som ikke har', (await rpc('vorskroner_gi', { p_user: B, p_sum: 30, p_tak: 150, p_start: L.nyLeilighet() })) === 30 && (await rpc('leilighet_hent', { p_user: B })).saldo === 30);
  rad = await rpc('leilighet_hent', { p_user: A });
  sjekk('saldo etter opptjening', rad.saldo === 150 && rad.data.rom.ting.length === 2, rad.saldo);
  r = L.lagre(rad, { ...inn, sekk: { stol: 1 } });
  sjekk('kjøp av stol trekkes', !r.feil && r.pris === 60 && r.rad.saldo === 90, r);
  sjekk('for dyrt kjøp avvises', L.lagre(rad, { ...inn, sekk: { peis: 1 } }).feil === 'saldo');
  x = await rpc('leilighet_vis', { p_pid: rad.pid, p_gjest: B });
  const igjen = await rpc('leilighet_vis', { p_pid: rad.pid, p_gjest: B }), selv = await rpc('leilighet_vis', { p_pid: rad.pid, p_gjest: A });
  sjekk('leilighet_vis: besøk telles én gang per dag, ikke ditt eget', x.besok === 1 && igjen.besok === 1 && selv.besok === 1 && selv.min === true && x.min === false && x.data.rom.ting.length === 2, [x.besok, igjen.besok, selv.besok]);
  sjekk('leilighet_vis: B har ikke lagret noe rom ennå, så den kan ikke besøkes', (await rpc('leilighet_vis', { p_pid: (await rpc('leilighet_hent', { p_user: B })).pid, p_gjest: A })) === null);
  x = await rpc('leilighet_lik', { p_pid: rad.pid, p_gjest: B });
  const av = await rpc('leilighet_lik', { p_pid: rad.pid, p_gjest: B });
  sjekk('leilighet_lik: på, av, og ikke din egen', x.liker === 1 && x.likt === true && av.liker === 0 && av.likt === false && (await rpc('leilighet_lik', { p_pid: rad.pid, p_gjest: A })) === null, [x, av]);
  await rpc('endre_brukernavn', { p_user: A, p_brukernavn: 'Leil' + Math.floor(Math.random() * 1e9) });
  x = await rpc('leilighet_liste', { p_user: B, p_pider: [rad.pid] });
  sjekk('leilighet_liste: A står i lobbyen og blant de populære hos B', x.lobby.length === 1 && x.lobby[0].pid === rad.pid && x.populaere.some((l) => l.pid === rad.pid) && x.lobby[0].besok === 1, x.lobby);
  x = await rpc('leilighet_liste', { p_user: A, p_pider: [rad.pid] });
  sjekk('leilighet_liste: aldri din egen', x.lobby.length === 0 && !x.tilfeldige.some((l) => l.pid === rad.pid));
  x = await rpc('leilighet_pider', { p_brukere: [A, B] });
  sjekk('leilighet_pider: bare de som har et rom', x[A] === rad.pid && x[B] === undefined, x);
}
// oppdrag: dagens stempel, ukeskista, ukens oppdrag og invitasjoner
{
  const O = await import('../src/lib/oppdrag.js'), L = await import('../src/lib/leilighet.js');
  const DB = p.env.DB, ny = () => 'bruker-' + crypto.randomUUID();
  const saldo = async (u) => ((await rpc('leilighet_hent', { p_user: u })) || { saldo: 0 }).saldo;
  const { dag, uke } = O.periode(), d = O.dagens(dag);
  const U = ny();
  x = await rpc('oppdrag_hent', { p_user: U });
  sjekk('oppdrag_hent: ny konto', x.dag.id === d.id && x.dag.n === 0 && !x.dag.ferdig && x.uke.length === 3 && x.uke.some((o) => o.id === 'leker8') && x.stempler === 0 && x.stempelIDag === false && x.verv.maks === 5, x);
  sjekk('oppdrag_tell: ingenting som gjelder', (await rpc('oppdrag_tell', { p_user: U, p_hva: { tull: 3 } })).length === 0);
  x = await rpc('oppdrag_tell', { p_user: U, p_hva: { [d.hva]: d.mal } });
  const h = await rpc('oppdrag_hent', { p_user: U });
  const ventet = O.OPPDRAG.dagKr + O.ukens(uke).filter((o) => o.hva === d.hva && o.mal <= d.mal).reduce((s, o) => s + o.kr, 0);
  sjekk('oppdrag_tell: dagens oppdrag betales og gir stempel', x.includes(d.id) && h.dag.ferdig && h.stempler === 1 && h.stempelIDag && (await saldo(U)) === ventet, [x, h, await saldo(U)]);
  sjekk('oppdrag_tell: betales bare én gang', !(await rpc('oppdrag_tell', { p_user: U, p_hva: { [d.hva]: d.mal } })).includes(d.id) && (await saldo(U)) === ventet);
  x = await rpc('oppdrag_nye', { p_user: U });
  sjekk('oppdrag_nye: beskjeden kommer én gang', x.some((o) => o.id === d.id && o.kr === O.OPPDRAG.dagKr) && (await rpc('oppdrag_nye', { p_user: U })).length === 0, x);
  // ukeskista: sjette stempel er fra en annen dag, det sjuende åpner kista
  const K2 = ny();
  await DB.prepare("INSERT INTO stempler (user_id, antall, kister, sist) VALUES (?, 6, 0, '2000-01-01')").bind(K2).run();
  await rpc('oppdrag_tell', { p_user: K2, p_hva: { [d.hva]: d.mal } });
  x = await rpc('oppdrag_hent', { p_user: K2 });
  sjekk('ukeskista: sju stempler gir kista og nytt kort', x.stempler === 0 && x.kister === 1 && (await saldo(K2)) === ventet + O.OPPDRAG.kisteKr, [x, await saldo(K2)]);
  sjekk('ukeskista: beskjed', (await rpc('oppdrag_nye', { p_user: K2 })).some((o) => o.id === 'kiste:1' && o.kr === O.OPPDRAG.kisteKr));
  // ukens oppdrag via fremgang_tell (slik leker telles etter en kveld)
  const W = ny();
  await rpc('fremgang_tell', { p_user: W, p_leker: 7, p_res: [] });
  x = await rpc('oppdrag_hent', { p_user: W });
  sjekk('ukens oppdrag: 7 av 8 er ikke ferdig', x.uke.find((o) => o.id === 'leker8').n === 7 && !x.uke.find((o) => o.id === 'leker8').ferdig, x.uke);
  await rpc('fremgang_tell', { p_user: W, p_leker: 3, p_res: [] });
  x = await rpc('oppdrag_hent', { p_user: W });
  sjekk('ukens oppdrag: ferdig og betalt, ikke over målet', x.uke.find((o) => o.id === 'leker8').n === 8 && x.uke.find((o) => o.id === 'leker8').ferdig && (await saldo(W)) >= O.OPPDRAG.ukeKr, [x.uke, await saldo(W)]);
  // invitasjon: begge får vorskroner når den nye har spilt 3 leker med den som inviterte
  const V = ny(), N = ny();
  await DB.prepare('INSERT INTO vervinger (vervet, verver, tid) VALUES (?, ?, ?)').bind(N, V, new Date().toISOString()).run();
  await rpc('fremgang_tell', { p_user: N, p_leker: 2, p_res: [], p_med: { [V]: 2, annen: 5 } });
  sjekk('invitasjon: 2 leker sammen er ikke nok', (await saldo(V)) === 0);
  await rpc('fremgang_tell', { p_user: N, p_leker: 1, p_res: [], p_med: { [V]: 1 } });
  sjekk('invitasjon: 3 leker sammen gir begge 100', (await saldo(V)) === O.OPPDRAG.vervKr && (await saldo(N)) >= O.OPPDRAG.vervKr, [await saldo(V), await saldo(N)]);
  await rpc('fremgang_tell', { p_user: N, p_leker: 1, p_res: [], p_med: { [V]: 5 } });
  sjekk('invitasjon: bare én gang', (await saldo(V)) === O.OPPDRAG.vervKr);
  sjekk('invitasjon: beskjed og telling', (await rpc('oppdrag_nye', { p_user: V })).some((o) => o.id.startsWith('v:')) && (await rpc('oppdrag_hent', { p_user: V })).verv.brukt === 1);
  sjekk('oppdragTekst', /inviterte/.test(O.oppdragTekst('v:1')) && /Ukeskist|ukeskist/i.test(O.oppdragTekst('kiste:1')) && O.oppdragTekst('leker8', true).length > 3, [O.oppdragTekst('v:1'), O.oppdragTekst('kiste:1')]);

  // markedsplassen
  const S = ny(), Kj = ny();
  const lag = async (u, mobler, kr) => {
    const r0 = await rpc('leilighet_hent', { p_user: u, p_start: L.nyLeilighet() });
    const fig = { haar: { t: 'kort', f: '#1C1B1F' }, skjegg: '', hatt: { t: 'ingen' }, briller: '', hals: { t: 'ingen' }, over: { t: 'tee', f: '#FFFFFF' }, under: { t: 'shorts' }, sko: { t: 'sko' } };
    const r = L.lagre(r0, { fig, rom: { nx: 5, ny: 5, ting: [{ k: 'sofa', x: 0, y: 1, rot: 1 }], vegger: [] }, sekk: {}, eier: [], dans: [1, 1], prof: {} });
    await rpc('leilighet_skriv', { p_user: u, p_saldo: r.rad.saldo, p_eid: r.rad.eid, p_data: r.rad.data, p_versjon: r0.versjon });
    const eid = { ...r.rad.eid, mobler: { ...r.rad.eid.mobler, ...mobler } };
    await DB.prepare('UPDATE leilighet SET eid = ?, saldo = ? WHERE user_id = ?').bind(JSON.stringify(eid), kr, u).run();
  };
  await lag(S, { stol: 2, neon: 1 }, 0);
  await lag(Kj, {}, 1000);
  const neonNr = 100000 + Math.floor(Math.random() * 1e8);
  await DB.prepare('INSERT INTO opplag (ting, nr, eier, laget) VALUES (?, ?, ?, ?)').bind('neon', neonNr, S, new Date().toISOString()).run();
  sjekk('marked_kan: ny konto kan ikke selge', (await rpc('marked_kan', { p_user: S })).ok === false);
  sjekk('marked_legg: krav ikke oppfylt', (await rpc('marked_legg', { p_user: S, p_ting: 'stol', p_pris: 50 })).feil === 'krav');
  await DB.prepare('INSERT INTO brukere (id, laget) VALUES (?, ?)').bind(S, new Date(Date.now() - 30 * 864e5).toISOString()).run();
  await DB.prepare('INSERT INTO fremgang (user_id, leker) VALUES (?, 12)').bind(S).run();
  x = await rpc('marked_kan', { p_user: S });
  sjekk('marked_kan: 30 dager og 12 leker', x.ok === true && x.dager >= 29 && x.leker === 12, x);
  const snitt = (await rpc('marked_snitt', { p_ting: ['stol'] })).stol, maks = snitt ? snitt.snitt * 10 : L.vareInfo('stol').pris * 10;
  x = await rpc('marked_legg', { p_user: S, p_ting: 'stol', p_pris: maks + 1 });
  sjekk('marked_legg: høyst 10 × snittet', x.feil === 'pris' && x.maks === maks, x);
  sjekk('marked_legg: ugyldig ting', (await rpc('marked_legg', { p_user: S, p_ting: 'finnesikke', p_pris: 5 })).feil === 'ugyldig');
  sjekk('marked_legg: har ikke', (await rpc('marked_legg', { p_user: S, p_ting: 'peis', p_pris: 5 })).feil === 'har-ikke');
  await rpc('kjopt_logg', { p_user: S, p_ting: { stol: 1 } });
  const salg1 = await rpc('marked_legg', { p_user: S, p_ting: 'stol', p_pris: 100 });
  let ls = await rpc('leilighet_hent', { p_user: S });
  sjekk('marked_legg: stol ut av Sekken', salg1.ok && ls.eid.mobler.stol === 1 && ls.eid.rev >= 1, [salg1, ls.eid]);
  sjekk('marked_legg: nykjøpt stol må vente 3 dager', (await rpc('marked_legg', { p_user: S, p_ting: 'stol', p_pris: 100 })).feil === 'vent');
  const salg2 = await rpc('marked_legg', { p_user: S, p_ting: 'neon', p_pris: 500, p_nr: neonNr });
  const eierNeon = async () => (await DB.prepare('SELECT eier FROM opplag WHERE ting = ? AND nr = ?').bind('neon', neonNr).first()).eier;
  sjekk('marked_legg: nummeret ligger hos markedet', salg2.ok && (await eierNeon()) === 'm' + salg2.id, [salg2, await eierNeon()]);
  x = await rpc('marked_liste', { p_user: Kj });
  sjekk('marked_liste: annonsene, ikke mine for kjøperen', x.annonser.some((a) => a.id === salg1.id && !a.min) && x.annonser.some((a) => a.id === salg2.id && a.nr === neonNr), x.annonser.slice(0, 3));
  sjekk('marked_kjop: egen annonse', (await rpc('marked_kjop', { p_user: S, p_id: salg1.id })).feil === 'egen');
  x = await rpc('marked_kjop', { p_user: Kj, p_id: salg1.id });
  const lk = await rpc('leilighet_hent', { p_user: Kj });
  ls = await rpc('leilighet_hent', { p_user: S });
  sjekk('marked_kjop: kjøperen betaler og får stolen, selgeren får 90', x.ok && lk.saldo === 900 && lk.eid.mobler.stol === 1 && ls.saldo === 90, [x, lk.saldo, lk.eid.mobler, ls.saldo]);
  sjekk('marked_kjop: solgt kan ikke kjøpes igjen', (await rpc('marked_kjop', { p_user: Kj, p_id: salg1.id })).feil === 'borte');
  await DB.prepare('UPDATE leilighet SET saldo = 100 WHERE user_id = ?').bind(Kj).run();
  sjekk('marked_kjop: for lite vorskroner', (await rpc('marked_kjop', { p_user: Kj, p_id: salg2.id })).feil === 'kr-saldo');
  await DB.prepare('UPDATE leilighet SET saldo = 900 WHERE user_id = ?').bind(Kj).run();
  x = await rpc('marked_kjop', { p_user: Kj, p_id: salg2.id });
  sjekk('marked_kjop: nummeret følger med', x.ok && (await eierNeon()) === Kj && (await rpc('leilighet_hent', { p_user: S })).saldo === 90 + 450, [x, await eierNeon()]);
  x = await rpc('marked_solgt_nye', { p_user: S });
  sjekk('marked_solgt_nye: to salg, én gang', x.length === 2 && x.some((s) => s.ting === 'stol' && s.faar === 90) && (await rpc('marked_solgt_nye', { p_user: S })).length === 0, x);
  sjekk('marked_snitt: stolen har en snittpris', (await rpc('marked_snitt', { p_ting: ['stol'] })).stol.antall >= 1);
  await DB.prepare('DELETE FROM kjopt WHERE user_id = ?').bind(S).run();
  const salg3 = await rpc('marked_legg', { p_user: S, p_ting: 'stol', p_pris: 40 });
  sjekk('marked_mine: til salgs og solgt', (await rpc('marked_mine', { p_user: S })).length === 3);
  x = await rpc('marked_trekk', { p_user: S, p_id: salg3.id });
  sjekk('marked_trekk: stolen tilbake i Sekken', salg3.ok && x.ok && (await rpc('leilighet_hent', { p_user: S })).eid.mobler.stol === 1, x);
  sjekk('marked_trekk: bare én gang, og ikke andres', (await rpc('marked_trekk', { p_user: S, p_id: salg3.id })).feil === 'borte' && (await rpc('marked_trekk', { p_user: Kj, p_id: salg2.id })).feil === 'borte');
}

// økonomien i tall, vertsbonusen og selg tilbake (eier, 16. des 2026)
{
  const O = await import('../src/lib/oppdrag.js'), DB = p.env.DB, ny = () => 'bruker-' + crypto.randomUUID();
  const saldo = async (u) => ((await rpc('leilighet_hent', { p_user: u })) || { saldo: 0 }).saldo;
  const logg = async (hva) => Number(((await DB.prepare('SELECT kr FROM kr_logg WHERE uke = ? AND hva = ?').bind(O.periode().uke, hva).first()) || {}).kr || 0);
  const V = ny(), gml = om(-10), unge = [ny(), ny(), ny()], gamle = [ny(), ny(), ny()];
  function om(d) { return new Date(Date.now() + d * 864e5).toISOString(); }
  for (const u of gamle) await DB.prepare('INSERT INTO brukere (id, laget) VALUES (?, ?)').bind(u, gml).run();
  for (const u of unge) await DB.prepare('INSERT INTO brukere (id, laget) VALUES (?, ?)').bind(u, new Date().toISOString()).run();
  const start = { saldo: 0, eid: { mobler: {}, plagg: [], dans: [0, 1], dyr: [], nx: 5, ny: 5 } };
  const lek0 = await logg('lek');
  sjekk('vorskroner_gi: telles i kr_logg', (await rpc('vorskroner_gi', { p_user: V, p_sum: 140, p_tak: 150, p_start: start })) === 140 && (await logg('lek')) === lek0 + 140);
  const arg = { p_user: V, p_min: 3, p_dager: 7, p_sum: 25, p_tak: 150, p_start: start };
  sjekk('vertsbonus_gi: nye kontoer teller ikke', (await rpc('vertsbonus_gi', { ...arg, p_andre: unge })) === 0);
  sjekk('vertsbonus_gi: bare det som er igjen av taket', (await rpc('vertsbonus_gi', { ...arg, p_andre: gamle })) === 10 && (await saldo(V)) === 150);
  sjekk('vertsbonus_gi: én gang om dagen', (await rpc('vertsbonus_gi', { ...arg, p_andre: gamle })) === 0);
  const V2 = ny();
  sjekk('vertsbonus_gi: 25 og en beskjed', (await rpc('vertsbonus_gi', { ...arg, p_user: V2, p_andre: [...gamle, V2] })) === 25 && (await rpc('oppdrag_nye', { p_user: V2 })).some((x) => x.id.startsWith('vert:') && x.kr === 25));
  // Selg tilbake: bare det som ligger i Sekken, og tingen er borte for godt
  const S = ny();
  await rpc('leilighet_hent', { p_user: S, p_start: start });
  await DB.prepare('UPDATE leilighet SET eid = ?, data = ? WHERE user_id = ?').bind(JSON.stringify({ mobler: { stol: 2, sofa: 1 }, fast: { sofa: 1 }, plagg: [], dans: [0, 1], dyr: [], nx: 5, ny: 5 }),
    JSON.stringify({ rom: { ting: [{ k: 'stol', x: 0, y: 0 }], vegger: [] } }), S).run();
  const selg0 = await logg('selg');
  let x = await rpc('butikk_selg', { p_user: S, p_ting: 'stol', p_pris: 30 });
  sjekk('butikk_selg: stolen i Sekken selges', x.ok && (await saldo(S)) === 30 && (await rpc('leilighet_hent', { p_user: S })).eid.mobler.stol === 1 && (await logg('selg')) === selg0 + 30, x);
  sjekk('butikk_selg: ikke den som står ute', (await rpc('butikk_selg', { p_user: S, p_ting: 'stol', p_pris: 30 })).feil === 'har-ikke');
  sjekk('butikk_selg: ikke startmøbler (fast)', (await rpc('butikk_selg', { p_user: S, p_ting: 'sofa', p_pris: 75 })).feil === 'har-ikke');
  sjekk('butikk_selg: ikke opplagsting', (await rpc('butikk_selg', { p_user: S, p_ting: 'neon', p_pris: 5 })).feil === 'ugyldig');
  sjekk('vare_tall_hent: brent', (await rpc('vare_tall_hent', { p_ting: ['stol'] })).stol.brent >= 1);
  await rpc('kjopt_logg', { p_user: S, p_ting: { dj: 2 } });
  sjekk('kjopt_logg: laget', (await rpc('vare_tall_hent', { p_ting: ['dj'] })).dj.laget >= 2);
  await rpc('kr_logg', { p_user: S, p_hva: 'niva', p_kr: 100, p_id: 'niva:5' });
  sjekk('kr_logg: beskjed om nivået', (await rpc('oppdrag_nye', { p_user: S })).some((b) => b.id === 'niva:5' && b.kr === 100) && O.oppdragTekst('niva:5', false) === 'Du nådde nivå 5');
  x = await rpc('statistikk', { p_dager: 30, p_utgatt: ['dj'] });
  sjekk('statistikk: økonomien', x.okonomi && x.okonomi.uker.some((u) => u.hva === 'selg') && x.okonomi.utgatt.some((u) => u.ting === 'dj') && typeof x.okonomi.saldoMedian === 'number', x.okonomi);
}

// auksjon på Markedet (eier, 16. des 2026)
{
  const DB = p.env.DB, ny = () => 'bruker-' + crypto.randomUUID();
  const les = async (u) => rpc('leilighet_hent', { p_user: u });
  const gml = new Date(Date.now() - 30 * 864e5).toISOString();
  const lag = async (saldo, mobler) => { const u = ny(); await DB.prepare('INSERT INTO brukere (id, laget) VALUES (?, ?)').bind(u, gml).run();
    await DB.prepare('INSERT INTO fremgang (user_id, leker) VALUES (?, 20)').bind(u).run();
    await rpc('leilighet_hent', { p_user: u, p_start: { saldo, eid: { mobler, plagg: [], dans: [0, 1], dyr: [], nx: 5, ny: 5 } } });
    await DB.prepare('UPDATE leilighet SET data = ? WHERE user_id = ?').bind(JSON.stringify({ rom: { ting: [], vegger: [] } }), u).run(); return u; };
  const S = await lag(100, { stol: 2 }), A = await lag(500, {}), B = await lag(500, {});
  let x = await rpc('marked_legg', { p_user: S, p_ting: 'stol', p_pris: 0, p_start: 50, p_timer: 24 });
  const id = x.id;
  sjekk('auksjon: legges ut, depositum 2 % × 2 = 2', x.ok && x.depositum === 2 && (await les(S)).saldo === 98 && (await les(S)).eid.mobler.stol === 1, x);
  sjekk('auksjon: feil varighet avvises', (await rpc('marked_legg', { p_user: S, p_ting: 'stol', p_pris: 0, p_start: 50, p_timer: 5 })).feil === 'ugyldig');
  sjekk('auksjon: for lavt bud', (await rpc('marked_by', { p_user: A, p_id: id, p_bud: 40 })).min === 50);
  sjekk('auksjon: kan ikke by på egen', (await rpc('marked_by', { p_user: S, p_id: id, p_bud: 60 })).feil === 'egen');
  x = await rpc('marked_by', { p_user: A, p_id: id, p_bud: 50 });
  sjekk('auksjon: A byr 50, holdes av', x.ok && (await les(A)).saldo === 450, x);
  sjekk('auksjon: neste bud minst 53', (await rpc('marked_by', { p_user: B, p_id: id, p_bud: 52 })).min === 53);
  x = await rpc('marked_by', { p_user: B, p_id: id, p_bud: 60 });
  sjekk('auksjon: B byr 60, A får 50 tilbake og beskjed', x.ok && (await les(B)).saldo === 440 && (await les(A)).saldo === 500 && (await rpc('oppdrag_nye', { p_user: A })).some((b) => b.id.startsWith('bud:stol:') && b.kr === 50), x);
  x = await rpc('marked_by', { p_user: B, p_id: id, p_bud: 70 });
  sjekk('auksjon: B øker eget bud, betaler bare forskjellen', x.ok && (await les(B)).saldo === 430, x);
  sjekk('auksjon: med bud kan den ikke trekkes', (await rpc('marked_trekk', { p_user: S, p_id: id })).feil === 'har-bud');
  // Tida er ute: B vinner, S får 70 − 7 + 2
  await DB.prepare('UPDATE marked SET slutt = ? WHERE id = ?').bind(new Date(Date.now() - 1000).toISOString(), id).run();
  sjekk('auksjon: bud etter slutt avvises', (await rpc('marked_by', { p_user: A, p_id: id, p_bud: 100 })).feil === 'borte');
  await rpc('marked_avslutt', {});
  sjekk('auksjon: vinneren får stolen, selgeren 65', (await les(B)).eid.mobler.stol === 1 && (await les(S)).saldo === 98 + 65 && (await rpc('oppdrag_nye', { p_user: B })).some((b) => b.id.startsWith('vant:stol:')));
  sjekk('auksjon: selgeren får beskjed om salget', (await rpc('marked_solgt_nye', { p_user: S })).some((v) => v.ting === 'stol' && v.faar === 65));
  // Kjøp nå: A kjøper, B (som har høyeste bud) får budet tilbake
  const id2 = (await rpc('marked_legg', { p_user: S, p_ting: 'stol', p_pris: 120, p_start: 30, p_timer: 12 })).id;
  await rpc('marked_by', { p_user: B, p_id: id2, p_bud: 40 });
  const bFor = (await les(B)).saldo;
  x = await rpc('marked_by', { p_user: A, p_id: id2, p_bud: 150 });
  sjekk('auksjon: bud over «kjøp nå» er et kjøp', x.ok && x.pris === 120 && (await les(A)).eid.mobler.stol === 1 && (await les(A)).saldo === 380 && (await les(B)).saldo === bFor + 40, x);
  // Ingen bud: tingen tilbake, depositumet borte
  await DB.prepare('UPDATE leilighet SET eid = ? WHERE user_id = ?').bind(JSON.stringify({ mobler: { stol: 1 }, plagg: [], dans: [0, 1], dyr: [], nx: 5, ny: 5 }), A).run();
  const id3 = (await rpc('marked_legg', { p_user: A, p_ting: 'stol', p_pris: 0, p_start: 100, p_timer: 48 })).id;
  const aFor = (await les(A)).saldo;
  await DB.prepare('UPDATE marked SET slutt = ? WHERE id = ?').bind(new Date(Date.now() - 1000).toISOString(), id3).run();
  await rpc('marked_avslutt', {});
  sjekk('auksjon: uten bud tilbake i Sekken, depositumet (8) er borte', (await les(A)).eid.mobler.stol === 1 && (await les(A)).saldo === aFor && aFor === 380 - 8 && (await rpc('oppdrag_nye', { p_user: A })).some((b) => b.id.startsWith('utlopt:stol:')));
  // Forlengelse
  const id4 = (await rpc('marked_legg', { p_user: A, p_ting: 'stol', p_pris: 0, p_start: 10, p_timer: 12 })).id;
  await DB.prepare('UPDATE marked SET slutt = ? WHERE id = ?').bind(new Date(Date.now() + 60000).toISOString(), id4).run();
  await rpc('marked_by', { p_user: B, p_id: id4, p_bud: 10 });
  const sl = (await DB.prepare('SELECT slutt FROM marked WHERE id = ?').bind(id4).first()).slutt;
  sjekk('auksjon: bud siste minutter forlenger til 5 min', Date.parse(sl) - Date.now() > 4.5 * 60000, sl);
}

let kastet = false; try { await rpc('finnes_ikke', {}); } catch { kastet = true; }
sjekk('ukjent funksjon gir feil', kastet);
console.log(feilet ? feilet + ' FEILET' : 'Alt gikk.');
await p.dispose();
process.exit(feilet ? 1 : 0);
