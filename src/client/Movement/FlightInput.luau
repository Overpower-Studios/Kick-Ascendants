--!strict
-- Eingabe-Modul fuer den Flug. Liefert einen Bewegungsvektor + Aktionen.
-- Quellen: Tastatur, Gamepad1 (T-008) und Touch (T-009). Es gibt genau EINE aktive Quelle ("Keyboard", "Gamepad" oder "Touch"):
-- * Buttons/Tasten beider Quellen loesen immer direkt aus; ein Druck schaltet die aktive Quelle um.
-- * Die Sticks zaehlen nur, solange das Gamepad aktiv ist. Das Gamepad wird durch einen Button oder einen Stick ueber
--   InputConfig.StickActivation aktiv, die Tastatur durch jeden Tasten-/Maustasten-Druck. Ein liegender, driftender
--   Controller bewegt und dreht damit nichts, solange mit der Tastatur gespielt wird.
-- * Touch wird nur durch einen echten Touch-Beginn aktiv (UserInputType.Touch, auch auf einem Button). Joystick (TouchJoystick)
--   und Kamera-Ziehen zaehlen nur, solange Touch aktiv ist; jede Taste/jeder Button/jeder Stick (ab StickActivation) einer
--   anderen Quelle schaltet um und leert die Touch-Werte. Touch wird nie zu einem Controller-Stick addiert (Tasten addieren
--   wie bisher, da jeder Tastendruck die Quelle ohnehin auf Tastatur stellt).
-- Touch-Buttons (T-010) melden ueber SetTouchAction. Folge-Tasks haengen hier an: sie koennen
-- weitere Quellen in GetMove/IsActionDown ergaenzen, ohne den FlightController anzufassen.

