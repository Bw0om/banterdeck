-- Det kontoen har gjort i festene: grunnlaget for nivå, merker, titler og dansetrinn som låses opp.
-- Telles av serveren når leker og kvelder er over (aldri av telefonen). Kvelder ligger alt i profiler.kvelder.
CREATE TABLE fremgang (
  user_id TEXT PRIMARY KEY,
  leker INTEGER NOT NULL DEFAULT 0,          -- leker med minst tre spillere og minst et minutt
  seire INTEGER NOT NULL DEFAULT 0,          -- førsteplasser i slike leker (ikke når verten kåret vinneren selv)
  rad INTEGER NOT NULL DEFAULT 0,            -- seire på rad akkurat nå
  rad_best INTEGER NOT NULL DEFAULT 0,
  skaal INTEGER NOT NULL DEFAULT 0,          -- seire i Skålsprinten
  quiz INTEGER NOT NULL DEFAULT 0,           -- seire i Kategorikongen
  vert INTEGER NOT NULL DEFAULT 0,           -- kvelder som vert
  maks_gjester INTEGER NOT NULL DEFAULT 0,   -- flest spillere i en kveld du var vert for
  bytter INTEGER NOT NULL DEFAULT 0
);
