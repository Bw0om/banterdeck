// Måler hvor høyt hvert møbel rekker der det står inntil veggen, og hvor høyt hver veggting henger.
// Skriver ut HOY og VZ slik de står i scripts/etasje/prototype.html. Kjør etter nye møbler eller veggting:
//   node scripts/bygg-etasje.mjs && node scripts/etasje/maal-hoyder.mjs
// Trenger Playwright og Chrome (PW_MODUL kan peke på en Playwright som ligger et annet sted).
import { readFileSync } from 'node:fs';
import vm from 'node:vm';
let chromium;
try { ({ chromium } = await import('playwright')); }
catch { ({ chromium } = await import(process.env.PW_MODUL || 'playwright')); }

const c = vm.createContext({ console });
vm.runInContext(readFileSync(new URL('../../ios/App/App/Etasje/motor.js', import.meta.url), 'utf8'), c);
const { m, v } = JSON.parse(vm.runInContext(`(() => { Object.assign(ROM[MITT], { nx: 6, ny: 6, ting: [], vegger: [] }); byggRom(MITT, false);
  const m = Object.values(kat).filter((k) => !k.flat).map((k) => ({ id: k.id, s: bakSort(k.tegn(lok(P, { k: k.id, x: 1, y: 1, rot: 0 }))), by: P(1, 1)[1] }));
  const v = Object.values(vkat).map((k) => ({ id: k.id, s: k.tegn(vlok(P, { t: 'v', k: k.id, v: 'y', a: 1, b: 1 + k.w })), y0: P(1, 0)[1], y1: P(1 + k.w, 0)[1] }));
  return JSON.stringify({ m, v }); })()`, c));

const b = await chromium.launch({ channel: 'chrome' });
const p = await b.newPage();
await p.setContent(`<svg xmlns="http://www.w3.org/2000/svg" width="2000" height="2000">${m.map((x, i) => `<g id="m${i}">${x.s.replace(/[\x01-\x06]/g, '')}</g>`).join('')}${v.map((x, i) => `<g id="v${i}">${x.s}</g>`).join('')}</svg>`);
const ut = await p.evaluate(({ m, v }) => ({
  m: m.map((x, i) => { const bb = document.getElementById('m' + i).getBBox(); return `${x.id}:${Math.max(0, Math.round(x.by - bb.y))}`; }),
  v: v.map((x, i) => { const bb = document.getElementById('v' + i).getBBox(); return `${x.id}:[${Math.round(x.y1 - bb.y - bb.height)},${Math.round(x.y0 - bb.y)}]`; }) }), { m, v });
await b.close();
console.log(`const HOY = {${ut.m.join(',')}};\nconst VZ = {${ut.v.join(',')}};`);
