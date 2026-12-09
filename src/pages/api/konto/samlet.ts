// Alt profilsiden trenger når den åpnes, i ett kall: de samme svarene som de fem adressene gir hver for seg.
// Hver del kjøres av sin egen API-fil, så reglene står bare ett sted.
import type { APIRoute } from 'astro';
import * as verv from '../verv/index';
import * as gjeng from '../gjeng/index';
import * as pynt from './pynt';
import * as statistikk from '../statistikk';
import * as pluss from '../pluss/status';
export const prerender = false;

const DELER: Record<string, [any, string]> = {
  verv: [verv, '/api/verv'],
  gjeng: [gjeng, '/api/gjeng'],
  pynt: [pynt, '/api/konto/pynt'],
  stat: [statistikk, '/api/statistikk?sjekk=1'],
  pluss: [pluss, '/api/pluss/status'],
};

export const GET: APIRoute = async ({ request }) => {
  const deler: Record<string, { status: number; data: any }> = {};
  await Promise.all(Object.keys(DELER).map(async (navn) => {
    const [fil, sti] = DELER[navn];
    try {
      const url = new URL(sti, request.url);
      const r: Response = await fil.GET({ request: new Request(url, { headers: request.headers }), params: {}, url });
      deler[navn] = { status: r.status, data: await r.json().catch(() => null) };
    } catch (e) {
      deler[navn] = { status: 500, data: null };
    }
  }));
  return new Response(JSON.stringify({ deler }), { headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });
};
