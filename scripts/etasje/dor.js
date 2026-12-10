/* Appens dør inn til kjernen. Limes bak prototypen av scripts/bygg-etasje.mjs – redigeres her. */
/* ---------- Appens dør inn til kjernen ---------- */
function APPM(m, deler, lag) {
  const hva = deler.join('|'); let anim = APPANIM[hva];
  if (anim === undefined) { const t0 = tid, a = lag(); tid = t0 + .37; const b = lag(); tid = t0; anim = APPANIM[hva] = a !== b; }
  const n = anim ? hva + '|' + Math.floor(tid * 5) : hva;
  if (m.__n !== n) { if (m.__id) delete APPSVG[m.__id]; m.__n = n; m.__s = lag(); m.__id = APPN++; APPSVG[m.__id] = m.__s; }
  return m.__s;
}
globalThis.APP = (() => {
  let statisk = '', flatt = '', sv = 0, fv = 0;
  const falsk = (tag) => ({ closest(sel) { const m = /^\[data-([a-z]+)\]$/.exec(sel); if (!m || !tag) return null; const [hva, verdi] = tag.split(':'); return hva === m[1] ? { dataset: { [hva]: verdi == null ? '1' : verdi } } : null; } });
  const kall = (id, type, e) => { for (const f of (__el[id] && __el[id].__lyttere[type]) || []) f(e); };
  const valgtInfo = (c) => { if (!innred) return null; const vg = c.vegger[valgtVegg], m = c.ting[valgtTing];
    if (valgtVare) { const k = kat[valgtVare] || vkat[valgtVare]; return { t: 'vare', navn: k.navn, hint: `${vkat[valgtVare] ? 'Trykk på en vegg' : 'Trykk på en rute'} for å ${valgtFraSekk ? 'sette den ut' : 'prøve den der'}.` }; }
    if (vg) return { t: 'vegg', navn: vg.t === 'v' ? vkat[vg.k].navn : VNAVN[vg.t] || 'Veggting', prove: vg.prove ? 1 : 0, pris: vg.t === 'v' ? vkat[vg.k].pris : 0 };
    if (m) return { t: 'ting', navn: kat[m.k].navn, prove: m.prove ? 1 : 0, pris: kat[m.k].pris };
    return null; };
  const merkeAv = (ref, c) => ref === meg ? 'meg' : folk.includes(ref) ? 'f:' + ref.id : dyrene.includes(ref) ? 'dyr:' + dyrene.indexOf(ref) : c.ting.includes(ref) ? 'i:' + c.ting.indexOf(ref) : '';
  return {
    /* Ett steg fram i tid (ms). Svaret er bildet som skal tegnes, som JSON. */
    steg(ms) {
      __klokke += ms;
      const naaT = __tidere.filter((q) => q.t <= __klokke); __tidere = __tidere.filter((q) => q.t > __klokke); for (const q of naaT) q.f();
      bilde(__klokke);
      const c = ROM[naa], s = __el.statisk.innerHTML, f = __el.flatt.innerHTML;
      if (s !== statisk) { statisk = s; sv++; } if (f !== flatt) { flatt = f; fv++; }
      const vb = (__el.rom.__attr.viewBox || '0 0 600 500').split(' ').map(Number);
      return JSON.stringify({ vb: [vb[2], vb[3]], s: sv, f: fv, m: __el.merke.innerHTML, k: APPUT.skilt,
        d: APPUT.deler.map((t) => t.ref.__s === t.s ? [0, t.ref.__id, merkeAv(t.ref, c)] : [1, t.s, merkeAv(t.ref, c)]),
        st: __el.status.textContent, ti: __el.tittel.textContent, op: !__el.oppgang.hidden, ko: fkort ? fkort.id : '', rom: naa, inn: innred ? 1 : 0, by: bytte ? JSON.stringify([bytte.med, bytte.mitt, bytte.deres, bytte.kr, bytte.okMeg, bytte.okDem]) : '', saldo, v: valgtInfo(c), pr: (() => { const l = proveListe(c); return [l.length, l.reduce((n, [, k]) => n + k.pris, 0)]; })(), lik: [c.liker, LIKT.has(naa) ? 1 : 0], gave: GAVER.length ? FOLK[GAVER[0].fra].navn : '' });
    },
    svg(id) { return APPSVG[id] || ''; },
    lag(hva) { return hva === 's' ? statisk : flatt; },
    trykk(x, y, tag) { kall('rom', 'pointerdown', { clientX: x, clientY: y, target: falsk(tag) }); },
    klikk(id, data) {
      const treff = (sel) => sel.split(',').some((d) => { d = d.trim(); if (d === 'button') return true; const m = /^\[data-([a-z]+)(?:="?([^"\]]*)"?)?\]$/.exec(d); return !!m && data[m[1]] != null && (m[2] == null || String(data[m[1]]) === m[2]); });
      kall(id, 'click', { target: { id, dataset: data, closest: (sel) => treff(sel) ? { dataset: data } : null }, currentTarget: __el[id] });
    },
    valg() { return JSON.stringify({ fraser: FRASER, gester: GESTER }); },
    etasjer() { const topp = Math.max(...Object.values(ROM).map((x) => x.liker)); __el.oppgang.hidden = true;
      return JSON.stringify(Object.entries(ROM).sort((a, b) => b[1].etg - a[1].etg).map(([id, c]) => ({ id, navn: c.navn, etg: c.etg, liker: c.liker, besok: c.besok, her: id === naa, mitt: id === MITT, vert: id === VERT, dor: id === MITT ? 'apen' : c.dorL, topp: c.liker === topp }))); },
    gaaInn(id) { if (id !== naa) gaaInn(id); },
    kort() { if (!fkort) return ''; const id = fkort.id, p = NPROF[id] || NPROF.emil; return JSON.stringify({ id, navn: FOLK[id].navn, tittel: p.tittel, niva: p.niva, motto: p.motto, farge: p.farge, venn: VENNER.has(id), figur: fig(FOLK[id], 0, 0, false, 0),
      merker: p.merker.map((i) => [MERKER[i][0], MERKER[i][1]]), hylle: Object.keys(NPCSEKK[id] || {}).filter((k) => NPCSEKK[id][k] > 0 && (kat[k] || vkat[k])).slice(0, 3).map((k) => ({ id: k, navn: (kat[k] || vkat[k]).navn })),
      gaver: Object.keys(sekk).filter((k) => sekk[k] > 0 && (kat[k] || vkat[k]) && !(kat[k] || vkat[k]).vunnet && !(kat[k] || vkat[k]).grunnl).map((k) => ({ id: k, navn: (kat[k] || vkat[k]).navn, n: sekk[k] })) }); },
    /* Bytting: begge legger inn, begge må godta */
    bytte() { const bt = bytte; if (!bt) return ''; const rad = (o) => Object.entries(o).filter(([, n]) => n > 0).map(([k, n]) => ({ id: k, navn: (kat[k] || vkat[k]).navn, n }));
      return JSON.stringify({ med: bt.med, navn: FOLK[bt.med].navn, mitt: rad(bt.mitt), deres: rad(bt.deres), kr: bt.kr, okMeg: bt.okMeg ? 1 : 0, okDem: bt.okDem ? 1 : 0, saldo,
        sekk: Object.entries(sekk).map(([k, n]) => [k, n - (bt.mitt[k] || 0)]).filter(([k, n]) => n > 0 && (kat[k] || vkat[k]) && !(kat[k] || vkat[k]).vunnet).map(([k, n]) => ({ id: k, navn: (kat[k] || vkat[k]).navn, n })) }); },
    /* Din egen profil */
    profil() { const alle = [...Object.values(kat), ...Object.values(vkat)], rare = alle.filter((k) => k.sj === 2).reduce((n, k) => n + harAnt(k.id), 0);
      PROF.hylle = PROF.hylle.map((id) => id && harAnt(id) > 0 ? id : null);
      return JSON.stringify({ tittel: PROF.tittel, titler: TITLER.map(([n, har, hvordan]) => [n, har ? 1 : 0, hvordan]), motto: PROF.motto, mottoer: MOTTO, farge: PROF.farge, farger: [F.gull, ...VEGGF.slice(0, 7)],
        niva: 7, poeng: '620 av 1000 poeng til nivå 8', stat: [14, 9, rare], merker: MERKER.map((m) => [m[0], m[1], m[2] ? 1 : 0, m[3]]), venner: [...VENNER].map((id) => FOLK[id].navn),
        hylle: PROF.hylle.map((id) => id ? { id, navn: (kat[id] || vkat[id]).navn } : null), dans: DANSER.map(([n, har, hvordan, pris], i) => [n, har ? 1 : 0, hvordan, pris || 0, PROF.dans.includes(i) ? 1 : 0]),
        dyr: Object.entries(DYRDEF).map(([id, D]) => ({ id, navn: D.navn, pris: D.pris, eid: PROF.dyrEid[id] ? 1 : 0, valgt: PROF.dyr === id ? 1 : 0 })), melding: profMeld, saldo, figur: fig(FOLK[meg.id], 0, 0, false, 0) }); },
    kortValg(h) { if (fkort) APP.klikk('fkort', { fk: h }); },
    /* Innredning */
    innred(paa) { settModus(!!paa); return innred ? '1' : ''; },
    katalog(f, st, sok) {
      if (f && f !== fane) { fane = f; valgtVare = null; visValgt(); }
      stil = st || ''; sokT = (sok || '').trim().toLowerCase();
      const c = ROM[naa], alleV = [...Object.values(kat), ...Object.values(vkat)], rare = alleV.filter((k) => k.sj === 2), iSekk = Object.values(sekk).reduce((a, b) => a + b, 0);
      const varer = sokT ? alleV.filter((k) => k.sj < 2 && k.navn.toLowerCase().includes(sokT)) : fane === 'rom' ? [] : fane === 'sekk' ? Object.keys(sekk).filter((id) => sekk[id] > 0).map((id) => kat[id] || vkat[id]) : fane === 'rar' ? rare.filter((k) => harAnt(k.id) > 0) : alleV.filter((k) => k.sj < 2 && (fane === 'ny' ? k.ny : typeAv(k) === fane) && (!stil || k.tema === stil));
      const under = (k) => fane === 'rar' && !sokT ? `Du har ${harAnt(k.id)} · opplag ${opplagAv(k)}` : fane === 'sekk' && !sokT ? `Du har ${sekk[k.id]} · settes ut gratis` : k.sj === 2 ? 'Spesialutgave' : `${k.pris} vorskroner${k.sj === 1 ? ' · sjelden' : ''}${sekk[k.id] > 0 ? ' · har ' + sekk[k.id] + ' i Sekken' : ''}`;
      const vk = valgtVare && (kat[valgtVare] || vkat[valgtVare]), g0 = c.gulvF || c.gulv[0];
      return JSON.stringify({ fane, stil, faner: TEMA.map(([id, n]) => [id, id === 'sekk' ? `${n} (${iSekk})` : n]), stiler: ['rar', 'sekk', 'rom'].includes(fane) || sokT ? [] : STIL,
        varer: varer.map((k) => ({ id: k.id, navn: k.navn, under: under(k), sj: k.sj, ny: k.ny ? 1 : 0, valgt: valgtVare === k.id ? 1 : 0 })),
        info: sokT ? `${varer.length} treff på «${sokT}» i hele katalogen.` : fane === 'rar' ? `Du har ${varer.length} av ${rare.length} sjeldne ting. De deles ut ved spesielle anledninger og kommer aldri tilbake. De du ikke har, er hemmelige.` : fane === 'sekk' && !varer.length ? 'Sekken er tom. Alt du kjøper, tar ned eller bytter til deg havner her.' : '',
        vis: vk ? { id: vk.id, navn: vk.navn, tekst: `${vk.vegg ? `Henger på veggen, ${vk.w} ${vk.w === 1 ? 'rute' : 'ruter'} bred` : `${vk.w} × ${vk.d} ruter`}. Du har ${harAnt(vk.id)}, og ${sekk[vk.id] || 0} av dem ligger i Sekken.`, pris: vk.sj === 2 ? 0 : vk.pris } : null,
        rom: fane === 'rom' && !sokT ? { nx: c.nx, ny: c.ny, utv: utvPris(c), vegg: c.vegg, veggF: VEGGF, veggM: c.veggM || 'ens', gulv: g0, gulvF: GULVF, gulvM: c.gulvM || 'rute', mitt: naa === MITT ? 1 : 0, innredere: c.innredere, dorL: c.dorL } : null });
    },
    mini(id) { const k = kat[id] || vkat[id]; if (!k) return ''; const m = /viewBox="([^"]*)">([^]*)<\/svg>$/.exec(mini(k)); return m ? JSON.stringify({ vb: m[1].split(' ').map(Number), svg: m[2] }) : ''; },
  };
})();
