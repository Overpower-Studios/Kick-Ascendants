--!strict
-- Client-Einstieg: startet die Client-Systeme.
-- Reihenfolge: MovementState registriert seinen Session-Rueckruf, BEVOR der FlightController die erste Session anlegt.

local FlightCamera = require(script.Camera.FlightCamera)
local FlightController = require(script.Movement.FlightController)
local Minimap = require(script.UI.Minimap)
local FlightDebugTools = require(script.Movement.FlightDebugTools)
local MovementState = require(script.Movement.MovementState)

local DepositPromptVisibility = require(script.UI.DepositPromptVisibility)

FlightCamera.Start()
MovementState.Start()
FlightController.Start()
require(script.UI.CarryOverhead).Start()
require(script.UI.CrystalHud).Start()
require(script.UI.BoostEnergyBar).Start()
require(script.UI.HealthBar).Start()
require(script.UI.Scoreboard).Start()
require(script.UI.ResultScreen).Start()
Minimap.Start()
DepositPromptVisibility.Start()
FlightDebugTools.Start()
