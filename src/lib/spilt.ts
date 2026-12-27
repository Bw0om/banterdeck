// Felles for tellingen av hva som blir spilt. Bare disse referansene godtas av serveren.
import { games } from './content';
export const GYLDIGE: Record<string, Set<string>> = {
  lek: new Set(games.map((g: any) => g.slug)),
};
type Rpc = (navn: string, args: any) => Promise<any>;
let egenRpc: Rpc | null = null;
/** Databasen bor hos Cloudflare (sky/): romverten og nettsiden setter inn databasefunksjonene sine her. */
export function brukRpc(f: Rpc | null) { egenRpc = f; }
export async function rpc(navn: string, args: any) {
  if (egenRpc) return egenRpc(navn, args);
  throw new Error('Databasen er ikke koblet til (' + navn + ')');
}
