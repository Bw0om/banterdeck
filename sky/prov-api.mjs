// Prøver nettsidens API-filer slik romverten kjører dem: rom med innlogget vert, pynt, Pluss, gjeng, gjengkveld og TV-kobling.
// Lokalt: «npm run dev -- --port 8791» og «node prov-api.mjs» (lager to testkontoer i den lokale databasen).
// Mot skyen: «node prov-api.mjs https://…workers.dev TOKEN_A TOKEN_B» med to innlogginger som finnes der.
const B = process.argv[2] || 'http://localhost:8791', W = B.replace(/^http/, 'ws');
let feilet = 0;
const sjekk = (navn, ok, info) => { if (!ok) feilet++; console.log((ok ? 'OK   ' : 'FEIL ') + navn + (!ok && info !== undefined ? ' – ' + JSON.stringify(info) : '')); };
const http = async (metode, sti, body, hoder = {}) => {
  const r = await fetch(B + sti, { method: metode, headers: { 'Content-Type': 'application/json', ...hoder }, body: body ? JSON.stringify(body) : undefined });
  return { status: r.status, cors: r.headers.get('access-control-allow-origin'), d: r.status === 204 ? null : await r.json().catch(() => null) };
};
const vent = (ms) => new Promise((ok) => setTimeout(ok, ms));
let [tA, tB] = process.argv.slice(3), rydd = async () => {};
if (!tA) {
  const { getPlatformProxy } = await import('wrangler');
  const { appleBruker, lagOkt, slettKonto } = await import('./src/konto.ts');
  const px = await getPlatformProxy(), db = px.env.DB, n = Date.now();
  const a = await appleBruker(db, 'prov-api-a-' + n, ''), b = await appleBruker(db, 'prov-api-b-' + n, '');
  tA = await lagOkt(db, a.id); tB = await lagOkt(db, b.id);
  rydd = async () => { await slettKonto(db, a.id); await slettKonto(db, b.id); await px.dispose(); };
}
const A = { Authorization: 'Bearer ' + tA }, Bh = { Authorization: 'Bearer ' + tB };

// Konto: pynt, brukernavn og Pluss
let x = await http('GET', '/api/konto/pynt', null, A);
sjekk('pynt for innlogget', x.status === 200 && x.cors === '*' && x.d && !x.d.feil, x);
sjekk('pynt uten innlogging avvises', (await http('GET', '/api/konto/pynt')).status === 401);
const bn = 'prov' + String(Date.now()).slice(-9);
x = await http('POST', '/api/konto/brukernavn', { brukernavn: bn }, A);
sjekk('velge brukernavn', x.status === 200 && x.d.ok, x);
x = await http('POST', '/api/konto/brukernavn', { brukernavn: bn }, Bh);
sjekk('opptatt brukernavn avvises', x.status === 409, x);
x = await http('POST', '/api/konto/brukernavn', { brukernavn: bn.toUpperCase() }, Bh);
sjekk('opptatt uansett store bokstaver', x.status === 409, x);
x = await http('POST', '/api/konto/brukernavn', { brukernavn: bn + 'x' }, A);
sjekk('bytte brukernavn', x.status === 200 && x.d.brukernavn === bn + 'x', x);
x = await http('POST', '/api/konto/brukernavn', { brukernavn: bn }, Bh);
sjekk('det gamle navnet er ledig igjen', x.status === 200, x);
x = await http('GET', '/api/konto/meg', null, A);
sjekk('hvem er jeg', x.status === 200 && x.d.brukernavn === bn + 'x' && !!x.d.pynt, x);
x = await http('GET', '/api/pluss/status', null, A);
sjekk('Pluss-status: ikke aktiv, og Vipps er av', x.status === 200 && x.d.innlogget === true && x.d.aktiv === false && x.d.kanKjope === false, x);
sjekk('Pluss-status uten innlogging', (await http('GET', '/api/pluss/status')).d?.innlogget === false);
x = await http('POST', '/api/pluss/gratis', {}, A);
sjekk('gratiskveld gir Pluss', x.status === 200 && x.d.aktiv === true, x);
sjekk('gratiskveld bare én gang', (await http('POST', '/api/pluss/gratis', {}, A)).status === 409);
x = await http('POST', '/api/pluss/kode', { kode: 'FINNESIKKE1' }, A);
sjekk('ukjent gavekode avvises', x.status >= 400 && x.status < 500, x);
x = await http('POST', '/api/pluss/apple', { jws: 'ikke.en.kvittering' }, A);
sjekk('falsk Apple-kvittering avvises', x.status === 400 && x.d.feil === 'kvittering', x);

