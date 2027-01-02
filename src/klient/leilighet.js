// Leiligheten på nettsiden og TV-en: samme kjerne som i appen (scripts/etasje/prototype.html), kjørt i en egen tråd.
// Tråden regner ut rommet og sender ferdige SVG-lag hit; her tegnes de, og trykk sendes tilbake.
import { ETASJE_VERSJON } from '../lib/etasje-versjon.js';

/**
 * @param {HTMLElement} vert  elementet rommet skal tegnes i
 * @param {{ kanGaa?: boolean, merkelapp?: string, maal?: (rute: number[]) => void, tittel?: (t: string) => void }} [valg]
 *   kanGaa: trykk på gulvet flytter figuren din (av på TV-en). maal: kalles når du er på vei til en ny rute i en fest.
 */
/** Ordene i boblene over figurene når noe skjer i leken: [norsk, engelsk]. «a|b» = den det gjelder | de andre. */
const HEND_ORD = { drikk: ['Skål!', 'Cheers!'], bom: ['Bom!|Oi!', 'Miss!|Whoa!'], pekt: ['Meg?', 'Me?'], vinner: ['Vant!', 'Won!'], pall: ['Vinner!|Tørstest', 'Winner!|Thirstiest'] };
export function lagLeilighet(vert, valg) {
  valg = valg || {};
  const NS = 'http://www.w3.org/2000/svg';
  const svg = document.createElementNS(NS, 'svg');
  svg.setAttribute('class', 'leil-svg');
  svg.setAttribute('font-family', 'Archivo,system-ui,sans-serif');
  svg.setAttribute('role', 'img');
  svg.setAttribute('aria-label', valg.merkelapp || 'Leiligheten');
  svg.setAttribute('viewBox', '0 0 600 500');
  svg.innerHTML = '<g data-lag="s"></g><g data-lag="f"></g><g data-lag="m"></g><g data-lag="d"></g>';
  const lag = { s: svg.children[0], f: svg.children[1], m: svg.children[2], d: svg.children[3] };
  vert.appendChild(svg);

  let traad = null, klar = false, stoppet = false, nr = 1, sistMaal = '', iFest = false, maalKlokke = 0;
  const ko = [], venter = {};
  function send(m) { if (stoppet) return; if (klar) traad.postMessage(m); else ko.push(m); }
  function kall(metode, args, svar) {
    const m = { t: 'kall', m: metode, a: args || [] };
    if (svar) { m.id = nr++; venter[m.id] = svar; }
    send(m);
  }
  function spoerMaal() {
    if (!iFest || !valg.maal) return;
    kall('festMaal', [true], function (v) {
      if (!v || v === sistMaal) return;
      sistMaal = v;
      try { valg.maal(JSON.parse(v)); } catch (e) {}
    });
  }
  try {
    traad = new Worker('/etasje/arbeider.js?v=' + ETASJE_VERSJON);
    traad.onmessage = function (e) {
      const b = e.data || {};
      if (b.t === 'klar') { klar = true; while (ko.length) traad.postMessage(ko.shift()); return; }
      if (b.t === 'svar') { const f = venter[b.id]; delete venter[b.id]; if (f) f(b.v); return; }
      if (b.t !== 'b') return;
      if (b.vb) svg.setAttribute('viewBox', '0 0 ' + b.vb[0] + ' ' + b.vb[1]);
      if (b.s != null) lag.s.innerHTML = b.s;
      if (b.f != null) lag.f.innerHTML = b.f;
      if (b.m != null) lag.m.innerHTML = b.m;
      if (b.d != null) lag.d.innerHTML = b.d;
      if (b.ti != null && valg.tittel) valg.tittel(b.ti);
    };
    traad.onerror = function () { vert.classList.add('leil-feil'); };
  } catch (e) { vert.classList.add('leil-feil'); }

  if (valg.kanGaa !== false) {
    svg.addEventListener('pointerdown', function (e) {
      const m = svg.getScreenCTM(); if (!m) return;
      const p = new DOMPoint(e.clientX, e.clientY).matrixTransform(m.inverse());
      const t = e.target.closest && e.target.closest('[data-t]');
      kall('trykk', [p.x, p.y, (t && t.getAttribute('data-t')) || '']);
      if (iFest) setTimeout(spoerMaal, 120);
      // Holder fingeren seg på rommet, kommer alle navnene fram til den slippes
      clearTimeout(holdT); holdT = setTimeout(function () { holder = true; kall('alleNavn', [true]); }, 380);
    });
    let holdT = 0, holder = false;
    const slipp = function () { clearTimeout(holdT); if (holder) { holder = false; kall('alleNavn', [false]); } };
    ['pointerup', 'pointercancel', 'pointerleave'].forEach(function (h) { svg.addEventListener(h, slipp); });
    svg.addEventListener('pointermove', function (e) { if (!holder && (Math.abs(e.movementX) + Math.abs(e.movementY) > 6)) clearTimeout(holdT); });
  }

  // Tråden hviler når rommet ikke er synlig (fanen i bakgrunnen, eller rullet ut av skjermen)
  let synlig = true, fane = !document.hidden;
  function paa() { send({ t: 'paa', v: synlig && fane }); }
  function fanebytte() { fane = !document.hidden; paa(); }
  document.addEventListener('visibilitychange', fanebytte);
  const io = 'IntersectionObserver' in window ? new IntersectionObserver(function (r) { synlig = r[r.length - 1].isIntersecting; paa(); }) : null;
  if (io) io.observe(vert);

  return {
    svg: svg,
    /** Festen: vertens leilighet med alle i rommet (se APP.fest i scripts/etasje/dor.js) */
    fest: function (d) {
      kall('fest', [JSON.stringify(d)]);
      if (!iFest) { iFest = true; sistMaal = ''; if (valg.maal) maalKlokke = setInterval(spoerMaal, 1500); }
    },
    festSlutt: function () { if (!iFest) return; iFest = false; clearInterval(maalKlokke); kall('festSlutt', []); },
    /** Snakkeboble over en figur i festen */
    si: function (id, tekst, erMeg) { kall('festSi', [id, tekst, !!erMeg]); },
    /** Det du holder på å skrive, står i bobla over figuren din (bare hos deg). null = ferdig eller avbrutt. */
    skriv: function (tekst) { if (tekst == null) kall('skrivSlutt', []); else kall('skriv', [String(tekst)]); },
    /** Leken stiller figurene opp: 'rundt' eller 'sider' (se APP.festStill) */
    still: function (type, grupper) { kall('festStill', [type, JSON.stringify(grupper || [])]); },
    /** Det som skjer i leken, vist på figurene (se APP.festHend). Uten egen tekst står et kort ord i bobla, likt på telefon og TV. */
    hend: function (type, ider, tekst, en) { kall('festHend', [type, JSON.stringify(ider || []), tekst || (HEND_ORD[type] || [])[en ? 1 : 0] || '']); },
    /** Gjestens figur i startleiligheten (forsiden) */
    gjest: function (fig, nokkel, pynt) { kall('gjest', [fig ? JSON.stringify(fig) : '', nokkel || 'gjest', pynt ? JSON.stringify(pynt) : '']); },
    stopp: function () {
      stoppet = true; clearInterval(maalKlokke);
      document.removeEventListener('visibilitychange', fanebytte);
      if (io) io.disconnect();
      if (traad) traad.terminate();
      svg.remove();
    },
  };
}

