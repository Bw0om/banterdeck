/* Appens dør inn til kjernen. Limes bak prototypen av scripts/bygg-etasje.mjs – redigeres her. */
/* ---------- Appens dør inn til kjernen ---------- */
/* Nivået ditt slik serveren har regnet det ut (APP.frem). 0 = ikke lest ennå: da vises ikke noe nivå. */
let FREM = { niva: 0, xp: 0, fra: 0, til: 0, kvelder: 0, seire: 0 };
/* Numrene dine på opplagstingene, fra serveren: { neon: { nr: [12], av: 250 } } */
let OPPLAG = {};
/* Kolleksjonene: siste dag i butikken ({ fest: '2027-03-01' }, fra serveren), og laget/brent per ting ({ dj: [120, 4] }) */
let KOLSLUTT = {}, VARETALL = {};
const utgaar = (k) => { const s = KOLSLUTT[kollAv(k)]; return s ? String(s) : ''; };
const utgatt = (k) => { const s = utgaar(k); return !!s && new Date().toISOString().slice(0, 10) > s; };
const datoTekst = (s) => { const d = new Date(s + 'T12:00:00Z'); return d.getUTCDate() + '. ' + ['januar', 'februar', 'mars', 'april', 'mai', 'juni', 'juli', 'august', 'september', 'oktober', 'november', 'desember'][d.getUTCMonth()]; };
/* Folkene på lekebildene og i «Se en runde» (scripts/lag-lekebilder.mjs leser dem herfra): hver med sitt eget utseende */
const DEMOFOLK = {
  ida: { hud: '#F2C6A0', haar: { t: 'lang', f: '#E8B84A' }, over: { t: 'kjole', f: F.rust }, under: { t: 'shorts', f: F.sort }, sko: { t: 'sko', f: F.sort }, vipper: 1 },
  marius: { hud: '#C68E62', haar: { t: 'kort', f: F.sort }, over: { t: 'skjorte', f: F.bla }, under: { t: 'bukse', f: F.sort }, sko: { t: 'stovler', f: F.brun }, skjegg: 'full' },
  sara: { hud: '#8A5A3A', haar: { t: 'bolle', f: F.sort }, over: { t: 'topp', f: F.gul }, under: { t: 'skjort', f: F.rosa }, sko: { t: 'sko', f: HVIT }, briller: 'briller' },
  emil: { hud: '#E9B58E', haar: { t: 'kort', f: F.brun }, over: { t: 'tee', f: HVIT }, under: { t: 'shorts', f: F.graa }, sko: { t: 'sko', f: HVIT } },
  nora: { hud: '#E9B58E', haar: { t: 'hestehale', f: '#B5651D' }, over: { t: 'hette', f: F.mint }, under: { t: 'bukse', f: F.jeans }, sko: { t: 'sko', f: HVIT }, vipper: 1 },
  jonas: { hud: '#F2C6A0', haar: { t: 'krus', f: '#E8B84A' }, over: { t: 'hawaii', f: F.rosa }, under: { t: 'shorts', f: F.sort }, sko: { t: 'sko', f: HVIT } },
  aksel: { hud: '#5A3A26', haar: { t: 'kortkrus', f: F.sort }, over: { t: 'polo', f: F.gronn }, under: { t: 'bukse', f: F.jeans }, sko: { t: 'sko', f: HVIT }, skjegg: 'stubb' },
  live: { hud: '#F7D7BD', haar: { t: 'bob', f: '#FF9CC2' }, over: { t: 'strikk', f: F.marine }, under: { t: 'skjort', f: F.sort }, sko: { t: 'sko', f: F.sort }, vipper: 1 },
  tobias: { hud: '#C68E62', haar: { t: 'side', f: '#7A4A2A' }, over: { t: 'jakke', f: F.rust }, under: { t: 'bukse', f: F.sort }, sko: { t: 'sko', f: HVIT }, skjegg: 'bart' },
  mia: { hud: '#F2C6A0', haar: { t: 'fletter', f: '#B5651D' }, over: { t: 'singlet', f: F.rosa }, under: { t: 'bukse', f: F.jeans }, sko: { t: 'sko', f: HVIT }, vipper: 1 },
};
/* Møbler tegnes én gang og huskes. De som rører seg, går i appens løkke (APPLOOP): hvert av de APP_N bildene tegnes
   én gang og får sitt eget nummer, så appen bare bytter mellom ferdige bilder når løkka går rundt igjen. */
function APPM(m, deler, lag) {
  const hva = deler.join('|'); let anim = APPANIM[hva];
  if (anim === undefined) { const t0 = tid; tid = 0; const a = lag(); tid = .37; const b = lag(); tid = 1.1; const c = lag(); tid = t0; anim = APPANIM[hva] = a !== b || b !== c; }
  if (m.__n !== hva) {
    if (m.__b) { for (const k in m.__b) delete APPSVG[m.__b[k].id]; } else if (m.__id) delete APPSVG[m.__id];
    m.__n = hva; m.__b = anim ? {} : null;
    if (!anim) { m.__s = lag(); m.__id = APPN++; APPSVG[m.__id] = m.__s; }
  }
  if (!anim) return m.__s;
  APPA = 1;
  const nr = APPNR(); let b = m.__b[nr];
  if (!b) { const t0 = tid; tid = nr * APP_DT; const s = lag(); tid = t0; b = m.__b[nr] = { s, id: APPN++ }; APPSVG[b.id] = s; }
  m.__s = b.s; m.__id = b.id;
  return m.__s;
}
/* Hovedsiden er din egen leilighet, uten andre til stede. De som er i lobbyen, bor i hver sin leilighet du kan besøke. */
/* Appen viser bare det som er ekte: ingen prøveleiligheter, ingen oppdiktede folk, tall, gaver eller vorskroner.
   Prototypens prøvedata blir bare med når testen ber om det (APPDEMO), så bytting og gaver fortsatt kan prøves der. */
