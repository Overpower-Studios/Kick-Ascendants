--!strict
-- Eingabe-Modul fuer den Flug. Liefert einen Bewegungsvektor + Aktionen.
-- Folge-Tasks (Controller, Touch, Schub, Haken, ...) haengen hier an: sie koennen
-- weitere Quellen in GetMove/IsActionDown ergaenzen, ohne den FlightController anzufassen.

local GuiService = game:GetService("GuiService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local InputConfig = require(game:GetService("ReplicatedStorage").Shared.Data.InputConfig)

local FlightInput = {}

export type Action = "Ascend" | "Descend" | "Boost" | "Dash" | "Brake" | "Turn"

-- Nach Abheben/Landen wird der noch gehaltene zweite Tipp nicht als Steigen/Sprung gewertet, bis die Taste einmal
-- losgelassen wurde (GDD "Doppeltipp-Kollision" Punkt 2/3).
local ascendSuppressed = false

-- Texteingabe (Chat/Textfeld) oder Roblox-Menue offen: keine Flug-Eingabe (wie FlightCamera).
local function isTextInputActive(): boolean
	if UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen then
		return true
	end
	local chatInput = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	return chatInput ~= nil and chatInput.IsFocused
end

local function isDown(keyCode: Enum.KeyCode): boolean
	if isTextInputActive() then
		return false
	end
	if ascendSuppressed and keyCode == InputConfig.Keyboard.Ascend then
		if UserInputService:IsKeyDown(keyCode) then
			return false
		end
		ascendSuppressed = false
	end
	return UserInputService:IsKeyDown(keyCode)
end

-- Ascend zaehlt erst nach dem naechsten Loslassen wieder als gedrueckt (Steigen/Sprung). Aufruf nach dem Doppeltipp.
function FlightInput.SuppressAscendUntilRelease()
	ascendSuppressed = true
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
local pressHandlers: { () -> boolean } = {}
local lastAscendTap: number? = nil
local started = false

-- Registriert einen Rueckruf fuer JEDEN neuen Druck der Aktion Ascend (vor der Doppeltipp-Auswertung, synchron im
-- Eingabe-Ereignis). Gibt der Rueckruf true zurueck, ist der Druck verbraucht: er zaehlt nicht fuer den Doppeltipp und
-- der Doppeltipp-Zaehler wird zurueckgesetzt. Gibt eine Funktion zurueck, die den Rueckruf entfernt.
function FlightInput.OnAscendPressed(handler: () -> boolean): () -> ()
	table.insert(pressHandlers, handler)
	return function()
		local index = table.find(pressHandlers, handler)
		if index then
			table.remove(pressHandlers, index)
		end
	end
end

-- Registriert einen Rueckruf fuer jeden neuen Druck einer Aktion AUSSER Ascend (z. B. "Boost", T-004; Ascend hat die
-- Doppeltipp-Logik, siehe OnAscendPressed/OnToggleFlight). Laeuft synchron im Eingabe-Ereignis; kein Druck bei offenem
-- Textfeld/Menue. Gibt eine Funktion zurueck, die den Rueckruf entfernt.
local actionHandlers: { [Action]: { () -> () } } = {}
function FlightInput.OnActionPressed(action: Action, callback: () -> ()): () -> ()
	local list: { () -> () } = actionHandlers[action] or {}
	actionHandlers[action] = list
	table.insert(list, callback)
	return function()
		local index = table.find(list, callback)
		if index then
			table.remove(list, index)
		end
	end
end

-- Meldet "Aktion gedrueckt" (Flanke). Ascend: Zwei Drucke mit Abstand <= DoubleTapWindow loesen
-- ToggleFlight aus; danach zaehlt der naechste Druck wieder als erster Tipp (dreifaches Tippen schaltet nur einmal).
-- Alle anderen Aktionen gehen an die Rueckrufe aus OnActionPressed.
function FlightInput.NotifyActionPressed(action: Action)
	if action ~= "Ascend" then
		local list = actionHandlers[action]
		if list == nil or isTextInputActive() then
			return
		end
		for _, callback in table.clone(list) do
			local ok, err = pcall(callback)
			if not ok then
				warn("FlightInput: Aktions-Rueckruf (" .. action .. ") hat einen Fehler geworfen: " .. tostring(err))
			end
		end
		return
	end
	-- Kein Doppeltipp, solange ein Textfeld (z. B. Chat) den Fokus hat.
	if isTextInputActive() then
		lastAscendTap = nil
		return
	end
	-- Zustands-Module (T-102: Segelabstieg) koennen den Druck vor der Doppeltipp-Logik verbrauchen. Ein verbrauchter
	-- Druck ist weder erster noch zweiter Tipp; die Erkennung startet danach neu.
	for _, handler in table.clone(pressHandlers) do
		local ok, consumed = pcall(handler)
		if not ok then
			warn("FlightInput: Ascend-Rueckruf hat einen Fehler geworfen: " .. tostring(consumed))
		elseif consumed then
			lastAscendTap = nil
			return
		end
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
	-- gameProcessed wird bewusst ignoriert: der Standard-Keyboard-Controller (PlayerModule) kann die Leertaste sonst
	-- als verarbeitet melden und den Doppeltipp still verschlucken. Chat/Menue-Fokus prueft isTextInputActive.
	UserInputService.InputBegan:Connect(function(input: InputObject, _gameProcessed: boolean)
		if input.KeyCode == InputConfig.Keyboard.Ascend then
			FlightInput.NotifyActionPressed("Ascend")
		elseif input.KeyCode == InputConfig.Keyboard.Boost then
			FlightInput.NotifyActionPressed("Boost")
		elseif input.KeyCode == InputConfig.Keyboard.Dash then
			FlightInput.NotifyActionPressed("Dash")
		elseif input.KeyCode == InputConfig.Keyboard.Turn then
			FlightInput.NotifyActionPressed("Turn")
		end
	end)
end

return FlightInput
