-- Auksjon på Markedet (eier, 16. des 2026, «slik som på WoW»). En annonse er enten fast pris (start IS NULL) eller en
-- auksjon: startbud (start), høyeste bud og hvem som byr (bud, byder – budet er trukket fra byderens saldo), når den
-- slutter (slutt) og depositumet selgeren betalte (kommer tilbake ved salg). pris = «kjøp nå» (0 = ingen), og
-- salgsprisen når auksjonen er solgt. sett_byder = 0 når vinneren ikke har fått beskjed ennå.
ALTER TABLE marked ADD COLUMN start INTEGER;
ALTER TABLE marked ADD COLUMN bud INTEGER;
ALTER TABLE marked ADD COLUMN byder TEXT;
ALTER TABLE marked ADD COLUMN slutt TEXT;
ALTER TABLE marked ADD COLUMN depositum INTEGER NOT NULL DEFAULT 0;
CREATE INDEX marked_slutt ON marked (status, slutt);
CREATE INDEX marked_byder ON marked (byder, status);
