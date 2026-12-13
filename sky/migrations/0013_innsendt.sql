-- Det gjestene sender inn: forslag til kort og leker, og «Noe galt?»-meldinger. Lå før som åpne saker på GitHub.
-- Leses bare av eieren (admin). data er JSON med feltene for typen.
CREATE TABLE innsendt (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  type TEXT NOT NULL,              -- kort | lek | feil
  data TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'ny',   -- ny | tatt | avvist
  laget TEXT NOT NULL
);
CREATE INDEX innsendt_laget ON innsendt (laget);
