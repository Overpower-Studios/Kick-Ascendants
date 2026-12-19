--!strict
-- Bewegungs-Signale (T-108): der Kanal, ueber den jeder Client den Bewegungszustand und die Manoever aller Charaktere kennt.
-- Er zog aus FlightEffects (T-013) hierher um und ist erweitert. Es gibt genau EINEN Weg, keine zweite Leitung:
--   1. der eigene Client meldet Zustandswechsel/Manoever ueber das Remote MovementFxState (rein kosmetisch),
--   2. der Server prueft und setzt Attribute am Character (MovementFxService; Namen in FlightConfig.Attributes),
--   3. jeder Client liest diese Attribute fuer FREMDE Charaktere (auch bei Spaetbeitritt/Streaming/Respawn).
-- Der eigene Charakter nutzt KEINE Netz-Daten: er reagiert lokal und sofort (MovementState, LocalPlayer-Attribute, Emit).
--
-- Arten (FlightConfig.Effects.Net): Zustaende (Ground/Flight/Descent/DescentDive/DescentSlow, genau einer aktiv),
-- Schalter (Boost, Brake; an/aus), Ereignisse (Dash, Takeoff, Fold, Release, Catch, Land, Turn; einmalig, mit Zeitstempel).
-- Dash ist beides: Ereignis beim Start und fuer FlightConfig.Dash.Duration ein Schalter. Dazu die NUR lokale Art Teleport
-- (Server-Versetzung/Korrektur, T-012): Folge-Tasks beenden darauf laufende Manoever-Posen und Effekte.
--
-- API:
--   Observe(callback(character, kind, active, payload?)) -> abmelden. Meldet jeden Wechsel (auch eigener Charakter).
--     Ereignisse kommen als (kind, true, payload). Ein neuer Beobachter bekommt den aktuellen Stand aller aktiven
--     Zustaende/Schalter sofort nachgespielt (keine alten Ereignisse). Ein Fehler in einem Beobachter bricht weder das
--     Melden noch andere Beobachter ab (jeder laeuft in eigenem task.spawn).
--     Beobachter duerfen NICHT yielden: nach dem ersten Yield ist die Reihenfolge der Meldungen nicht mehr garantiert
--     (laengere Arbeit in einen eigenen task.spawn auslagern).
--   IsActive(character, kind): Zustand oder Schalter aktiv?
--   GetLast(character, kind) -> { time, payload }?: letztes Ereignis (time = Serverzeit)
--   Emit(kind, payload?): eigener Charakter, Zustand oder Ereignis: wirkt sofort lokal und meldet an den Server.
--   SetSwitch(kind, active): wie Emit, fuer Schalter (Boost, Brake).
--   OnAttach(callback(character, player, isLocal) -> cleanup?): Rueckruf, sobald ein Charakter verfolgt wird (und fuer alle
--     bereits verfolgten); cleanup laeuft beim Entfernen des Charakters.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local FlightConfig = require(Shared.Data.FlightConfig)
local Remotes = require(Shared.Remotes)

local Dash = require(script.Parent.Dash)
local MovementState = require(script.Parent.MovementState)

local MovementSignals = {}

export type Payload = { dir: Vector3?, speed: number? }
export type Observer = (character: Model, kind: string, active: boolean, payload: Payload?) -> ()
export type LastEvent = { time: number, payload: Payload? }
type AttachCallback = (character: Model, player: Player, isLocal: boolean) -> (() -> ())?

type Entry = {
	character: Model,
	player: Player,
	isLocal: boolean,
	alive: boolean,
	state: string?,
	switches: { [string]: boolean },
	last: { [string]: LastEvent },
	connections: { RBXScriptConnection },
	cleanups: { () -> () },
	dashThread: thread?, -- nur fremde Charaktere: Ende des Haken-Schalters nach Dash.Duration
}

local localPlayer = Players.LocalPlayer
local entries: { [Player]: Entry } = {}
local byCharacter: { [Model]: Entry } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local observers: { Observer } = {}
local attachCallbacks: { AttachCallback } = {}
local started = false
local lastReportedState: string? = nil -- zuletzt an den Server gemeldeter eigener Zustand (entdoppelt Respawn + OnChanged)

local stateKinds: { [string]: boolean } = {}
local switchKinds: { [string]: boolean } = {}
local eventKinds: { [string]: boolean } = {}
for _, kind in FlightConfig.Effects.Net.StateKinds do
	stateKinds[kind] = true
