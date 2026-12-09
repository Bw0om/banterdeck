// Bygger nettsiden for Cloudflare (se astro.config.mjs og sky/nett.jsonc). Vanlig «npm run build» er fortsatt Vercel.
import { spawnSync } from 'node:child_process';
const r = spawnSync('npx', ['astro', 'build'], { stdio: 'inherit', shell: true, env: { ...process.env, MV_SKY: '1' } });
process.exit(r.status ?? 1);
