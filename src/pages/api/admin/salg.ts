// Admin: salgsoversikten var bygget for Vipps-kjøp. Kjøpene går nå gjennom Apple, og oversikten er ikke bygget for dem ennå.
import type { APIRoute } from 'astro';
import { json, adminBruker } from '../../../lib/konto';
export const prerender = false;

const svar = async (request: Request) => {
  const admin = await adminBruker(request).catch(() => null);
  if (!admin) return json({ feil: 'nei', melding: 'Logg inn på Profil med admin-kontoen.' }, 403);
  return json({ feil: 'server', melding: 'Salgsoversikten er ikke bygget for Apple-kjøp ennå.' }, 503);
};
export const GET: APIRoute = ({ request }) => svar(request);
export const POST: APIRoute = ({ request }) => svar(request);
