// Figuren din (uten konto): én stor figur på en scene, og to faner – «Deg» (frisyre, hårfarge, hudtone, skjegg) og
// «Genser» (fargen). Figuren endres med en gang. Klær, hatter, kjæledyr og danser kjøpes med vorskroner i appen.
// Brukes både i rommet (arket «Figuren din») og på profilsiden, så de ser helt like ut.
import { figurHtml, utseende } from './stua.js';
import { FIGUR_VALG } from '../lib/figur-ny.js';

export const FV_FRISYRER = FIGUR_VALG.haar;
export const FV_SKJEGG = FIGUR_VALG.skjegg;
export const FV_FARGER = { fh: FIGUR_VALG.fh, fhud: FIGUR_VALG.fhud, ftopp: FIGUR_VALG.ftopp };
const SLOTS = ['deg', 'genser'];
const NAVN = { no: { deg: 'Deg', genser: 'Genser' }, en: { deg: 'You', genser: 'Top' } };
const FARGENAVN = { fh: ['Hårfarge', 'Hair colour'], fhud: ['Hudtone', 'Skin tone'], ftopp: ['Farge på genseren', 'Top colour'] };
const SKJEGGNAVN = {
  ingen: ['Glattbarbert', 'Clean-shaven'], stubb: ['Skjeggstubber', 'Stubble'], bart: ['Bart', 'Moustache'], snurr: ['Snurrebart', 'Curly moustache'],
  fipp: ['Fippskjegg', 'Goatee'], kinn: ['Kinnskjegg', 'Sideburns'], hake: ['Hakeskjegg', 'Chin beard'], full: ['Fullskjegg', 'Full beard'], langt: ['Langt skjegg', 'Long beard'],
};
const FRISYRENAVN = {
  kort: ['Kort', 'Short'], side: ['Sideskill', 'Side part'], gardin: ['Midtskill', 'Centre part'], sleik: ['Sleik', 'Slick'], pigg: ['Pigger', 'Spikes'],
  mohawk: ['Hanekam', 'Mohawk'], kortkrus: ['Korte krøller', 'Short curls'], krus: ['Krøller', 'Curls'], bob: ['Bob', 'Bob'], lang: ['Langt', 'Long'],
  langlugg: ['Pannelugg', 'Bangs'], bolger: ['Bølger', 'Waves'], bolle: ['Bolle', 'Bun'], hestehale: ['Hestehale', 'Ponytail'], fletter: ['Fletter', 'Braids'],
  krans: ['Krans', 'Crown braid'], ingen: ['Snau', 'Shaved'],
};
const IKON = {
  deg: '<circle cx="12" cy="13" r="7"/><path d="M5 11q2-7 7-7t7 7"/><path d="M10 16q2 1.5 4 0"/>',
  genser: '<path d="M8 4h8l4 4-3 2v10H7V10L4 8z"/>',
};
const FARGEIKON = {
  fh: '<path d="M5 13q0-9 7-9t7 9"/><path d="M5 13v6M19 13v6"/>',
  fhud: '<path d="M7 11V6a1.5 1.5 0 0 1 3 0v5M10 10V4a1.5 1.5 0 0 1 3 0v6M13 10V5a1.5 1.5 0 0 1 3 0v7M16 12V8a1.5 1.5 0 0 1 3 0v6a6 6 0 0 1-12 0v-3"/>',
  ftopp: '<path d="M8 4h8l4 4-3 2v10H7V10L4 8z"/>',
};

/**
 * @param rot  elementet velgeren tegnes i
 * @param o    { lang, nokkel (figurens utseende-nøkkel), valgt {haar, skjegg, fh, fhud, ftopp}, onEndre(valgt) }
 */
