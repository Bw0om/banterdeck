// Nettsiden på Cloudflare: Astro lager sidene og kjører API-filene i src/pages/api. Her kobles de til databasen (D1)
// og rommene (romverten), og de få adressene som bare finnes hos romverten, svares på før Astro slipper til.
import { handle } from '@astrojs/cloudflare/handler';
import { gyldigKode, rensLang } from '../../src/lib/rom';
import { kobleTil, kontoRute, feil, type Env } from './kobling';
import { denne } from './erstatt/vercel';

const KONTO = new Set(['apple', 'meg', 'ut', 'slett']);

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext) {
    kobleTil(env);
    const deler = new URL(request.url).pathname.split('/').filter(Boolean);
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
    // etterpaa() i src/lib får gjøre seg ferdig etter at svaret er sendt
    const svar = await denne.run(ctx, () => handle(request, env as any, ctx));
    // Testadressen (…workers.dev) skal ikke havne i søkemotorene ved siden av mittvors.no
    if (!new URL(request.url).hostname.endsWith('.workers.dev') || svar.status === 101) return svar;
    const ut = new Response(svar.body, svar);
    ut.headers.set('X-Robots-Tag', 'noindex');
    return ut;
  },
};
