// De andre domenene (drikkeleke.no og senere banterdeck.com, vorslek.no, chugge.no) sender alt videre til mittvors.no,
// slik vercel.json gjorde: forsiden går til drikkelekene, alt annet beholder stien. banterdeck.com går til forsiden.
const TIL = 'https://mittvors.no';
const FORSIDE: Record<string, string> = { 'banterdeck.com': '/' };

export default {
  fetch(request: Request) {
    const u = new URL(request.url), vert = u.hostname.replace(/^www\./, '');
    const sti = u.pathname === '/' ? (FORSIDE[vert] ?? '/no/drinking-games') : u.pathname;
    return Response.redirect(TIL + sti + u.search, 301);
  },
};
