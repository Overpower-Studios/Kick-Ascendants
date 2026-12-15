--!strict
-- Client-Einstieg: startet die Client-Systeme.

local FlightCamera = require(script.Camera.FlightCamera)
local FlightController = require(script.Movement.FlightController)

local DepositPromptVisibility = require(script.UI.DepositPromptVisibility)

FlightCamera.Start()
FlightController.Start()
DepositPromptVisibility.Start()
