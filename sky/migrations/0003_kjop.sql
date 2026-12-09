-- Kjøp gjennom Apple (ett kjøp gir Pluss bare én gang), og telling av hva som spilles – uten navn.
CREATE TABLE betalinger (
  ref TEXT PRIMARY KEY,
  user_id TEXT,
  produkt TEXT NOT NULL,
  belop_ore INTEGER NOT NULL,
  status TEXT NOT NULL DEFAULT 'startet',
  laget TEXT NOT NULL,
  fullfort TEXT,
  kvittering_sendt TEXT,
  refundert TEXT
);
CREATE INDEX betalinger_bruker ON betalinger (user_id);
CREATE TABLE spilt (
  dag TEXT NOT NULL,
  type TEXT NOT NULL,
  ref TEXT NOT NULL,
  antall INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (dag, type, ref)
);
