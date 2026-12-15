--!strict
-- Client-Einstieg: startet die Client-Systeme.

local FlightCamera = require(script.Camera.FlightCamera)
local FlightController = require(script.Movement.FlightController)
local Minimap = require(script.UI.Minimap)

FlightCamera.Start()
FlightController.Start()
Minimap.Start()
