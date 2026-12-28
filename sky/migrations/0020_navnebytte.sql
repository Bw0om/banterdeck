-- Brukernavnet kan byttes høyst én gang i uka: tidspunktet for siste bytte huskes på profilen.
-- Første valg av navn teller ikke som et bytte.
ALTER TABLE profiler ADD COLUMN navn_byttet TEXT;