end
for _, kind in FlightConfig.Effects.Net.SwitchKinds do
	switchKinds[kind] = true
end
for _, kind in FlightConfig.Effects.Net.EventKinds do
	eventKinds[kind] = true
end

-- Beobachter einzeln in eigenem Thread: ein Fehler bricht nichts anderes ab (T-013-Review, Mangel 3).
local function notify(entry: Entry, kind: string, active: boolean, payload: Payload?)
	for _, observer in table.clone(observers) do
		task.spawn(observer, entry.character, kind, active, payload)
	end
end

local function report(kind: string, active: boolean, payload: Payload?)
	Remotes.MovementFxState:FireServer(kind, active, payload)
end

-- Eigenen Zustand melden, aber nicht zweimal hintereinander denselben (neuer Character: attach setzt zurueck).
local function reportState(kind: string)
	if lastReportedState == kind then
		return
	end
	lastReportedState = kind
	report(kind, true, nil)
end

local function setState(entry: Entry, kind: string)
	local old = entry.state
	if old == kind then
		return
	end
	entry.state = kind
	if old then
		notify(entry, old, false, nil)
	end
	notify(entry, kind, true, nil)
end

local function setSwitch(entry: Entry, kind: string, active: boolean)
	if (entry.switches[kind] == true) == active then
		return
	end
	entry.switches[kind] = active
	notify(entry, kind, active, nil)
end

local function fireEvent(entry: Entry, kind: string, time: number, payload: Payload?)
	entry.last[kind] = { time = time, payload = payload }
	if kind == FlightConfig.Effects.Net.KindDash then
		entry.switches[kind] = true
	end
	notify(entry, kind, true, payload)
end

local function endDash(entry: Entry)
	local kind = FlightConfig.Effects.Net.KindDash
	if entry.dashThread then
		task.cancel(entry.dashThread)
		entry.dashThread = nil
	end
	if entry.switches[kind] == true then
		entry.switches[kind] = false
		notify(entry, kind, false, nil)
	end
end

local function detach(player: Player)
	local entry = entries[player]
	if entry == nil then
		return
	end
	entries[player] = nil
	byCharacter[entry.character] = nil
	entry.alive = false
	if entry.dashThread then
		task.cancel(entry.dashThread)
		entry.dashThread = nil
	end
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	table.clear(entry.connections)
	for _, cleanup in entry.cleanups do
		task.spawn(cleanup)
	end
	table.clear(entry.cleanups)
	-- Aktive Zustaende/Schalter beenden, damit Beobachter (Folge-Tasks) aufraeumen koennen.
	local state = entry.state
	entry.state = nil
	if state then
		notify(entry, state, false, nil)
	end
	for kind, active in entry.switches do
		if active then
			entry.switches[kind] = false
			notify(entry, kind, false, nil)
		end
	end
end

local function runAttachCallback(entry: Entry, callback: AttachCallback)
	local ok, cleanup = pcall(callback, entry.character, entry.player, entry.isLocal)
	if not ok then
		task.spawn(error, cleanup) -- Fehler sichtbar machen, ohne den Kanal zu stoeren
		return
	end
	if cleanup ~= nil then
		if entry.alive then
			table.insert(entry.cleanups, cleanup :: () -> ())
		else
			task.spawn(cleanup :: () -> ())
		end
	end
end

