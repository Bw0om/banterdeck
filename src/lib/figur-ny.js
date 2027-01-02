// LAGET AV scripts/bygg-etasje.mjs fra scripts/etasje/prototype.html – ikke rediger her.
// Den nye figuren (samme tegning som i appen), til hodene på nettsiden og TV-en.
const B = '#16120F', HVIT = '#FFF8EE';
const F = { rust: '#FF5B1F', mint: '#63E2A8', gul: '#FFD23F', rosa: '#FF9CC2', bla: '#5A8DEE', sort: '#1C1B1F', graa: '#B9B2A7', jeans: '#3F6FD1', brun: '#7A4A2A', gronn: '#3E9E62', rod: '#D8362F', eik: '#B8793A', gull: '#F2B92C', marine: '#27335C', flaske: '#1F5A3D', beige: '#E3CFA4', stein: '#9A9388', vann: '#5CC8F0' };
const mork = (hex, k = .72) => { const n = parseInt(hex.slice(1), 16); return '#' + [n >> 16, (n >> 8) & 255, n & 255].map((v) => Math.max(0, Math.min(255, Math.round(v * k))).toString(16).padStart(2, '0')).join(''); };
const st = (w = 2) => `stroke="${B}" stroke-width="${w}" stroke-linejoin="round" stroke-linecap="round"`;
const ERME = { fotball: 9, trening: 22, allvaer: 22, band: 9, batikk: 9, paljett: 0, regnbue: 9, russ: 22, bunad: 22, singlet: 0, tee: 9, hette: 22, skjorte: 22, topp: 0, kjole: 6, jakke: 22, strikk: 22, dress: 22, blazer: 22, hawaii: 9, polo: 9, boble: 22 };
/* Hatter som dekker issen: håret tegnes da bare der det faktisk stikker ut under hatten */
const TETT = { hijab: 1, turban: 1, russelue: 1, nisselue: 1, viking: 1, caps: 1, lue: 1, botte: 1, cowboy: 1, solhatt: 1, floss: 1 };
/* retning: 0 = mot deg til høyre, 1 = mot deg til venstre, 2 = fra deg til venstre, 3 = fra deg til høyre. sitt: 0..1 */
/* Krona glitrer: små stjerner som tennes etter tur rundt taggene (klokka finnes ikke på nettsidens stillbilder – da står de stille) */
function kroneGlitter() {
  const k = Math.floor((typeof tid === 'number' ? tid : 0) * 2.5) % 5;
  const stj = (x, y, s) => `<path transform="translate(${x} ${y}) scale(${s})" d="M0 -3.4L.9 -.9L3.4 0L.9 .9L0 3.4L-.9 .9L-3.4 0L-.9 -.9z" fill="#fff" stroke="${B}" stroke-width=".7" stroke-linejoin="round"/>`;
  return k === 0 ? stj(-13, -93, 1) : k === 1 ? stj(-13, -93, .6) + stj(12.6, -96, 1) : k === 2 ? stj(12.6, -96, .6) + stj(0, -99, 1.1) : k === 3 ? stj(0, -99, .6) : '';
}
function fig(o, retning, fase, gaar, sitt = 0, pose = null) {
  const PH = pose ? pose.h : null, PV = pose ? pose.v : null, BH = pose && pose.hb, BV = pose && pose.vb, UT = (pose && pose.ut) || '', LAG = !!(pose && pose.lag); /* LAG: stua-klassene (arm-ro, oyne, pupiller, munn-s) som CSS-bevegelsene på nettsiden styrer. UT: '' | 'oi' (store øyne, åpen munn) | 'flat' – brukes av portrettene i spillene */
  const bak = retning >= 2, snu = retning === 1 || retning === 2;
  const s = gaar ? Math.sin(fase) : 0, hopp = gaar ? -Math.abs(Math.cos(fase)) * 1.8 : 0;
  const S = (w = 2.3) => st(w);
  const r = (x, y, w, h, f, rx = 2.5) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${rx}" fill="${f}" ${S()}/>`;
  const p = (d, f, w) => `<path d="${d}" fill="${f}" ${S(w)}/>`;
  const skV = (x, y, w, h, rx = 2) => `<rect x="${x + 1.2}" y="${y + 1.2}" width="${w * .3 - 1.2}" height="${h - 2.4}" rx="${rx}" fill="${B}" opacity=".17"/>`;
  const skH = (x, y, w, h, rx = 2) => `<rect x="${x + w * .66}" y="${y + 1.2}" width="${w * .34 - 1.2}" height="${h - 2.4}" rx="${rx}" fill="${B}" opacity=".15"/>`;
  const sk = bak ? skH : skV;
  const h = o.haar && o.haar.t !== 'ingen' && !(o.hatt && o.hatt.t === 'hijab') ? o.haar : null, hf = h && h.f, ht = h ? h.t : '', ov = o.over, un = o.under || { t: 'shorts', f: F.graa }, kjole = ov.t === 'kjole', bukse = !!{ bukse: 1, jogge: 1, russ: 1 }[un.t] && !kjole;
  const hatt = o.hatt && o.hatt.t !== 'ingen' ? o.hatt : null, sko = o.sko || { t: 'sko', f: HVIT }, hals = o.hals && o.hals.t !== 'ingen' ? o.hals : null;
  const tett = !!(hatt && TETT[hatt.t]), loft = ({ krus: 7, pigg: 3, sleik: 3, kortkrus: 2 })[ht] || 0, lav = tett || !!(hatt && { hodetlf: 1, krone: 1, partyhatt: 1, grunnl: 1, krans: 1, idakrans: 1 }[hatt.t]);
  const c = bak ? 0 : 2.5; /* midten av halsen: alt på overkroppen måles herfra */
  const L = 27;
  const prikker = (x0, y0, w, hh, f) => [[.25, .3], [.7, .22], [.45, .62], [.8, .7], [.18, .8]].map(([a, b]) => `<circle cx="${x0 + w * a}" cy="${y0 + hh * b}" r="1.5" fill="${f}"/>`).join('');
  /* Sittende: kroppen synker SD ned i setet, låret peker fram (forfra ned mot deg, bakfra opp fra deg) og leggen henger ned til føttene */
  const SD = 10 * sitt;
  const beinSitt = (x) => {
    const kx = 8 * sitt, ky = (bak ? -4 : 4) * sitt, kne = -30 + ky + 4, fot = -SD - 1, lf = bukse || (!kjole && (un.t === 'shorts' || un.t === 'bade')) ? un.f : o.hud, lx = x + kx;
    const laar = `<path d="M${x} -31h8l${kx} ${ky}v8h-8l${-kx} ${-ky}z" fill="${lf}" ${S()} stroke-linejoin="round"/>`, legg = r(lx, kne, 8, Math.max(4, fot - kne), bukse ? un.f : o.hud, 2);
    const fx = lx - 1 - (bak ? 2 : 0), sk = sko.t === 'stovler' ? r(lx - .5, fot - 9, 9, 9, sko.f, 2) + `<rect x="${fx + .5}" y="${fot - 1}" width="11" height="4" rx="1.5" fill="${sko.f}" ${S()}/>` : `<rect x="${fx}" y="${fot - 2}" width="12" height="${sko.t === 'sandaler' ? 2.6 : 5}" rx="2" fill="${sko.f}" ${S()}/>`;
    return bak ? laar : laar + legg + sk; };
  const bein = (x, v, loftB) => {
    if (sitt > .01) return beinSitt(x);
    let u = r(x, -30, 8, L, bukse ? un.f : o.hud, 2);
    if (bukse && un.t === 'jogge') u += `<path d="M${x + (bak ? 6.4 : 1.6)} -28.5v${L - 4}" stroke="${HVIT}" stroke-width="1.5" stroke-linecap="round"/>`;
    if (bukse && un.t === 'russ') u += `<rect x="${x + 1.6}" y="${-30 + L * .42}" width="4.8" height="4.8" rx="1" fill="${HVIT}" ${S(.8)}/><path d="M${x + 1.2} ${-30 + L * .8}h5.6" stroke="${HVIT}" stroke-width="1.3"/>`;
    if (!kjole && (un.t === 'shorts' || un.t === 'bade')) u += r(x - .5, -31, 9, 12, un.f, 2) + (un.t === 'bade' ? prikker(x, -30, 8, 10, HVIT) : '');
    if (sko.t === 'stovler') u += r(x - .5, -39 + L, 9, 9, sko.f, 2) + `<rect x="${x - .5}" y="${-31 + L}" width="${bak ? 9 : 11}" height="4" rx="1.5" fill="${sko.f}" ${S()}/>`;
    else if (sko.t === 'loafers') u += `<rect x="${x - 1}" y="${-31 + L}" width="${bak ? 10 : 12}" height="4" rx="1.8" fill="${sko.f}" ${S()}/>` + (bak ? '' : `<circle cx="${x + 6.5}" cy="${-29 + L}" r="1.1" fill="${F.gull}"/>`);
    else if (sko.t === 'sandaler') u += `<rect x="${x - 1}" y="${-29.5 + L}" width="${bak ? 10 : 12}" height="2.6" rx="1.2" fill="${sko.f}" ${S(1.8)}/><path d="M${x} ${-32.5 + L}h8" stroke="${B}" stroke-width="3.6"/><path d="M${x + .6} ${-32.5 + L}h6.8" stroke="${sko.f}" stroke-width="1.8"/>`;
    else if (sko.t === 'hael') u += `<rect x="${x - 1}" y="${-32.4 + L}" width="${bak ? 10 : 12}" height="3.6" rx="1.7" fill="${sko.f}" ${S()}/><rect x="${bak ? x + 2.6 : x - .4}" y="${-29.6 + L}" width="2.6" height="3.4" fill="${B}"/>`;
    else if (sko.t === 'sko') u += `<rect x="${x - 1}" y="${-32 + L}" width="${bak ? 10 : 12}" height="5" rx="2" fill="${sko.f}" ${S()}/>`;
    return `<g transform="translate(0 ${-loftB}) rotate(${v} ${x + 4} -30)">${u}</g>`;
  };
  const erme = ERME[ov.t];
  /* b: albuen bøyd (grader): overarmen ned til albuen, underarmen dreid rundt den */
  const arm = (x, v, b) => {
    if (b) {
      const E = -42, ned = erme ? Math.min(erme, 13) : 0;
      let ov2 = r(x, -55, 6, 14, o.hud, 3) + (ned ? r(x, -55, 6, ned + (erme > 13 ? 1 : 0), ov.t === 'bunad' ? HVIT : ov.f, 2) : '');
      let un2 = r(x, E - 1, 6, 12, o.hud, 3);
      if (erme > 13) un2 += r(x, E - 1, 6, Math.min(12, erme - 12), ov.t === 'bunad' ? HVIT : ov.f, erme > 20 ? 3 : 2);
      if (erme > 20) un2 += `<rect x="${x}" y="${E + 7.5}" width="6" height="5.5" rx="2.7" fill="${o.hud}" ${S()}/>`;
      return `<g transform="rotate(${v} ${x + 3} -53)"><g transform="rotate(${b} ${x + 3} ${E + 1})">${un2}</g>${ov2}</g>`;
    }
    let u = r(x, -55, 6, 24, o.hud, 3);
    if (erme) u += r(x, -55, 6, erme, ov.t === 'bunad' ? HVIT : ov.f, erme > 20 ? 3 : 2);
    if (ov.t === 'trening' || ov.t === 'russ') u += `<path d="M${x + 3} -53.5v19" stroke="${HVIT}" stroke-width="1.5" stroke-linecap="round"/>`;
    if (ov.t === 'fotball') u += `<path d="M${x + .8} -47.6h4.4" stroke="${HVIT}" stroke-width="1.6"/>`;
    if (erme > 20) u += `<rect x="${x}" y="-35.5" width="6" height="5.5" rx="2.7" fill="${o.hud}" ${S()}/><path d="M${x + .8} -38.4h4.4" ${S(1.2)} opacity=".55"/>`;
    return `<g transform="rotate(${v} ${x + 3} -53)">${u}</g>`;
  };
  const hd = (x) => `<g transform="translate(${bak ? 0 : 2} ${hopp}) translate(0 -59) scale(1.22) translate(0 59)">${x}</g>`;
  let u = `<ellipse cx="1" cy="0" rx="16" ry="4.5" fill="${B}" opacity="${(.2 * (1 - sitt)).toFixed(2)}"/>`;
  const sky = (pts, rr, sv = 1) => `M${pts[0][0]} ${pts[0][1]}` + pts.slice(1).map(([x, y]) => `A${rr} ${rr} 0 0 ${sv} ${x} ${y}`).join('');
  const ring = (cx, cy, rx, ry, a0, a1, n) => Array.from({ length: n + 1 }, (_, i) => { const a = (a0 + (a1 - a0) * i / n) * Math.PI / 180; return [+(cx + rx * Math.cos(a)).toFixed(1), +(cy - ry * Math.sin(a)).toFixed(1)]; });
  const tone = (d, op = .17) => `<path d="${d}" fill="${B}" opacity="${op}"/>`;
  const strek = (d, op = .45) => `<path d="${d}" fill="none" stroke="${B}" stroke-width="1.15" stroke-linecap="round" opacity="${op}"/>`;
  const krusM = (dy) => strek(`M-9 ${-86 + dy}a3 3 0 0 1 5 -1.4M3 ${-89 + dy}a3 3 0 0 1 5 .6M-15 ${-75 + dy}a3 3 0 0 1 3 -4M11 ${-80 + dy}a3 3 0 0 1 4.6 1.6`);
  const puff = () => p(sky([[-13, -77], [-19, -73], [-20, -66.5], [-16.5, -61], [-12, -62.5]], 4.3, 0) + 'Z', hf) + p(sky([[13, -77], [19, -73], [20, -66.5], [16.5, -61], [12, -62.5]], 4.3) + 'Z', hf);
  /* Hår bak hodet, sett forfra */
  if (!bak && h) {
    let b = '';
    if (ht === 'lang' || ht === 'langlugg') b = p('M-15 -76V-52q3.75 2.6 7.5 0q3.75 2.6 7.5 0q3.75 2.6 7.5 0q3.75 2.6 7.5 0V-76z', hf);
    if (ht === 'bolger') b = p('M-16 -76V-57q4 3.2 8 0q4 3.2 8 0q4 3.2 8 0q4 3.2 8 0V-76z', hf);
    if (ht === 'bob') b = p('M-15 -76V-62q0 3 3 3h24q3 0 3 -3V-76z', hf);
    if (ht === 'krus') b = tett ? puff() : p(sky(ring(0, -75, 19, 18, 212, -32, 9), 5) + 'Z', hf) + krusM(0);
    if (ht === 'hestehale') b = `<g transform="translate(0 ${tett ? 5 : 0})">${p('M-10 -84q-10 0 -11.5 12q-.8 9 3.5 15q1.5 -3 1 -6q2.5 2 3 -1q-2 -8 2 -14z', hf)}</g>`;
    if (b) u += hd(b);
  }
  u += bak ? bein(-9, s * 24, 0) + bein(1, -s * 24, 0) : bein(2, -s * 4, 1.5 + Math.max(0, -s) * 5) + bein(-8, s * 4, Math.max(0, s) * 5);
  const ro = (x, k) => (LAG ? `<g class="arm-ro ${k}">${x}</g>` : x);
  let kr = bak ? arm(-15.5, PV ?? -s * 26, BV) : ro(arm(8, PH ?? s * 13, BH), 'arm-ro-h');
  if (!bak && ov.t === 'hette') kr += r(c - 10, -61, 20, 9, ov.f, 4.5);
  if (!bak && (ov.t === 'boble' || ov.t === 'allvaer' || ov.t === 'trening')) kr += r(c - 7.5, -60, 15, 7, ov.f, 3.5);
  if (kjole) kr += `<path d="M-9 -56h18q2 0 2 2v21l5 14q.6 2-1.5 2h-29q-2.1 0-1.5-2l5-14v-21q0-2 2-2z" fill="${ov.f}" ${S()}/><path d="${bak ? 'M5 -55h4q1.5 0 1.5 1.5v20.5l4.6 13h-6z' : 'M-5 -55h-4q-1.5 0-1.5 1.5v20.5l-4.6 13h6z'}" fill="${B}" opacity=".16"/><path d="M-11 -37h22" ${S(1.6)}/>`;
  else {
    if (un.t === 'skjort') kr += `<path d="M-11 -33h22l4 13q.5 2-1.5 2h-27q-2 0-1.5-2z" fill="${un.f}" ${S()}/><path d="${bak ? 'M5 -32h6l3.6 12h-6z' : 'M-5 -32h-6l-3.6 12h6z'}" fill="${B}" opacity=".16"/>`;
    const kortO = ov.t === 'topp' || ov.t === 'paljett', th = kortO ? 23 : 27;
    if (kortO) kr += r(-10, -40, 20, 11, o.hud, 2);
    kr += r(-11, -56, 22, th, ov.f, 3) + sk(-11, -56, 22, th);
    if (ov.t === 'strikk') kr += `<path d="M-10 -45l3.3 -4 3.4 4 3.3 -4 3.4 4 3.3 -4 3.3 4" fill="none" stroke="${HVIT}" stroke-width="1.8" stroke-linejoin="round"/><path d="M-10 -39.5h20" stroke="${HVIT}" stroke-width="1.4" stroke-dasharray="2 2"/>`;
    if (ov.t === 'hawaii') kr += prikker(-10, -55, 20, 25, HVIT) + [[-6, -47], [5, -37]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="2" fill="${F.gul}"/>`).join('');
    if (ov.t === 'boble') kr += `<path d="M-11 -48.5h22M-11 -41h22M-11 -34h22" ${S(1.3)} opacity=".7"/>`;
    if (ov.t === 'fotball') kr += [-7.6, -1.5, 4.6].map((x) => `<rect x="${x}" y="-54.8" width="3" height="24.6" fill="${HVIT}" opacity=".9"/>`).join('') + (bak ? `<text x="0" y="-38" text-anchor="middle" font-size="10" font-weight="900" fill="${B}">10</text>` : '');
    if (ov.t === 'trening') kr += `<path d="M-10 -46.5h20" stroke="${HVIT}" stroke-width="3"/><path d="M-10 -31.6h20" stroke="${mork(ov.f, .75)}" stroke-width="2.6"/>`;
    if (ov.t === 'allvaer') kr += `<rect x="-9.8" y="-42" width="19.6" height="11.8" rx="1.5" fill="${mork(ov.f, .72)}"/><path d="M-10 -42h20" ${S(1.2)}/>`;
    if (ov.t === 'batikk') kr += [[9, HVIT], [6, F.gul], [3, HVIT]].map(([rr, f]) => `<circle cx="0" cy="-43" r="${rr}" fill="none" stroke="${f}" stroke-width="1.7" opacity=".85"/>`).join('');
    if (ov.t === 'regnbue') kr += [F.rod, F.rust, F.gul, F.gronn, F.bla].map((f, i) => `<rect x="-9.8" y="${-50 + i * 2.6}" width="19.6" height="2.6" fill="${f}"/>`).join('');
    if (ov.t === 'paljett') kr += prikker(-10, -55, 20, 21, F.gull) + prikker(-9, -52, 17, 17, '#fff');
    if (ov.t === 'russ') kr += `<path d="M-10 -40h20" stroke="${HVIT}" stroke-width="1.6"/>`;
    if (ov.t === 'bunad') kr += `<path d="M-10 -33.6h20M-10 -36.4h20" stroke="${F.gull}" stroke-width="1.2"/>` + (bak ? '' : '');
    if (ov.t === 'singlet') kr += `<path d="M-10 -40.5h20" stroke="${HVIT}" stroke-width="2"/>` + (bak ? `<text x="0" y="-43" text-anchor="middle" font-size="8" font-weight="900" fill="${HVIT}">23</text>` : '');
  }
  if (!bak) {
    kr += `<g transform="translate(${c - 4} 0)">`;
    if ({ tee: 1, topp: 1, strikk: 1, kjole: 1, hette: 1, fotball: 1, band: 1, batikk: 1, regnbue: 1, paljett: 1, singlet: 1 }[ov.t]) kr += `<path d="M-.4 -56q4.4 4.6 8.8 0" fill="${o.hud}" ${S(1.6)}/>`;
    if (ov.t === 'hette') kr += `<path d="M-3 -39h12l-1 6h-10z" fill="none" ${S(1.6)}/><path d="M1 -53v6M7 -53v6" ${S(1.5)}/>`;
    if (ov.t === 'skjorte' || ov.t === 'hawaii') kr += `<path d="M4 -54v24" ${S(1.3)}/>` + [-48, -42, -36].map((y) => `<circle cx="4" cy="${y}" r="1" fill="${B}"/>`).join('') + `<path d="M-2 -56l6 5 6-5" fill="${ov.t === 'hawaii' ? ov.f : HVIT}" ${S(1.6)}/>`;
    if (ov.t === 'polo') kr += `<path d="M4 -51v8" ${S(1.3)}/><circle cx="4" cy="-47" r=".9" fill="${B}"/><path d="M-2 -56l6 5 6-5" fill="${mork(ov.f, .85)}" ${S(1.6)}/>`;
    if (ov.t === 'boble') kr += `<path d="M4 -55v26" ${S(1.5)}/>`;
    if (ov.t === 'jakke') kr += `<rect x="1" y="-55" width="6.5" height="25" fill="${HVIT}"/><path d="M1 -55l-3 8 3 3v14M7.5 -55l3 8-3 3v14" fill="none" ${S(1.3)}/>`;
    if (ov.t === 'dress') kr += `<path d="M-2 -55.5l6 13 6-13z" fill="${HVIT}" ${S(1.3)}/><path d="M4 -42.5v12" ${S(1.3)}/><circle cx="6.4" cy="-37" r="1.1" fill="${F.gull}"/>`;
    if (ov.t === 'blazer') kr += `<path d="M-2 -55.5l6 11 6-11z" fill="${HVIT}" ${S(1.3)}/><path d="M4 -44v14" ${S(1.3)}/><circle cx="6.6" cy="-40" r="1.3" fill="${F.gull}" ${S(.7)}/><circle cx="6.6" cy="-35" r="1.3" fill="${F.gull}" ${S(.7)}/>`;
    if (ov.t === 'band') kr += `<path d="M.6 -46.4q0 -4.4 3.4 -4.4t3.4 4.4q0 2 -1.2 2.8v1.8h-4.4v-1.8q-1.2 -.8 -1.2 -2.8z" fill="${HVIT}" ${S(.9)}/><circle cx="2.7" cy="-46.4" r=".9" fill="${B}"/><circle cx="5.3" cy="-46.4" r=".9" fill="${B}"/><path d="M-1.6 -38.6h11.2" stroke="${HVIT}" stroke-width="1.2" stroke-dasharray="2 1.2"/>`;
    if (ov.t === 'trening' || ov.t === 'allvaer' || ov.t === 'russ') kr += `<path d="M4 -55v25" ${S(1.4)}/><rect x="3" y="-52.6" width="2" height="3" fill="${F.graa}" ${S(.6)}/>`;
    if (ov.t === 'russ') kr += `<rect x="-2.6" y="-50" width="4.6" height="5.4" fill="${HVIT}" ${S(.7)}/><path d="M6.4 -49.4h3.4M6.4 -47h3.4M6.4 -44.6h2.4" stroke="${HVIT}" stroke-width="1.1"/>`;
    if (ov.t === 'bunad') kr += `<path d="M1.2 -55.6h5.6v25h-5.6z" fill="${HVIT}" ${S(1.1)}/><path d="M1.2 -50l5.6 3M6.8 -50l-5.6 3M1.2 -44l5.6 3M6.8 -44l-5.6 3" stroke="${F.gull}" stroke-width=".9"/><circle cx="4" cy="-54" r="2.2" fill="#DDE3EA" ${S(.9)}/><circle cx="4" cy="-54" r=".7" fill="${F.rod}"/>`;
    if (ov.t === 'singlet') kr += `<text x="4" y="-44.4" text-anchor="middle" font-size="7" font-weight="900" fill="${HVIT}">23</text>`;
    kr += '</g>';
  } else if (ov.t === 'hette') kr += r(-8.5, -60, 17, 11, ov.f, 5.5);
  else if (ov.t === 'boble' || ov.t === 'allvaer' || ov.t === 'trening') kr += r(-7.5, -60, 15, 7, ov.f, 3.5);
  kr += bak ? arm(9.5, PH ?? s * 26, BH) : ro(arm(-14, PV ?? -s * 13, BV), 'arm-ro-v');
  kr += `<rect x="${c - 3.5}" y="-60" width="7" height="6" fill="${o.hud}" ${S()}/>`;
  /* Rundt halsen: festes til halsen og følger kroppen i alle retninger */
  const hij = !!(hatt && hatt.t === 'hijab'), krFor = kr;
  if (hals) {
    const hfg = hals.f || F.rod, kj = `M${c - 3.4} -57Q${c - 3.8} -47.6 ${c} -46.2Q${c + 3.8} -47.6 ${c + 3.4} -57`, kjB = 'M-3.6 -57.5q3.6 2.8 7.2 0';
    if (hals.t === 'kjede') kr += `<path d="${bak ? kjB : kj}" fill="none" stroke="${B}" stroke-width="3.2" stroke-linecap="round"/><path d="${bak ? kjB : kj}" fill="none" stroke="${F.gull}" stroke-width="1.6" stroke-linecap="round"/>` + (bak ? '' : `<circle cx="${c}" cy="-45.2" r="2" fill="${F.gull}" ${S(.9)}/>`);
    if (hals.t === 'perler') kr += (bak ? [[-3, -57], [-1, -56.2], [1, -56.2], [3, -57]] : [[-3.5, -54.6], [-3.1, -51.2], [-1.7, -48.5], [0, -47.4], [1.7, -48.5], [3.1, -51.2], [3.5, -54.6]]).map(([x, y]) => `<circle cx="${c + x}" cy="${y}" r="1.5" fill="#fff" ${S(.8)}/>`).join('');
    if (hals.t === 'skjerf') kr += (bak ? '' : `<path d="M${c - .5} -55h6v13.5h-6z" fill="${hfg}" ${S(1.8)}/><path d="M${c + 1.5} -43.5v2M${c + 3.5} -43.5v2" ${S(1)}/>`) + r(c - 6.8, -60.5, 13.6, 7.5, hfg, 3.6) + `<path d="M${c - 2.2} -59.5v5.5M${c + 2.2} -59.5v5.5" ${S(1)} opacity=".5"/>`;
    if (hals.t === 'choker') kr += `<path d="M${c - 3.4} -57.2h6.8" stroke="${B}" stroke-width="3.8"/><path d="M${c - 3.4} -57.2h6.8" stroke="${hfg}" stroke-width="2"/>` + (bak ? '' : `<circle cx="${c}" cy="-56.2" r="1.2" fill="#DDE3EA" ${S(.6)}/>`);
    if (hals.t === 'medalje') { const bd = bak ? kjB : `M${c - 3.2} -57L${c} -47.6L${c + 3.2} -57`; kr += `<path d="${bd}" fill="none" stroke="${B}" stroke-width="3.8" stroke-linejoin="round"/><path d="${bd}" fill="none" stroke="${F.bla}" stroke-width="2" stroke-linejoin="round"/>` + (bak ? '' : `<circle cx="${c}" cy="-45" r="3.3" fill="${F.gull}" ${S(1)}/><path d="M${c} -47l.7 1.4 1.5 .2 -1.1 1 .3 1.5 -1.4 -.8 -1.4 .8 .3 -1.5 -1.1 -1 1.5 -.2z" fill="#fff"/>`); }
    if (hals.t === 'lei') kr += (bak ? [[-3.2, -57], [0, -55.8], [3.2, -57]] : [[-4, -55.4], [-3.8, -51.4], [-2.2, -48], [0, -46.6], [2.2, -48], [3.8, -51.4], [4, -55.4]]).map(([x, y], i) => `<circle cx="${c + x}" cy="${y}" r="2.3" fill="${[F.rosa, F.gul, '#fff', F.rust][i % 4]}" ${S(.8)}/>`).join('');
    if (!bak && hals.t === 'sloyfe') kr += `<path d="M${c} -53.5l-5.5 -3v6zM${c} -53.5l5.5 -3v6z" fill="${hfg}" ${S(1.4)}/><circle cx="${c}" cy="-53.5" r="1.6" fill="${mork(hfg, .8)}" ${S(.9)}/>`;
    if (!bak && hals.t === 'slips') kr += `<path d="M${c - 1.4} -55.6h2.8l1.3 9.6 -2.7 3.2 -2.7 -3.2z" fill="${hfg}" ${S(1.2)}/><path d="M${c - 1.7} -52.8h3.4" ${S(.9)}/>`;
  }
  let halsOver = '';   // hijab: tette ting rundt halsen ligger under stoffet, lange smykker oppå
  if (hij && hals) { const hs = kr.slice(krFor.length); kr = krFor; if (!bak && { kjede: 1, perler: 1, medalje: 1, lei: 1 }[hals.t]) halsOver = `<g transform="translate(0 ${hopp * .6})">${hs}</g>`; }
  u += `<g transform="translate(0 ${hopp * .6})">${kr}</g>`;
  const haandS = pose && pose.ting ? haandTing(pose.ting, (bak ? 10 : 11) - 22 * Math.sin((PH || 0) * Math.PI / 180), -53 + 22 * Math.cos((PH || 0) * Math.PI / 180) + hopp * .6) : '';
  if (bak) u += haandS;
  const HAAND = bak ? '' : haandS;
  let hode = '';
  const kinn = 'M-14 -70v-6h3q-.6 3.6 -3 6zM14 -70v-6h-3q.6 3.6 3 6z';
  const skV2 = tone('M-13.3 -71V-78Q-13.3 -85 -7.5 -87Q-11 -82 -11.2 -71z');
  const stram = 'M-14.2 -70V-78Q-14.2 -88 0 -88Q14.2 -88 14.2 -78V-74Q13 -79 7 -81.5Q-2 -84 -9.5 -79Q-10.6 -75 -10.8 -70z';
  const skillT = 'M3 -88.6Q-14.6 -89 -14.6 -76V-68Q-13 -70 -10.6 -71Q-9.5 -78 3 -82.5Q10.5 -79 11.4 -73Q13 -72 14.6 -70V-76Q14.6 -89 3 -88.6z';
  const knute = p('M-6 -88q-2.5 -6.5 3 -8.5q3 -2.6 6.5 0q5 2.5 2.5 8.5z', hf) + strek('M-2.5 -92q3 -3.4 6 -.4');
  const pigger = 'M-14.5 -70V-79L-13 -86L-10 -83.5L-7.5 -91L-4 -86L-.5 -93L3 -86.5L6.5 -92L9 -85.5L13 -88L14.5 -79V-73';
  const flett = (x, y0) => [3, 2, 1, 0].map((i) => { const w = 3.7 - i * .35, y = y0 + i * 5; return `<path d="M${x - w} ${y}q${w} -2.6 ${2 * w} 0q-.3 4.2 -${w} 5.8q-${(w - .3).toFixed(2)} -1.6 -${w} -5.8z" fill="${hf}" ${S(1.5)}/>`; }).join('') + `<path d="M${x - 1.7} ${y0 + 21.4}l1.7 4.6 1.7 -4.6z" fill="${hf}" ${S(1.3)}/><rect x="${x - 2.3}" y="${y0 + 19.6}" width="4.6" height="2.6" rx="1.2" fill="${F.rod}" ${S(1)}/>`;
  const topp = () => {
    if (!h) return '';
    if (tett) return ht === 'mohawk' ? '' : ht === 'lang' || ht === 'langlugg' || ht === 'bolger' ? p('M-15 -76V-52q2.5 2 5 0V-76zM11.2 -76V-52q2 2 3.8 0V-76z', hf) : ht === 'bob' ? p('M-15 -76V-62q2.2 2 4.4 0V-76zM11 -76V-62q2 2 4 0V-76z', hf) : p(kinn, hf);
    return ({
      kort: () => p('M-14.5 -69V-78Q-14.5 -88.5 -2 -88.5l3 -2.2l.6 2.3Q14.5 -88 14.5 -78V-73Q13 -76 11.5 -78.5L8 -77.6L6 -80.6L2.5 -77.8L0 -81L-3.5 -78L-6 -81L-9 -78Q-10.5 -74 -10.8 -70z', hf) + skV2 + strek('M-5 -86.5q3.6 1.6 4.6 5.5M5 -87q3 2.4 3.4 5.6'),
      pigg: () => p(pigger + 'Q13 -76.5 11.5 -78.5L7 -77.5L3 -79.5L-2 -77.5L-6.5 -79.5L-10 -77Q-10.6 -73.5 -10.8 -70z', hf) + skV2,
      sleik: () => p('M-14.5 -69V-78Q-15 -87 -6 -90Q4 -93.5 12 -89Q16.5 -85 14.5 -77V-73Q13.4 -77 11 -79.5Q2 -82.5 -9.5 -78Q-10.6 -74 -10.8 -70z', hf) + skV2 + strek('M-9 -80.5q6 -8 18 -7M-3 -82q6 -4.6 14 -3.4'),
      gardin: () => p('M-14.5 -69V-78Q-14.5 -88.5 3 -88.5Q14.5 -88.5 14.5 -78V-72Q13.6 -74 12 -74.5Q10 -80 3.2 -83.5Q-6 -81 -9 -73.5Q-10.4 -72 -10.8 -69z', hf) + skV2 + strek('M3.2 -88.2v4.6'),
      bolle: () => p(stram, hf) + skV2 + strek('M-6 -81.6q2 -4 5 -5.6M3.4 -82.6q0 -3 -1 -5'),
      hestehale: () => p(stram, hf) + skV2 + strek('M-6 -81.6q-3 -3 -6 -3.4M3.4 -82.6q-5 -4 -12 -3.4'),
      fletter: () => p(skillT, hf) + skV2 + strek('M3 -88.3v5.6'),
      lang: () => p('M3 -88.6Q-15 -89 -15 -76V-52q2.5 2 5 0V-70Q-9.5 -78 3 -82.5Q10.5 -79 11.2 -71V-52q2 2 3.8 0V-76Q15 -89 3 -88.6z', hf) + tone('M-13.8 -76V-53.4h2.2V-72Q-11.4 -80 -8 -84.6Q-13.8 -84 -13.8 -76z') + strek('M3 -88.3v5.6'),
      bolger: () => p('M-2 -89Q-16 -89.5 -16 -77q-2.5 5 0 9q2.6 5 -.4 10q3 3.4 6.6 1q1.6 -4 -.6 -8q-1.6 -4 .6 -8Q-8 -79 -2 -83Q9 -81 11.4 -72q1.6 4 0 8q-1 4 .8 7q2.6 2 4.6 -1q-2 -5 0 -9q2 -5 -.6 -10Q16 -90 -2 -89z', hf) + tone('M-14.6 -77q-2.4 5 .1 9q2.6 5 0 9.4l2 .6q1.4 -5 -.8 -9.6q-1.4 -4 .7 -8.4Q-11.6 -82 -8.6 -85.4Q-14 -84 -14.6 -77z') + strek('M-2 -88.6q-1 3 0 5.4'),
      bob: () => p('M-15 -62V-77Q-15 -89 0 -89Q15 -89 15 -77V-62q-2 2.2 -4 .4V-74Q11 -77.5 9 -77.5L-9.5 -77.5Q-10.6 -77 -10.6 -74V-62q-2.2 2 -4.4 0z', hf) + tone('M-13.8 -63V-77Q-13.8 -84.5 -8 -87Q-11.6 -82 -11.6 -77V-63z') + strek('M-3 -85q-.8 3.6 -.4 7M5 -85.4q.8 3.6 .4 7.4', .35),
      krus: () => { const k = sky([[14.5, -73], [10.5, -78], [5.5, -79.6], [.5, -80], [-4.5, -79], [-8.5, -76.5], [-10.8, -72], [-13.6, -69]], 3.1); return `<path d="${k}L-14.5 -70V-80Q-14.5 -88 0 -88Q14.5 -88 14.5 -80z" fill="${hf}"/><path d="${k}" fill="none" ${S()}/>` + strek('M-6 -84a3 3 0 0 1 5 -1M5 -85a3 3 0 0 1 4.6 1.4'); },
      langlugg: () => p('M-15 -52V-77Q-15 -89 0 -89Q15 -89 15 -77V-52q-2 2 -3.8 0V-74Q11 -77.5 9 -77.5L-9.5 -77.5Q-10.6 -77 -10.6 -74V-52q-2.4 2 -4.4 0z', hf) + tone('M-13.8 -53.4V-77Q-13.8 -84.5 -8 -87Q-11.6 -82 -11.6 -77V-53.4z') + strek('M-3 -85q-.8 3.6 -.4 7M5 -85.4q.8 3.6 .4 7.4', .35),
      side: () => p('M-14.5 -66V-78Q-14.5 -88.5 0 -88.5Q14.5 -88.5 14.5 -78V-71Q12.5 -73 11.8 -77Q5 -79.6 -2 -76.6Q-7.5 -74 -10.6 -66z', hf) + skV2 + strek('M9.6 -86q-10 1 -17 10M11 -82.6q-8 0 -14 5.4'),
      krans: () => p('M-14.3 -68V-77q2.6 -1.6 4 -3q-1.6 5 -.6 10.5zM14.3 -70V-77q-1.6 -1 -2.4 -2.4q.6 3.6 .2 6.4z', hf),
      kortkrus: () => p(sky(ring(0, -76, 15.5, 13, 200, -20, 9), 3.8) + sky([[14.6, -71.6], [11, -77.5], [6, -79.4], [1, -80], [-4, -79.2], [-8.4, -76.6], [-10.8, -72], [-14.6, -71.6]], 3.1).replace(/^M[^A]*/, '') + 'Z', hf) + skV2 + strek('M-6 -84.6a3 3 0 0 1 5 -1M4 -85.4a3 3 0 0 1 4.6 1.4M-1 -88a2.6 2.6 0 0 1 4 .4'),
      mohawk: () => `<path d="M-13 -72v-5q0-9.4 13-9.4t13 9.4v5q-4-7-13-7t-13 7z" fill="${hf}" opacity=".3"/>` + p('M-5.5 -80L-6 -88L-3.5 -86L-3 -93L0 -89.5L2 -95.5L4 -89.5L7 -92L7 -80z', hf),
    }[ht] || (() => p(stram, hf)))();
  };
  if (bak) {
    const lange = ht === 'lang' || ht === 'langlugg' || ht === 'bolger' || ht === 'bob', sky2 = ht === 'krus' && !tett;
    if (ht === 'bolle' && !lav) hode += knute;
    if (ht === 'pigg' && !tett) hode += p('M-13 -80L-12.5 -87L-10 -84L-7.5 -91L-4 -86L-.5 -93L3 -86.5L6.5 -92L9 -85.5L12.5 -88L13 -80z', hf);
    if (ht === 'sleik' && !tett) hode += p('M-12.5 -80Q-14 -90.5 0 -91.5Q14 -90.5 12.5 -80z', hf);
    if (ht === 'krus') hode += tett ? puff() : p(sky(ring(0, -75.5, 19, 17, 360, 0, 13), 5.2) + 'Z', hf) + tone('M4 -91.5Q17.5 -88 17.5 -75.5Q17.5 -63 4 -59.6Q12 -66 12 -75.5Q12 -85 4 -91.5z', .15) + krusM(0) + krusM(17);
    if (ht === 'kort' && !tett) hode += p('M-4.4 -84l2.6 -4.8 1.7 2.7 2.7 -2.3 .8 4.4z', hf);
    if (ht === 'kortkrus' && !tett) hode += p(sky(ring(0, -74, 15, 13.5, 200, -20, 9), 3.8) + 'Z', hf);
    if (ht === 'gardin' || ht === 'side') hode += p('M-13 -70q-3.4 6 -1.6 11.4q3.6 -1.4 4.6 -5zM13 -70q3.4 6 1.6 11.4q-3.6 -1.4 -4.6 -5z', hf);
    if (!sky2) hode += r(-13, -85, 26, 26, h && ht !== 'mohawk' && ht !== 'krans' ? hf : o.hud, 9) + skH(-13, -85, 26, 26, 6);
    if (ht === 'mohawk') hode += `<rect x="-11.8" y="-83.8" width="23.6" height="20" rx="8" fill="${hf}" opacity=".3"/>` + (tett ? '' : p('M-3.5 -74V-88L-2 -93L0 -89.5L2 -94L3.5 -88V-74L0 -65z', hf));
    if (ht === 'krans') hode += p('M-13 -75Q-7 -78 0 -78Q7 -78 13 -75V-68Q13 -59.8 4 -59.8H-4Q-13 -59.8 -13 -68z', hf);
    if (ht === 'kortkrus') hode += strek('M-7 -79a3 3 0 0 1 5 -1M3 -74a3 3 0 0 1 5 .6M-8 -69a3 3 0 0 1 4 -2M4 -82a3 3 0 0 1 4 1');
    if (h && !lange && !sky2 && ht !== 'mohawk' && ht !== 'gardin' && ht !== 'side') hode += `<path d="${ht === 'kort' || ht === 'pigg' ? 'M-8 -60.6l2.7 1.6 2.6 -2 2.7 2 2.7 -2 2.6 2 2.7 -1.6' : 'M-8 -60.2q8 3.4 16 0'}" fill="none" stroke="${o.hud}" stroke-width="3" stroke-linecap="round"/>`;
    if (ht === 'lang' || ht === 'langlugg') hode += p((tett ? 'M-15 -77H15' : 'M-15 -78Q-15 -89 0 -89Q15 -89 15 -78') + 'V-52q-3.75 2.6 -7.5 0q-3.75 2.6 -7.5 0q-3.75 2.6 -7.5 0q-3.75 2.6 -7.5 0z', hf) + skH(-15, -86, 30, 33, 6) + strek('M-5 -82q-2 14 -1 27M5 -82q2 14 1 27', .3);
    if (ht === 'bolger') hode += p((tett ? 'M-16 -78H16' : 'M-16 -78Q-16 -90 0 -90Q16 -90 16 -78') + 'q2 5 0 10q-2 5 .6 11q-4.15 3.2 -8.3 0q-4.15 3.2 -8.3 0q-4.15 3.2 -8.3 0q-4.15 3.2 -8.3 0q2.6 -6 .6 -11q-2 -5 0 -10z', hf) + skH(-15, -86, 30, 28, 6) + strek('M-6 -81q-3 6 0 11t0 11M5 -81q3 6 0 11t0 11', .35);
    if (ht === 'bob') hode += p((tett ? 'M-15 -77H15' : 'M-15 -78Q-15 -89 0 -89Q15 -89 15 -78') + 'V-62q0 3 -3 3h-24q-3 0 -3 -3z', hf) + skH(-15, -86, 30, 26, 6) + strek('M-5 -82q-1 10 -.4 20M5 -82q1 10 .4 20', .3);
    if (ht === 'fletter') hode += strek('M0 -84.6v16') + flett(-9, -68) + flett(9, -68);
    if (ht === 'gardin') hode += strek('M0 -84.6v13');
    if (ht === 'side') hode += strek('M5 -84.6q-6 4 -8 12');
    if (ht === 'kort' || ht === 'sleik') hode += strek('M-4 -66q1.4 2 .6 4M3.4 -66.4q1.4 2 .6 4.2', .35);
    if (ht === 'bolle' && lav) hode += p('M-5.5 -61.6q-2 -6 3 -7.6q2.6 -1.2 5.2 0q5 1.8 2.8 7.6q-5.5 2.6 -11 0z', hf) + strek('M-2.4 -65.6q2.6 -2.4 5 0');
    if (ht === 'hestehale') hode += `<g transform="translate(0 ${tett ? 6 : 0})">${p('M-4.5 -80q-2.5 12 -.5 22q1.5 5 5 8q3.5 -3 5 -8q2 -10 -.5 -22z', hf)}<path d="M-4.4 -77h8.8" ${S(1.6)}/>${strek('M0 -74q-1 9 0 18', .35)}</g>`;
    if (o.briller === 'ski') hode += `<path d="M-13 -72h26" stroke="${B}" stroke-width="5"/><path d="M-12 -72h24" stroke="${F.rust}" stroke-width="2.6"/>`;
    if (o.briller === 'lapp') hode += `<path d="M-13 -76L13 -76" ${S(1.6)}/>`;
  } else {
    const d = 2.6, e1 = -3.5 + d, e2 = 7.5 + d;
    const sg = o.skjegg === 1 || o.skjegg === true ? 'full' : o.skjegg || (o.bart ? 'bart' : ''), sf = hf || B;
    const inne = 'Q12 -69.4 10.6 -67.4Q7.6 -66 4.6 -66.6Q1 -67 -3 -66.2Q-8 -66 -11 -70.5z';
    hode += r(-13, -85, 26, 26, o.hud, 9) + skV(-13, -85, 26, 26, 6);
    hode += `<circle cx="${-6 + d}" cy="-66" r="2.6" fill="${F.rust}" opacity=".35"/><circle cx="10.5" cy="-66" r="2.2" fill="${F.rust}" opacity=".35"/>`;
    if (o.fregner) hode += [[-5, -67.5], [-3, -66], [-1.4, -68], [9, -67.5], [10.8, -66.2]].map(([x, y]) => `<circle cx="${x + (x < 0 ? d : 0)}" cy="${y}" r=".7" fill="${mork(o.hud, .62)}"/>`).join('');
    if (ht === 'bolle' && !lav) hode += knute;
    hode += topp();
    if (sg === 'stubb') hode += `<path d="M-11.8 -71V-68Q-11.8 -60.3 -4 -60.3H4Q11.8 -60.3 11.8 -68V-71Q10.5 -67.4 8.5 -66.6Q4.6 -67.8 0 -66.6Q-6 -66 -10 -68z" fill="${mork(sf === B ? '#3A2A20' : sf, .75)}" opacity=".45"/>`;
    if (sg === 'full') hode += p('M-13.4 -73L-13.7 -66Q-13.2 -57.8 -4.4 -57.3q2.2 1.5 4.5 .2q2.3 1.4 4.5 -.2Q13.2 -57.8 13.7 -66L13.4 -73' + inne, sf) + tone('M-12.5 -71L-12.7 -66Q-12.3 -59.6 -6 -58.5Q-9.6 -62 -10 -69z');
    if (sg === 'langt') hode += p('M-13.4 -73L-13.7 -66Q-13.6 -58 -9 -54.5q1.6 3.4 4.6 3.2q1.4 3.6 5 3.6q3.4 0 4.6 -3.6q3 .2 4.6 -3.2Q13.6 -58 13.7 -66L13.4 -73' + inne, sf) + tone('M-12.5 -71L-12.7 -66Q-12.6 -59 -8.4 -55.6Q-9.8 -62 -10 -69z') + strek('M-3 -58.5q1 4 2.4 7M6 -58.5q-.6 4 -2.2 7', .4);
    if (sg === 'fipp') hode += p('M-.6 -66.6q5.2 -1.7 10.4 0l1 5.6q-.6 4.2 -6.2 4.6q-5.6 -.4 -6.2 -4.6z', sf);
    if (sg === 'kinn') hode += p('M-13.4 -73L-13.7 -66Q-13.4 -61 -9 -59.4Q-5.6 -61 -5 -64.6Q-8.6 -66 -11 -70.5z', sf) + p('M13 -73L13 -66Q12.6 -62.4 10.6 -61Q9.4 -63.6 10.4 -67.4Q11.6 -69.6 13 -73z', sf);
    if (sg === 'hake') hode += p('M-13.4 -71L-13.7 -66Q-13.2 -57.8 -4.4 -57.3q2.2 1.5 4.5 .2q2.3 1.4 4.5 -.2Q13.2 -57.8 13.7 -66L13.4 -71Q12.6 -66 10.4 -62.4Q7 -60.4 4.6 -60.6Q-2 -60 -7 -61.6Q-10.6 -64 -11.4 -69z', sf);
    if (sg === 'full' || sg === 'langt' || sg === 'fipp') hode += `<ellipse cx="${2 + d}" cy="-63.5" rx="3.2" ry="1.6" fill="${o.hud}"/>`;
    hode += pose && pose.lukk ? `<path d="M${e1 - 3.2} -70.4q3.2 2.8 6.4 0M${e2 - 2.5} -70.4q2.5 2.8 5 0" fill="none" ${S(1.6)}/><path d="M${e2 - 3.6} -68.2q1.7 .9 .2 2.2" fill="none" ${S(1.2)}/>` : (LAG ? '<g class="oyne"><g class="oyne-v">' : '') + `<ellipse cx="${e1}" cy="-71" rx="3.2" ry="3.8" fill="#fff" ${S(1.4)}/><ellipse cx="${e2}" cy="-71" rx="2.5" ry="3.8" fill="#fff" ${S(1.4)}/>` + (LAG ? '<g class="pupiller">' : '') + `<circle cx="${e1 + 1}" cy="-70.6" r="1.9" fill="${B}"/><circle cx="${e2 + .5}" cy="-70.6" r="1.7" fill="${B}"/><circle cx="${e1 + 1.6}" cy="-71.4" r=".7" fill="#fff"/><circle cx="${e2 + 1}" cy="-71.4" r=".6" fill="#fff"/>` + (LAG ? '</g></g></g>' : '') + `<path d="M${e2 - 3.6} -68.2q1.7 .9 .2 2.2" fill="none" ${S(1.2)}/>`;
    if (UT === 'oi') hode += `<ellipse cx="${e1}" cy="-71.3" rx="3.4" ry="4.7" fill="#fff" ${S(1.4)}/><ellipse cx="${e2}" cy="-71.3" rx="2.7" ry="4.7" fill="#fff" ${S(1.4)}/><circle cx="${e1 + .6}" cy="-71" r="1.25" fill="${B}"/><circle cx="${e2 + .4}" cy="-71" r="1.15" fill="${B}"/><path d="M${e1 - 3} -78.2q3 -2.2 6 -.6M${e2 - 2.4} -78.6q2.4 -1.8 5 -.2" fill="none" ${S(1.3)}/><path d="M-10 -82.5q2.4 3.2 0 5q-2.4 -1.8 0 -5z" fill="#7CC6FE" ${S(1)}/>`;
    if (o.vipper) hode += `<path d="M${e1 - 2.4} -74l-2-1.6M${e1 - .4} -75l-.7-2.2M${e2 + 2.2} -74l1.8-1.6M${e2 + .4} -75l.7-2.2" fill="none" ${S(1.1)}/>`;
    if (o.briller === 'briller') hode += `<rect x="${e1 - 4.8}" y="-75.5" width="9.5" height="9" rx="3" fill="#fff" fill-opacity=".25" ${S(1.5)}/><rect x="${e2 - 3.7}" y="-75.5" width="7.3" height="9" rx="3" fill="#fff" fill-opacity=".25" ${S(1.5)}/><path d="M${e1 - 4.8} -72h-5.5" ${S(1.3)}/>`;
    if (o.briller === 'runde') hode += `<circle cx="${e1}" cy="-71" r="5" fill="#fff" fill-opacity=".2" stroke="${F.gull}" stroke-width="1.5"/><circle cx="${e2}" cy="-71" r="4.3" fill="#fff" fill-opacity=".2" stroke="${F.gull}" stroke-width="1.5"/><path d="M${e1 + 5} -71.5h${e2 - e1 - 9.3}M${e1 - 5} -71.5h-5.4" stroke="${F.gull}" stroke-width="1.3"/>`;
    if (o.briller === 'sol') hode += `<rect x="${e1 - 5}" y="-75" width="9.8" height="7.5" rx="2.5" fill="${B}" ${S(1.3)}/><rect x="${e2 - 3.9}" y="-75" width="7.6" height="7.5" rx="2.5" fill="${B}" ${S(1.3)}/><path d="M${e1 - 5} -72h-5.3" ${S(1.3)}/><path d="M${e1 - 3} -73l3 -1" stroke="#fff" stroke-width="1" stroke-linecap="round" opacity=".7"/>`;
    if (o.briller === 'ski') hode += `<path d="M-13.4 -72h27" stroke="${B}" stroke-width="5.4"/><path d="M-12.6 -72h25.4" stroke="${F.rust}" stroke-width="3"/><rect x="${e1 - 6}" y="-76.5" width="${e2 - e1 + 10.5}" height="10.5" rx="4" fill="${F.gul}" ${S(1.6)}/><path d="M${e1 - 3} -74l5 -1" stroke="#fff" stroke-width="1.3" stroke-linecap="round" opacity=".8"/>`;
    if (o.briller === 'hjerte') hode += [[e1, 5], [e2, 4.2]].map(([x, w]) => `<path d="M${x} -67.2q-${w} -3.4 -${w} -6.6q0 -2.6 ${w / 2} -2.6q${w / 2} 0 ${w / 2} 1.6q0 -1.6 ${w / 2} -1.6q${w / 2} 0 ${w / 2} 2.6q0 3.2 -${w} 6.6z" fill="${F.rosa}" ${S(1.3)}/>`).join('') + `<path d="M${e1 - 5} -72.4h-5.3" ${S(1.3)}/>`;
    if (o.briller === 'lapp') hode += `<path d="M-13 -80L13.4 -72" ${S(1.6)}/><path d="M${e2 - 4} -74.6h8q0 8 -4 8t-4 -8z" fill="${B}" ${S(1.2)}/>`;
    if (o.briller === 'monokkel') hode += `<circle cx="${e2}" cy="-71" r="4.6" fill="#fff" fill-opacity=".25" stroke="${F.gull}" stroke-width="1.6"/><path d="M${e2 + 3.6} -68q3 6 1 13" fill="none" stroke="${F.gull}" stroke-width="1"/>`;
    if (sg === 'bart') hode += p('M4.6 -66.8q-2.6 -1.2 -5 .5q-1.6 1.2 -3.2 .3q1 3 4.6 2.2q2.2 -.5 3.6 -1.6q1.4 1.1 3.2 1.5q3 .7 3.8 -2.1q-1.4 .8 -2.6 -.3q-2 -1.7 -4.4 -.5z', sf, 1.3);
    if (sg === 'snurr') { const sn = 'M4.6 -65.8q-3.6 2.2 -7 -.2q-1.4 -1 -2 -1.6M4.6 -65.8q3 2.2 5.6 -.2q1.2 -1 1.6 -1.8'; hode += `<path d="${sn}" fill="none" stroke="${B}" stroke-width="3.8" stroke-linecap="round" stroke-linejoin="round"/><path d="${sn}" fill="none" stroke="${sf}" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>`; }
    const my = sg === 'bart' || sg === 'snurr' ? 62.9 : sg === 'full' || sg === 'langt' || sg === 'fipp' ? 64.2 : 64.5;
    hode += UT === 'oi' ? `<ellipse cx="${2 + d}" cy="${-my + 1}" rx="2.1" ry="2.4" fill="${B}"/>` : UT === 'flat' ? `<path d="M${-1 + d} ${-my + 1.2}h6" fill="none" ${S(1.8)}/>` : (LAG ? '<g class="munn-s">' : '') + `<path d="M${-1 + d} -${my}q3 2.6 6 0" fill="none" ${S(1.8)}/>` + (LAG ? '</g>' : '');
    if (LAG && pose.lag.ansikt) hode += pose.lag.ansikt;
    if (o.leppe) hode += `<path d="M${-1 + d} -64.3q1.6 -1.6 3 -.6q1.4 -1 3 .6q-3 3.6 -6 0z" fill="${F.rod}" ${S(.9)}/>`;
    if (o.skygge) hode += `<path d="M${e1 - 3} -73q3 -4.6 6 0" fill="none" stroke="${F.bla}" stroke-width="2" stroke-linecap="round" opacity=".85"/><path d="M${e2 - 2.4} -73q2.4 -4.6 4.8 0" fill="none" stroke="${F.bla}" stroke-width="2" stroke-linecap="round" opacity=".85"/>`;
    if (o.ore && !(hatt && hatt.t === 'hijab')) hode += `<circle cx="-12.2" cy="-64.4" r="2.3" fill="none" stroke="${B}" stroke-width="2.8"/><circle cx="-12.2" cy="-64.4" r="2.3" fill="none" stroke="${F.gull}" stroke-width="1.3"/>`;
    if (o.hoere && !(hatt && hatt.t === 'hijab')) hode += `<path d="M-13.4 -73.4q-3 0 -3 3.6v3.2q1.8 1 3 0z" fill="#D9B48F" ${S(1.2)}/><path d="M-14.6 -66.4q.2 2.6 2.4 3" fill="none" ${S(1)}/>`;
    if (o.arr) hode += `<path d="M${e2 - 1} -77.6l2.6 12" ${S(1)} opacity=".6"/><path d="M${e2 - .6} -66.6l2.4 -.6M${e2 - 1.2} -76.6l2.4 -.6" ${S(.8)} opacity=".6"/>`;
    if (ht === 'fletter') hode += flett(-14.5, -68) + flett(13.4, -68);
  }
  /* Hijab: følger hodet, stoffet faller over hals og skuldre. Ansiktsåpningen er tegnet MOT klokka (ytterkanten med):
     appen (SvgListe) kjenner ikke fill-rule og fyller da likevel ikke igjen ansiktet. */
  const hijab = (hfg) => {
    const n = parseInt(hfg.slice(1), 16), mk = ((n >> 16) * .3 + ((n >> 8) & 255) * .59 + (n & 255) * .11) < 90; /* mørkt stoff: lyse foldestreker, ellers synes de ikke */
    const fold = (d, op = .42) => (mk ? `<path d="${d}" fill="none" stroke="${HVIT}" stroke-width="1.15" stroke-linecap="round" opacity=".3"/>` : strek(d, op));
    const skygge = (d) => (mk ? '' : tone(d, .15));
    if (bak) {
      const ytre = 'M-14.6 -72Q-14.6 -88.6 0 -88.6Q14.6 -88.6 14.6 -72V-66Q14.6 -61.4 13.2 -59Q15.4 -54 14 -49.4Q9 -45.4 4.4 -45Q2 -42.6 0 -42.2Q-2 -42.6 -4.4 -45Q-9 -45.4 -14 -49.4Q-15.4 -54 -13.2 -59Q-14.6 -61.4 -14.6 -66z';
      return p(ytre, hfg)
        + skygge('M6.4 -86.4Q13.4 -83 13.4 -72V-66Q13.4 -61.6 11.8 -59Q14 -54 12.8 -50Q10 -47.6 7.4 -46.8Q10 -52 8.6 -58.6Q10.4 -63 10.4 -72Q10.4 -81 6.4 -86.4z')
        + fold('M-9.4 -60.4Q0 -56 9.4 -60.4', .4)
        + (fold('M-5 -56.4Q-5.6 -50.6 -2.4 -45.6M5 -56.4Q5.6 -50.6 2.4 -45.6', .34));
    }
    const ytre = 'M-14.6 -72Q-14.6 -88.6 0 -88.6Q14.6 -88.6 14.6 -72V-66Q14.6 -61.4 12.6 -59Q13.8 -54 12.4 -49.4Q9 -46.2 5.4 -46.8Q1.6 -43.4 -3 -44.6Q-8 -42.4 -13.2 -45.6Q-17 -51 -14.2 -59Q-14.6 -61.4 -14.6 -66z';
    const aapning = 'M-9 -70Q-9 -60.2 1 -60.2H4Q13 -60.2 13 -69.6V-73Q13 -81.6 4 -81.6H2Q-9 -81.6 -9 -73z';
    return `<path d="${ytre}${aapning}" fill="${hfg}" ${S()}/>`
      + skygge('M-13.2 -66V-72Q-13.2 -84.4 -6.6 -86.8Q-10.8 -81 -10.8 -72V-68Q-10.8 -62 -8 -59.4Q-11.4 -56.6 -10.6 -52.6' + ('Q-11.4 -48.6 -9.4 -45.4Q-12.4 -46 -13.4 -48.4Q-15 -53 -13 -59') + 'Q-13.2 -61.4 -13.2 -66z')
      + (`<path d="M-8.6 -74.4Q-8.2 -81.2 2 -81.2H4Q12.6 -81.2 12.6 -75.4Q11 -78.8 4 -78.8H2Q-6.2 -78.8 -8.6 -74.4z" fill="${mork(hfg, mk ? 1.9 : .8)}"/>`)
      + fold('M11.8 -61Q4 -55.6 -9.6 -53.2', .45)
      + (fold('M6.4 -55Q7.4 -51.4 6.6 -48.6M-9 -50.6Q-9.6 -48.4 -8.8 -46.4', .36));
  };
  if (hatt) {
    const hfg = hatt.f, apen = (x) => `<g transform="translate(0 ${-loft})">${x}</g>`;
    /* Idas krans: en flettet grein med mintblader og store blomster med kronblad. Bakfra: sløyfe med to bånd nedover */
    const idakrans = () => {
      const MB = mork(F.mint, .62), Q = (u) => [-14.2 * (1 - u) * (1 - u) + 14.2 * u * u, -79.8 * ((1 - u) * (1 - u) + u * u) - 182 * u * (1 - u)], T = (v) => (+v).toFixed(1);
      const grein = 'M-14.2 -79.8Q0 -91 14.2 -79.8';
      const blad = (u, v, l0 = 6.4) => { const [x, y] = Q(u), l = l0 * .82; return `<path transform="translate(${T(x)} ${T(y)}) rotate(${v})" d="M0 .6Q-2.7 -${T(l * .4)} 0 -${l}Q2.7 -${T(l * .4)} 0 .6z" fill="${F.mint}" ${S(.9)}/><path transform="translate(${T(x)} ${T(y)}) rotate(${v})" d="M0 -.6V-${T(l * .62)}" stroke="${MB}" stroke-width=".7" stroke-linecap="round"/>`; };
      const blomst = (u, r0, far, midt, dy = 0) => { const [x, y0] = Q(u), y = y0 + dy, r = r0 * .82; return [0, 1, 2, 3, 4].map((k) => { const a = (k * 72 - 90) * Math.PI / 180; return `<circle cx="${T(x + Math.cos(a) * r * .6)}" cy="${T(y + Math.sin(a) * r * .6)}" r="${T(r * .5)}" fill="${far}" ${S(.9)}/>`; }).join('') + `<circle cx="${T(x)}" cy="${T(y)}" r="${T(r * .56)}" fill="${far}"/><circle cx="${T(x)}" cy="${T(y)}" r="${T(r * .34)}" fill="${midt}" ${S(.7)}/>`; };
      const knopp = (u, far, dy = 0) => { const [x, y] = Q(u); return `<circle cx="${T(x)}" cy="${T(y + dy)}" r="1.3" fill="${far}" ${S(.8)}/>`; };
      const g = `<path d="${grein}" fill="none" stroke="${B}" stroke-width="4.4" stroke-linecap="round"/><path d="${grein}" fill="none" stroke="${MB}" stroke-width="2.4" stroke-linecap="round"/>`;
      if (bak) return `<path d="M-1.2 -83.6q-4.6 7 -3.8 17.4l2.4 -2 1.8 2.6q-1.2 -9 1.6 -17z" fill="${F.rosa}" ${S(1.1)}/><path d="M1.2 -83.6q4.2 6 3.2 14.4l-2.2 -1.8 -1.8 2.4q1 -7.4 -1.2 -14z" fill="${mork(F.rosa, .86)}" ${S(1.1)}/>`
        + g + blad(.04, -118, 5.6) + blad(.14, -38) + blad(.2, 150, 4.6) + blad(.3, -22) + blad(.7, 22) + blad(.8, -150, 4.6) + blad(.86, 38) + blad(.96, 118, 5.6)
        + blomst(.1, 2.8, '#fff', F.rust) + blomst(.25, 3.3, F.rosa, F.gul) + blomst(.75, 3.3, F.rosa, F.gul) + blomst(.9, 2.8, '#fff', F.rust) + knopp(.36, F.gul, -.6) + knopp(.64, F.gul, -.6)
        + `<path d="M0 -85.2l-5.4 -3.2v6.4zM0 -85.2l5.4 -3.2v6.4z" fill="${F.rosa}" ${S(1.1)}/><circle cx="0" cy="-85.2" r="1.7" fill="${mork(F.rosa, .82)}" ${S(.9)}/>`;
      return g + blad(.03, -120, 5.6) + blad(.13, -46) + blad(.3, -26) + blad(.47, -8, 7) + blad(.66, 14) + blad(.82, 36) + blad(.97, 120, 5.6) + blad(.22, 160, 4.4) + blad(.76, -160, 4.4)
        + knopp(.06, F.gul, .4) + blomst(.18, 3.2, '#fff', F.rust) + blomst(.38, 3.7, F.rosa, F.gul) + blomst(.74, 3.5, '#fff', F.rust) + blomst(.9, 3, F.rosa, F.gul) + knopp(.98, F.gul, .6) + blomst(.57, 4.6, F.rosa, F.gul, -.4) + knopp(.47, F.rust, 2.2);
    };
    hode += ({
      caps: p('M-14.5 -76v-2q0-11 14.5-11t14.5 11v2z', hfg) + (bak ? `<path d="M-5 -76q5 -5 10 0" fill="none" ${S(1.4)}/>` : p('M4 -78.6h13q2.5 0 2.5 2t-2.5 2h-13z', mork(hfg, .8))),
      lue: `<circle cx="0" cy="-93.5" r="4.5" fill="${HVIT}" ${S()}/>` + p('M-14.5 -77v-3q0-12 14.5-12t14.5 12v3z', hfg) + r(-15, -81.5, 30, 6.5, mork(hfg, .82), 3),
      botte: p('M-12 -79v-4q0-8 12-8t12 8v4z', hfg) + p('M-13.5 -80.5h27l4.5 6q.6 1.2 -1 1.2h-34q-1.6 0 -1 -1.2z', mork(hfg, .85)),
      cowboy: p('M-22 -78q5 5.5 22 5.5t22 -5.5q-2.5 -4.5 -7 -2h-30q-4.5 -2.5 -7 2z', '#8A5A33') + p('M-9.5 -79.5v-9q0-4.5 4.7-3q4.8 2.2 9.6 0q4.7-1.5 4.7 3v9z', '#A06A3C') + `<path d="M-9.5 -82.5h19" stroke="${B}" stroke-width="3.4"/><path d="M-9 -82.5h18" stroke="${hfg}" stroke-width="1.8"/>`,
      solhatt: `<ellipse cx="0" cy="-77.5" rx="23" ry="5" fill="#E8CF8E" ${S()}/>` + p('M-10.5 -78v-5q0-8 10.5-8t10.5 8v5z', '#F1DDA4') + `<path d="M-10.5 -80.5h21" stroke="${B}" stroke-width="3.6"/><path d="M-10 -80.5h20" stroke="${hfg}" stroke-width="2"/>`,
      floss: `<rect x="-10.5" y="-102" width="21" height="22" rx="2" fill="${F.sort}" ${S()}/><rect x="-10.5" y="-86" width="21" height="4" fill="${F.gull}"/><rect x="-17" y="-82" width="34" height="5" rx="2.5" fill="${F.sort}" ${S()}/>`,
      krone: apen(`<path d="M-12 -80v-11l6 5 6-8 6 8 6-5v11z" fill="${F.gull}" ${S()}/><circle cx="0" cy="-83.5" r="1.6" fill="${F.rod}"/><circle cx="-7" cy="-83.5" r="1.2" fill="${F.bla}"/><circle cx="7" cy="-83.5" r="1.2" fill="${F.bla}"/>` + kroneGlitter()),
      pannebaand: r(-13.6, -82.5, 27.2, 4.6, hfg, 2.2) + (bak ? `<path d="M-2 -78l-3 6M2 -78l3 6" ${S(1.6)}/>` : ''),
      hodetlf: `<path d="M-14 -72q0 ${-19 - loft} 14 ${-19 - loft}t14 ${19 + loft}" fill="none" stroke="${B}" stroke-width="5.4"/><path d="M-14 -72q0 ${-19 - loft} 14 ${-19 - loft}t14 ${19 + loft}" fill="none" stroke="${hfg}" stroke-width="2.8"/>` + r(-18, -77, 6, 11, hfg, 2.6) + r(12, -77, 6, 11, hfg, 2.6),
      hijab: hijab(hfg),
      turban: p(bak ? 'M-15 -76Q-16 -92.5 0 -93.5Q16 -92.5 15 -76z' : 'M-15 -77Q-16 -92.5 0 -93.5Q16 -92.5 15 -77Q8 -81.5 2 -79.6Q-6 -81 -15 -77z', hfg) + strek(bak ? 'M-13 -80Q0 -93 13 -80M-14 -77Q0 -85 14 -77' : 'M-13 -80Q0 -92 13 -82M-9 -79Q2 -88 14 -79.6M2 -79.6Q0 -86 -6 -90', .5) + (bak ? '' : `<circle cx="2" cy="-83.4" r="1.8" fill="${F.gull}" ${S(.9)}/>`),
      russelue: p('M-14.5 -77v-3q0-10.5 14.5-10.5t14.5 10.5v3z', hfg) + (bak ? '' : p('M2 -78.8h12.4q2.4 0 2.4 1.9t-2.4 1.9h-12.4z', F.sort)) + `<path d="M-9 -87q-9 6 -8 21" fill="none" stroke="${B}" stroke-width="3.4" stroke-linecap="round"/><path d="M-9 -87q-9 6 -8 21" fill="none" stroke="${HVIT}" stroke-width="1.6" stroke-linecap="round"/><path d="M-18.6 -66h3.4l.6 6h-4.6z" fill="${hfg}" ${S(1.1)}/><circle cx="-13.6" cy="-80" r="1.3" fill="${F.gull}"/>`,
      nisselue: p('M-14.5 -78Q-14 -93 1 -93.6Q13 -93 18.6 -80L14.5 -78z', hfg) + r(-15.5, -81.5, 31, 6.5, HVIT, 3.2) + `<circle cx="${bak ? -19 : 19}" cy="-78.6" r="3.8" fill="${HVIT}" ${S()}/>`,
      viking: p('M-13 -84q-9 -2 -9.6 -13q5 4.4 10.6 5.6z', '#F1E3C4') + p('M13 -84q9 -2 9.6 -13q-5 4.4 -10.6 5.6z', '#F1E3C4') + p('M-14.5 -77v-2q0-12.5 14.5-12.5t14.5 12.5v2z', '#AEB6C2') + `<path d="M0 -91.4v13" ${S(1.6)}/>` + r(-15, -80.6, 30, 4.6, '#8B939E', 2) + [-10, -3.4, 3.4, 10].map((x) => `<circle cx="${x}" cy="-78.3" r="1" fill="${F.gull}"/>`).join('') + (bak ? '' : r(1.2, -78, 3.4, 8.4, '#8B939E', 1.4)),
      krans: apen([[-11.4, -80.4, F.rosa], [-6, -83.6, F.gul], [0, -84.8, '#fff'], [6, -83.6, F.rosa], [11.4, -80.4, F.gul]].map(([x, y, f]) => `<path d="M${x - 4} ${y + 1.6}q2 -3 4 -1.4q2 -1.6 4 1.4z" fill="${F.gronn}" ${S(.9)}/><circle cx="${x}" cy="${y}" r="2.7" fill="${f}" ${S(1)}/><circle cx="${x}" cy="${y}" r="1" fill="${F.rust}"/>`).join('')),
      idakrans: apen(idakrans()),
      grunnl: apen(`<path d="M-10.6 -87q10.6 -15 21.2 0z" fill="${F.rod}" ${S(1.2)}/><path d="M-13.4 -87v-11.6l4.6 5 4.2 -8.6 4.6 7.2 4.6 -7.2 4.2 8.6 4.6 -5v11.6z" fill="${F.gull}" ${S()}/><path d="M-11.4 -88.6v-5.6M11.4 -88.6v-5.6" stroke="#FFE89A" stroke-width="1.4" stroke-linecap="round"/><circle cx="-13.4" cy="-99.4" r="1.8" fill="#FFE89A" ${S(1)}/><circle cx="-4.6" cy="-103" r="1.9" fill="#FFE89A" ${S(1)}/><circle cx="4.6" cy="-103" r="1.9" fill="#FFE89A" ${S(1)}/><circle cx="13.4" cy="-99.4" r="1.8" fill="#FFE89A" ${S(1)}/><circle cx="0" cy="-91.4" r="1.5" fill="${F.rod}" ${S(.8)}/><rect x="-14" y="-88" width="28" height="9.6" rx="1.6" fill="#FFE89A" ${S()}/><path d="M-13 -86.2h26M-13 -80.2h26" stroke="${F.gull}" stroke-width="1"/><text x="0" y="-80.7" font-size="6.6" font-weight="900" text-anchor="middle" fill="${B}">MV</text><circle cx="-10" cy="-83.2" r="1.3" fill="${F.rod}" ${S(.7)}/><circle cx="10" cy="-83.2" r="1.3" fill="${F.rod}" ${S(.7)}/>`),
      partyhatt: apen(p('M-7.5 -83l7.5 -20 7.5 20z', hfg) + `<path d="M-5 -89.5l9.4 -2.6M-2.6 -96l5 -1.4" stroke="${HVIT}" stroke-width="1.8"/><circle cx="0" cy="-104" r="2.8" fill="${F.gul}" ${S(1.3)}/>`),
    })[hatt.t] || '';
  }
  u += hd(hode) + halsOver + HAAND + (LAG && pose.lag.foran ? pose.lag.foran : '');
  if (sitt) u = `<g transform="translate(0 ${(13 * sitt).toFixed(1)})">${u}</g>`;
  if (SD > .1) u = `<g transform="translate(0 ${SD.toFixed(2)})">${u}</g>`;
  return snu ? `<g transform="scale(-1 1)">${u}</g>` : u;
}
const HUD = ['#F7D7BD', '#F2C6A0', '#E9B58E', '#C68E62', '#8A5A3A', '#5A3A26'];
const HAARF = ['#1C1B1F', '#7A4A2A', '#B5651D', '#E8B84A', '#D9D9D9', '#FF9CC2', '#5A8DEE'];
const KLF = [HVIT, '#1C1B1F', F.rust, F.rod, F.gul, F.mint, F.gronn, F.bla, F.marine, F.rosa, F.beige, F.brun];
/* <FIGUR-STANDARD> Deles med nettsiden (scripts/bygg-etasje.mjs lager src/lib/figur-ny.js av figuren og denne blokka). */
const FIGUR_GRUNN = { over: { t: 'tee', f: HVIT }, under: { t: 'shorts', f: F.graa }, sko: { t: 'sko', f: HVIT } };
const FIGUR_FRIHAAR = ['kort', 'gardin', 'pigg', 'side', 'lang', 'langlugg', 'bob', 'bolle', 'hestehale', 'krus', 'kortkrus', 'krans'];
/* Det gjester (uten konto) kan velge selv: frisyre, skjegg og farger. Lagres som pynt { haar, skjegg, fh, fhud, ftopp }. */
const FIGUR_VALG = { haar: ['kort', 'side', 'gardin', 'sleik', 'pigg', 'mohawk', 'kortkrus', 'krus', 'bob', 'lang', 'langlugg', 'bolger', 'bolle', 'hestehale', 'fletter', 'krans', 'ingen'],
  skjegg: ['ingen', 'stubb', 'bart', 'snurr', 'fipp', 'kinn', 'hake', 'full', 'langt'], fh: HAARF, fhud: HUD, ftopp: KLF };
const figurFarge = (v) => (typeof v === 'string' && /^#[0-9a-f]{6}$/i.test(v) ? v : null);
/* En spiller uten lagret figur: fast utseende ut fra nøkkelen (likt på alle skjermer), med gjestens egne valg oppå */
function standardFig(nokkel, pynt) {
  let h = 2166136261; for (const c of String(nokkel || 'x')) h = Math.imul(h ^ c.charCodeAt(0), 16777619) >>> 0;
  const o = { hud: HUD[h % HUD.length], haar: { t: FIGUR_FRIHAAR[(h >>> 4) % FIGUR_FRIHAAR.length], f: HAARF[(h >>> 9) % 5] }, over: { t: 'tee', f: KLF[(h >>> 13) % KLF.length] } };
  if (pynt && typeof pynt === 'object') {
    if (figurFarge(pynt.fhud)) o.hud = pynt.fhud;
    if (figurFarge(pynt.fh)) o.haar.f = pynt.fh;
    if (figurFarge(pynt.ftopp)) o.over.f = pynt.ftopp;
    if (FIGUR_VALG.haar.includes(pynt.haar)) o.haar.t = pynt.haar;
    if (FIGUR_VALG.skjegg.includes(pynt.skjegg) && pynt.skjegg !== 'ingen') o.skjegg = pynt.skjegg;
  }
  return o;
}
/* Figuren som skal tegnes: den lagrede (fra leiligheten) hvis den finnes, ellers den faste */
function portrettFig(o, nokkel, pynt) {
  const ok = o && typeof o === 'object' && figurFarge(o.hud) && o.over && typeof o.over === 'object';
  return Object.assign(JSON.parse(JSON.stringify(FIGUR_GRUNN)), ok ? o : standardFig(nokkel, pynt));
}
/* </FIGUR-STANDARD> */
export { fig, standardFig, portrettFig, FIGUR_VALG };
