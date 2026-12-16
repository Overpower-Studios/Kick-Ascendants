--!strict
-- Eingabe-Modul fuer den Flug. Liefert einen Bewegungsvektor + Aktionen.
-- Quellen: Tastatur und Gamepad1 (T-008), beide immer aktiv und addiert (kein Umschalter beim Geraetewechsel).
-- Folge-Tasks (Touch, T-010, ...) haengen hier an: sie koennen
-- weitere Quellen in GetMove/IsActionDown ergaenzen, ohne den FlightController anzufassen.

local GuiService = game:GetService("GuiService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local InputConfig = require(game:GetService("ReplicatedStorage").Shared.Data.InputConfig)

local FlightInput = {}

-- Das gelesene Gamepad (T-008: nur der erste Controller).
local GAMEPAD = Enum.UserInputType.Gamepad1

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

-- Aktion gehalten (Tastatur oder Gamepad), ohne Text-/Menue-Pruefung und ohne Ascend-Sperre.
local function isActionHeld(action: Action): boolean
	return UserInputService:IsKeyDown(InputConfig.Keyboard[action])
		or UserInputService:IsGamepadButtonDown(GAMEPAD, InputConfig.Gamepad[action])
end

local function isDown(action: Action): boolean
	if isTextInputActive() then
		return false
	end
	local held = isActionHeld(action)
	if ascendSuppressed and action == "Ascend" then
		if held then
			return false
		end
		ascendSuppressed = false
	end
	return held
end

-- Ascend zaehlt erst nach dem naechsten Loslassen wieder als gedrueckt (Steigen/Sprung). Aufruf nach dem Doppeltipp.
function FlightInput.SuppressAscendUntilRelease()
	ascendSuppressed = true
end

local function keyAxis(positive: Enum.KeyCode, negative: Enum.KeyCode): number
	if isTextInputActive() then
		return 0
	end
	local value = 0
	if UserInputService:IsKeyDown(positive) then
		value += 1
	end
	if UserInputService:IsKeyDown(negative) then
		value -= 1
	end
	return value
end

local function actionAxis(positive: Action, negative: Action): number
	local value = 0
	if isDown(positive) then
		value += 1
	end
	if isDown(negative) then
		value -= 1
	end
	return value
end

-- ---------------------------------------------------------------------------
-- Analogsticks (T-008). Position kommt aus InputChanged (kein Polling pro GetMove-Aufruf). Radiale Totzone
-- InputConfig.StickDeadzone: darunter 0, darueber unveraendert (kein Umskalieren, halbe Auslenkung = halbes
-- Tempo), Laenge auf 1 begrenzt. Y: oben = positiv (wie Roblox liefert).
-- ---------------------------------------------------------------------------

local moveStick = Vector2.zero
local cameraStick = Vector2.zero

local function applyDeadzone(raw: Vector2): Vector2
	local length = raw.Magnitude
	if length < InputConfig.StickDeadzone then
		return Vector2.zero
	end
	if length > 1 then
		return raw / length
	end
	return raw
end

local function resetSticks()
	moveStick = Vector2.zero
	cameraStick = Vector2.zero
end

-- Kamera-Stick nach Totzone, Laenge <= 1 (X = rechts, Y = hoch). Null bei offenem Textfeld/Menue.
function FlightInput.GetCameraStick(): Vector2
	if isTextInputActive() then
		return Vector2.zero
	end
	return applyDeadzone(cameraStick)
end

-- Bewegungsvektor in Kamerarichtung: X = rechts(+)/links(-), Y = hoch(+)/runter(-), Z = vorwaerts(+)/rueckwaerts(-).
-- Tastatur (-1/0/1) und linker Stick (analog) werden addiert und je Achse auf [-1, 1] begrenzt; die Laenge der
-- Planarkomponente wird nicht normiert (macht der Aufrufer). Y kommt nur aus den Tasten/Buttons (Ascend/Descend).
function FlightInput.GetMove(): Vector3
	local keys = InputConfig.Keyboard
	local stick = if isTextInputActive() then Vector2.zero else applyDeadzone(moveStick)
	return Vector3.new(
		math.clamp(keyAxis(keys.MoveRight, keys.MoveLeft) + stick.X, -1, 1),
		actionAxis("Ascend", "Descend"),
		math.clamp(keyAxis(keys.MoveForward, keys.MoveBackward) + stick.Y, -1, 1)
	)
end

-- Ist die Aktion (Taste/Button) gerade gedrueckt? Fuer Folge-Tasks (Schub, Haken, ...).
function FlightInput.IsActionDown(action: Action): boolean
	return isDown(action)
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

-- Aktion, die dieser Tastendruck ausloest (Tastatur oder Gamepad1); nil = nicht belegt/nicht gemeldet.
local function pressedAction(input: InputObject): Action?
	local keyboard = InputConfig.Keyboard
	local pad = InputConfig.Gamepad
	local code = input.KeyCode
	if code == keyboard.Ascend or (input.UserInputType == GAMEPAD and code == pad.Ascend) then
		return "Ascend"
	elseif code == keyboard.Boost or (input.UserInputType == GAMEPAD and code == pad.Boost) then
		return "Boost"
	elseif code == keyboard.Dash or (input.UserInputType == GAMEPAD and code == pad.Dash) then
		return "Dash"
	elseif code == keyboard.Turn or (input.UserInputType == GAMEPAD and code == pad.Turn) then
		return "Turn"
	end
	return nil
end

-- Verbindet Tastatur und Gamepad (einmalig, laeuft fuer die Lebensdauer des Clients).
function FlightInput.Start()
	if started then
		return
	end
	started = true
	-- gameProcessed wird bewusst ignoriert: der Standard-Keyboard-Controller (PlayerModule) kann die Leertaste sonst
	-- als verarbeitet melden und den Doppeltipp still verschlucken. Chat/Menue-Fokus prueft isTextInputActive.
	UserInputService.InputBegan:Connect(function(input: InputObject, _gameProcessed: boolean)
		local action = pressedAction(input)
		if action then
			FlightInput.NotifyActionPressed(action)
		end
	end)
	-- Stickpositionen (Gamepad1): Aenderungen kommen als InputChanged mit Position.X/Y in [-1, 1].
	UserInputService.InputChanged:Connect(function(input: InputObject, _gameProcessed: boolean)
		if input.UserInputType ~= GAMEPAD then
			return
		end
		if input.KeyCode == InputConfig.Gamepad.MoveStick then
			moveStick = Vector2.new(input.Position.X, input.Position.Y)
		elseif input.KeyCode == InputConfig.Gamepad.CameraStick then
			cameraStick = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	-- Kein haengender Stick-Wert nach Controller-Abzug oder Fokusverlust.
	UserInputService.GamepadDisconnected:Connect(function(gamepad: Enum.UserInputType)
		if gamepad == GAMEPAD then
			resetSticks()
		end
	end)
	UserInputService.WindowFocusReleased:Connect(resetSticks)
end

return FlightInput
