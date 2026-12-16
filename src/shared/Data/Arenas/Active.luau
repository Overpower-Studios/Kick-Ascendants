--!strict
-- Aktives Arena-Layout. Alle Verbraucher (ArenaBuilder, MatchService, CrystalDrops, CrystalHud, Minimap)
-- lesen nur hier. Zurück zur Testarena: require auf TestArena umstellen.

local ArenaLayout = require(script.Parent.ArenaLayout)
local Crosswind = require(script.Parent.Crosswind)

local active: ArenaLayout.ArenaLayout = Crosswind

return active
