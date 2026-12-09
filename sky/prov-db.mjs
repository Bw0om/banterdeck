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
let kastet = false; try { await rpc('finnes_ikke', {}); } catch { kastet = true; }
sjekk('ukjent funksjon gir feil', kastet);
console.log(feilet ? feilet + ' FEILET' : 'Alt gikk.');
await p.dispose();
process.exit(feilet ? 1 : 0);
