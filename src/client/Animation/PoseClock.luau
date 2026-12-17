--!strict
-- Takt-Uhr der Posen (T-107). Eine einzige PreSimulation-Verbindung (laeuft nur, solange jemand zuhoert).
-- Pro Frame: erst Takt-Rueckrufe (hoechstens einer pro Frame), dann Frame-Rueckrufe. So steht fest, dass die Posen
-- im Frame eines Takts neu berechnet UND im selben Frame geschrieben werden. PreSimulation laeuft nach dem Animator-Schritt.
-- Reihenfolge der Takt-Hoerer ist fest: aufsteigend nach Prioritaet (AnimationConfig.TickPriority), bei gleicher Prioritaet
-- nach Anmelde-Reihenfolge. Zustandslogik (setzt im Takt eine Pose) laeuft damit vor dem PosePlayer-Takt desselben Takts.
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
local connection: RBXScriptConnection? = nil

local function step(dt: number)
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

-- Meldet sich fuer jeden Frame an (nach den Takt-Rueckrufen desselben Frames, Reihenfolge = Anmeldung). Rueckgabe: Funktion zum Abmelden.
function PoseClock.OnFrame(listener: (dt: number) -> ()): () -> ()
	return add(frameEntries, listener, AnimationConfig.TickPriority.Default)
end

function PoseClock.GetTickCount(): number
	return tickCount
end

-- Debug: Anzahl angemeldeter Rueckrufe (soll nach Respawns nicht wachsen).
function PoseClock.GetListenerCount(): number
	return listenerCount
end

return PoseClock
