-- Økonomi: vorskroner i bytte (med avgift og tak per dag) og nummererte opplag av de sjeldneste tingene.
-- Kronene hver side legger i byttet. Ingenting flyttes før begge har godtatt.
ALTER TABLE bytter ADD COLUMN a_kr INTEGER NOT NULL DEFAULT 0;
ALTER TABLE bytter ADD COLUMN b_kr INTEGER NOT NULL DEFAULT 0;
-- Hvor mye en konto har sendt fra seg i bytter per dag (taket står i KRONER.bytte)
CREATE TABLE kroner_sendt (
  user_id TEXT NOT NULL,
  dag TEXT NOT NULL,
  sum INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, dag)
);
-- Ett eksemplar av en opplagsting: nummeret lages én gang og følger tingen når den byttes eller gis bort.
CREATE TABLE opplag (
  ting TEXT NOT NULL,
  nr INTEGER NOT NULL,
  eier TEXT NOT NULL,
  laget TEXT NOT NULL,
  PRIMARY KEY (ting, nr)
);
CREATE INDEX opplag_eier ON opplag (eier);
