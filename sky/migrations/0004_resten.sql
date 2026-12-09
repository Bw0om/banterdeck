-- Resten av det som lå i den gamle databasen: egne kortstokker, kontodata (favoritter og replikker),
-- feillogg, verving og Vorsbørs-tellingen.
CREATE TABLE kortstokker (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  navn TEXT NOT NULL,
  kort TEXT NOT NULL DEFAULT '[]',
  delt INTEGER NOT NULL DEFAULT 0,
  oppdatert TEXT NOT NULL
);
CREATE INDEX kortstokker_bruker ON kortstokker (user_id);
CREATE TABLE kontodata (
  user_id TEXT PRIMARY KEY,
  data TEXT NOT NULL DEFAULT '{}',
  oppdatert TEXT NOT NULL
);
CREATE TABLE feillogg (
  nokkel TEXT PRIMARY KEY,
  melding TEXT NOT NULL,
  kilde TEXT, side TEXT, stakk TEXT, nettleser TEXT, versjon TEXT, kontekst TEXT,
  antall INTEGER NOT NULL DEFAULT 1,
  forst TEXT NOT NULL,
  sist TEXT NOT NULL
);
CREATE TABLE vervekoder (
  user_id TEXT PRIMARY KEY,
  kode TEXT NOT NULL UNIQUE
);
CREATE TABLE vervinger (
  vervet TEXT PRIMARY KEY,
  verver TEXT NOT NULL,
  tid TEXT NOT NULL
);
CREATE INDEX vervinger_verver ON vervinger (verver);
CREATE TABLE bors_stat (
  nokkel TEXT PRIMARY KEY,
  q TEXT NOT NULL DEFAULT '', kat TEXT, type TEXT,
  vist INTEGER NOT NULL DEFAULT 0, kjop INTEGER NOT NULL DEFAULT 0, kjopere INTEGER NOT NULL DEFAULT 0,
  meldt INTEGER NOT NULL DEFAULT 0, avgjort INTEGER NOT NULL DEFAULT 0, skjedde INTEGER NOT NULL DEFAULT 0,
  vinnere INTEGER NOT NULL DEFAULT 0,
  oppdatert TEXT NOT NULL
);
CREATE TABLE bors_egne (
  nokkel TEXT PRIMARY KEY,   -- teksten med små bokstaver, så «Hvem» og «hvem» telles sammen
  tekst TEXT NOT NULL,
  type TEXT NOT NULL,
  antall INTEGER NOT NULL DEFAULT 1,
  sist TEXT NOT NULL
);
