--!strict
-- Takt-/Frame-Uhr der Posen (T-107, T-126). Eine einzige PreSimulation-Verbindung (laeuft nur, solange jemand zuhoert).
-- Pro Frame: erst Takt-Rueckrufe (hoechstens einer pro Frame), dann Frame-Rueckrufe. PreSimulation laeuft nach dem Animator-Schritt.
-- PoseRate ist seit T-126 der Effekt-/Abtast-Takt (OnTick), NICHT mehr der Posen-Takt: Posen werden jedes Frame (OnFrame)
-- berechnet und interpoliert.
-- Reihenfolge der Takt-Hoerer: aufsteigend nach AnimationConfig.TickPriority, der Frame-Hoerer: aufsteigend nach
-- AnimationConfig.FramePriority (Presence 0 < States 50 < Debug 75 < PosePlayer 100); bei gleicher Prioritaet nach
-- Anmelde-Reihenfolge. So laeuft erst die Abtastung, dann die Zustandslogik, dann der PosePlayer desselben Frames.
-- Wird spaeter auch von src/client/Vfx/ benutzt (OnTick).

local RunService = game:GetService("RunService")

local AnimationConfig = require(game:GetService("ReplicatedStorage").Shared.Data.AnimationConfig)

local PoseClock = {}

type Entry = { id: number, priority: number, listener: any, active: boolean }

local tickEntries: { Entry } = {}
local frameEntries: { Entry } = {}
-- Schnappschuss zum Iterieren: Abmelden waehrend eines Rueckrufs veraendert die laufende Schleife nicht.
local tickSnapshot: { Entry } = {}
local frameSnapshot: { Entry } = {}
local listenerCount = 0
local nextId = 0
local accumulator = 0
local tickCount = 0
local frameCount = 0
local dispatchSeconds = 0 -- Debug: Rechenzeit aller Takt- und Frame-Rueckrufe (Abtastung, Zustaende, PosePlayer)
local connection: RBXScriptConnection? = nil

local function step(dt: number)
	local startedAt = if AnimationConfig.Debug.Enabled then os.clock() else 0
	frameCount += 1
	accumulator += dt
	local interval = 1 / AnimationConfig.PoseRate
	if accumulator >= interval then
		accumulator -= interval
		if accumulator > interval then
			accumulator = 0 -- Rueckstand verwerfen (Hitch), nie mehrere Takte nachholen
		end
		tickCount += 1
		for _, entry in tickSnapshot do
			if entry.active then
				entry.listener(tickCount)
			end
		end
	end
	for _, entry in frameSnapshot do
		if entry.active then
			entry.listener(dt)
		end
	end
	if startedAt ~= 0 then
		dispatchSeconds += os.clock() - startedAt
	end
end

local function release()
	listenerCount -= 1
	if listenerCount <= 0 then
		listenerCount = 0
		local current = connection
		if current then
			current:Disconnect()
			connection = nil
		end
	end
end

local function acquire()
	listenerCount += 1
	if connection == nil then
		accumulator = 0
		connection = RunService.PreSimulation:Connect(step)
	end
end

local function refreshSnapshots()
	tickSnapshot = table.clone(tickEntries)
	frameSnapshot = table.clone(frameEntries)
end

local function add(registry: { Entry }, listener: any, priority: number): () -> ()
	nextId += 1
	local entry: Entry = { id = nextId, priority = priority, listener = listener, active = true }
	table.insert(registry, entry)
	table.sort(registry, function(a, b)
		if a.priority ~= b.priority then
			return a.priority < b.priority
		end
		return a.id < b.id
	end)
	refreshSnapshots()
	acquire()
	return function()
		if entry.active then
			entry.active = false
			local index = table.find(registry, entry)
			if index then
				table.remove(registry, index)
			end
			refreshSnapshots()
			release()
		end
	end
end

-- Meldet sich fuer jeden Takt an. priority (Standard AnimationConfig.TickPriority.Default): niedrigere Werte laufen im
-- selben Takt zuerst; gleiche Prioritaet = Anmelde-Reihenfolge. Rueckgabe: Funktion zum Abmelden.
function PoseClock.OnTick(listener: (tickCount: number) -> (), priority: number?): () -> ()
	return add(tickEntries, listener, priority or AnimationConfig.TickPriority.Default)
end

-- Meldet sich fuer jeden Frame an (nach den Takt-Rueckrufen desselben Frames). priority (Standard AnimationConfig.FramePriority.Presence):
-- niedrigere Werte laufen im selben Frame zuerst; gleiche Prioritaet = Anmelde-Reihenfolge. Rueckgabe: Funktion zum Abmelden.
function PoseClock.OnFrame(listener: (dt: number) -> (), priority: number?): () -> ()
	return add(frameEntries, listener, priority or AnimationConfig.FramePriority.Presence)
end

-- Anzahl der Frames seit Start der Uhr (Debug: Posen ms pro Frame).
function PoseClock.GetFrameCount(): number
	return frameCount
end

-- Debug: aufsummierte Rechenzeit aller Rueckrufe (nur mit Debug.Enabled): gesamter Posen-Pfad inkl. Abtastung.
function PoseClock.GetDispatchSeconds(): number
	return dispatchSeconds
end

function PoseClock.GetTickCount(): number
	return tickCount
end

-- Debug: Anzahl angemeldeter Rueckrufe (soll nach Respawns nicht wachsen).
function PoseClock.GetListenerCount(): number
	return listenerCount
end

return PoseClock
