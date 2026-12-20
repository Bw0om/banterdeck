// Når kvelden er over: sesongtabellen, lovboka, pynt til kontoene – og gjengen frigjøres.
// Brukes både av rommet («Avslutt kvelden» i Mer-menyen) og av gjengsiden (en kveld som aldri ble avsluttet).
import { kaaringer, hentRom, endreRom, handling, varsle, kveldForGjeng } from './rom';
import { rpc } from './spilt';
import { etterpaa } from './etterpaa';
import { kveldInn } from './lovbok';
import { nyLeilighet, KRONER, VERTSBONUS } from './leilighet.js';

/** Etter kvelden: tell kvelden på hver konto (stua låser opp ting for verten etter antall kvelder). */
export async function delUtPynt(kode: string, data: any) {
  try {
    const med = data.spillere.filter((p: any) => p.konto || p.bruker).map((p: any) => ({ id: p.id, konto: p.konto || p.bruker }));
    const kvelder: Record<string, number> = {};
    for (const p of med) { try { kvelder[p.konto] = Number(await rpc('kveld_tell', { p_user: p.konto })) || 0; } catch { kvelder[p.konto] = 0; } }
    // Verten: en kveld som vert teller når hen selv var med på minst én lek som telte (minst tre spillere)
    const vert = med.find((p: any) => p.id === data.vert);
    if (vert && data.kveld && data.kveld.spilt && data.kveld.spilt[vert.id] > 0) {
      try { await rpc('fremgang_tell', { p_user: vert.konto, p_vert: 1, p_gjester: data.spillere.length }); } catch { /* fremgangen bor bare hos Cloudflare */ }
    }
    await endreRom(kode, (d) => { d.pyntDelt = true; return { ok: true }; });
  } catch (e) { console.warn('Kvelden ble ikke telt:', (e as Error).message); }
}

/** Har noen med konto spilt leker de ikke har fått vorskroner for ennå? (Billig sjekk før delUtKroner.) */
export function kronerVenter(data: any, slutt = false) {
  const k = data.kveld, betalt = data.kronerBetalt || {};
  if (!k || !k.spilt) return false;
  return data.spillere.some((p: any) => (p.konto || p.bruker) && ((k.spilt[p.id] || 0) > (betalt[p.id] || 0) || (slutt && !data.kronerVinner && k.vinner === p.id)));
}

/**
 * Vorskroner: noe for hver lek spilleren var med på (minst tre i leken, minst et minutt), og litt ekstra til kveldens vinner.
 * Deles ut etter hver lek, så ingen er avhengig av at verten trykker «Avslutt kvelden». Hver lek betales bare én gang:
 * lekene reserveres i rommet (kronerBetalt) før kontoene får pengene. Taket per dag ligger i databasen.
 */
