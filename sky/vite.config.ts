// Bygges med Vite fordi spillereglene i ../src/lib bruker import.meta.glob (quiz og nyhetsrunden).
import { defineConfig } from 'vite';
import { cloudflare } from '@cloudflare/vite-plugin';
export default defineConfig({
  plugins: [cloudflare()],
  // Reglene ligger under nettsidens tsconfig (Astro). Den trengs ikke her, så sky/ kan bygges uten at nettsiden er installert.
  esbuild: { tsconfigRaw: '{}' },
});
