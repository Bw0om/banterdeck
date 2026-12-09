import { defineConfig } from 'astro/config';
import sitemap from '@astrojs/sitemap';
import vercel from '@astrojs/vercel';
import minifyInline from './integrations/minify-inline.mjs';
import { fileURLToPath } from 'node:url';

// Byggversjonen (git-commit på Vercel, ellers datoen). Den automatiske feilloggen viser hvilken versjon en feil kom fra.
const BYGG = String(process.env.VERCEL_GIT_COMMIT_SHA || '').slice(0, 7) || new Date().toISOString().slice(0, 10);
// Appen (iPhone, senere Android): samme sider, men pakket inn i app-pakken (scripts/bygg-app.mjs setter MV_APP=1).
// Da vet siden at API-et ligger på mittvors.no og at den allerede er installert.
const APP = process.env.MV_APP === '1';
// Nettsiden på Cloudflare («npm run build:sky»): samme sider og API-filer, men de kjører som en Worker (sky/nett.jsonc).
// Tre pakker som bare virker på Vercel/Node, byttes med romvertens egne utgaver (sky/src/erstatt).
const SKY = process.env.MV_SKY === '1';
const her = (sti) => fileURLToPath(new URL(sti, import.meta.url));
const skyAdapter = async () => (await import('@astrojs/cloudflare')).default({ configPath: './sky/nett.jsonc', imageService: 'passthrough', prerenderEnvironment: 'node' });
const skyAlias = { '@vercel/functions': her('./sky/src/erstatt/vercel.ts'), 'web-push': her('./sky/src/erstatt/tom.ts'), nodemailer: her('./sky/src/erstatt/tom.ts') };

export default defineConfig({
  site: 'https://www.mittvors.no',
  integrations: [minifyInline(), sitemap({
    filter: (p) => !p.includes('/admin') && !/\/tv\/?$/.test(p) && !/\/(statistikk|kortstokk|aksjer|salg|feillogg)\/?$/.test(p) && !p.includes('/kortstokk'),
    // Nyhetsrunden lages på serveren (slippes fredag kl. 12), så den legges til her
    customPages: ['https://mittvors.no/no/nyhetsrunden', 'https://mittvors.no/no/nyhetsrunden/arkiv'],
  })],
  // Statisk side, men med én serverfunksjon (/api/forslag) som kjører på Vercel.
  adapter: SKY ? await skyAdapter() : vercel(),
  vite: { define: { __MV_BYGG__: JSON.stringify(BYGG), __MV_APP__: JSON.stringify(APP) }, ...(SKY ? { resolve: { alias: skyAlias } } : {}) },
  build: {
    // Små stilark legges rett inn i siden, det store felles stilarket blir en egen fil med versjonsnavn.
    // Før lå 430 kB CSS inne i hver eneste side og ble lastet ned på nytt ved hver sidevisning;
    // nå lagres den én gang (også av appens service worker, så den virker uten nett).
    inlineStylesheets: 'auto',
  },
});