/** Kort fingeravtrykk av en tekst */
function sum(t) { let h = 5381; for (let i = 0; i < t.length; i++) h = ((h << 5) + h + t.charCodeAt(i)) | 0; return (h >>> 0).toString(36); }

/** Rommet og folkene i en fest slik kjernen vil ha dem, fra romtilstanden serveren sender (stuaVisning i src/lib/rom.ts). */
export function festData(d, megId, tv) {
  const stua = d.stua || {}, vert = (d.spillere || []).find(function (p) { return p.id === d.vert; });
  const rom = stua.leil || null;
  return {
    vertErMeg: false, tv: !!tv, gjest: !tv,
    vert: d.vert || '', vertNavn: megId && megId === d.vert ? '' : (vert && vert.navn) || '',
    // Rommet bygges på nytt bare når verten har innredet om
    romV: (d.kode || '') + '|' + (rom ? sum(JSON.stringify(rom)) : '0'),
    rom: rom || {},
    // De som har mistet linja, går ut av festen (du selv blir alltid stående hos deg)
    folk: (d.spillere || []).filter(function (p) { return !(stua.borte || []).includes(p.id) || (!tv && p.id === megId); }).concat(stua.sofa || []).map(function (p) { return { id: p.id, navn: p.navn || '', fig: p.fig || null, nokkel: p.figur || p.id, pynt: p.pynt || null, nett: !!p.nett, meg: !tv && p.id === megId }; }),
    pos: stua.lpos || {},
  };
}
