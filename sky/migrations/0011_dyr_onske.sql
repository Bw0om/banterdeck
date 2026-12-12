-- Unikt kjæledyr til dem som har Pluss de to første månedene (eier, 12. des 2026): kontoen sender ett ønske,
-- eieren ser ønskene i admin, dyret tegnes for hånd og legges på kontoen (eid.dyr). «gitt» settes når det er gjort.
CREATE TABLE dyr_onske (
  user_id TEXT PRIMARY KEY,
  tekst TEXT NOT NULL,
  laget TEXT NOT NULL,
  oppdatert TEXT NOT NULL,
  gitt TEXT
);
