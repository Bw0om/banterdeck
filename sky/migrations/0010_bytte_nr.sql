-- Hvilke nummer av opplagstingene hver side har valgt å legge i byttet: { "gullsofa": [7] }.
-- Tomt = de høyeste numrene går (som før), så du beholder det laveste.
ALTER TABLE bytter ADD COLUMN a_nr TEXT NOT NULL DEFAULT '{}';
ALTER TABLE bytter ADD COLUMN b_nr TEXT NOT NULL DEFAULT '{}';
