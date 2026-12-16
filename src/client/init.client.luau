--!strict
-- Client-Einstieg: startet die Client-Systeme.
-- Reihenfolge: MovementState, Boost und TouchButtons registrieren ihre Session-Rueckrufe, BEVOR der FlightController die erste Session anlegt.

local Boost = require(script.Movement.Boost)
local BrakeAndTurn = require(script.Movement.BrakeAndTurn)
local Dash = require(script.Movement.Dash)
local FlightCamera = require(script.Camera.FlightCamera)
local FlightController = require(script.Movement.FlightController)
local FlightDebugTools = require(script.Movement.FlightDebugTools)
local MovementState = require(script.Movement.MovementState)
local TouchButtons = require(script.Movement.TouchButtons)
local TouchJoystick = require(script.Movement.TouchJoystick)

FlightCamera.Start()
MovementState.Start()
Boost.Start()
BrakeAndTurn.Start()
Dash.Start()
require(script.Movement.FlightEffects).Start() -- T-013: Flug-Effekte (eigene Zeile, kein Top-Level-Require, wegen Merge-Naehe)
TouchButtons.Start()
FlightController.Start()
FlightDebugTools.Start()
TouchJoystick.Start()