-- Fremde Charaktere: alles aus den Attributen am Character (Server-Schreibweg).
local function readRemote(entry: Entry)
	local net = FlightConfig.Effects.Net
	local attributes = FlightConfig.Attributes
	local character = entry.character

	local function readState()
		local value = character:GetAttribute(attributes.FxState)
		if typeof(value) == "string" and stateKinds[value] then
			setState(entry, value)
		end
	end
	local function readSwitch(kind: string, attribute: string)
		setSwitch(entry, kind, character:GetAttribute(attribute) == true)
	end

	table.insert(entry.connections, character:GetAttributeChangedSignal(attributes.FxState):Connect(readState))
	table.insert(entry.connections, character:GetAttributeChangedSignal(attributes.FxBoosting):Connect(function()
		readSwitch(net.KindBoost, attributes.FxBoosting)
	end))
	table.insert(entry.connections, character:GetAttributeChangedSignal(attributes.FxBraking):Connect(function()
		readSwitch(net.KindBrake, attributes.FxBraking)
	end))

	-- Ereignisse nur bei einer Aenderung (ein Spaetbeitritt spielt keine alten Ereignisse ab)
	for kind, attribute in net.EventAttributes do
		table.insert(entry.connections, character:GetAttributeChangedSignal(attribute):Connect(function()
			local time = character:GetAttribute(attribute)
			if typeof(time) ~= "number" then
				return
			end
			local payload: Payload? = nil
			if kind == net.KindDash then
				local dir = character:GetAttribute(attributes.FxDashDir)
				payload = { dir = if typeof(dir) == "Vector3" then dir else nil }
				if entry.dashThread then
					task.cancel(entry.dashThread)
					entry.dashThread = nil
				end
				entry.dashThread = task.delay(FlightConfig.Dash.Duration, function()
					entry.dashThread = nil
					endDash(entry)
				end)
			elseif kind == net.KindLand then
				local speed = character:GetAttribute(attributes.FxLandSpeed)
				payload = { speed = if typeof(speed) == "number" then speed else 0 }
			end
			fireEvent(entry, kind, time, payload)
		end))
	end
	table.insert(entry.connections, character:GetAttributeChangedSignal(attributes.FxTeleportAt):Connect(function()
		local time = character:GetAttribute(attributes.FxTeleportAt)
		if typeof(time) == "number" then
			fireEvent(entry, net.KindTeleport, time, nil)
		end
	end))

	-- Erster Stand (Spaetbeitritt): Zustaende und Schalter melden, Ereignisse nicht
	readState()
	readSwitch(net.KindBoost, attributes.FxBoosting)
	readSwitch(net.KindBrake, attributes.FxBraking)
end

-- Eigener Charakter: Stand der lokalen Quellen; dem Server den Zustand (neu) melden, denn ein neuer Character hat noch kein FxState.
local function readLocal(entry: Entry)
	local net = FlightConfig.Effects.Net
	local attributes = FlightConfig.Attributes
	local current = MovementState.Get()
	reportState(current)
	setState(entry, current)
	local boosting = localPlayer:GetAttribute(attributes.IsBoosting) == true
	if boosting then
		report(net.KindBoost, true, nil)
	end
	setSwitch(entry, net.KindBoost, boosting)
end

local function attach(player: Player, character: Model)
	detach(player)
	local entry: Entry = {
		character = character,
		player = player,
		isLocal = player == localPlayer,
		alive = true,
		state = nil,
		switches = {},
		last = {},
		connections = {},
		cleanups = {},
		dashThread = nil,
	}
	entries[player] = entry
	byCharacter[character] = entry
	-- Erst die Anmelde-Rueckrufe (Beobachter-Module legen ihre Eintraege an), dann den ersten Stand lesen und melden.
	for _, callback in table.clone(attachCallbacks) do
		runAttachCallback(entry, callback)
	end
	if entry.isLocal then
		lastReportedState = nil -- neuer Character hat noch kein FxState
		readLocal(entry)
	else
		readRemote(entry)
	end
end

local function track(player: Player)
	if playerConnections[player] then
		return
	end
	local connections: { RBXScriptConnection } = {}
	playerConnections[player] = connections
	table.insert(
		connections,
		player.CharacterAdded:Connect(function(character)
			attach(player, character)
		end)
	)
	table.insert(
		connections,
		player.CharacterRemoving:Connect(function()
			detach(player)
		end)
	)
	local current = player.Character
	if current then
		task.spawn(attach, player, current)
	end
end

local function untrack(player: Player)
	detach(player)
	local connections = playerConnections[player]
	if connections then
		for _, connection in connections do
			connection:Disconnect()
		end
		playerConnections[player] = nil
	end
end

