-- Rapporter og blokker (eier, 27. des 2026). Apple krever at spillere kan si fra om andre og stenge dem ute
-- når appen har fri prat, egne navn og besøk hos fremmede.
-- blokk: a har blokkert b. Virker begge veier (prat, besøk, venner, marked) – men bare a kan oppheve.
CREATE TABLE blokk (
  a TEXT NOT NULL,
  b TEXT NOT NULL,
  tid TEXT NOT NULL,
  PRIMARY KEY (a, b)
);
CREATE INDEX blokk_b ON blokk (b);

-- rapporter: fra = kontoen som sa fra, om = kontoen det gjelder (NULL når det er en gjest uten konto).
-- meldinger = det den rapporterte sist skrev der det skjedde (hentet av serveren, ikke sendt inn av den som rapporterer).
-- status: ny | ferdig. tiltak: ingen | advarsel | prat7 | steng.
CREATE TABLE rapporter (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  fra TEXT NOT NULL,
  om TEXT,
  om_navn TEXT NOT NULL DEFAULT '',
  grunn TEXT NOT NULL,
  tekst TEXT NOT NULL DEFAULT '',
  meldinger TEXT NOT NULL DEFAULT '[]',
  hvor TEXT NOT NULL DEFAULT '',
  laget TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'ny',
  tiltak TEXT,
  behandlet TEXT
);
CREATE INDEX rapporter_om ON rapporter (om, laget);
CREATE INDEX rapporter_status ON rapporter (status, id);

-- tiltak: det som gjelder for en konto nå. prat_av_til = praten er av til dette tidspunktet (auto = 1: skrudd av
-- automatisk fordi tre ulike har rapportert på ett døgn, til eieren har sett på saken). stengt = kan ikke logge inn.
-- beskjed: 1 = advarsel som ikke er vist ennå, 2 = «praten er skrudd av» som ikke er vist ennå. antall = tiltak til nå.
CREATE TABLE tiltak (
  user_id TEXT PRIMARY KEY,
  prat_av_til TEXT,
  auto INTEGER NOT NULL DEFAULT 0,
  stengt INTEGER NOT NULL DEFAULT 0,
  beskjed INTEGER NOT NULL DEFAULT 0,
  antall INTEGER NOT NULL DEFAULT 0,
  oppdatert TEXT NOT NULL
);
