--!strict
-- Client-Einstieg: startet die Client-Systeme.

local FlightCamera = require(script.Camera.FlightCamera)
local FlightController = require(script.Movement.FlightController)
local FlightDebugTools = require(script.Movement.FlightDebugTools)

FlightCamera.Start()
FlightController.Start()
FlightDebugTools.Start()
