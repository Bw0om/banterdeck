-- Oppdrag og markedsplass (eier, 16. des 2026).
-- Ett oppdrag per konto per dag eller uke (periode «d2026-12-16» / «u2026-12-14»), og beskjedene om det som er betalt:
-- ukeskista (periode «kiste») og invitasjoner (periode «verv»). sett = 0 til telefonen har vist beskjeden.
CREATE TABLE oppdrag (
  user_id TEXT NOT NULL,
  periode TEXT NOT NULL,
  id TEXT NOT NULL,
  n INTEGER NOT NULL DEFAULT 0,
  kr INTEGER NOT NULL DEFAULT 0,
  ferdig TEXT,
  sett INTEGER NOT NULL DEFAULT 1,
  PRIMARY KEY (user_id, periode, id)
);
CREATE INDEX oppdrag_nye ON oppdrag (user_id, sett);
-- Stempelkortet: antall stempler nå (0–6), kister åpnet i alt, og dagen for siste stempel
CREATE TABLE stempler (
  user_id TEXT PRIMARY KEY,
  antall INTEGER NOT NULL DEFAULT 0,
  kister INTEGER NOT NULL DEFAULT 0,
  sist TEXT
);
-- Invitasjoner: leker den vervede har spilt sammen med den som vervet, og når de 100 vorskronene ble betalt
ALTER TABLE vervinger ADD COLUMN sammen INTEGER NOT NULL DEFAULT 0;
ALTER TABLE vervinger ADD COLUMN kr TEXT;
-- Markedsplassen. status: 0 til salgs, 1 solgt, 2 trukket. Tingen ligger hos markedet mens den er til salgs
-- (trukket fra selgerens eie), så den ikke kan gis bort, byttes eller settes ut. nr = nummeret på en opplagsting.
-- sett = 0 når selgeren ikke har fått beskjed om salget ennå.
CREATE TABLE marked (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  selger TEXT NOT NULL,
  ting TEXT NOT NULL,
  nr INTEGER,
  pris INTEGER NOT NULL,
  status INTEGER NOT NULL DEFAULT 0,
  kjoper TEXT,
  laget TEXT NOT NULL,
  endret TEXT NOT NULL,
  sett INTEGER NOT NULL DEFAULT 1
);
CREATE INDEX marked_aapne ON marked (status, ting);
CREATE INDEX marked_selger ON marked (selger, status);
-- Møbler kjøpt i butikken: de kan selges på markedet først etter noen dager
CREATE TABLE kjopt (
  user_id TEXT NOT NULL,
  ting TEXT NOT NULL,
  antall INTEGER NOT NULL,
  tid TEXT NOT NULL
);
CREATE INDEX kjopt_bruker ON kjopt (user_id, ting, tid);
