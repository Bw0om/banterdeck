-- Kjernen: kontoer, pynt, Pluss og gjenger. Samme tabeller og kolonner som i den gamle databasen,
-- så funksjonene i src/db.ts gir de samme svarene. Tider er ISO-tekst (UTC), JSON er tekst.
CREATE TABLE brukere (
  id TEXT PRIMARY KEY,
  apple TEXT UNIQUE,            -- Apples faste id for kontoen (sub)
  epost TEXT,
  laget TEXT NOT NULL
);
CREATE TABLE profiler (
  user_id TEXT PRIMARY KEY,
  brukernavn TEXT,
  laget TEXT NOT NULL,
  pynt TEXT NOT NULL DEFAULT '{}',
  kvelder INTEGER NOT NULL DEFAULT 0
);
CREATE UNIQUE INDEX profiler_brukernavn ON profiler (lower(brukernavn)) WHERE brukernavn IS NOT NULL;
CREATE TABLE pynt (
  user_id TEXT NOT NULL,
  id TEXT NOT NULL,
  tid TEXT NOT NULL,
  PRIMARY KEY (user_id, id)
);
CREATE TABLE pluss (
  user_id TEXT PRIMARY KEY,
  til TEXT,
  gratis_brukt INTEGER NOT NULL DEFAULT 0,
  oppdatert TEXT NOT NULL,
  kveldspass INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE gjenger (
  id TEXT PRIMARY KEY,
  navn TEXT NOT NULL,
  eier TEXT NOT NULL,
  kode TEXT NOT NULL UNIQUE,
  laget TEXT NOT NULL,
  lov TEXT NOT NULL DEFAULT '{}',
  lov_versjon INTEGER NOT NULL DEFAULT 0,
  kveld_rom TEXT,
  kveld_start TEXT
);
CREATE INDEX gjenger_eier ON gjenger (eier);
CREATE TABLE gjeng_medlem (
  gjeng_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  laget TEXT NOT NULL,
  PRIMARY KEY (gjeng_id, user_id)
);
CREATE INDEX gjeng_medlem_bruker ON gjeng_medlem (user_id);
CREATE TABLE gjeng_kvelder (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  gjeng_id TEXT NOT NULL,
  rom TEXT NOT NULL,
  dato TEXT NOT NULL,
  data TEXT NOT NULL,
  UNIQUE (gjeng_id, rom)
);
CREATE TABLE gavekoder (
  kode TEXT PRIMARY KEY,
  dager INTEGER NOT NULL,
  maks INTEGER NOT NULL DEFAULT 1,
  brukt INTEGER NOT NULL DEFAULT 0,
  notat TEXT,
  laget TEXT NOT NULL,
  utloper TEXT
);
CREATE TABLE gavekode_bruk (
  kode TEXT NOT NULL,
  user_id TEXT NOT NULL,
  tid TEXT NOT NULL,
  PRIMARY KEY (kode, user_id)
);
-- Telling uten navn: hvor mange rom og leker per dag
CREATE TABLE rom_logg (
  dag TEXT NOT NULL,
  hva TEXT NOT NULL,
  ref TEXT NOT NULL,
  antall INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (dag, hva, ref)
);
CREATE TABLE rom_spilt (
  user_id TEXT PRIMARY KEY,
  tid TEXT NOT NULL
);
