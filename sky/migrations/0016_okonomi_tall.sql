-- Økonomien i tall (eier, 16. des 2026). Alt er anonymt: summer per uke, ikke per konto.
-- kr_logg: vorskroner som kom inn i spillet (lek, oppdrag, vert, niva, mellomlegg, selg) eller gikk ut (butikk, avgift),
-- per uke (mandagen, samme som oppdragene).
CREATE TABLE kr_logg (
  uke TEXT NOT NULL,
  hva TEXT NOT NULL,
  kr INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (uke, hva)
);
-- Hvor mange av hver ting butikken har laget, og hvor mange som er solgt tilbake (de forsvinner for godt).
-- «Finnes nå» = laget − brent.
CREATE TABLE vare_tall (
  ting TEXT PRIMARY KEY,
  laget INTEGER NOT NULL DEFAULT 0,
  brent INTEGER NOT NULL DEFAULT 0
);
-- Vertsbonusen: høyst én om dagen
ALTER TABLE vorskroner_dag ADD COLUMN vert INTEGER NOT NULL DEFAULT 0;