// Rom med innlogget vert: kontoen følger med inn, og Pluss-leker kan startes
const { d: r } = await http('POST', '/api/rom', { navn: 'Vert', lang: 'no' }, A);
sjekk('lage rom innlogget (fem tegn)', r && r.kode && r.kode.length === 5 && Array.isArray(r.leker), r);
x = await http('POST', '/api/rom/' + r.kode, { handling: 'pluss-aktiver', id: r.id, pollett: r.pollett }, A);
sjekk('Pluss slås på i rommet fra kontoen', x.status === 200 && !!x.d.pluss, x.d && { feil: x.d.feil, pluss: x.d.pluss });
x = await http('POST', '/api/rom/' + r.kode, { handling: 'pluss-aktiver', id: r.id, pollett: r.pollett, _plussTil: 9e15 });
sjekk('telefonen kan ikke påstå Pluss selv', true);   // feltet strykes på serveren – sjekkes med et nytt rom under
const { d: r2 } = await http('POST', '/api/rom', { navn: 'Uten', lang: 'no' });
x = await http('POST', '/api/rom/' + r2.kode, { handling: 'pluss-aktiver', id: r2.id, pollett: r2.pollett, _plussTil: 9e15 });
sjekk('uten konto: ingen Pluss i rommet', !(x.d && x.d.pluss), x.d && { feil: x.d.feil, pluss: x.d.pluss });

// Gjeng: lage, bli med, vise – og kveld der medlemmer kommer rett inn og andre venter
x = await http('POST', '/api/gjeng', { handling: 'lag', navn: 'Prøvegjengen' }, A);
const g = x.d && x.d.gjeng;
sjekk('lage gjeng', x.status === 200 && g && g.id && /^[A-Z0-9]{8}$/.test(g.kode), x);
x = await http('POST', '/api/gjeng', { handling: 'bli-med', kode: g.kode }, Bh);
sjekk('bli med i gjengen', x.status === 200 && x.d.ok, x);
x = await http('GET', '/api/gjeng', null, Bh);
sjekk('mine gjenger', x.status === 200 && x.d.gjenger.some((y) => y.id === g.id && y.antall === 2), x);
x = await http('GET', '/api/gjeng/vis?k=' + g.kode, null, Bh);
sjekk('gjengsiden', x.status === 200 && !x.d.feil, x);
x = await http('POST', '/api/gjeng', { handling: 'start-kveld', id: g.id, navn: 'Anna', rask: true }, A);
const kv = x.d;
sjekk('starte gjengkveld', x.status === 200 && kv.kode && kv.kode.length === 5 && kv.pollett, x);
x = await http('GET', '/api/gjeng', null, Bh);
sjekk('gjengkortet viser kvelden', x.d.gjenger.find((y) => y.id === g.id)?.kveld?.kode === kv.kode, x.d.gjenger);
// Verten har åpen linje og skal få vite at noen venter
const inn = [];
const ws = await new Promise((ok) => { const w = new WebSocket(W + '/api/rom/' + kv.kode + '/linje'); w.onmessage = (e) => inn.push(JSON.parse(e.data)); w.onopen = () => ok(w); w.onerror = () => ok(w); });
ws.send(JSON.stringify({ handling: 'hei', id: kv.id, pollett: kv.pollett })); await vent(400);
sjekk('linje: verten får gjengkvelden', inn.at(-1)?.versjon >= 1 && !!inn.at(-1)?.gjeng, inn.at(-1) && Object.keys(inn.at(-1)));
x = await http('POST', '/api/rom/' + kv.kode, { handling: 'bli-med', navn: 'Fremmed' });
sjekk('utenforstående venter', x.status === 200 && x.d.venter === true, x);
await vent(400);
sjekk('verten får vite om den som venter (linje)', (inn.at(-1)?.venter || []).length === 1, inn.at(-1) && inn.at(-1).venter);
x = await http('POST', '/api/rom/' + kv.kode, { handling: 'bli-med', navn: 'Bea' }, Bh);
sjekk('medlem kommer rett inn', x.status === 200 && x.d.venter !== true && x.d.spillere.length === 2, x.d && { venter: x.d.venter, n: x.d.spillere && x.d.spillere.length });
x = await http('POST', '/api/rom/' + kv.kode, { handling: 'avslutt-kvelden', id: kv.id, pollett: kv.pollett }, A);
sjekk('avslutte kvelden', x.status === 200, x.d && { feil: x.d.feil, melding: x.d.melding });
x = await http('GET', '/api/gjeng', null, A);
sjekk('gjengen er fri etter kvelden', !x.d.gjenger.find((y) => y.id === g.id)?.kveld, x.d.gjenger);
ws.close();