-- Eigener Client: lokale Quellen sofort anwenden (ohne Serverrunde) und dem Server melden (fuer alle anderen Clients).
local function connectLocalSource()
	local net = FlightConfig.Effects.Net
	local attributes = FlightConfig.Attributes

	localPlayer:GetAttributeChangedSignal(attributes.IsBoosting):Connect(function()
		local entry = entries[localPlayer]
		local active = localPlayer:GetAttribute(attributes.IsBoosting) == true
		report(net.KindBoost, active, nil) -- zuerst melden, dann Beobachter
		if entry and entry.alive then
			setSwitch(entry, net.KindBoost, active)
		end
	end)

	localPlayer:GetAttributeChangedSignal(attributes.IsDashing):Connect(function()
		local entry = entries[localPlayer]
		local active = localPlayer:GetAttribute(attributes.IsDashing) == true
		if active then
			-- Haken-Richtung: von Dash vor dem Start gemerkt (Weltkoordinaten, Einheitsvektor, auch am Boden)
			local direction = Dash.GetLastDirection()
			local payload: Payload? = nil
			if direction.Magnitude > 0.01 then
				payload = { dir = direction }
			end
			-- Nur der Start wird gemeldet; das Ende ergibt sich fuer andere aus Dash.Duration.
			report(net.KindDash, true, payload)
			if entry and entry.alive then
				fireEvent(entry, net.KindDash, workspace:GetServerTimeNow(), payload)
			end
		elseif entry and entry.alive then
			endDash(entry)
		end
	end)

	-- Jeder Wechsel des lokalen MovementState (nicht pro Frame)
	MovementState.OnChanged(function(newState)
		local entry = entries[localPlayer]
		reportState(newState)
		if entry and entry.alive then
			setState(entry, newState)
		end
	end)

	-- Server-Versetzung/Korrektur (T-012, beide Gruende): lokal die Art Teleport (nie ans Remote)
	MovementState.OnCorrection(function()
		local entry = entries[localPlayer]
		if entry and entry.alive then
			fireEvent(entry, net.KindTeleport, workspace:GetServerTimeNow(), nil)
		end
	end)
end

-- Beobachter fuer Wechsel aller Charaktere. Gibt eine Funktion zum Abmelden zurueck.
function MovementSignals.Observe(callback: Observer): () -> ()
	table.insert(observers, callback)
	-- Aktuellen Stand nachspielen (T-013-Review, Mangel 4); Ereignisse nie
	for _, entry in entries do
		local state = entry.state
		if state then
			task.spawn(callback, entry.character, state, true, nil)
		end
		for kind, active in entry.switches do
			if active then
				task.spawn(callback, entry.character, kind, true, nil)
			end
		end
	end
	return function()
		local index = table.find(observers, callback)
		if index then
			table.remove(observers, index)
		end
	end
end

function MovementSignals.IsActive(character: Model, kind: string): boolean
	local entry = byCharacter[character]
	if entry == nil then
		return false
	end
	if stateKinds[kind] then
		return entry.state == kind
	end
	return entry.switches[kind] == true
end

-- Aktueller Zustand (Art) eines verfolgten Charakters, nil wenn unbekannt.
function MovementSignals.GetState(character: Model): string?
	local entry = byCharacter[character]
	return if entry then entry.state else nil
end

function MovementSignals.GetLast(character: Model, kind: string): LastEvent?
	local entry = byCharacter[character]
	return if entry then entry.last[kind] else nil
end

-- Eigener Charakter: Zustand oder Ereignis. Meldet zuerst an den Server, wirkt dann lokal sofort.
function MovementSignals.Emit(kind: string, payload: Payload?)
	local entry = entries[localPlayer]
	if entry == nil or not entry.alive then
		return
	end
	local net = FlightConfig.Effects.Net
	if kind == net.KindTeleport then
		fireEvent(entry, kind, workspace:GetServerTimeNow(), nil) -- nur lokal
	elseif stateKinds[kind] then
		reportState(kind)
		setState(entry, kind)
	elseif eventKinds[kind] then
		report(kind, true, payload)
		fireEvent(entry, kind, workspace:GetServerTimeNow(), payload)
	else
		warn("MovementSignals.Emit: unbekannte Art " .. tostring(kind))
	end
end

-- Eigener Charakter: Schalter (Boost/Brake). Boost laeuft ueber das LocalPlayer-Attribut IsBoosting (T-004), Brake ueber dies hier.
function MovementSignals.SetSwitch(kind: string, active: boolean)
	local entry = entries[localPlayer]
	if entry == nil or not entry.alive then
		return
	end
	if not switchKinds[kind] then
		warn("MovementSignals.SetSwitch: keine Schalter-Art " .. tostring(kind))
		return
	end
	report(kind, active, nil)
	setSwitch(entry, kind, active)
end

function MovementSignals.OnAttach(callback: AttachCallback): () -> ()
	table.insert(attachCallbacks, callback)
	for _, entry in entries do
		runAttachCallback(entry, callback)
	end
	return function()
		local index = table.find(attachCallbacks, callback)
		if index then
			table.remove(attachCallbacks, index)
		end
	end
end

function MovementSignals.Start()
	if started then
		return
	end
	started = true
	connectLocalSource()
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(untrack)
	for _, player in Players:GetPlayers() do
		track(player)
	end
end

return MovementSignals
