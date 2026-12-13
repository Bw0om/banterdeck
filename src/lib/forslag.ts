// Det gjestene sender inn (forslag til kort og leker, og «Noe galt?»-meldinger) ligger i vår egen database,
// i tabellen innsendt. Bare eieren kan lese dem (src/pages/api/admin/forslag.ts).
import { rpc } from './spilt';

export const rensInn = (x: any, n: number) => String(x == null ? '' : x).replace(/[\u0000-\u0008\u000b-\u001f<>]/g, '').trim().slice(0, n);

/** Lagrer én innsending. Kaster hvis databasen ikke svarer. */
export async function lagreInnsendt(type: 'kort' | 'lek' | 'feil', data: Record<string, any>) {
  await rpc('innsendt_ny', { p_type: type, p_data: data });
}

/** Én rad gjort om til det innboksen viser. */
export function lesForslag(r: any) {
  const d = r.data || {};
  const felles = { nr: Number(r.id), nar: String(r.laget || ''), fra: String(d.n || ''), status: String(r.status || 'ny'), type: String(r.type) };
  if (r.type === 'lek') return { ...felles, navn: String(d.navn || ''), pl: String(d.pl || ''), utstyr: String(d.utstyr || ''), regler: String(d.regler || '') };
  if (r.type === 'feil') return { ...felles, tekst: String(d.tekst || ''), kontekst: d.kontekst || {} };
  return { ...felles, lek: String(d.lek || ''), tekst: String(d.tekst || '') };
}
