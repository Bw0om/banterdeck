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

let kastet = false; try { await rpc('finnes_ikke', {}); } catch { kastet = true; }
sjekk('ukjent funksjon gir feil', kastet);
console.log(feilet ? feilet + ' FEILET' : 'Alt gikk.');
await p.dispose();
process.exit(feilet ? 1 : 0);
