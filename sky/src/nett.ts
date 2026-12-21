// Nettsiden på Cloudflare: Astro lager sidene og kjører API-filene i src/pages/api. Her kobles de til databasen (D1)
// og rommene (romverten), og de få adressene som bare finnes hos romverten, svares på før Astro slipper til.
import { handle } from '@astrojs/cloudflare/handler';
import { gyldigKode, rensLang } from '../../src/lib/rom';
import { kobleTil, kontoRute, feil, type Env } from './kobling';
import { denne } from './erstatt/vercel';
import { forMange } from './vern';

const KONTO = new Set(['apple', 'meg', 'ut', 'slett']);
/** Ord som ser ut som romkoder, men ikke er det (samme liste som i vercel.json) */
const IKKE_KODE = new Set(['room', 'crew', 'plan', 'deck', 'plus', 'home', 'null']);

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext) {
    kobleTil(env);
    const deler = new URL(request.url).pathname.split('/').filter(Boolean);
    const stopp = await forMange(request, env, deler);
    if (stopp) return stopp;
    if (deler[0] === 'api' && request.method !== 'OPTIONS') {
      // Logg inn med Apple, hvem er jeg, logg ut, slett kontoen
      if (deler[1] === 'konto' && deler.length === 3 && KONTO.has(deler[2])) return kontoRute(request, env, deler[2], rensLang(request.headers.get('x-lang')));
      // Åpen linje til et rom
      if (deler[1] === 'rom' && deler.length === 4 && deler[3] === 'linje') {
        const kode = deler[2].toUpperCase();
        if (!gyldigKode(kode)) return feil('finnes-ikke', request.headers.get('x-lang') || '', 404);
        return env.ROM.get(env.ROM.idFromName(kode)).fetch(request);
      }
    }
    // mittvors.no/AB12C: romkoden rett etter skråstreken går til bli med-siden (sider med ekte adresser svares på før vi kommer hit)
    if (deler.length === 1 && request.method === 'GET' && /^[A-Za-z0-9]{4,5}$/.test(deler[0]) && !IKKE_KODE.has(deler[0].toLowerCase())) {
      // «?n=1» (lenka verten deler, ikke QR-koden) følger med: da spør rommet om du sitter sammen med verten
      const delt = new URL(request.url).searchParams.get('n') === '1' ? '&n=1' : '';
      return Response.redirect(new URL('/no/rom/?k=' + deler[0].toUpperCase() + delt, request.url).toString(), 302);
    }
    // etterpaa() i src/lib får gjøre seg ferdig etter at svaret er sendt
    const svar = await denne.run(ctx, () => handle(request, env as any, ctx));
    // Testadressen (…workers.dev) skal ikke havne i søkemotorene ved siden av mittvors.no
    if (!new URL(request.url).hostname.endsWith('.workers.dev') || svar.status === 101) return svar;
    const ut = new Response(svar.body, svar);
    ut.headers.set('X-Robots-Tag', 'noindex');
    return ut;
  },
};