local GuiService = game:GetService("GuiService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local InputConfig = require(game:GetService("ReplicatedStorage").Shared.Data.InputConfig)

local FlightInput = {}

-- Das gelesene Gamepad (T-008: nur der erste Controller).
local GAMEPAD = Enum.UserInputType.Gamepad1

export type Action = "Ascend" | "Descend" | "Boost" | "Dash" | "Brake" | "Turn"
export type Source = "Keyboard" | "Gamepad" | "Touch"

-- Nach Abheben/Landen wird der noch gehaltene zweite Tipp nicht als Steigen/Sprung gewertet, bis die Taste einmal
-- losgelassen wurde (GDD "Doppeltipp-Kollision" Punkt 2/3).
local ascendSuppressed = false

-- Aktive Eingabequelle (siehe Kopf). Startwert: Gamepad nur, wenn zuletzt ein Gamepad benutzt wurde.
local lastInputName = UserInputService:GetLastInputType().Name
local activeSource: Source = if string.find(lastInputName, "^Gamepad") ~= nil
	then "Gamepad"
	elseif lastInputName == "Touch" then "Touch"
	else "Keyboard"
local sourceListeners: { (Source) -> () } = {}
-- Touch-Zustand fuer den Maus-Fallback (T-009): aufliegende Finger und Zeit des letzten Touch-Ereignisses.
local touchesDown = 0
local lastTouchTime = -math.huge

-- Texteingabe (Chat/Textfeld), Roblox-Menue oder Gamepad-Auswahl einer GUI (GuiService.SelectedObject; A/B bedienen dann
-- die GUI) offen: keine Flug-Eingabe (wie FlightCamera).
local function isTextInputActive(): boolean
	if UserInputService:GetFocusedTextBox() ~= nil or GuiService.MenuIsOpen or GuiService.SelectedObject ~= nil then
		return true
	end
	local chatInput = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	return chatInput ~= nil and chatInput.IsFocused
end

-- ---------------------------------------------------------------------------
-- Analogsticks und Trigger (T-008). Stickpositionen kommen aus InputChanged (kein Polling pro GetMove-Aufruf),
-- InputEnded setzt sie auf 0. Radiale Totzone InputConfig.StickDeadzone: darunter 0, darueber unveraendert (kein
-- Umskalieren, halbe Auslenkung = halbes Tempo), Laenge auf 1 begrenzt. Y: oben = positiv (wie Roblox liefert).
-- Trigger (R2/L2) sind analog und werden mit Hysterese (TriggerPressThreshold/TriggerReleaseThreshold) zu "gedrueckt".
-- ---------------------------------------------------------------------------

local moveStick = Vector2.zero
local cameraStick = Vector2.zero
local touchStick = Vector2.zero -- Joystick (T-009): Auslenkung 0..1 (X rechts, Y oben), vom TouchJoystick gesetzt
local touchLook = Vector2.zero -- Kamera-Ziehen (T-009): seit dem letzten ConsumeTouchLook angesammelte Pixel
local touchHeld: { [Action]: boolean } = {} -- Aktions-Buttons (T-010), die gerade gehalten werden
local triggerDown: { [Enum.KeyCode]: boolean } = {}
local hasAnalog: { [Enum.KeyCode]: boolean } = {} -- Trigger hat schon einen Zwischenwert (0 < Z < 1) geliefert

local function isTrigger(code: Enum.KeyCode): boolean
	return code == Enum.KeyCode.ButtonR2 or code == Enum.KeyCode.ButtonL2
end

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

local function resetGamepad()
	resetSticks()
	table.clear(triggerDown)
end

local function setSource(source: Source)
	if activeSource == source then
		return
	end
	activeSource = source
	if source ~= "Touch" then
		-- Quelle verlassen: keine Touch-Werte behalten (der Finger kann noch aufliegen).
		touchStick = Vector2.zero
		touchLook = Vector2.zero
		table.clear(touchHeld)
	end
	for _, listener in table.clone(sourceListeners) do
		local ok, err = pcall(listener, source)
		if not ok then
			warn("FlightInput: Quellen-Rueckruf hat einen Fehler geworfen: " .. tostring(err))
		end
	end
end

-- Aktive Eingabequelle ("Keyboard", "Gamepad" oder "Touch").
function FlightInput.GetActiveSource(): Source
	return activeSource
end

-- Rueckruf bei jedem Wechsel der aktiven Quelle (neue Quelle als Argument). Gibt eine Funktion zurueck, die ihn entfernt.
function FlightInput.OnSourceChanged(callback: (Source) -> ()): () -> ()
	table.insert(sourceListeners, callback)
	return function()
		local index = table.find(sourceListeners, callback)
		if index then
			table.remove(sourceListeners, index)
		end
	end
end

-- Ist ein Maus-Button-Druck nur das Echo eines Touches? Dann darf er Touch nicht verdraengen: Geraet ohne Maus (Handy, Emulator),
-- Finger liegt noch auf oder das letzte Touch-Ereignis ist hoechstens InputConfig.TouchMouseEchoWindow her.
local function isTouchEcho(): boolean
	if activeSource ~= "Touch" then
		return false
	end
	return (UserInputService.TouchEnabled and not UserInputService.MouseEnabled)
		or touchesDown > 0
		or os.clock() - lastTouchTime <= InputConfig.TouchMouseEchoWindow
end

-- Aktion gehalten (Tastatur, Gamepad oder Touch-Button), ohne Text-/Menue-Pruefung und ohne Ascend-Sperre.
local function isActionHeld(action: Action): boolean
	if touchHeld[action] == true or UserInputService:IsKeyDown(InputConfig.Keyboard[action]) then
		return true
	end
	local code = InputConfig.Gamepad[action]
	if isTrigger(code) then
		-- Nur gehalten, solange auch Roblox den Button als unten meldet (die Bremse darf nie haengen bleiben).
		return triggerDown[code] == true and UserInputService:IsGamepadButtonDown(GAMEPAD, code)
	end
	return UserInputService:IsGamepadButtonDown(GAMEPAD, code)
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

-- Ein Touch-Button (T-010) wird gedrueckt (down = true) oder losgelassen. Beim Druck gilt die Aktion als gehalten (IsActionDown,
-- GetMove) und wird wie ein Tastendruck gemeldet (NotifyActionPressed: Doppeltipp, Ausklinken, Schub, Haken, Kehre).
-- Keine eigene Manoever-Logik hier.
function FlightInput.SetTouchAction(action: Action, down: boolean)
	if down then
		if touchHeld[action] == true then
			return
		end
		touchHeld[action] = true -- vor der Meldung: Rueckrufe duerfen IsActionDown lesen
		FlightInput.NotifyActionPressed(action)
	else
		touchHeld[action] = nil
	end
end

-- Alle gehaltenen Touch-Buttons loslassen (Tod, Menue, Fokusverlust, Zustandswechsel).
function FlightInput.ClearTouchActions()
	table.clear(touchHeld)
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

-- Stick nach Totzone, nur bei aktivem Gamepad und ohne offenes Textfeld/Menue.
local function readStick(raw: Vector2): Vector2
	if isTextInputActive() then
		return Vector2.zero
	end
	-- Bei aktiver Tastatur zaehlt ein Stick erst ab der Aktivierungsschwelle (Ruherauschen/Drift).
	if activeSource ~= "Gamepad" and raw.Magnitude < InputConfig.StickActivation then
		return Vector2.zero
	end
	return applyDeadzone(raw)
end

-- Touch-Joystick nach Totzone (gleiche StickDeadzone wie Controller), nur bei aktivem Touch und ohne Textfeld/Menue.
local function readTouchStick(): Vector2
	if activeSource ~= "Touch" or isTextInputActive() then
		return Vector2.zero
	end
	return applyDeadzone(touchStick)
end

-- Der TouchJoystick meldet hier die aktuelle Auslenkung (X rechts, Y oben, Laenge <= 1; Zero = losgelassen).
function FlightInput.SetTouchStick(value: Vector2)
	touchStick = value
end

-- Der TouchJoystick meldet Ziehen in der Kamera-Zone in Pixeln (Delta seit dem letzten Ereignis, Y nach unten positiv).
function FlightInput.AddTouchLook(pixels: Vector2)
	touchLook += pixels
end

-- Holt und leert das angesammelte Kamera-Ziehen (Pixel, Y nach unten positiv). Liefert Zero ohne aktives Touch oder bei
-- offenem Textfeld/Menue; geleert wird immer (kein Nachholen von Altwerten).
function FlightInput.ConsumeTouchLook(): Vector2
	local value = touchLook
	touchLook = Vector2.zero
	if activeSource ~= "Touch" or isTextInputActive() then
		return Vector2.zero
	end
	return value
end

-- Kamera-Stick nach Totzone, Laenge <= 1 (X = rechts, Y = hoch). Null bei Tastatur als Quelle oder offenem Textfeld/Menue.
function FlightInput.GetCameraStick(): Vector2
	return readStick(cameraStick)
end

-- Bewegungsvektor in Kamerarichtung: X = rechts(+)/links(-), Y = hoch(+)/runter(-), Z = vorwaerts(+)/rueckwaerts(-).
-- Tastatur (-1/0/1) und linker Stick bzw. Touch-Joystick (analog, nur bei aktivem Gamepad bzw. Touch) werden addiert und je Achse auf [-1, 1] begrenzt;
-- die Laenge der Planarkomponente wird nicht normiert (macht der Aufrufer). Y kommt nur aus den Tasten/Buttons
-- (Ascend/Descend).
function FlightInput.GetMove(): Vector3
	local keys = InputConfig.Keyboard
	-- Genau eine Stick-Quelle: Touch-Joystick bei aktivem Touch, sonst der Controller-Stick (nur bei aktivem Gamepad).
	local stick = if activeSource == "Touch" then readTouchStick() else readStick(moveStick)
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

-- Aktion, die dieser Druck ausloest (Tastatur oder Gamepad1); nil = nicht belegt/nicht gemeldet. Trigger (R2/L2) laufen
-- nicht hierueber, sondern ueber die Hysterese in InputChanged.
local function pressedAction(input: InputObject): Action?
	local keyboard = InputConfig.Keyboard
	local pad = InputConfig.Gamepad
	local code = input.KeyCode
	local isPad = input.UserInputType == GAMEPAD and not isTrigger(code)
	if code == keyboard.Ascend or (isPad and code == pad.Ascend) then
		return "Ascend"
	elseif code == keyboard.Boost or (isPad and code == pad.Boost) then
		return "Boost"
	elseif code == keyboard.Dash or (isPad and code == pad.Dash) then
		return "Dash"
	elseif code == keyboard.Turn or (isPad and code == pad.Turn) then
		return "Turn"
	end
	return nil
end

-- Aktion eines Triggers (nach Gamepad-Belegung), nil wenn der Trigger nicht belegt ist.
local function triggerAction(code: Enum.KeyCode): Action?
	local pad = InputConfig.Gamepad
	if code == pad.Boost then
		return "Boost"
	elseif code == pad.Dash then
		return "Dash"
	elseif code == pad.Turn then
		return "Turn"
	elseif code == pad.Ascend then
		return "Ascend"
	end
	return nil
end

-- Trigger-Wert (Position.Z, 0..1) mit Hysterese auswerten; meldet nur die steigende Flanke.
local function onTriggerChanged(code: Enum.KeyCode, value: number)
	local wasDown = triggerDown[code] == true
	if not wasDown and value >= InputConfig.TriggerPressThreshold then
		triggerDown[code] = true
		setSource("Gamepad")
		local action = triggerAction(code)
		if action then
			FlightInput.NotifyActionPressed(action)
		end
	elseif wasDown and value <= InputConfig.TriggerReleaseThreshold then
		triggerDown[code] = false
	end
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
		local inputType = input.UserInputType
		if inputType == GAMEPAD then
			-- Jeder Gamepad-Button macht das Gamepad aktiv.
			if isTrigger(input.KeyCode) then
				-- Trigger: Analogwerte laufen ueber die Hysterese in InputChanged. Digitaler Druck (Fallback), wenn der Wert
				-- schon ueber der Press-Schwelle liegt oder dieser Trigger noch nie einen Analogwert geliefert hat
				-- (digitale Controller/Treiber-Mappings).
				if input.Position.Z >= InputConfig.TriggerPressThreshold or not hasAnalog[input.KeyCode] then
					onTriggerChanged(input.KeyCode, 1)
				end
			else
				setSource("Gamepad")
			end
		elseif inputType == Enum.UserInputType.Keyboard then
			setSource("Keyboard")
		elseif string.find(inputType.Name, "^MouseButton") ~= nil then
			-- Manche Geraete/der Emulator melden zum Touch zusaetzlich MouseButton1: das schaltet nicht von Touch weg (T-009).
			if not isTouchEcho() then
				setSource("Keyboard")
			end
		elseif inputType == Enum.UserInputType.Touch then
			touchesDown += 1
			lastTouchTime = os.clock()
			-- Nur ein echter Touch-Beginn macht Touch aktiv (auch auf einem Button), nie Bewegung/Beschleunigungssensor.
			setSource("Touch")
		end
		local action = pressedAction(input)
		if action then
			FlightInput.NotifyActionPressed(action)
		end
	end)
	-- Stick- und Triggerwerte (Gamepad1): Aenderungen kommen als InputChanged, Sticks mit Position.X/Y in [-1, 1].
	-- Ein Stick wird erst ab InputConfig.StickActivation uebernommen, wenn die Tastatur aktiv ist (Ruherauschen).
	UserInputService.InputChanged:Connect(function(input: InputObject, _gameProcessed: boolean)
		if input.UserInputType ~= GAMEPAD then
			return
		end
		local code = input.KeyCode
		local pad = InputConfig.Gamepad
		if code == pad.MoveStick or code == pad.CameraStick then
			-- Rohwert immer speichern; die Aktivierungsschwelle wirkt erst beim Lesen (readStick).
			local position = Vector2.new(input.Position.X, input.Position.Y)
			if activeSource ~= "Gamepad" and position.Magnitude >= InputConfig.StickActivation then
				setSource("Gamepad")
			end
			if code == pad.MoveStick then
				moveStick = position
			else
				cameraStick = position
			end
		elseif isTrigger(code) then
			local value = input.Position.Z
			if value > 0 and value < 1 then
				hasAnalog[code] = true -- dieser Trigger liefert Zwischenwerte (nicht digital)
			end
			onTriggerChanged(code, value)
		end
	end)
	-- Stick losgelassen/abgebrochen: Wert auf 0 (kein veralteter Wert).
	UserInputService.InputEnded:Connect(function(input: InputObject, _gameProcessed: boolean)
		if input.UserInputType == Enum.UserInputType.Touch then
			touchesDown = math.max(touchesDown - 1, 0)
			lastTouchTime = os.clock()
			return
		end
		if input.UserInputType ~= GAMEPAD then
			return
		end
		if input.KeyCode == InputConfig.Gamepad.MoveStick then
			moveStick = Vector2.zero
		elseif input.KeyCode == InputConfig.Gamepad.CameraStick then
			cameraStick = Vector2.zero
		elseif isTrigger(input.KeyCode) then
			triggerDown[input.KeyCode] = false -- Ende gibt den Trigger immer frei (letzter Analogwert kann ueber der Release-Schwelle liegen)
		end
	end)
	-- Kein haengender Stick-/Trigger-Wert nach Controller-Abzug oder Fokusverlust.
	UserInputService.GamepadDisconnected:Connect(function(gamepad: Enum.UserInputType)
		if gamepad == GAMEPAD then
			resetGamepad()
			table.clear(hasAnalog) -- naechster Controller kann digitale Trigger haben (Review T-008 R3-K2)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		resetGamepad()
		touchesDown = 0
		table.clear(touchHeld)
	end)
end

return FlightInput
