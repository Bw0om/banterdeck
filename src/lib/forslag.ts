// Det gjestene sender inn (forslag til kort og leker, og «Noe galt?»-meldinger) ligger i vår egen database,
// i tabellen innsendt. Bare eieren kan lese dem (src/pages/api/admin/forslag.ts).
import { rpc } from './spilt';

export const rensInn = (x: any, n: number) => String(x == null ? '' : x).replace(/[\u0000-\u0008\u000b-\u001f<>]/g, '').trim().slice(0, n);

/** Lagrer én innsending. Kaster hvis databasen ikke svarer. */
export async function lagreInnsendt(type: 'kort' | 'lek' | 'feil' | 'utbedre', data: Record<string, any>, bilde?: string) {
  return await rpc('innsendt_ny', { p_type: type, p_data: data, ...(bilde ? { p_bilde: bilde } : {}) });
}

/** Én rad gjort om til det innboksen viser. */
export function lesForslag(r: any) {
  const d = r.data || {};
  const felles = { nr: Number(r.id), nar: String(r.laget || ''), fra: String(d.n || ''), status: String(r.status || 'ny'), type: String(r.type), bilde: !!r.bilde };
  // «Trykk og utbedre»: eierens egen lapp, festet til det som ble trykket på
  if (r.type === 'utbedre') return { ...felles, tekst: String(d.tekst || ''), skjerm: String(d.skjerm || ''), ting: d.ting || {}, versjon: String(d.versjon || '') };
  if (r.type === 'lek') return { ...felles, navn: String(d.navn || ''), pl: String(d.pl || ''), utstyr: String(d.utstyr || ''), regler: String(d.regler || '') };
  if (r.type === 'feil') return { ...felles, tekst: String(d.tekst || ''), kontekst: d.kontekst || {} };
  return { ...felles, lek: String(d.lek || ''), tekst: String(d.tekst || '') };
}