export async function delUtKroner(kode: string, slutt = false) {
  try {
    let gi: { id: string; konto: string; sum: number }[] = [];
    // Fremgangen på kontoene (nivå, merker, titler): leker som telte, og seier eller ikke i hver av dem, i rekkefølge
    // stor = leker med 5 eller flere (ukens oppdrag), med = andre kontoer i de samme lekene (invitasjoner)
    let frem: Record<string, { leker: number; res: number[]; skaal: number; quiz: number; stor: number; med: Record<string, number> }> = {};
    // Vertsbonusen: verten og de andre kontoene i hver lek som ble spilt ferdig med nok andre
    let vert: { id: string; konto: string; lister: string[][] } | null = null;
    const r: any = await endreRom(kode, (d) => {
      gi = []; frem = {}; vert = null;
      const k = d.kveld; if (!k || !k.spilt) return { feil: 'ingenting' };
      const betalt = d.kronerBetalt || (d.kronerBetalt = {});
      for (const p of d.spillere) {
        const konto = p.konto || p.bruker, spilt = k.spilt[p.id] || 0; if (!konto) continue;
        let sum = Math.max(0, spilt - (betalt[p.id] || 0)) * KRONER.perLek;
        if (slutt && !d.kronerVinner && k.vinner === p.id && spilt > 0) sum += KRONER.vinner;
        if (spilt > (betalt[p.id] || 0)) frem[konto] = { leker: spilt - (betalt[p.id] || 0), res: [], skaal: 0, quiz: 0, stor: 0, med: {} };
        betalt[p.id] = spilt;
        if (sum) gi.push({ id: p.id, konto, sum });
      }
      // Seire: bare leker appen selv kåret (ikke vertens valg), med minst tre spillere
      const telt = d.fremNr || 0, vp = d.spillere.find((x: any) => x.id === d.vert), vertKonto = vp ? vp.konto || vp.bruker : null;
      for (const runde of k.runder || []) {
        if (!runde.nr || runde.nr <= telt || runde.manuell || !Array.isArray(runde.med) || runde.med.length < KRONER.minSpillere) continue;
        const vinnere: string[] = (runde.plass && runde.plass[0]) || [];
        const kontoer: string[] = runde.med.map((id: string) => { const p = d.spillere.find((x: any) => x.id === id); return p ? p.konto || p.bruker : null; }).filter(Boolean);
        // Seire og fremgang teller bare når minst to kontoer var med (som vorskronene)
        if (new Set(kontoer).size < KRONER.minKontoer) continue;
        const andre = [...new Set(kontoer.filter((x) => x !== vertKonto))];
        if (vertKonto && andre.length >= VERTSBONUS.andre) (vert || (vert = { id: vp.id, konto: vertKonto, lister: [] })).lister.push(andre);
        for (const id of runde.med) {
          const p = d.spillere.find((x: any) => x.id === id), konto = p && (p.konto || p.bruker); if (!konto) continue;
          const f = frem[konto] || (frem[konto] = { leker: 0, res: [], skaal: 0, quiz: 0, stor: 0, med: {} }), vant = vinnere.includes(id);
          f.res.push(vant ? 1 : 0);
          if (runde.med.length >= 5) f.stor++;
          for (const k2 of kontoer) if (k2 !== konto) f.med[k2] = (f.med[k2] || 0) + 1;
          if (vant && runde.type === 'skal') f.skaal++;
          if (vant && runde.type === 'quiz') f.quiz++;
        }
      }
      d.fremNr = k.rundeNr || telt;
      if (slutt) d.kronerVinner = true;
      return gi.length || Object.keys(frem).length ? { ok: true } : { feil: 'ingenting' };
    });
    if (r.feil) return;
    for (const [konto, f] of Object.entries(frem)) {
      try { await rpc('fremgang_tell', { p_user: konto, p_leker: f.leker, p_res: f.res, p_skaal: f.skaal, p_quiz: f.quiz, p_stor: f.stor, p_med: f.med }); } catch { /* fremgangen bor bare hos Cloudflare */ }
    }
    const fikk: Record<string, number> = {};
    for (const g of gi) {
      try { const n = Number(await rpc('vorskroner_gi', { p_user: g.konto, p_sum: g.sum, p_tak: KRONER.dagstak, p_start: nyLeilighet() })) || 0; if (n) fikk[g.id] = n; }
      catch { /* leilighetene bor bare hos Cloudflare */ }
    }
    // Vertsbonusen etter lekenes vorskroner, så den holder seg innenfor taket (databasen gir den høyst én gang om dagen)
    const v = vert as { id: string; konto: string; lister: string[][] } | null;
    if (v) for (const andre of v.lister.slice(-5)) {
      try {
        const n = Number(await rpc('vertsbonus_gi', { p_user: v.konto, p_andre: andre, p_min: VERTSBONUS.andre, p_dager: VERTSBONUS.dager, p_sum: VERTSBONUS.kr, p_tak: KRONER.dagstak, p_start: nyLeilighet() })) || 0;
        if (n) { fikk[v.id] = (fikk[v.id] || 0) + n; break; }
      } catch { /* bare hos Cloudflare */ }
    }
    if (!Object.keys(fikk).length) return;
    const r2: any = await endreRom(kode, (d) => { const kr = d.kroner || (d.kroner = {}); for (const id in fikk) kr[id] = (kr[id] || 0) + fikk[id]; return { ok: true }; });
    if (!r2.feil) await varsle(kode, r2.versjon);
  } catch (e) { console.warn('Vorskroner ble ikke delt ut:', (e as Error).message); }
}

export const kveldId = (data: any, kode: string) => kode + '-' + data.laget;

/** Leser og lagrer lovboka med versjonssjekk, så to telefoner ikke overskriver hverandre. */
export async function endreBok(gjengId: string, endring: (bok: any) => any) {
  for (let i = 0; i < 4; i++) {
    const cur = await rpc('gjeng_lov_hent', { p_gjeng: gjengId });
    if (!cur) return null;
    const ny = endring(cur.lov);
    if (!ny) return null;
    const v = await rpc('gjeng_lov_lagre', { p_gjeng: gjengId, p_lov: ny, p_versjon: cur.versjon });
    if (v !== null && v !== undefined) return ny;
  }
  return null;
}

