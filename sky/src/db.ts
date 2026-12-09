// Databasen hos Cloudflare (D1). Hver funksjon har samme navn, argumenter og svar som databasefunksjonen den erstatter
// (rpc('gjeng_tilgang', …) i src/lib), så resten av koden ikke merker hvor dataene bor.
// Avvik fra den gamle: «pluss_gratis» er én gratis kveld per konto (uten e-postsjekken – kontoene her kommer fra Apple).

type Arg = Record<string, any>;
type Db = D1Database;
const naa = () => new Date().toISOString();
const om = (ms: number, fra = Date.now()) => new Date(fra + ms).toISOString();
const DOGN = 24 * 60 * 60 * 1000;
const KODETEGN = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const json = (t: unknown, ellers: any) => { try { return t == null ? ellers : JSON.parse(String(t)); } catch { return ellers; } };
function nyKode(n: number) {
  const a = new Uint32Array(n); crypto.getRandomValues(a);
  return Array.from(a, (x) => KODETEGN[x % KODETEGN.length]).join('');
}
const rensKode = (k: any) => String(k || '').trim().toUpperCase();

async function plussStatus(db: Db, u: string) {
  const r = await db.prepare('SELECT til, gratis_brukt, kveldspass FROM pluss WHERE user_id = ?').bind(u).first<any>();
  return { til: r ? r.til : null, gratisBrukt: !!(r && r.gratis_brukt), aktiv: !!(r && r.til && r.til > naa()), kveldspass: r ? r.kveldspass : 0 };
}
/** Legger tid til Pluss: fra nå, eller fra der den allerede varer til. */
async function plussLegg(db: Db, u: string, ms: number, ekstra = '') {
  const t = naa();
  await db.prepare('INSERT INTO pluss (user_id, oppdatert) VALUES (?, ?) ON CONFLICT DO NOTHING').bind(u, t).run();
  const r = await db.prepare('SELECT til FROM pluss WHERE user_id = ?').bind(u).first<any>();
  const fra = Math.max(Date.now(), r && r.til ? Date.parse(r.til) || 0 : 0);
  await db.prepare(`UPDATE pluss SET til = ?, oppdatert = ?${ekstra} WHERE user_id = ?`).bind(om(ms, fra), t, u).run();
}
const gjengUt = (g: any, u?: string) => ({ id: g.id, navn: g.navn, kode: g.kode, ...(u === undefined ? {} : { eier: g.eier === u }) });

