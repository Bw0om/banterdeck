// mittvors pluss: hvem som har Pluss. Kjøpene går gjennom Apple (lib/apple.ts og api/pluss/apple).
import { rpc } from './spilt';

export const PRODUKTER: Record<string, { navn: string; ore: number; beskrivelse: string }> = {
  kveld: { navn: 'Kveldspass', ore: 2900, beskrivelse: 'mittvors pluss i 24 timer' },
  aar: { navn: 'Årspass', ore: 19900, beskrivelse: 'mittvors pluss i ett år' },
};

/* ---------- Pluss-status ---------- */
export async function plussStatus(userId: string): Promise<{ aktiv: boolean; til: string | null; gratisBrukt: boolean; kveldspass: number }> {
  const s = await rpc('pluss_status', { p_user: userId });
  return { aktiv: !!(s && s.aktiv), til: (s && s.til) || null, gratisBrukt: !!(s && s.gratisBrukt), kveldspass: Number((s && s.kveldspass) || 0) };
}
export async function harPluss(userId: string) {
  try { return (await plussStatus(userId)).aktiv; } catch { return false; }
}
