--!strict
-- Takt-Uhr der Posen (T-107). Eine einzige PreSimulation-Verbindung (laeuft nur, solange jemand zuhoert).
-- Pro Frame: erst Takt-Rueckrufe (hoechstens einer pro Frame), dann Frame-Rueckrufe. So steht fest, dass die Posen
-- im Frame eines Takts neu berechnet UND im selben Frame geschrieben werden. PreSimulation laeuft nach dem Animator-Schritt.
-- Wird spaeter auch von src/client/Vfx/ benutzt (OnTick).

local RunService = game:GetService("RunService")

local AnimationConfig = require(game:GetService("ReplicatedStorage").Shared.Data.AnimationConfig)

local PoseClock = {}

local tickListeners: { [number]: (tickCount: number) -> () } = {}
local frameListeners: { [number]: (dt: number) -> () } = {}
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
		for _, listener in tickListeners do
			listener(tickCount)
		end
	end
	for _, listener in frameListeners do
		listener(dt)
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

local function add(registry: { [number]: any }, listener: any): () -> ()
	nextId += 1
	local id = nextId
	registry[id] = listener
	acquire()
	local active = true
	return function()
		if active then
			active = false
			registry[id] = nil
			release()
		end
	end
end

-- Meldet sich fuer jeden Takt an. Rueckgabe: Funktion zum Abmelden.
function PoseClock.OnTick(listener: (tickCount: number) -> ()): () -> ()
	return add(tickListeners, listener)
end

-- Meldet sich fuer jeden Frame an (nach den Takt-Rueckrufen desselben Frames). Rueckgabe: Funktion zum Abmelden.
function PoseClock.OnFrame(listener: (dt: number) -> ()): () -> ()
	return add(frameListeners, listener)
end

function PoseClock.GetTickCount(): number
	return tickCount
end

-- Debug: Anzahl angemeldeter Rueckrufe (soll nach Respawns nicht wachsen).
function PoseClock.GetListenerCount(): number
	return listenerCount
end

return PoseClock
