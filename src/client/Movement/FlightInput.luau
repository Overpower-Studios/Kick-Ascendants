--!strict
-- Eingabe-Modul fuer den Flug. Liefert einen Bewegungsvektor + Aktionen.
-- Folge-Tasks (Controller, Touch, Schub, Haken, ...) haengen hier an: sie koennen
-- weitere Quellen in GetMove/IsActionDown ergaenzen, ohne den FlightController anzufassen.

local UserInputService = game:GetService("UserInputService")

local InputConfig = require(game:GetService("ReplicatedStorage").Shared.Data.InputConfig)

local FlightInput = {}

export type Action = "Ascend" | "Descend" | "Boost" | "Dash" | "Brake" | "Turn"

local function isDown(keyCode: Enum.KeyCode): boolean
	-- Keine Flug-Eingabe, solange ein Textfeld (z. B. Chat) den Fokus hat.
	if UserInputService:GetFocusedTextBox() ~= nil then
		return false
	end
	return UserInputService:IsKeyDown(keyCode)
end

local function axis(positive: Enum.KeyCode, negative: Enum.KeyCode): number
	local value = 0
	if isDown(positive) then
		value += 1
	end
	if isDown(negative) then
		value -= 1
	end
	return value
end

-- Bewegungsvektor in Kamerarichtung: X = rechts(+)/links(-), Y = hoch(+)/runter(-), Z = vorwaerts(+)/rueckwaerts(-).
-- Komponenten liegen in [-1, 1]; die Laenge wird nicht normiert (macht der Aufrufer).
function FlightInput.GetMove(): Vector3
	local keys = InputConfig.Keyboard
	return Vector3.new(
		axis(keys.MoveRight, keys.MoveLeft),
		axis(keys.Ascend, keys.Descend),
		axis(keys.MoveForward, keys.MoveBackward)
	)
end

-- Ist die Aktion (Taste) gerade gedrueckt? Fuer Folge-Tasks (Schub, Haken, ...).
function FlightInput.IsActionDown(action: Action): boolean
	return isDown(InputConfig.Keyboard[action])
end

return FlightInput
