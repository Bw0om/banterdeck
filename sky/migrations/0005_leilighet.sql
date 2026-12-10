-- Leiligheten til hver konto: det den eier (møbler, klær, dansetrinn, dyr, romstørrelse), vorskronene og selve rommet.
-- «pid» er adressen andre besøker den med, så konto-id-en aldri sendes til andre.
CREATE TABLE leilighet (
  user_id TEXT PRIMARY KEY,
  pid TEXT NOT NULL UNIQUE,
  saldo INTEGER NOT NULL DEFAULT 0,
  eid TEXT NOT NULL,
  data TEXT,
  versjon INTEGER NOT NULL DEFAULT 0,
  besok INTEGER NOT NULL DEFAULT 0,
  liker INTEGER NOT NULL DEFAULT 0,
  laget TEXT NOT NULL,
  oppdatert TEXT NOT NULL
);
CREATE INDEX leilighet_mest_besokt ON leilighet (besok);
-- Ett besøk per gjest per leilighet per dag teller, så tallet er ekte og ikke kan trykkes opp
CREATE TABLE leilighet_besok (
  eier TEXT NOT NULL,
  gjest TEXT NOT NULL,
  dag TEXT NOT NULL,
  PRIMARY KEY (eier, gjest, dag)
);
CREATE TABLE leilighet_liker (
  eier TEXT NOT NULL,
  gjest TEXT NOT NULL,
  tid TEXT NOT NULL,
  PRIMARY KEY (eier, gjest)
);
-- Vorskroner tjent per dag (taket per dag håndheves her)
CREATE TABLE vorskroner_dag (
  user_id TEXT NOT NULL,
  dag TEXT NOT NULL,
  tjent INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, dag)
);
