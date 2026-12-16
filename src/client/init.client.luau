--!strict
-- Client-Einstieg: startet die Client-Systeme.
-- Reihenfolge: MovementState und Boost registrieren ihre Session-Rueckrufe, BEVOR der FlightController die erste Session anlegt.

local Boost = require(script.Movement.Boost)
local BrakeAndTurn = require(script.Movement.BrakeAndTurn)
local Dash = require(script.Movement.Dash)
local FlightCamera = require(script.Camera.FlightCamera)
local FlightController = require(script.Movement.FlightController)
local Minimap = require(script.UI.Minimap)
local FlightDebugTools = require(script.Movement.FlightDebugTools)
local MovementState = require(script.Movement.MovementState)

local DepositPromptVisibility = require(script.UI.DepositPromptVisibility)

FlightCamera.Start()
MovementState.Start()
Boost.Start()
BrakeAndTurn.Start()
Dash.Start()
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
