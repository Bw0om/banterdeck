// Videresending hos Cloudflare, slik vercel.json gjorde det:
// – mittvors.no (uten www) går til www.mittvors.no med samme sti. Appens lenkefil svares direkte, for Apple følger ikke videresendinger.
// – de andre domenene (drikkeleke.no, og senere banterdeck.com, vorslek.no, chugge.no) går til mittvors.no:
//   forsiden til drikkelekene (banterdeck.com til forsiden), alt annet beholder stien.
const TIL = 'https://www.mittvors.no';
const FORSIDE: Record<string, string> = { 'banterdeck.com': '/' };
const LENKEFIL = '/.well-known/apple-app-site-association';

export default {
  async fetch(request: Request) {
    const u = new URL(request.url), vert = u.hostname.replace(/^www\./, '');
    if (vert === 'mittvors.no') {
      if (u.pathname === LENKEFIL) {
        const r = await fetch(TIL + LENKEFIL);
        return new Response(r.body, { status: r.status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'public, max-age=3600' } });
      }
      return Response.redirect(TIL + u.pathname + u.search, 308);
    }
    const sti = u.pathname === '/' ? (FORSIDE[vert] ?? '/no/drinking-games') : u.pathname;
    return Response.redirect(TIL + sti + u.search, 301);
  },
};
