-- Private quizrunder: én runde i Nyhetsrunden-format (JSON) som bare kontoen som eier den kan spille i sitt rom.
-- Innholdet settes inn for hånd og ligger aldri i koden. Raden fjernes når runden er brukt: DELETE FROM nr_privat WHERE id = '...';
CREATE TABLE nr_privat (
  id TEXT PRIMARY KEY,
  konto TEXT NOT NULL,             -- konto-id-en til eieren
  json TEXT NOT NULL,              -- runden: { id, tittel, format, runder, sporsmal }
  utloper TEXT                     -- ISO-tid; etter den vises ikke runden lenger (tom = ingen frist)
);
CREATE INDEX nr_privat_konto ON nr_privat (konto);