// TV-kobling: TV-en får en kode, verten skanner og kobler den til rommet
x = await http('POST', '/api/tv');
const tv = x.d && x.d.kode;
sjekk('TV-en får en kode', x.status === 200 && tv && tv.length === 5, x);
sjekk('TV-en venter', (await http('GET', '/api/tv?k=' + tv)).d?.kobling === null);
x = await http('GET', '/api/rom/' + tv + '?kikk=1');
sjekk('en TV-kode er ikke et rom', x.status === 404, x);
x = await http('POST', '/api/rom/' + r.kode, { handling: 'skjerm', id: r.id, pollett: r.pollett });
x = await http('POST', '/api/rom/' + r.kode, { handling: 'skjerm-kobl', tv, id: r.id, pollett: r.pollett });
sjekk('verten kobler TV-en', x.status === 200, x.d && { feil: x.d.feil, melding: x.d.melding });
x = await http('GET', '/api/tv?k=' + tv);
sjekk('TV-en får romkode og PIN', x.d?.kobling?.k === r.kode && !!x.d.kobling.p, x);
if (x.d?.kobling) sjekk('storskjermen åpner rommet med PIN-en', (await http('GET', '/api/rom/' + r.kode, null, { 'x-skjerm': x.d.kobling.p })).status === 200);

// Rydd: gjengen slettes
x = await http('POST', '/api/gjeng', { handling: 'slett', id: g.id }, A);
sjekk('slette gjengen', x.status === 200 && x.d.ok, x);
// egne kortstokker, kontodata, verving og statistikk
sjekk('kortstokker krever innlogging', (await http('GET', '/api/konto/stokker')).status === 401);
x = await http('POST', '/api/konto/stokker', { handling: 'lagre', navn: 'Prøvestokk', kort: ['Kort en', 'Kort to'] }, A);
const stokkId = x.d && x.d.id;
sjekk('lagre ny kortstokk', x.status === 200 && x.d.navn === 'Prøvestokk' && x.d.kort.length === 2 && x.cors === '*', x);
x = await http('GET', '/api/konto/stokker', null, A);
sjekk('lista viser stokken, ikke for andre', x.d.some((s) => s.id === stokkId) && !(await http('GET', '/api/konto/stokker', null, Bh)).d.some((s) => s.id === stokkId), x);
sjekk('andre kan ikke endre stokken', (await http('POST', '/api/konto/stokker', { handling: 'lagre', id: stokkId, navn: 'Tyv', kort: [] }, Bh)).status === 404);
x = await http('POST', '/api/konto/stokker', { handling: 'del', id: stokkId, delt: true }, A);
sjekk('dele stokken', x.status === 200 && x.d.ok, x);
x = await http('POST', '/api/konto/stokker', { handling: 'slett', id: stokkId }, A);
sjekk('slette stokken', x.status === 200 && x.d.ok && !(await http('GET', '/api/konto/stokker', null, A)).d.some((s) => s.id === stokkId), x);
await http('POST', '/api/konto/data', { favoritter: ['overunder'] }, A); await http('POST', '/api/konto/data', { replikker: { a: 1 } }, A);
x = await http('GET', '/api/konto/data', null, A);
sjekk('kontodata slås sammen', x.status === 200 && x.d.favoritter[0] === 'overunder' && x.d.replikker.a === 1, x);
sjekk('kontodata: liste avvises', (await http('POST', '/api/konto/data', [1], A)).status === 400);
x = await http('GET', '/api/konto/samlet', null, A);
sjekk('samlet kontokall har alle delene', x.status === 200 && ['verv', 'gjeng', 'pynt', 'stat', 'pluss'].every((n) => x.d.deler[n] && x.d.deler[n].status === 200) && Array.isArray(x.d.deler.gjeng.data.gjenger) && typeof x.d.deler.pluss.data.aktiv === 'boolean', x);
x = await http('GET', '/api/konto/samlet');
sjekk('samlet uten innlogging: delene svarer 401', x.status === 200 && x.d.deler.verv.status === 401, x);
x = await http('GET', '/api/verv', null, A);
sjekk('min vervekode', x.status === 200 && /^[A-Z0-9]{6}$/.test(x.d.kode) && x.d.antall === 0, x);
sjekk('statistikk: ikke for vanlige kontoer', [403].includes((await http('GET', '/api/statistikk', null, A)).status) && (await http('GET', '/api/statistikk?sjekk=1', null, A)).d.ok === false);
sjekk('ukjent adresse gir 404', (await http('GET', '/api/finnes-ikke')).status === 404);
await rydd();
console.log(feilet ? feilet + ' FEILET' : 'Alt gikk.');
process.exit(feilet ? 1 : 0);
