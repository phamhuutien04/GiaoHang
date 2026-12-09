-- Run once in the selected ShipMatch_AI database (ghdnt for the current Laragon setup).
ALTER TABLE addresses ADD COLUMN note VARCHAR(500) NULL AFTER city;