const FUNKSJONER: Record<string, (db: Db, a: Arg) => Promise<any>> = {
  // ---------- profil og pynt ----------
  async brukernavn_ledig(db, a) {
    return !(await db.prepare('SELECT 1 FROM profiler WHERE lower(brukernavn) = lower(?)').bind(a.p_brukernavn).first());
  },
  async sett_brukernavn(db, a) {
    const r = await db.prepare('INSERT INTO profiler (user_id, brukernavn, laget) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(a.p_user, a.p_brukernavn, naa()).run();
    return r.meta.changes > 0;
  },
  /** Velg eller bytt brukernavn. false hvis noen andre har det (store og små bokstaver teller likt). */
  async endre_brukernavn(db, a) {
    if (await db.prepare('SELECT 1 FROM profiler WHERE lower(brukernavn) = lower(?) AND user_id != ?').bind(a.p_brukernavn, a.p_user).first()) return false;
    try {
      await db.prepare('INSERT INTO profiler (user_id, brukernavn, laget) VALUES (?, ?, ?) ON CONFLICT (user_id) DO UPDATE SET brukernavn = excluded.brukernavn').bind(a.p_user, a.p_brukernavn, naa()).run();
      return true;
    } catch { return false; }   // noen andre rakk å ta det i samme øyeblikk
  },
  async pynt_hent(db, a) {
    const [l, p] = await db.batch<any>([
      db.prepare('SELECT id FROM pynt WHERE user_id = ? ORDER BY tid').bind(a.p_user),
      db.prepare('SELECT pynt, kvelder FROM profiler WHERE user_id = ?').bind(a.p_user),
    ]);
    const pr = p.results[0];
    return { laast: l.results.map((x) => x.id), valgt: json(pr && pr.pynt, {}), kvelder: pr ? pr.kvelder : 0 };
  },
  async pynt_velg(db, a) {
    await db.prepare('INSERT INTO profiler (user_id, laget, pynt) VALUES (?, ?, ?) ON CONFLICT (user_id) DO UPDATE SET pynt = excluded.pynt')
      .bind(a.p_user, naa(), JSON.stringify(a.p_valg || {})).run();
    return true;
  },
  async pynt_laas_opp(db, a) {
    const ider: string[] = Array.isArray(a.p_ider) ? a.p_ider.map(String) : [];
    if (!ider.length) return [];
    const t = naa();
    const svar = await db.batch(ider.map((id) => db.prepare('INSERT INTO pynt (user_id, id, tid) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(a.p_user, id, t)));
    return ider.filter((_, i) => svar[i].meta.changes > 0);
  },
  async kveld_tell(db, a) {
    const r = await db.prepare('INSERT INTO profiler (user_id, laget, kvelder) VALUES (?, ?, 1) ON CONFLICT (user_id) DO UPDATE SET kvelder = kvelder + 1 RETURNING kvelder')
      .bind(a.p_user, naa()).first<any>();
    return r ? r.kvelder : 0;
  },
  async konto_rom_spilt(db, a) {
    await db.prepare('INSERT INTO rom_spilt (user_id, tid) VALUES (?, ?) ON CONFLICT DO NOTHING').bind(a.p_user, naa()).run();
    return null;
  },

  // ---------- Pluss ----------
  pluss_status: (db, a) => plussStatus(db, a.p_user),
  async pluss_gi(db, a) {
    await plussLegg(db, a.p_user, Math.max(1, Math.min(Number(a.p_dager) || 0, 3650)) * DOGN);
    return plussStatus(db, a.p_user);
  },
  async pluss_gratis(db, a) {
    const r = await db.prepare('SELECT gratis_brukt FROM pluss WHERE user_id = ?').bind(a.p_user).first<any>();
    // Brukt før: svaret sier nei (som hos Supabase), selv om Pluss ellers er aktiv
    if (r && r.gratis_brukt) return { aktiv: false, grunn: 'brukt' };
    await plussLegg(db, a.p_user, DOGN, ', gratis_brukt = 1');
    return plussStatus(db, a.p_user);
  },
  async kveldspass_bruk(db, a) {
    const r = await db.prepare('UPDATE pluss SET kveldspass = kveldspass - 1 WHERE user_id = ? AND kveldspass > 0').bind(a.p_user).run();
    if (!r.meta.changes) return { ok: false };
    await plussLegg(db, a.p_user, DOGN);
    return { ok: true, status: await plussStatus(db, a.p_user) };
  },
  async gavekode_los(db, a) {
    const kode = rensKode(a.p_kode);
    const g = await db.prepare('SELECT * FROM gavekoder WHERE kode = ?').bind(kode).first<any>();
    if (!g) return { ok: false, melding: 'Fant ikke koden. Sjekk at den er skrevet riktig.' };
    if (g.utloper && g.utloper < naa()) return { ok: false, melding: 'Koden har gått ut.' };
    if (g.brukt >= g.maks) return { ok: false, melding: 'Koden er allerede brukt opp.' };
    // Raden i gavekode_bruk er låsen: samme konto kan ikke løse inn koden to ganger, heller ikke med to trykk samtidig
    const b = await db.prepare('INSERT INTO gavekode_bruk (kode, user_id, tid) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(kode, a.p_user, naa()).run();
    if (!b.meta.changes) return { ok: false, melding: 'Du har allerede brukt denne koden.' };
    const t = await db.prepare('UPDATE gavekoder SET brukt = brukt + 1 WHERE kode = ? AND brukt < maks').bind(kode).run();
    if (!t.meta.changes) {
      await db.prepare('DELETE FROM gavekode_bruk WHERE kode = ? AND user_id = ?').bind(kode, a.p_user).run();
      return { ok: false, melding: 'Koden er allerede brukt opp.' };
    }
    return { ok: true, dager: g.dager, status: await FUNKSJONER.pluss_gi(db, { p_user: a.p_user, p_dager: g.dager }) };
  },

  // ---------- gjenger ----------
  async gjeng_tilgang(db, a) {
    const g = await db.prepare('SELECT g.* FROM gjenger g JOIN gjeng_medlem m ON m.gjeng_id = g.id AND m.user_id = ? WHERE g.id = ?').bind(a.p_user, a.p_id).first<any>();
    return g ? gjengUt(g, a.p_user) : null;
  },
  async gjeng_lag(db, a) {
    const n = await db.prepare('SELECT count(*) AS n FROM gjenger WHERE eier = ?').bind(a.p_user).first<any>();
    if (n && n.n >= 20) return { feil: 'tak', melding: 'Du kan ha maks 20 gjenger.' };
    const id = crypto.randomUUID(), t = naa(), navn = String(a.p_navn || '').trim();
    for (let forsok = 0; forsok < 10; forsok++) {
      const kode = nyKode(8);
      const r = await db.prepare('INSERT INTO gjenger (id, navn, eier, kode, laget) VALUES (?, ?, ?, ?, ?) ON CONFLICT (kode) DO NOTHING').bind(id, navn, a.p_user, kode, t).run();
      if (!r.meta.changes) continue;
      await db.prepare('INSERT INTO gjeng_medlem (gjeng_id, user_id, laget) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(id, a.p_user, t).run();
      return { id, navn, kode, eier: true };
    }
    throw new Error('Fant ingen ledig gjengkode');
  },
  async gjeng_bli_med(db, a) {
    const g = await db.prepare('SELECT * FROM gjenger WHERE kode = ?').bind(rensKode(a.p_kode)).first<any>();
    if (!g) return { feil: 'ukjent', melding: 'Fant ingen gjeng med den koden.' };
    await db.prepare('INSERT INTO gjeng_medlem (gjeng_id, user_id, laget) VALUES (?, ?, ?) ON CONFLICT DO NOTHING').bind(g.id, a.p_user, naa()).run();
    return gjengUt(g);
  },
  async gjeng_mine(db, a) {
    const r = await db.prepare(`SELECT g.id, g.navn, g.kode, g.eier,
        (SELECT count(*) FROM gjeng_kvelder k WHERE k.gjeng_id = g.id) AS kvelder,
        (SELECT max(dato) FROM gjeng_kvelder k WHERE k.gjeng_id = g.id) AS sist
      FROM gjenger g JOIN gjeng_medlem m ON m.gjeng_id = g.id AND m.user_id = ? ORDER BY g.laget DESC`).bind(a.p_user).all<any>();
    return r.results.map((g) => ({ id: g.id, navn: g.navn, kode: g.kode, eier: g.eier === a.p_user, kvelder: g.kvelder, sist: g.sist }));
  },
  async gjeng_hent(db, a) {
    const g = await db.prepare('SELECT * FROM gjenger WHERE kode = ?').bind(rensKode(a.p_kode)).first<any>();
    if (!g) return null;
    const k = await db.prepare('SELECT id, dato, data FROM gjeng_kvelder WHERE gjeng_id = ? ORDER BY dato DESC LIMIT 500').bind(g.id).all<any>();
    return { id: g.id, navn: g.navn, kode: g.kode, eier: g.eier, kvelder: k.results.map((x) => ({ id: x.id, dato: x.dato, data: json(x.data, {}) })) };
  },
  async gjeng_endre(db, a) {
    return (await db.prepare('UPDATE gjenger SET navn = ? WHERE id = ? AND eier = ?').bind(String(a.p_navn || '').trim(), a.p_id, a.p_user).run()).meta.changes > 0;
  },
  async gjeng_forlat(db, a) {
    return (await db.prepare('DELETE FROM gjeng_medlem WHERE gjeng_id = ? AND user_id = ? AND EXISTS (SELECT 1 FROM gjenger g WHERE g.id = gjeng_medlem.gjeng_id AND g.eier <> ?)')
      .bind(a.p_id, a.p_user, a.p_user).run()).meta.changes > 0;
  },
  async gjeng_slett(db, a) {
    const r = await db.prepare('DELETE FROM gjenger WHERE id = ? AND eier = ?').bind(a.p_id, a.p_user).run();
    if (!r.meta.changes) return false;
    await db.batch([db.prepare('DELETE FROM gjeng_medlem WHERE gjeng_id = ?').bind(a.p_id), db.prepare('DELETE FROM gjeng_kvelder WHERE gjeng_id = ?').bind(a.p_id)]);
    return true;
  },
  async gjeng_antall(db, a) {
    const r = await db.prepare('SELECT count(*) AS n FROM gjeng_medlem WHERE gjeng_id = ?').bind(a.p_gjeng).first<any>();
    return r ? r.n : 0;
  },
  async gjeng_lov_hent(db, a) {
    const g = await db.prepare('SELECT lov, lov_versjon FROM gjenger WHERE id = ?').bind(a.p_gjeng).first<any>();
    return g ? { lov: json(g.lov, {}), versjon: g.lov_versjon } : null;
  },
  /** Lagrer bare hvis ingen andre har lagret i mellomtiden. Gir den nye versjonen, ellers null. */
  async gjeng_lov_lagre(db, a) {
    const r = await db.prepare('UPDATE gjenger SET lov = ?, lov_versjon = lov_versjon + 1 WHERE id = ? AND lov_versjon = ? RETURNING lov_versjon')
      .bind(JSON.stringify(a.p_lov || {}), a.p_gjeng, a.p_versjon).first<any>();
    return r ? r.lov_versjon : null;
  },
  async gjeng_kveld_aktiv(db, a) {
    const g = await db.prepare('SELECT kveld_rom FROM gjenger WHERE id = ? AND kveld_start > ?').bind(a.p_gjeng, om(-20 * 60 * 60 * 1000)).first<any>();
    return g ? g.kveld_rom : null;
  },
  async gjeng_kveld_aktiv_sett(db, a) {
    const rom = a.p_rom == null ? null : String(a.p_rom);
    await db.prepare('UPDATE gjenger SET kveld_rom = ?, kveld_start = ? WHERE id = ?').bind(rom, rom === null ? null : naa(), a.p_gjeng).run();
    return null;
  },
  async gjeng_kveld_lagre(db, a) {
    await db.prepare('INSERT INTO gjeng_kvelder (gjeng_id, rom, dato, data) VALUES (?, ?, ?, ?) ON CONFLICT (gjeng_id, rom) DO UPDATE SET data = excluded.data, dato = excluded.dato')
      .bind(a.p_gjeng, a.p_rom, naa(), JSON.stringify(a.p_data || {})).run();
    return null;
  },
  async gjeng_kveld_slett(db, a) {
    return (await db.prepare('DELETE FROM gjeng_kvelder WHERE id = ? AND gjeng_id = ? AND EXISTS (SELECT 1 FROM gjenger g WHERE g.id = gjeng_kvelder.gjeng_id AND g.eier = ?)')
      .bind(a.p_kveld, a.p_gjeng, a.p_user).run()).meta.changes > 0;
  },

  // ---------- kjøp (Apple): samme kjøp gir Pluss bare én gang ----------
  async betaling_hent(db, a) {
    return (await db.prepare('SELECT * FROM betalinger WHERE ref = ?').bind(a.p_ref).first<any>()) || null;
  },
  async betaling_lag(db, a) {
    await db.prepare('INSERT INTO betalinger (ref, user_id, produkt, belop_ore, laget) VALUES (?, ?, ?, ?, ?)').bind(a.p_ref, a.p_user, a.p_produkt, a.p_belop, naa()).run();
    return null;
  },
  async betaling_fullfor(db, a) {
    const b = await db.prepare("UPDATE betalinger SET status = 'fullfort', fullfort = ? WHERE ref = ? AND status = 'startet' RETURNING *").bind(naa(), a.p_ref).first<any>();
    if (b && b.user_id) await plussLegg(db, b.user_id, (b.produkt === 'aar' ? 365 : 1) * DOGN);
    return (await db.prepare('SELECT * FROM betalinger WHERE ref = ?').bind(a.p_ref).first<any>()) || null;
  },

  // ---------- det romverten ikke har: varsler i nettleseren og børsstatistikk ----------
  gjeng_varsel_mottakere: async () => [],
  gjeng_varsel_lagre: async () => null,
  gjeng_varsel_fjern: async () => null,
  bors_stat_logg: async () => null,
  bors_egen_logg: async () => null,

  // ---------- telling uten navn ----------
  async registrer_spilt(db, a) {
    await db.prepare('INSERT INTO spilt (dag, type, ref, antall) VALUES (?, ?, ?, 1) ON CONFLICT (dag, type, ref) DO UPDATE SET antall = antall + 1')
      .bind(naa().slice(0, 10), String(a.p_type), String(a.p_ref)).run();
    return null;
  },
  async logg_rom(db, a) {
    await db.prepare('INSERT INTO rom_logg (dag, hva, ref, antall) VALUES (?, ?, ?, 1) ON CONFLICT (dag, hva, ref) DO UPDATE SET antall = antall + 1')
      .bind(naa().slice(0, 10), String(a.p_hva), String(a.p_ref).slice(0, 40)).run();
    return null;
  },
};

/** rpc(navn, args) mot D1 – samme kall som src/lib/spilt.ts gjør mot den gamle databasen. */
export function d1Rpc(db: Db) {
  return async (navn: string, args: Arg = {}) => {
    const f = FUNKSJONER[navn];
    if (!f) throw new Error('Databasefunksjonen finnes ikke hos romverten: ' + navn);
    return f(db, args || {});
  };
}
export const DB_FUNKSJONER = Object.keys(FUNKSJONER);
