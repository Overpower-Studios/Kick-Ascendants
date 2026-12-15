--!strict
-- Einstieg des Kristall-Modus (T-019): koppelt das Kristallfeld an die Match-Phasen.
-- Running: Kristalle an allen Fundorten + Aufsammeln. Alle anderen Phasen: Feld leer, CarriedCrystals = 0.

local MatchService = require(script.Parent.Parent.Match.MatchService)
local CrystalField = require(script.CrystalField)
local DepositService = require(script.DepositService)
local CrystalDrops = require(script.CrystalDrops)

local CrystalMode = {}

local started = false

local function onPhase(phase: MatchService.Phase)
	if phase == "Running" then
		CrystalField.clearAll()
		CrystalField.spawnAll()
		CrystalField.startPickup()
	else
		CrystalField.stopPickup()
		CrystalField.clearAll()
	end
end

function CrystalMode.start()
	if started then
		return
	end
	started = true
	CrystalField.init()
	DepositService.start()
	CrystalDrops.start()
	MatchService.PhaseChanged:Connect(onPhase)
	onPhase(MatchService.getPhase())
end

return CrystalMode
