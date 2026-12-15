--!strict
-- Client-Einstieg: startet die Client-Systeme.
-- Reihenfolge: MovementState und Boost registrieren ihre Session-Rueckrufe, BEVOR der FlightController die erste Session anlegt.

local Boost = require(script.Movement.Boost)
local FlightCamera = require(script.Camera.FlightCamera)
local FlightController = require(script.Movement.FlightController)
local FlightDebugTools = require(script.Movement.FlightDebugTools)
local MovementState = require(script.Movement.MovementState)

FlightCamera.Start()
MovementState.Start()
Boost.Start()
FlightController.Start()
FlightDebugTools.Start()
