-- Gratis Pluss-kveld (eier, 20. des 2026): når en konto som har brukt gratiskvelden slettes, huskes det – så en ny konto
-- med samme Apple-ID ikke får en ny. Bare et fingeravtrykk (SHA-256) av Apples id lagres: det kan ikke leses tilbake,
-- og ingenting annet om kontoen blir igjen. mnd = måneden kontoen ble slettet.
CREATE TABLE gratis_husk (
  hash TEXT PRIMARY KEY,
  mnd TEXT NOT NULL
);