const APPLOBBY = globalThis.APPDEMO ? [...ROM[VERT].gjester].filter((id) => id !== MITT) : [];
ROM[MITT].gjester = [];
if (!globalThis.APPDEMO) {
  for (const id of Object.keys(ROM)) if (id !== MITT) delete ROM[id];
  /* Startpakken: et lite rom med noen få gratis møbler */
  Object.assign(ROM[MITT], { navn: 'Leiligheten din', nx: 5, ny: 5, dor: 1, gulv: ['#F6E3C3', '#EED3A8'], gulvF: undefined, gulvM: undefined, vegg: '#BFEFD8', veggM: undefined, vegger: [],
    ting: [T('sofa', 0, 1, 1), T('bord', 2, 2), T('lampe', 0, 4), T('plante', 4, 0)], dyr: null, besok: 0, liker: 0, innredere: 'meg', dorL: 'apen' });
  saldo = 0; for (const k of Object.keys(sekk)) delete sekk[k]; eier.clear();
  Object.assign(meg0, JSON.parse(JSON.stringify(SETT[0][1]))); meg0.navn = 'Du';
  for (const [slot, g] of Object.entries(GARD)) if (!g.bryter) { const t = g.ting.find((x) => x.id === g.les()); if (!t || !harTing(slot, t)) g.sett(meg0, g.ting.find((x) => harTing(slot, x)).id); }
  TITLER.forEach((t, i) => t[1] = i === 1 ? 1 : 0); MERKER.forEach((m) => m[2] = 0); DANSER.forEach((d, i) => { d[1] = i < 2 ? 1 : 0; d[2] = d[2].replace(' · du har den', ''); });
  Object.assign(PROF, { tittel: 1, hylle: [null, null, null], dans: [0, 1], dyr: null, dyrEid: {} });
  VENNER = new Set(); LIKT = new Set(); GAVER = []; visGave(); visSaldo();
}
byggRom(MITT, false);
globalThis.APP = (() => {
  let statisk = '', flatt = '', sv = 0, fv = 0, gardFor = null;
  /* Figurer som ser like ut som sist, får samme nummer – da har appen bildet fra før */
  const figId = new Map(), figNr = (s) => { let id = figId.get(s); if (!id) { id = APPN++; figId.set(s, id); APPSVG[id] = s; } return id; };
  const ren = (o) => JSON.parse(JSON.stringify(o, (k, v) => k.startsWith('__') ? undefined : v));
  const tidere = () => { const naaT = __tidere.filter((q) => q.t <= __klokke); __tidere = __tidere.filter((q) => q.t > __klokke); for (const q of naaT) q.f(); };
  const romrad = ([id, c]) => ({ id, navn: c.navn, eier: c.eier && FOLK[c.eier] ? FOLK[c.eier].navn : '', etg: c.etg, liker: c.liker, besok: c.besok, her: id === naa, dor: c.dorL });
  const falsk = (tag) => ({ closest(sel) { const m = /^\[data-([a-z]+)\]$/.exec(sel); if (!m || !tag) return null; const [hva, verdi] = tag.split(':'); return hva === m[1] ? { dataset: { [hva]: verdi == null ? '1' : verdi } } : null; } });
  const kall = (id, type, e) => { for (const f of (__el[id] && __el[id].__lyttere[type]) || []) f(e); };
  const valgtInfo = (c) => { if (!innred) return null; const vg = c.vegger[valgtVegg], m = c.ting[valgtTing];
    if (valgtVare) { const k = kat[valgtVare] || vkat[valgtVare]; return { t: 'vare', navn: k.navn, hint: `${vkat[valgtVare] ? 'Trykk på en vegg' : 'Trykk på en rute'} for å ${valgtFraSekk ? 'sette den ut' : 'prøve den der'}.` }; }
    if (vg) return { t: 'vegg', navn: vg.t === 'v' ? vkat[vg.k].navn : VNAVN[vg.t] || 'Veggting', prove: vg.prove ? 1 : 0, pris: vg.t === 'v' ? vkat[vg.k].pris : 0 };
    if (m) return { t: 'ting', navn: kat[m.k].navn, prove: m.prove ? 1 : 0, pris: kat[m.k].pris };
    return null; };
  /* Den fremre delen av et møbel noen sitter i (armlenet, kanten) er samme møbel når du trykker */
  const merkeAv = (ref, c) => ref && ref.foran ? merkeAv(ref.foran, c) : ref === meg ? 'meg' : folk.includes(ref) ? 'f:' + ref.id : dyrene.includes(ref) ? 'dyr:' + dyrene.indexOf(ref) : c.ting.includes(ref) ? 'i:' + c.ting.indexOf(ref) : '';
  return {
    /* Ett steg fram i tid (ms). Svaret er bildet som skal tegnes, som JSON. */
    steg(ms) {
      /* Lange steg (når appen tegner sjeldnere fordi alt står stille) deles opp, så tida går like fort */
      let igjen = ms; APPHOPP = 1; while (igjen > 50) { __klokke += 50; tidere(); bilde(__klokke); igjen -= 50; } APPHOPP = 0;
      __klokke += igjen; tidere(); APPA = 0; bilde(__klokke);
      /* Plass til en hel dans-løkke for flere figurer, så bildene kan brukes om igjen */
      if (figId.size > 900) { for (const x of figId.values()) delete APPSVG[x]; figId.clear(); }
      const c = ROM[naa], s = __el.statisk.innerHTML, f = __el.flatt.innerHTML;
      if (s !== statisk) { statisk = s; sv++; } if (f !== flatt) { flatt = f; fv++; }
      const vb = (__el.rom.__attr.viewBox || '0 0 600 500').split(' ').map(Number);
      const ly = APPLYD.splice(0);
      /* me: der figuren din står (føttene), så appen kan følge den når rommet er zoomet inn */
      return JSON.stringify({ vb: [vb[2], vb[3]], s: sv, f: fv, ly, m: __el.merke.innerHTML, k: APPUT.skilt, me: meg ? P(meg.x, meg.y, 0).map(Math.round) : null,
        /* Figurer og dyr: bildet (uten plassen) og plassen for seg, så samme bilde brukes om igjen der figuren står eller går */
        d: APPUT.deler.map((t) => t.s0 ? [1, figNr(t.s0), merkeAv(t.ref, c), t.fl[0], t.fl[1]] : t.ref.__s === t.s ? [0, t.ref.__id, merkeAv(t.ref, c)] : [1, figNr(t.s), merkeAv(t.ref, c)]),
        st: __el.status.textContent, ti: naa === MITT ? 'Leiligheten din' : c.navn, mitt: naa === MITT ? 1 : 0, g: folk.some((x) => x.sti.length || x.navnTil > tid || (x.gest && tid < x.gest.til)) || dyrene.some((x) => x.sti && x.sti.length) ? 1 : 0, a: APPA, op: !__el.oppgang.hidden, ko: fkort ? fkort.id : '', rom: naa, inn: innred ? 1 : 0, by: bytte ? JSON.stringify([bytte.med, bytte.mitt, bytte.deres, bytte.kr, bytte.okMeg, bytte.okDem]) : '', saldo, v: valgtInfo(c), pr: (() => { const l = proveListe(c); return [l.length, l.reduce((n, [, k]) => n + k.pris, 0)]; })(), lik: [c.liker, LIKT.has(naa) ? 1 : 0], gave: GAVER.length ? FOLK[GAVER[0].fra].navn : '' });
    },
    svg(id) { return APPSVG[id] || ''; },
    lag(hva) { return hva === 's' ? statisk : flatt; },
    trykk(x, y, tag) { kall('rom', 'pointerdown', { clientX: x, clientY: y, target: falsk(tag) }); },
    /** Fingeren holdes på rommet: alle navnene står så lenge (paa = true), og glir bort når den slippes */
    alleNavn(paa) { const var0 = alleNavn; alleNavn = !!paa; if (var0 && !alleNavn) for (const f of folk) { f.navnFra = tid - 1; f.navnTil = tid + .4; } return ''; },
    klikk(id, data) {
      const treff = (sel) => sel.split(',').some((d) => { d = d.trim(); if (d === 'button') return true; const m = /^\[data-([a-z]+)(?:="?([^"\]]*)"?)?\]$/.exec(d); return !!m && data[m[1]] != null && (m[2] == null || String(data[m[1]]) === m[2]); });
      kall(id, 'click', { target: { id, dataset: data, closest: (sel) => treff(sel) ? { dataset: data, id: data.id || '' } : null }, currentTarget: __el[id] });
    },
    valg() { return JSON.stringify({ fraser: FRASER, gester: GESTER }); },
    /* Døra: leilighetene til dem i lobbyen først, så noen å utforske */
    besok() { __el.oppgang.hidden = true;
      const andre = Object.entries(ROM).filter(([id]) => id !== MITT), stokk = andre.map((r) => [Math.random(), r]).sort((p, q) => p[0] - q[0]).map((p) => p[1]);
      return JSON.stringify({ hjemme: naa === MITT ? 1 : 0, grupper: [
        { id: 'lobby', navn: 'I lobbyen', tom: 'Ingen i lobbyen har leilighet ennå.', rom: andre.filter(([id]) => APPLOBBY.includes(id)).map(romrad) },
        { id: 'tilf', navn: 'Tilfeldige', tom: '', rom: stokk.slice(0, 5).map(romrad) },
        { id: 'pop', navn: 'Populære', tom: '', rom: [...andre].sort((p, q) => q[1].besok - p[1].besok).slice(0, 5).map(romrad) },
        { id: 'uopp', navn: 'Lite besøkt', tom: '', rom: [...andre].sort((p, q) => p[1].besok - q[1].besok).slice(0, 4).map(romrad) }] }); },
    /* Festen: vertens leilighet med alle som er i rommet. De andre går dit serveren sier (pos), du går selv.
       d: { vertErMeg, vert, vertNavn, romV, rom, folk: [{ id, navn, fig, nokkel, pynt, meg }], pos: { id: [x, y] } } */
    fest(tekst) {
      try {
        const d = JSON.parse(tekst); if (!d || !Array.isArray(d.folk)) return '';
        const andre = d.folk.filter((p) => !p.meg), jeg = d.folk.find((p) => p.meg), pos = d.pos || {};
        /* Nettsiden: gjesten har ingen konto, så figuren er den de valgte da de ble med */
        if (d.gjest && jeg) { Object.assign(meg0, portrettFig(jeg.fig || null, String(jeg.nokkel || jeg.id), jeg.pynt || null)); meg0.navn = String(jeg.navn || '').slice(0, 20) || 'Du'; }
        const nokkel = (d.vertErMeg ? 'meg' : 'v:' + d.vert) + '|' + (d.romV || '');
        for (const p of andre) { const o = portrettFig(p.fig || null, String(p.nokkel || p.id), p.pynt || null); o.navn = String(p.navn || '').slice(0, 20); o.nett = !!p.nett; FOLK['p:' + p.id] = o; }
        const gaa = (f, q) => { const c = ROM[naa], x = Math.max(0, Math.min(c.nx - 1, q[0] | 0)), y = Math.max(0, Math.min(c.ny - 1, q[1] | 0));
          const s = seter.find((z) => z.rute[0] === x && z.rute[1] === y && !(z.opptatt && z.opptatt !== f));
          if (s) { if (s !== f.sete && s !== f.vilSete) gaaTilSete(f, s); }
          else { const her = rute(f); if ((her[0] !== x || her[1] !== y || f.sete) && !gaaTil(f, [x, y])) gaaTil(f, ledigNaer(x, y)); }
          /* Tredje tall: retningen den andre står i (de snudde seg ved å trykke på figuren sin) */
          if (q.length > 2 && !s) f.vilR = (q[2] | 0) & 3; };
        /* Du innreder hjemme: gjestene kommer inn (og går) uten at rommet bygges på nytt, så du mister ikke det du holder på med */
        let ny = !FEST || FEST.nokkel !== nokkel;
        if (ny && d.vertErMeg && innred && naa === MITT) { FEST = { nokkel, vert: meg.id, pos: {}, tv: false, megId: jeg ? String(jeg.id) : '' }; megFri = false; ny = false; }
        if (ny) {
          let id = MITT;
          if (!d.vertErMeg) { id = 'b:fest'; /* verten har ingen leilighet (nettgjest): startleiligheten */
            const r = d.rom && d.rom.nx ? d.rom : { nx: 5, ny: 5, ting: [{ k: 'sofa', x: 0, y: 1, rot: 1 }, { k: 'bord', x: 2, y: 2 }, { k: 'lampe', x: 0, y: 4 }, { k: 'plante', x: 4, y: 0 }] };
            ROM[id] = { eier: '', etg: 0, navn: d.vertNavn ? `Hos ${d.vertNavn}` : 'Festen', nx: Math.min(ROMMAKS, Math.max(5, r.nx | 0)), ny: Math.min(ROMMAKS, Math.max(5, r.ny | 0)), gulv: r.gulv || ['#F6E3C3', '#EED3A8'], gulvF: r.gulvF, gulvM: r.gulvM, vegg: r.vegg || '#BFEFD8', veggM: r.veggM, soner: Array.isArray(r.soner) ? r.soner : [], dor: 1,
              vegger: (r.vegger || []).filter((w) => w.t === 'v' && vkat[w.k]), ting: (r.ting || []).filter((m) => kat[m.k]).map((m) => Object.assign(T(m.k, m.x, m.y, m.rot), m.av ? { av: m.av } : {})), gjester: [], dyr: DYRDEF[r.dyr] ? r.dyr : null, innredere: 'meg', dorL: 'apen', besok: 0, liker: 0 }; }
          if (innred) settModus(false);
          FEST = { nokkel, vert: d.vertErMeg ? meg.id : 'p:' + d.vert, pos: {}, tv: !!d.tv, megId: jeg ? String(jeg.id) : '' };
          ROM[id].gjester = andre.map((p) => 'p:' + p.id); byggRom(id, !d.vertErMeg); ROM[id].gjester = [];
          FEST.vert = d.vertErMeg ? meg.id : 'p:' + d.vert; megFri = false;
          for (const f of folk) { if (f.meg) { const q = jeg && pos[jeg.id]; if (q && d.vertErMeg) { const [x, y] = ledigNaer(q[0] | 0, q[1] | 0); f.x = x; f.y = y; f.sti = []; } continue; }
            f.styrt = true; visNavn(f, 3.5); const q = pos[f.id.slice(2)]; if (q) { const [x, y] = ledigNaer(q[0] | 0, q[1] | 0); f.x = x; f.y = y; gaa(f, q); } }
          /* Du kommer inn døra: gå dit du sto sist, ellers til nærmeste rute ingen andre står på eller er på vei til */
          if (!d.vertErMeg && !d.tv && meg) { const c = ROM[naa], mq = jeg && pos[jeg.id], opptatt = new Set();
            for (const f of folk) if (!f.meg) { opptatt.add(nk(...rute(f))); if (f.sti.length) opptatt.add(nk(...f.sti[f.sti.length - 1])); const q = pos[f.id.slice(2)]; if (q) opptatt.add(nk(q[0] | 0, q[1] | 0)); }
            let best = null, bd = 1e9;
            if (mq && !sperret.has(nk(mq[0] | 0, mq[1] | 0)) && sti([c.dor, 0], [mq[0] | 0, mq[1] | 0])) best = [mq[0] | 0, mq[1] | 0];
            else for (let x = 0; x < c.nx; x++) for (let y = 1; y < c.ny; y++) { const a = Math.abs(x - c.dor) + Math.abs(y - 1); if (a < bd && !sperret.has(nk(x, y)) && !opptatt.has(nk(x, y)) && sti([c.dor, 0], [x, y])) { bd = a; best = [x, y]; } }
            if (best) { meg.sti = []; gaaTil(meg, best); } }
        } else {
          const c = ROM[naa], ider = new Set(andre.map((p) => 'p:' + p.id));
          /* Gikk, eller mistet linja: figuren går ut døra (og forsvinner der). Kan den ikke gå dit, forsvinner den med en gang. */
          for (const f of folk) if (!f.meg && !ider.has(f.id) && !f.gaarUt) { if (fkort && fkort.id === f.id) fkort = null; f.gaarUt = true; f.vilSete = null; f.vilR = null; if (!gaaTil(f, [c.dor, 0])) { f.borte = true; if (f.sete) f.sete.opptatt = null; } }
          folk = folk.filter((f) => f.meg || ider.has(f.id) || (f.gaarUt && !f.borte));
          for (const p of andre) { const id = 'p:' + p.id, q = pos[p.id]; let f = folk.find((x) => x.id === id);
            if (f && f.gaarUt) { f.gaarUt = false; gaa(f, q || ledigNaer(c.dor, 1)); }   /* snudde i døra: kom tilbake */
            else if (!f) {   /* ny gjest: kommer inn døra */
              f = { id, x: c.dor, y: 0, retning: 1, fase: 0, sti: [], vent: 1, styrt: true }; folk.push(f); visNavn(f, 3.5);   /* så alle får hilst */
              gaa(f, q || ledigNaer(c.dor, 1));
            } else if (q && String(q) !== String(FEST.pos[p.id] || '')) gaa(f, q); }
        }
        FEST.pos = JSON.parse(JSON.stringify(pos)); FEST.megNett = !!(jeg && jeg.nett);
        return naa;
      } catch (e) { return ''; }
    },
    /* Noe en i festen har sagt (eller reagert med): snakkeboble over figuren, brutt over opptil fire linjer. */
    festSi(id, tekst, erMeg) { if (!FEST) return; const f = erMeg ? meg : folk.find((x) => x.id === 'p:' + id), t = String(tekst || '').trim(); if (f && t) si(f, t); },
    /* Det du holder på å skrive, står i bobla over figuren din (bare hos deg). skrivSlutt = ferdig eller avbrutt. */
    skriv(tekst) { if (meg) meg.skriver = String(tekst == null ? '' : tekst); },
    skrivSlutt() { if (meg) meg.skriver = null; },
    /* Det som skjer i leken, vist på figurene. type: drikk | bom | pekt | vinner | pall | straff, eller en gest (vink, juble, skaal, klapp, kyss).
       ider (JSON): de det gjelder; for pall er det [vinneren, den som drakk mest]. */
    festHend(type, idTekst, tekst) { if (!FEST) return; let ider = []; try { ider = JSON.parse(idTekst) || []; } catch (e) {}
      const av = (id) => folk.find((x) => x.id === 'p:' + id) || (!FEST.tv && id && FEST.megId === String(id) ? meg : null), mine = ider.map(av).filter(Boolean), andre = folk.filter((f) => !mine.includes(f) && !(FEST.tv && f.meg));
      const lenge = (f, t, sek) => { f.sier = { t, til: tid + sek }; };
      /* Skjermen som kaller kan gi ordene selv («Bom!|Oi!»), f.eks. TV-en som ikke bruker emoji. Uten tekst: de vanlige tegnene. */
      const ord = type === 'straff' ? [] : String(tekst || '').split('|'), o = (i, e) => (ord[i] || '').trim() || e;
      if (type === 'drikk') mine.forEach((f) => { gjor(f, 'skaal', 3); si(f, o(0, '🍺')); });
      else if (type === 'bom') { mine.forEach((f) => si(f, o(0, '💥'))); andre.forEach((f) => si(f, o(1, '😱'))); }
      else if (type === 'pekt') mine.forEach((f) => si(f, o(0, '😳')));
      else if (type === 'vinner') { mine.forEach((f) => { gjor(f, 'juble', 4); si(f, o(0, '🏆')); }); andre.forEach((f) => gjor(f, 'klapp', 3)); }
      else if (type === 'pall') { const v = av(ider[0]), t = av(ider[1]); if (v) { gjor(v, 'juble', 60); lenge(v, o(0, '🏆'), 60); } if (t && t !== v) lenge(t, o(1, '😵'), 20); folk.filter((f) => f !== v && f !== t && !(FEST.tv && f.meg)).forEach((f) => gjor(f, 'klapp', 4)); }
      else if (type === 'straff') mine.forEach((f) => { gjor(f, 'skaal', 3); const k = [...String(tekst || '🍺').trim()]; si(f, k.length > 22 ? k.slice(0, 21).join('') + '…' : k.join('')); });
      else if (GESTER.some((g) => g[0] === type)) mine.forEach((f) => gjor(f, type)); },
    /* Leken stiller figurene opp i rommet, likt på alle skjermer (din egen figur også).
       'rundt': [[den det gjelder, de som går bort til hen …], …] – Pekeleken: du går bort til den du pekte på.
       'sider': [[venstre gruppe …], [høyre gruppe …]] – Jeg har aldri: rommet deler seg i to. */
    festStill(type, tekst) { if (!FEST) return; let g = []; try { g = JSON.parse(tekst) || []; } catch (e) {} if (!Array.isArray(g)) return;
      const c = ROM[naa], av = (id) => folk.find((x) => x.id === 'p:' + id) || (!FEST.tv && id && FEST.megId === String(id) ? meg : null), tatt = new Set();
      const send = (f, x, y) => { if (!f) return; const kl = (v, n) => Math.max(0, Math.min(n - 1, Math.round(v)));
        let q = ledigNaer(kl(x, c.nx), kl(y, c.ny));
        for (let r = 1; tatt.has(nk(q[0], q[1])) && r < 6; r++) q = ledigNaer(kl(x + (r % 2 ? r : -r), c.nx), kl(y + (r % 3 ? -r : r), c.ny));
        tatt.add(nk(q[0], q[1])); if (rute(f)[0] !== q[0] || rute(f)[1] !== q[1]) gaaTil(f, q); };
      const RING = [[1, 0], [0, 1], [-1, 0], [0, -1], [1, 1], [-1, 1], [1, -1], [-1, -1], [2, 0], [0, 2], [-2, 0], [0, -2]];
      if (type === 'rundt') for (const rad of g) { const m = av(rad && rad[0]); if (!m) continue; const [mx, my] = rute(m); tatt.add(nk(mx, my));
        rad.slice(1).map(av).filter((f) => f && f !== m).forEach((f, i) => { const o = RING[i % RING.length]; send(f, mx + o[0], my + o[1]); }); }
      else if (type === 'sider') { const SPRE = [[0, 0], [1, 0], [0, -1], [1, -1], [2, 0], [0, -2], [2, -1], [1, -2]];
        (g[0] || []).map(av).filter(Boolean).forEach((f, i) => { const o = SPRE[i % SPRE.length]; send(f, 1 + o[0], c.ny - 2 + o[1]); });
        (g[1] || []).map(av).filter(Boolean).forEach((f, i) => { const o = SPRE[i % SPRE.length]; send(f, c.nx - 2 - o[0], 1 - o[1]); }); } },
    /* Ruta du er på vei til (eller står på) – appen sender den til de andre */
    /* medR: når du står stille, kommer retningen med som tredje tall, så de andre ser det når du snur deg */
    festMaal(medR) { if (!FEST || !meg) return ''; const s = meg.vilSete || meg.sete, t = s ? s.rute : meg.sti.length ? meg.sti[meg.sti.length - 1] : rute(meg);
      const stille = !s && !meg.sti.length && !meg.ov && !meg.tp;
      return JSON.stringify(medR && stille ? [t[0] | 0, t[1] | 0, meg.retning & 3] : [t[0] | 0, t[1] | 0]); },
    /* Festen er over (eller du gikk): hjem til din egen leilighet, alene */
    festSlutt() { if (!FEST) return; const myk = innred && naa === MITT; FEST = null;
      if (myk) { for (const f of folk) if (!f.meg && f.sete) f.sete.opptatt = null; folk = folk.filter((f) => f.meg); if (fkort && String(fkort.id).startsWith('p:')) fkort = null; } for (const id of Object.keys(FOLK)) if (id.startsWith('p:')) delete FOLK[id]; for (const id of Object.keys(ROM)) if (id.startsWith('b:')) delete ROM[id];
      ROM[MITT].gjester = []; megFri = true; if (myk) return; if (innred) settModus(false); byggRom(MITT, false); },
    hjem() { if (naa !== MITT) { if (innred) settModus(false); byggRom(MITT, false); } for (const id of Object.keys(ROM)) if (id.startsWith('b:')) delete ROM[id]; },
    gaaInn(id) { if (id !== naa) gaaInn(id); },
    kort() { if (!fkort) return ''; const id = fkort.id;
      /* Ekte folk (p:…): kortet viser det serveren sendte med figuren (fig.prof) – ellers bare navn og figur, aldri noe oppdiktet */
      const e = id.startsWith('p:') ? FOLK[id].prof || {} : null;
      const p = e ? { tittel: e.n && TITLER[e.t] ? TITLER[e.t][0] : '', niva: e.n | 0, motto: e.n && MOTTO[e.m] ? MOTTO[e.m] : '', farge: figurFarge(e.f) || '#FFE3A3', merker: (Array.isArray(e.k) ? e.k : []).filter((i) => MERKER[i]) } : NPROF[id] || NPROF.emil;
      return JSON.stringify({ id, navn: FOLK[id].navn, tittel: p.tittel, niva: p.niva, motto: p.motto, farge: p.farge, venn: VENNER.has(id), figur: fig(FOLK[id], 0, 0, false, 0),
      merker: p.merker.map((i) => [MERKER[i][0], MERKER[i][1]]), hylle: Object.keys(NPCSEKK[id] || {}).filter((k) => NPCSEKK[id][k] > 0 && (kat[k] || vkat[k])).slice(0, 3).map((k) => ({ id: k, navn: (kat[k] || vkat[k]).navn })),
      gaver: Object.keys(sekk).filter((k) => sekk[k] > 0 && (kat[k] || vkat[k]) && !(kat[k] || vkat[k]).vunnet && !(kat[k] || vkat[k]).grunnl).map((k) => ({ id: k, navn: (kat[k] || vkat[k]).navn, n: sekk[k] })) }); },
    /* Bytting: begge legger inn, begge må godta */
    bytte() { const bt = bytte; if (!bt) return ''; const rad = (o) => Object.entries(o).filter(([, n]) => n > 0).map(([k, n]) => ({ id: k, navn: (kat[k] || vkat[k]).navn, n }));
      return JSON.stringify({ med: bt.med, navn: FOLK[bt.med].navn, mitt: rad(bt.mitt), deres: rad(bt.deres), kr: bt.kr, okMeg: bt.okMeg ? 1 : 0, okDem: bt.okDem ? 1 : 0, saldo,
        sekk: Object.entries(sekk).map(([k, n]) => [k, n - (bt.mitt[k] || 0)]).filter(([k, n]) => n > 0 && (kat[k] || vkat[k]) && !(kat[k] || vkat[k]).vunnet).map(([k, n]) => ({ id: k, navn: (kat[k] || vkat[k]).navn, n })) }); },
    /* Nivå, merker og titler fra serveren (den teller leker, seire og kvelder): { niva, xp, fra, til, kvelder, seire, titler: [plass], merker: [plass] } */
    frem(tekst) { try { const d = JSON.parse(tekst); if (!d || !d.niva) return;
      FREM = { niva: d.niva | 0, xp: d.xp | 0, fra: d.fra | 0, til: d.til | 0, kvelder: d.kvelder | 0, seire: d.seire | 0 };
      OPPLAG = d.opplag && typeof d.opplag === 'object' ? d.opplag : {};
      TITLER.forEach((t, i) => t[1] = (d.titler || []).includes(i) ? 1 : 0); MERKER.forEach((m, i) => m[2] = (d.merker || []).includes(i) ? 1 : 0);
      if (!TITLER[PROF.tittel] || !TITLER[PROF.tittel][1]) PROF.tittel = 1; } catch (e) {} },
    /* Din egen profil */
    profil() { const alle = [...Object.values(kat), ...Object.values(vkat)], rare = alle.filter((k) => k.sj === 2).reduce((n, k) => n + harAnt(k.id), 0);
      PROF.hylle = PROF.hylle.map((id) => id && harAnt(id) > 0 ? id : null);
      return JSON.stringify({ tittel: PROF.tittel, titler: TITLER.map(([n, har, hvordan]) => [n, har ? 1 : 0, hvordan]), motto: PROF.motto, mottoer: MOTTO, farge: PROF.farge, farger: [F.gull, ...VEGGF.slice(0, 7)],
        niva: globalThis.APPDEMO ? 7 : FREM.niva, poeng: globalThis.APPDEMO ? '620 av 1000 poeng til nivå 8' : FREM.niva ? `${FREM.xp - FREM.fra} av ${FREM.til - FREM.fra} poeng til nivå ${FREM.niva + 1}` : '',
        del: globalThis.APPDEMO ? .62 : FREM.til > FREM.fra ? Math.max(0, Math.min(1, (FREM.xp - FREM.fra) / (FREM.til - FREM.fra))) : 0, stat: globalThis.APPDEMO ? [14, 9, rare] : [FREM.kvelder, FREM.seire, rare], merker: MERKER.map((m) => [m[0], m[1], m[2] ? 1 : 0, m[3]]), venner: [...VENNER].map((id) => FOLK[id].navn),
        hylle: PROF.hylle.map((id) => id ? { id, navn: (kat[id] || vkat[id]).navn } : null), dans: DANSER.map(([n, har, hvordan, pris], i) => [n, har ? 1 : 0, hvordan, pris || 0, PROF.dans.includes(i) ? 1 : 0]),
        dyr: Object.entries(DYRDEF).filter(([id, D]) => !D.unik || PROF.dyrEid[id]).map(([id, D]) => ({ id, navn: D.navn, pris: D.pris || 0, eid: PROF.dyrEid[id] ? 1 : 0, valgt: PROF.dyr === id ? 1 : 0 })), melding: profMeld, saldo, figur: fig(FOLK[meg.id], 0, 0, false, 0) }); },
    kortValg(h) { if (fkort) APP.klikk('fkort', { fk: h }); },
    /* Innredning */
    innred(paa) { settModus(!!paa); return innred ? '1' : ''; },
    katalog(f, st, sok) {
      if (f && f !== fane) { fane = f; valgtVare = null; visValgt(); }
      stil = st || ''; sokT = (sok || '').trim().toLowerCase();
      const c = ROM[naa], alleV = [...Object.values(kat), ...Object.values(vkat)], rare = alleV.filter((k) => k.sj === 2), iSekk = Object.values(sekk).reduce((a, b) => a + b, 0);
      /* Hvordan den sjeldne tingen fås (reglene ligger på serveren: SJELDNE i src/lib/fremgang.js) */
      const KRAV = { gteppe: 'grunnlegger', gplakett: 'grunnlegger, 10 kvelder', gneon: 'grunnlegger, 50 kvelder', vinnerpokal: '25 seire', pokal: '100 seire', krone: '7 seire på rad',
        kule: '50 kvelder', gstatue: '150 kvelder', gullplate: 'vert 50 kvelder', drage: 'nivå 30', drageh: 'nivå 40' };
      const varer = sokT ? alleV.filter((k) => k.sj < 2 && !utgatt(k) && k.navn.toLowerCase().includes(sokT)) : fane === 'rom' ? [] : fane === 'sekk' ? Object.keys(sekk).filter((id) => sekk[id] > 0).map((id) => kat[id] || vkat[id]) : fane === 'rar' ? [...rare.filter((k) => harAnt(k.id) > 0), ...rare.filter((k) => harAnt(k.id) <= 0 && KRAV[k.id])] : alleV.filter((k) => k.sj < 2 && !utgatt(k) && (fane === 'ny' ? k.ny : typeAv(k) === fane) && (!stil || k.tema === stil));
      /* Kolleksjonsting: når den går ut av butikken, og hvor mange som finnes */
      const kolTekst = (k) => { const s = utgaar(k); return s && !utgatt(k) ? ' · utgår ' + datoTekst(s) : ''; };
      const tallTekst = (k) => { const t = kollAv(k) && VARETALL[k.id]; return t ? ` Laget: ${t[0]}. Finnes nå: ${Math.max(0, t[0] - t[1])}.` : ''; };
      const nrTekst = (id) => { const o = OPPLAG[id]; return o && Array.isArray(o.nr) && o.nr.length ? 'nr. ' + o.nr.join(', ') + ' av ' + o.av : ''; };
      const under = (k) => fane === 'rar' && !sokT && harAnt(k.id) <= 0 ? 'Fås ved: ' + KRAV[k.id] : fane === 'rar' && !sokT ? `Du har ${harAnt(k.id)}${KRAV[k.id] ? ' · ' + KRAV[k.id] : ''}${nrTekst(k.id) ? ' · ' + nrTekst(k.id) : ''}` : fane === 'sekk' && !sokT ? `Du har ${sekk[k.id]} · settes ut gratis` : k.sj === 2 ? 'Spesialutgave' : `${k.pris} vorskroner${k.sj === 1 ? ' · sjelden' : ''}${kolTekst(k)}${sekk[k.id] > 0 ? ' · har ' + sekk[k.id] + ' i Sekken' : ''}`;
      const vk = valgtVare && (kat[valgtVare] || vkat[valgtVare]), cs = valgtSone ? soneStil(c, ...valgtSone) : grunnStil(c), g0 = cs.g0;
      return JSON.stringify({ fane, stil, faner: TEMA.map(([id, n]) => [id, id === 'sekk' ? `${n} (${iSekk})` : n]), stiler: ['rar', 'sekk', 'rom'].includes(fane) || sokT ? [] : STIL,
        varer: varer.map((k) => ({ id: k.id, navn: k.navn, under: under(k), sj: k.sj, ny: k.ny ? 1 : 0, valgt: valgtVare === k.id ? 1 : 0, laast: fane === 'rar' && !sokT && harAnt(k.id) <= 0 ? 1 : 0 })),
        info: sokT ? `${varer.length} treff på «${sokT}» i hele katalogen.` : fane === 'rar' ? `Du har ${varer.filter((k) => harAnt(k.id) > 0).length} av ${rare.length} sjeldne ting. De kan ikke kjøpes, men de kan byttes og gis bort. De nedtonede får du når du når milepælen; resten er hemmelige.` : fane === 'sekk' && !varer.length ? 'Sekken er tom. Alt du kjøper, tar ned eller bytter til deg havner her.' : '',
        vis: vk ? { id: vk.id, navn: vk.navn, tekst: `${vk.vegg ? `Henger på veggen, ${vk.w} ${vk.w === 1 ? 'rute' : 'ruter'} bred` : `${vk.w} × ${vk.d} ruter`}. Du har ${harAnt(vk.id)}, og ${sekk[vk.id] || 0} av dem ligger i Sekken.${kollAv(vk) ? ` Fra kolleksjonen ${KOLL[vk.tema]}${utgatt(vk) ? ', som er gått ut av butikken' : utgaar(vk) ? `, i butikken til ${datoTekst(utgaar(vk))}` : ''}.` : ''}${tallTekst(vk)}`, pris: vk.sj === 2 || utgatt(vk) ? 0 : vk.pris } : null,
        rom: fane === 'rom' && !sokT ? { nx: c.nx, ny: c.ny, maks: ROMMAKS, utv: utvPris(c), vegg: cs.vegg, veggF: VEGGF, veggM: cs.veggM || 'ens', veggMV: VEGGM, gulv: g0, gulvF: GULVF, gulvM: cs.gulvM || 'rute', gulvMV: GULVM, sone: valgtSone ? 'rom' : SONEANT > 1 ? 'kan' : '', mitt: naa === MITT ? 1 : 0, innredere: c.innredere, dorL: c.dorL } : null });
    },
    /* Garderoben: figuren din, plaggene i fanen og det du prøver uten å eie */
    garderobe(f) { if (f) gfane = f; if (!gardFor) gardFor = klon();
      const g = GARD[gfane], sv = (o) => fig(o, 0, 0, false, 0), mangler = iBruk().filter(([slot, t]) => !harTing(slot, t)), kjop = mangler.filter(([, t]) => t.sj < 2);
      const kort = !g ? SETT.map(([n, sett], i) => ({ id: String(i), navn: n, under: 'Prøv på', sj: 0, paa: 0, svg: sv(Object.assign(klon(), JSON.parse(JSON.stringify(sett)))) }))
        : g.ting.map((t) => { const o = klon(); if (g.bryter) o[t.id] = true; else g.sett(o, t.id); const paa = g.bryter ? g.les(t.id) : g.les() === t.id;
          return { id: t.id, navn: t.navn, under: g.bryter ? (paa ? 'På' : 'Av') : harTing(gfane, t) ? 'Har' : t.sj === 2 ? 'Spesialutgave' : `${t.pris} vorskroner`, sj: t.sj, paa: paa ? 1 : 0, svg: sv(o) }; });
      return JSON.stringify({ fane: gfane, faner: [...Object.entries(GARD).map(([id, x]) => [id, x.navn]), ['sett', 'Hele antrekk']], vb: (g ? g.vb : HEL).split(' ').map(Number), kort,
        note: !g ? 'Et helt antrekk bytter klær, sko, hatt, briller og halspynt på én gang. Håret og ansiktet beholder du.' : gfane === 'under' && meg0.over.t === 'kjole' ? 'Kjolen dekker underdelen. Bytt overdel for å se den.' : '',
        farger: g && g.farger && !(g.ufarget && g.ufarget[g.les()]) ? { navn: g.fargenavn || 'Farge', liste: g.farger[0], valgt: g.farger[1]() } : null,
        paa: iBruk().map(([slot, t]) => ({ id: slot, hva: GARD[slot].navn, navn: t.navn })), kjop: kjop.map(([, t]) => t.navn), sum: kjop.reduce((a, [, t]) => a + t.pris, 0),
        laast: mangler.filter(([, t]) => t.sj === 2).map(([, t]) => t.navn), saldo, figur: fig(meg0, speilRetn, 0, false, 0) }); },
    gardValg(d) { if (d.tilf) APP.klikk('gTilf', {}); else if (d.snu) speilRetn = (speilRetn + 1) % 4; else APP.klikk('skap', d); },
    /* Garderoben lukkes: det du prøvde uten å kjøpe, byttes tilbake til det du hadde på */
    gardFerdig() { if (gardFor) for (const [slot, t] of iBruk()) if (!harTing(slot, t)) meg0[slot] = gardFor[slot] == null ? gardFor[slot] : JSON.parse(JSON.stringify(gardFor[slot])); gardFor = null; speilRetn = 0; },
    /* Navnet ditt, slik det står over figuren */
    navn(n) { meg0.navn = String(n || '').trim().slice(0, 20) || 'Du'; },
    figur() { return fig(meg0, 0, 0, false, 0); },
    /* Nettsiden: gjestens figur (valgt i figurvelgeren) i startleiligheten */
    gjest(fj, nokkel, pj) { try { const les = (t) => { try { return t ? JSON.parse(t) : null; } catch (e) { return null; } }; Object.assign(meg0, portrettFig(les(fj), String(nokkel || 'gjest'), les(pj))); } catch (e) {} },
    /* En hvilken som helst spiller, til lobbyen og spillene (appen klipper ut hode og overkropp).
       fj: figuren rommet sendte (JSON) eller '' – da en fast figur ut fra nøkkelen, lik hver gang (pj: gjestens valg fra nettsiden). ut: '' | 'oi' | 'flat' */
    portrett(fj, nokkel, ut, pj) {
      try {
        const les = (t) => { try { return t ? JSON.parse(t) : null; } catch (e) { return null; } };
        return fig(portrettFig(les(fj), nokkel, les(pj)), 0, 0, false, 0, ut ? { ut: String(ut) } : null);
      } catch (e) { return ''; }
    },
    /* «Se en runde» i lekvelgeren: en av DEMOFOLK i en positur. r: 0 mot høyre, 1 mot venstre. pj: positur som JSON ({ h, ut, ting }) */
    demo(navn, r, pj) {
      try { const o = DEMOFOLK[navn]; return o ? fig(JSON.parse(JSON.stringify(o)), r | 0, 0, false, 0, pj ? JSON.parse(pj) : null) : ''; } catch (e) { return ''; }
    },
    /* Alt som er ditt, som tekst appen lagrer på telefonen – og leser inn igjen ved start */
    lagre() { const c = ROM[MITT]; APP.gardFerdig();
      return JSON.stringify({ v: 1, fig: meg0, eier: [...eier], saldo, sekk, prof: PROF, dans: DANSER.map((x) => x[1] ? 1 : 0), venner: [...VENNER], gaver: GAVER,
        rom: ren({ nx: c.nx, ny: c.ny, utv: c.utv || 0, vegg: c.vegg, veggM: c.veggM, gulv: c.gulv, gulvF: c.gulvF, gulvM: c.gulvM, soner: c.soner || [], innredere: c.innredere, dorL: c.dorL, ting: c.ting.filter((m) => !m.prove).map((m) => ({ k: m.k, x: m.x, y: m.y, rot: m.rot, av: m.av })), vegger: c.vegger.filter((w) => !w.prove) }) }); },
    /* Leser inn leiligheten: fra telefonen (det lagre() ga) eller fra serveren, som eier saldoen, skapet og Sekken */
    last(tekst) { let ok = '';
      try { const d = JSON.parse(tekst); if (d && d.v === 1) {
        if (d.fig) { const navn = meg0.navn; Object.assign(meg0, d.fig); meg0.navn = navn; }
        eier.clear(); (d.eier || []).forEach((x) => eier.add(x)); saldo = d.saldo | 0; for (const k of Object.keys(sekk)) delete sekk[k]; Object.assign(sekk, d.ny ? {} : d.sekk || {});   /* helt ny konto: startmøblene står alt ute i rommet */
        if (d.prof) Object.assign(PROF, d.prof); if (d.dyrEid) PROF.dyrEid = d.dyrEid; if (!PROF.dyrEid) PROF.dyrEid = {};
        (d.dans || []).forEach((har, i) => { if (har && DANSER[i]) DANSER[i][1] = 1; }); if (d.frem) APP.frem(JSON.stringify(d.frem)); VENNER = new Set(d.venner || []); GAVER = (d.gaver || []).filter((x) => FOLK[x.fra] && (kat[x.id] || vkat[x.id]));
        if (d.kol && typeof d.kol === 'object') KOLSLUTT = d.kol; if (d.vare && typeof d.vare === 'object') VARETALL = d.vare;
        if (d.rom) { const r = d.rom; if (r.utv == null) r.utv = Math.max(0, r.nx + r.ny - 10);
          r.ting = (r.ting || []).filter((m) => kat[m.k]).map((m) => Object.assign(T(m.k, m.x, m.y, m.rot), m.av ? { av: m.av } : {})); r.vegger = (r.vegger || []).filter((w) => w.t !== 'v' || vkat[w.k]);
          Object.assign(ROM[MITT], { veggM: undefined, gulvM: undefined, gulvF: undefined, soner: [] }, r); }
        ok = '1'; } } catch (e) { ok = ''; }
      for (const id of Object.keys(ROM)) if (id.startsWith('b:')) delete ROM[id];
      if (innred) settModus(false); visSaldo(); visGave(); byggRom(MITT, false); return ok; },
    /* På besøk: en annens leilighet slik serveren ga den. Du kan se og gå rundt, ikke innrede. */
    besokRom(tekst) {
      try { const d = JSON.parse(tekst), r = d && d.rom; if (!r || !d.pid) return ''; const id = 'b:' + d.pid;
        ROM[id] = { eier: '', etg: 0, navn: d.navn ? `Hos ${d.navn}` : 'På besøk', nx: Math.min(ROMMAKS, Math.max(5, r.nx | 0)), ny: Math.min(ROMMAKS, Math.max(5, r.ny | 0)), gulv: r.gulv || ['#F6E3C3', '#EED3A8'], gulvF: r.gulvF, gulvM: r.gulvM, vegg: r.vegg || '#BFEFD8', veggM: r.veggM, soner: Array.isArray(r.soner) ? r.soner : [], dor: 1,
          vegger: (r.vegger || []).filter((w) => w.t === 'v' && vkat[w.k]), ting: (r.ting || []).filter((m) => kat[m.k]).map((m) => Object.assign(T(m.k, m.x, m.y, m.rot), m.av ? { av: m.av } : {})), gjester: [],
          dyr: d.prof && DYRDEF[d.prof.dyr] ? d.prof.dyr : null, innredere: 'meg', dorL: 'apen', besok: d.besok | 0, liker: d.liker | 0 };
        if (d.likt) LIKT.add(id); else LIKT.delete(id);
        if (innred) settModus(false); byggRom(id, true); return id; } catch (e) { return ''; } },
    /* Serverens tall for liker i leiligheten du er i */
    settLik(liker, likt) { const c = ROM[naa]; if (!c || naa === MITT) return; c.liker = liker | 0; if (likt) LIKT.add(naa); else LIKT.delete(naa); visLik(); },
    mini(id) { const k = kat[id] || vkat[id]; if (!k) return ''; const m = /viewBox="([^"]*)">([^]*)<\/svg>$/.exec(mini(k)); return m ? JSON.stringify({ vb: m[1].split(' ').map(Number), svg: m[2] }) : ''; },
  };
})();
