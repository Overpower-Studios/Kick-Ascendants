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


-- ---------------------------------------------------------------------------
-- Doppeltipp (T-101): Erkennung haengt an der AKTION Ascend, nicht an der Taste. Controller-A (T-008) und der
-- Touch-Sprungbutton (T-010) melden nur FlightInput.NotifyActionPressed("Ascend") und bekommen den Doppeltipp damit
-- automatisch. Einzeltipp-Funktion (Sprung/Steigen) wird nicht verzoegert; der Tipp wird nur gezaehlt.
-- ---------------------------------------------------------------------------

local toggleCallbacks: { () -> () } = {}
local lastAscendTap: number? = nil
local started = false

-- Meldet "Aktion gedrueckt" (Flanke). Nur Ascend wird ausgewertet. Zwei Drucke mit Abstand <= DoubleTapWindow loesen
-- ToggleFlight aus; danach zaehlt der naechste Druck wieder als erster Tipp (dreifaches Tippen schaltet nur einmal).
function FlightInput.NotifyActionPressed(action: Action)
	if action ~= "Ascend" then
		return
	end
	-- Kein Doppeltipp, solange ein Textfeld (z. B. Chat) den Fokus hat.
	if UserInputService:GetFocusedTextBox() ~= nil then
		lastAscendTap = nil
		return
	end
	local now = os.clock()
	local previous = lastAscendTap
	if previous ~= nil and now - previous <= InputConfig.DoubleTapWindow then
		lastAscendTap = nil
		for _, callback in table.clone(toggleCallbacks) do
			local ok, err = pcall(callback)
			if not ok then
				warn("FlightInput: ToggleFlight-Rueckruf hat einen Fehler geworfen: " .. tostring(err))
			end
		end
	else
		lastAscendTap = now
	end
end

-- Registriert einen Rueckruf fuer das Ereignis "ToggleFlight" (Doppeltipp). Laeuft synchron im Eingabe-Ereignis.
-- Gibt eine Funktion zurueck, die den Rueckruf entfernt.
function FlightInput.OnToggleFlight(callback: () -> ()): () -> ()
	table.insert(toggleCallbacks, callback)
	return function()
		local index = table.find(toggleCallbacks, callback)
		if index then
			table.remove(toggleCallbacks, index)
		end
	end
end

-- Verbindet die Tastatur-Eingabe (einmalig, laeuft fuer die Lebensdauer des Clients).
function FlightInput.Start()
	if started then
		return
	end
	started = true
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or input.KeyCode ~= InputConfig.Keyboard.Ascend then
			return
		end
		FlightInput.NotifyActionPressed("Ascend")
	end)
end

return FlightInput
