// Forslagene fra gjestene ligger som saker i GitHub-repoet. Her er det som er felles for innsending
// (src/pages/api/forslag.ts) og eierens innboks (src/pages/api/admin/forslag.ts).
import { GITHUB_REPO } from '../config';

/** Kall mot GitHub med nøkkelen fra miljøet. null = nøkkelen mangler. GitHub avviser kall uten User-Agent. */
export async function github(sti: string, opts: { method?: string; body?: unknown } = {}): Promise<Response | null> {
  const env: any = (typeof process !== 'undefined' && process.env) || {};
  const token = env.GITHUB_TOKEN || import.meta.env.GITHUB_TOKEN;
  const repo = env.GITHUB_REPO || import.meta.env.GITHUB_REPO || GITHUB_REPO;
  if (!token || !repo) return null;
  return fetch(`https://api.github.com/repos/${repo}${sti}`, {
    method: opts.method || 'GET',
    headers: { Authorization: `Bearer ${token}`, Accept: 'application/vnd.github+json', 'Content-Type': 'application/json', 'User-Agent': 'mittvors' },
    body: opts.body === undefined ? undefined : JSON.stringify(opts.body),
  });
}

export type Kortforslag = { k: string; c?: string; l: string; n: string };
/** Teksten i saken for et kortforslag. Det skjulte feltet nederst er det innboksen leser. */
export function kortKropp(m: Kortforslag) {
  const meta = JSON.stringify({ k: m.k, c: m.c || '', l: m.l, n: m.n }).replace(/-->/g, '—>');
  return [`**Kategori:** ${m.k || 'ikke valgt'}`, m.c ? `**Kontekst:** ${m.c}` : '', `**Kort:** ${m.l}`, m.n ? `**Fra:** ${m.n}` : '', '', `<!-- ${meta} -->`]
    .filter((x, i, a) => x !== '' || i === a.length - 2).join('\n');
}

/** Én sak gjort om til det innboksen viser. null = saken er ikke et forslag. */
export function lesForslag(sak: any) {
  const tittel = String(sak.title || '');
  if (sak.pull_request || !((sak.labels || []).some((l: any) => l.name === 'forslag') || /^Forslag( \(lek\))?:/.test(tittel))) return null;
  let meta: any = {};
  try { const m = /<!--\s*(\{[\s\S]*?\})\s*-->/.exec(sak.body || ''); meta = m ? JSON.parse(m[1]) : {}; } catch { meta = {}; }
  const felles = {
    nr: sak.number as number, nar: String(sak.created_at || ''), fra: String(meta.n || ''),
    status: sak.state === 'open' ? 'ny' : sak.state_reason === 'not_planned' ? 'avvist' : 'tatt',
  };
  if (meta.t === 'lek') return { ...felles, type: 'lek', navn: String(meta.navn || tittel.replace(/^Forslag \(lek\):\s*/, '')), pl: String(meta.pl || ''), utstyr: String(meta.utstyr || ''), regler: String(meta.regler || '') };
  return { ...felles, type: 'kort', lek: String(meta.k || '').replace(/^Kort til lek:\s*/, ''), tekst: String(meta.l || tittel.replace(/^Forslag:\s*/, '')), meta };
}
