--!strict
-- Client-Einstieg: startet die Client-Systeme.

local FlightCamera = require(script.Camera.FlightCamera)
local FlightController = require(script.Movement.FlightController)

FlightCamera.Start()
FlightController.Start()

require(script.UI.CarryOverhead).Start()
