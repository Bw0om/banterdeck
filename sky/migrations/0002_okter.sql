-- Innlogginger: telefonen har en hemmelig nøkkel, databasen har bare fingeravtrykket (SHA-256) av den.
CREATE TABLE okter (
  hash TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  laget TEXT NOT NULL,
  sist TEXT NOT NULL
);
CREATE INDEX okter_bruker ON okter (user_id);
