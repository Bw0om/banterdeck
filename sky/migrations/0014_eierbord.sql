-- Eierbordet: ønskelista til eieren, og skjermbildene til «Trykk og utbedre»-lappene (innsendt med type utbedre).
-- Bare admin leser og skriver her.
CREATE TABLE onsker (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  tekst TEXT NOT NULL,
  steg TEXT NOT NULL DEFAULT 'ide',        -- ide | planlagt | bygget | ute
  pri TEXT NOT NULL DEFAULT 'middels',     -- hoy | middels | lav
  hvor TEXT NOT NULL DEFAULT '',           -- hvilken del av appen (lek, figuren, etasjen …)
  fra_nr INTEGER,                          -- innsendt.id når ønsket kom fra innboksen
  laget TEXT NOT NULL,
  endret TEXT NOT NULL
);
CREATE INDEX onsker_steg ON onsker (steg);

-- Ett lite skjermbilde (JPEG som data-URL) per lapp. Egen tabell, så innboks-lista holder seg lett.
CREATE TABLE innsendt_bilde (
  id INTEGER PRIMARY KEY,                  -- samme id som i innsendt
  bilde TEXT NOT NULL
);