export function lagFigurVelger(rot, o) {
  const en = o.lang === 'en', T = (a, b) => (en ? b : a), N = NAVN[en ? 'en' : 'no'];
  const st = { slot: 'deg', valgt: Object.assign({}, o.valgt || {}) };
  const med = (x) => utseende(o.nokkel, Object.assign({}, st.valgt, x));

  function prikker(k, valgtFarge) {
    return `<div class="fv-prikker" role="group" aria-label="${FARGENAVN[k][en ? 1 : 0]}"><span class="fv-prikk-ik"><svg viewBox="0 0 24 24" aria-hidden="true">${FARGEIKON[k]}</svg></span>` +
      FV_FARGER[k].map((f) => `<button type="button" class="fv-prikk${f === valgtFarge ? ' paa' : ''}" data-farge="${k}" data-verdi="${f}" style="background:${f}" aria-label="${FARGENAVN[k][en ? 1 : 0]} ${f}" aria-pressed="${f === valgtFarge}"></button>`).join('') + '</div>';
  }
  function rad(type, liste, naa, navn, boks) {
    return `<div class="fv-rad" aria-label="${type === 'haar' ? T('Frisyre', 'Hairstyle') : T('Skjegg', 'Beard')}">` + liste.map((id) => {
      const paa = naa === id;
      return `<button type="button" class="fv-valg${paa ? ' paa' : ''}" data-${type}="${id}" aria-pressed="${paa}" aria-label="${(navn[id] || [id, id])[en ? 1 : 0]}">` +
        `<svg class="figur" viewBox="${boks}" aria-hidden="true">${figurHtml(med({ [type]: id }))}</svg></button>`;
    }).join('') + '</div>';
  }
  function tegn() {
    const sammeDel = st.tegnet === st.slot && rot.firstChild, rull = sammeDel ? [...rot.querySelectorAll('.fv-rad,.fv-prikker')].map((e) => e.scrollLeft) : [];
    st.tegnet = st.slot;
    const p = med({}), f = p.ny;
    const deler = '<div class="fv-deler" role="tablist">' + SLOTS.map((sl) => `<button type="button" role="tab" class="fv-del${st.slot === sl ? ' valgt' : ''}" data-slot="${sl}" aria-selected="${st.slot === sl}"><svg viewBox="0 0 24 24" aria-hidden="true">${IKON[sl]}</svg><small>${N[sl]}</small></button>`).join('') + '</div>';
    const innhold = st.slot === 'deg'
      ? `<p class="fv-etikett">${T('Frisyre', 'Hairstyle')}</p>` + rad('haar', FV_FRISYRER, (f.haar && f.haar.t) || 'ingen', FRISYRENAVN, '-24 -90 48 46') +
        prikker('fh', f.haar && f.haar.f) + prikker('fhud', f.hud) +
        `<p class="fv-etikett">${T('Skjegg', 'Beard')}</p>` + rad('skjegg', FV_SKJEGG, f.skjegg || 'ingen', SKJEGGNAVN, '-24 -84 48 44')
      : st.slot === 'genser' ? prikker('ftopp', f.over && f.over.f) : '';
    rot.innerHTML = `<div class="fv valgt">` +
      `<div class="fv-scene"><i class="fv-gulv"></i><svg class="fv-figur figur" viewBox="-48 -100 96 106" aria-hidden="true">${figurHtml(p)}</svg></div>` +
      deler + innhold + `<p class="fv-fot">${T('Klær, hatter og kjæledyr kjøper du med vorskroner i Mitt Vors-appen.', 'Clothes, hats and pets are bought with vorskroner in the Mitt Vors app.')}</p></div>`;
    if (sammeDel) { rot.querySelector('.fv').classList.add('stille'); rot.querySelectorAll('.fv-rad,.fv-prikker').forEach((e, i) => { if (rull[i]) e.scrollLeft = rull[i]; }); }
  }
  function endret() { tegn(); if (o.onEndre) o.onEndre(Object.assign({}, st.valgt)); }
  rot.addEventListener('click', (e) => {
    const d = e.target.closest('.fv-del');
    if (d) { st.slot = st.slot === d.dataset.slot ? null : d.dataset.slot; tegn(); return; }
    const pr = e.target.closest('.fv-prikk');
    if (pr) { st.valgt[pr.dataset.farge] = pr.dataset.verdi; endret(); return; }
    const v = e.target.closest('.fv-valg'); if (!v) return;
    if (v.dataset.haar) { st.valgt.haar = v.dataset.haar; endret(); return; }
    if (v.dataset.skjegg) { if (v.dataset.skjegg === 'ingen') delete st.valgt.skjegg; else st.valgt.skjegg = v.dataset.skjegg; endret(); }
  });
  tegn();
  return {
    /** Nye valg fra serveren – tegnes på nytt */
    sett(d) { if (d && d.valgt) st.valgt = Object.assign({}, d.valgt); tegn(); },
    valgt() { return Object.assign({}, st.valgt); },
  };
}

// Swift-skallet: det native arket «Figuren din» bruker de samme navnene
export { NAVN as FV_NAVN, FARGENAVN as FV_FARGENAVN, SKJEGGNAVN as FV_SKJEGGNAVN, FRISYRENAVN as FV_FRISYRENAVN };
