-- Venner, gaver og bytte mellom kontoer. Alt går på konto-id her inne; telefonene ser bare «pid» (leilighetens adresse).
-- En venneforespørsel er én rad: a spurte b. status 0 = venter på svar, 1 = venner.
CREATE TABLE venner (
  a TEXT NOT NULL,
  b TEXT NOT NULL,
  status INTEGER NOT NULL DEFAULT 0,
  laget TEXT NOT NULL,
  PRIMARY KEY (a, b)
);
CREATE INDEX venner_b ON venner (b);
-- En gave er alt flyttet når raden skrives; «sett» sier bare om mottakeren har fått beskjeden
CREATE TABLE gaver (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  fra TEXT NOT NULL,
  til TEXT NOT NULL,
  ting TEXT NOT NULL,
  laget TEXT NOT NULL,
  sett INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX gaver_til ON gaver (til, sett);
-- Et bytte: begge legger inn ting fra Sekken, og ingenting flyttes før begge har godtatt.
-- status 0 = åpent, 1 = gjennomført, 2 = avbrutt
CREATE TABLE bytter (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  a TEXT NOT NULL,
  b TEXT NOT NULL,
  a_ting TEXT NOT NULL DEFAULT '{}',
  b_ting TEXT NOT NULL DEFAULT '{}',
  a_ok INTEGER NOT NULL DEFAULT 0,
  b_ok INTEGER NOT NULL DEFAULT 0,
  status INTEGER NOT NULL DEFAULT 0,
  oppdatert TEXT NOT NULL
);
CREATE INDEX bytter_a ON bytter (a, status);
CREATE INDEX bytter_b ON bytter (b, status);
