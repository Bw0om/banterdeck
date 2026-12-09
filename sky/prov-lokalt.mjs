// Prøve med to testtelefoner. Lokalt: «npm run dev -- --port 8791» og «node prov-lokalt.mjs». Mot skyen: «node prov-lokalt.mjs https://…workers.dev».
const B = process.argv[2] || 'http://localhost:8791', W = B.replace(/^http/, 'ws');
let feilet = 0;
const sjekk = (navn, ok, info = '') => { if (!ok) feilet++; console.log((ok ? 'OK   ' : 'FEIL ') + navn + (info ? ' – ' + info : '')); };
const http = async (metode, sti, body, hoder = {}) => {
  const r = await fetch(B + sti, { method: metode, headers: { 'Content-Type': 'application/json', ...hoder }, body: body ? JSON.stringify(body) : undefined });
  return { status: r.status, d: r.status === 204 ? null : await r.json().catch(() => null) };
};
const vent = (ms) => new Promise((ok) => setTimeout(ok, ms));

// Verten lager rommet over HTTP, slik nettsiden og appen gjør
const { d: r } = await http('POST', '/api/rom', { navn: 'Vert', lang: 'no' });
sjekk('lage rom', r && r.kode && r.kode.length === 5 && r.pollett, r && r.kode);
const megV = { 'x-spiller': r.id, 'x-pollett': r.pollett };

// Åpne linjer
const inn = { vert: [], gjest: [] };
const aapne = (navn) => new Promise((ok) => { const ws = new WebSocket(W + '/api/rom/' + r.kode + '/linje'); ws.onmessage = (e) => inn[navn].push(JSON.parse(e.data)); ws.onopen = () => ok(ws); ws.onerror = () => ok(ws); });
const vert = await aapne('vert'); vert.send(JSON.stringify({ handling: 'hei', id: r.id, pollett: r.pollett }));
await vent(400);
sjekk('linje: verten får rommet og lekelista', inn.vert.at(-1)?.versjon === 1 && Array.isArray(inn.vert.at(-1)?.leker));

// Gjesten kikker, blir med over HTTP (engelsk) og åpner linje
const kikk = await http('GET', '/api/rom/' + r.kode + '?kikk=1&lang=en');
sjekk('kikk uten å være med', kikk.status === 200 && kikk.d.meg === null && !kikk.d.leker && kikk.d.spillere.length === 1);
const { d: g } = await http('POST', '/api/rom/' + r.kode, { handling: 'bli-med', navn: 'Gjest', lang: 'en', _plussTil: 9e15 });
sjekk('bli med over HTTP', g && g.pollett && g.lang === 'en' && g.spillere.length === 2);
await vent(300);
sjekk('verten får vite det på linja med en gang', inn.vert.at(-1)?.spillere?.length === 2);
const gjest = await aapne('gjest'); gjest.send(JSON.stringify({ handling: 'hei', id: g.id, pollett: g.pollett }));
await vent(300);

// Spørring som før: samme versjon gir 204
const v = inn.vert.at(-1).versjon;
sjekk('GET med samme versjon gir 204', (await http('GET', '/api/rom/' + r.kode + '?v=' + v, null, megV)).status === 204);
sjekk('GET uten versjon gir rommet', (await http('GET', '/api/rom/' + r.kode, null, megV)).d?.meg === r.id);

// Verten starter en lek over HTTP – begge får den på linja, på hvert sitt språk
const st = await http('POST', '/api/rom/' + r.kode, { handling: 'start', lek: 'overunder', id: r.id, pollett: r.pollett });
await vent(400);
sjekk('start over HTTP', st.status === 200 && st.d.spill?.type === 'overunder');
sjekk('begge ser leken på linja', inn.vert.at(-1)?.spill?.navn === 'Over eller under' && inn.gjest.at(-1)?.spill?.navn === 'Higher or lower', inn.gjest.at(-1)?.spill?.navn);

// Avvisninger (handlinger går over HTTP – linja er bare for å få rommet)
const gs = await http('POST', '/api/rom/' + r.kode, { handling: 'start', lek: 'overunder', id: g.id, pollett: g.pollett });
sjekk('gjest kan ikke starte', gs.d?.feil === 'bare-vert', gs.d?.melding);
const feilP = await http('POST', '/api/rom/' + r.kode, { handling: 'slurk', id: r.id, pollett: 'feil' });
sjekk('feil pollett avvises (HTTP)', feilP.status === 403 && feilP.d.feil === 'ikke-med');
const ukjent = await http('GET', '/api/rom/ZZZZZ?lang=en');
sjekk('ukjent rom gir 404', ukjent.status === 404 && /Couldn/.test(ukjent.d?.melding || ''));
console.log(feilet ? feilet + ' FEILET' : 'Alt gikk.');
process.exit(feilet ? 1 : 0);
