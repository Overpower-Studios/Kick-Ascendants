--!strict
-- Aktives Arena-Layout. Alle Verbraucher (ArenaBuilder, MatchService, CrystalDrops, CrystalHud, Minimap)
-- lesen nur hier. Karte wählen: in der `require`-Zeile unten und in `active` dasselbe Layout eintragen
-- (Crosswind = Kreuzwind, Ringwall = Ringmauer, TestArena = Testarena), z. B.:
--   local Ringwall = require(script.Parent.Ringwall)
--   local active: ArenaLayout.ArenaLayout = Ringwall
-- Committet wird Crosswind (Standardkarte, M18).

local ArenaLayout = require(script.Parent.ArenaLayout)
local Crosswind = require(script.Parent.Crosswind)

local active: ArenaLayout.ArenaLayout = Crosswind

return active
