// Bygges med Vite fordi spillereglene i ../src/lib bruker import.meta.glob (quiz og nyhetsrunden).
import { defineConfig } from 'vite';
import { cloudflare } from '@cloudflare/vite-plugin';
import { fileURLToPath } from 'node:url';
const her = (sti: string) => fileURLToPath(new URL(sti, import.meta.url));
export default defineConfig({
  plugins: [cloudflare()],
  // Reglene ligger under nettsidens tsconfig (Astro). Den trengs ikke her, så sky/ kan bygges uten at nettsiden er installert.
  esbuild: { tsconfigRaw: '{}' },
  // Nettsidens API-filer kjøres som de er. Tre pakker de henter inn, har romverten sin egen utgave av (src/erstatt).
  resolve: { alias: { '@vercel/functions': her('./src/erstatt/vercel.ts'), 'web-push': her('./src/erstatt/tom.ts'), nodemailer: her('./src/erstatt/tom.ts') } },
});
