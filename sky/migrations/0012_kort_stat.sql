-- Telling uten navn: hvor ofte hvert kort i kortlekene er vist, og hvor ofte verten hoppet over det.
-- Teksten lagres uten navnene til dem som spilte.
CREATE TABLE kort_stat (
  lek TEXT NOT NULL,
  tekst TEXT NOT NULL,
  vist INTEGER NOT NULL DEFAULT 0,
  hoppet INTEGER NOT NULL DEFAULT 0,
  sist TEXT NOT NULL,
  PRIMARY KEY (lek, tekst)
);