/** Alt kvelden skal skrive i lovboka: vinner, Børskonge, formuen til medlemmene og aksjer som venter på stemmer. */
export function kveldData(data: any, kode: string, p: any, bk: any) {
  const e = (data.kveld && data.kveld.eksport) || null;
  const sp = (id: string) => data.spillere.find((x: any) => x.id === id);
  const tekst = (q: any, l: 'no' | 'en') => (q && typeof q === 'object' ? q[l] || q.no : String(q || ''));
  return {
    vinner: p ? { navn: p.navn, konto: p.konto || null } : null, borskonge: bk ? { navn: bk.navn, konto: bk.konto || null } : null,
    lommer: data.spillere.filter((x: any) => x.konto).map((x: any) => ({ konto: x.konto, navn: x.navn, saldo: e && e.saldoer && e.saldoer[x.id] != null ? e.saldoer[x.id] : null })),
    utsatte: e ? e.utsatte.map((u: any) => {
      const melder = sp(u.melder), subjekt = u.subjekt ? sp(u.subjekt) : null, stemmer: any = {};
      Object.entries(u.stemmer || {}).forEach(([id, v]) => { const x = sp(id); if (x && x.konto) stemmer[x.konto] = v; });
      return { id: kveldId(data, kode) + '-' + u.id, q: tekst(u.q, 'no'), qEn: tekst(u.q, 'en'), type: u.type,
        utfallNavn: u.type === 'hvem' ? (subjekt ? subjekt.navn : '?') : 'Ja',
        melderNavn: melder ? melder.navn : '?', melderKonto: melder && melder.konto ? melder.konto : null,
        subjektKonto: subjekt && subjekt.konto ? subjekt.konto : null, subjektNavn: subjekt ? subjekt.navn : null, stemmer,
        holdere: u.holdere.map((h: any) => { const x = sp(h.id); return x && x.konto ? { konto: x.konto, navn: x.navn, n: h.n } : null; }).filter(Boolean) };
    }) : [],
  };
}
export async function gjengKveldSlutt(data: any, kode: string) {
  const k = data.kveld || {};
  const p = k.vinner ? data.spillere.find((x: any) => x.id === k.vinner) : null;
  const bk = data.bors && data.bors.slutt && data.bors.slutt.konge ? data.spillere.find((x: any) => x.id === data.bors.slutt.konge) : null;
  try {
    await endreBok(data.gjeng.id, (bok) => kveldInn(bok, kveldId(data, kode), kveldData(data, kode, p, bk)));
  } catch (e) { console.warn('Lovboka ble ikke oppdatert:', (e as Error).message); }
  try { if (data.gjengKveld) await rpc('gjeng_kveld_aktiv_sett', { p_gjeng: data.gjeng.id, p_rom: null }); } catch { /* ikke satt opp */ }
}

/** Alt som skjer etter at «avslutt-kvelden» er gjort i rommet: lagre i sesongen, skriv lovboka, frigjør gjengen, del ut pynt. */
export async function etterAvslutt(kode: string, data: any) {
  // Kvelden er over: lagre den i sesongtabellen til gjengen
  if (data.gjeng && data.spillere.length >= 2 && (data.historikk || []).length) {
    try { await rpc('gjeng_kveld_lagre', { p_gjeng: data.gjeng.id, p_rom: kode + '-' + data.laget, p_data: kveldForGjeng(data) }); }
    catch (e) { console.warn('Gjengkvelden ble ikke lagret:', (e as Error).message); }
  }
  // Gjengkveld over: tell kvelden i lovboka (kveldens vinner får velge regel) og frigjør gjengen
  if (data.gjeng) await gjengKveldSlutt(data, kode);
  // Del ut pynt til kontoene som var med (krone til vinneren, kveldstelling osv.)
  // …og vorskroner for lekene som ikke er betalt ennå, pluss vinnerbonusen
  if (data.spillere.some((p: any) => p.konto || p.bruker)) etterpaa((async () => { if (!data.pyntDelt) await delUtPynt(kode, data); await delUtKroner(kode, true); })());
}

/** En gjengkveld som aldri ble avsluttet: rommet finnes, er ikke ferdig, men er eldre enn vinduet for «pågår nå» (20 timer). */
export async function gammelKveld(gjengId: string): Promise<{ kode: string; data: any } | null> {
  try {
    const kode = await rpc('gjeng_kveld_aktiv', { p_gjeng: gjengId });
    if (!kode || typeof kode !== 'string') return null;
    const rom = await hentRom(kode);
    // Rommet er borte: da er det ingenting å avslutte – gjengen frigjøres med en gang
    if (!rom) { await rpc('gjeng_kveld_aktiv_sett', { p_gjeng: gjengId, p_rom: null }).catch(() => null); return null; }
    if (!rom.data.gjengKveld || rom.data.ferdig || Date.now() - rom.data.laget < 20 * 3600 * 1000) return null;
    return { kode, data: rom.data };
  } catch { return null; }
}

/** Avslutter kvelden på vertens vegne (gjengsiden, eller før en ny kveld startes). Samme som «Avslutt kvelden» i rommet. */
export async function avsluttKveldForGjeng(kode: string): Promise<boolean> {
  const res: any = await endreRom(kode, (data) => {
    if (data.ferdig) return { ok: true };
    const vert = data.spillere.find((p: any) => p.id === data.vert) || data.spillere[0];
    if (!vert) return { feil: 'tom' };
    return handling(data, vert, { handling: 'avslutt-kvelden' });
  });
  if (res.feil) return false;
  etterpaa(varsle(kode, res.versjon));
  await etterAvslutt(kode, res.data);
  return true;
}
