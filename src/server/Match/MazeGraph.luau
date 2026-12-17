--!strict
-- Labyrinth-Prüfung für Ringmauer-Layouts (T-048): Abschnitte und Verbindungen aus den Layout-Daten,
-- dann Erreichbarkeit, Sackgassen, Mindestzahl Verbindungen und eine Weglängen-Tabelle.
-- Rechnet nur auf Daten (RingWalls, Spokes, CenterSpokes), nicht auf Parts. Layout wird nur gelesen.
-- Winkel in Grad (siehe ArenaLayout), Längen in Studs. Beim ersten Fehler: error mit Abschnittsname und Messwert.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArenaConfig = require(Shared.Data.ArenaConfig)
local ArenaLayout = require(Shared.Data.Arenas.ArenaLayout)
local FlightConfig = require(Shared.Data.FlightConfig)
local RingGeometry = require(Shared.Arena.RingGeometry)

local FULL_TURN = 360 -- Grad
local HALF_TURN = 180 -- Grad
local ANGLE_CHECK_TOLERANCE = 0.01 -- Grad; Tor auf der Mittelebene (wie ArenaValidator)
local ANGLE_EPSILON = 1e-6 -- Grad; Vergleich beim Einordnen in Abschnitte
local MIN_CONNECTIONS = 2 -- Verbindungen pro Abschnitt (ausser Kern)

type Opening = { Center: number, Half: number } -- Winkel im Abschnitt (abgerollt), halber Öffnungswinkel

type SpokeRef = {
	Name: string,
	Angle: number,
	Thickness: number,
	Openings: { ArenaLayout.SpokeOpening },
}

type Section = {
	Name: string,
	Corridor: number, -- 1 = Kern, 2 = Gang zwischen Ring 1 und 2, ...
	Center: number, -- Radius der Gangmitte (Kern: 0)
	From: number, -- Winkel des Anfangs (Mitte des Riegels), To > From
	To: number,
	Full: boolean, -- ganzer Umlauf ohne Riegel
	FromSpoke: SpokeRef?,
	ToSpoke: SpokeRef?,
	Gates: { Opening }, -- Tore und Fenster dieses Abschnitts (beide Ringseiten)
	Connections: number,
	Links: { number }, -- Abschnitte, die über eine Verbindung erreichbar sind
}

type Corridor = {
	Inner: number, -- Innenfläche (Radius)
	Outer: number,
	Center: number,
	Sections: { number }, -- Indizes in `sections`
}

type Node = { Section: number, Angle: number, Radius: number }
type Crossing = { Partner: number, Cost: number, Full: boolean }

type Passage = { Name: string, Angle: number, Half: number, Ring: number, Full: boolean }

local MazeGraph = {}

local function fail(message: string, ...: any)
	error("Arena-Prüfung (Labyrinth): " .. string.format(message, ...), 0)
end

local function normalize(angle: number): number
	return angle % FULL_TURN
end

-- Winkel `angle` im Abschnitt: liegt in [From, From + 360).
local function unwrap(section: Section, angle: number): number
	return section.From + (angle - section.From) % FULL_TURN
end

local function formatAngle(angle: number): string
	return string.format("%.0f", angle % FULL_TURN)
end

-- Tore, Fenster auf der Mittelebene einmal, sonst samt Spiegelung (wie ArenaValidator.checkPassages).
local function collectPassages(layout: ArenaLayout.ArenaLayout, rings: { ArenaLayout.RingWall }): { Passage }
	local low, high = RingGeometry.halfRange(layout.MirrorPlane)
	local result: { Passage } = {}
	for ringIndex, ring in rings do
		local innerRadius = ring.Radius - ring.Thickness / 2
		local function add(name: string, angle: number, width: number, full: boolean)
			local half = RingGeometry.gateHalfAngle(width, innerRadius)
			local label = string.format("%s/%s", ring.Name, name)
			table.insert(result, { Name = label, Angle = normalize(angle), Half = half, Ring = ringIndex, Full = full })
			local onPlane = math.abs(angle - low) <= ANGLE_CHECK_TOLERANCE or math.abs(angle - high) <= ANGLE_CHECK_TOLERANCE
			if not onPlane then
				table.insert(result, {
					Name = label .. " (gespiegelt)",
					Angle = normalize(RingGeometry.mirrorAngle(layout.MirrorPlane, angle)),
					Half = half,
					Ring = ringIndex,
					Full = full,
				})
			end
		end
		for _, gap in ring.Gaps do
			add(gap.Name, gap.Angle, gap.Width, true)
		end
		for _, window in ring.Windows do
			add(window.Name, window.Angle, window.Width, false)
		end
	end
	return result
end

local function toSpokeRef(spoke: ArenaLayout.Spoke, angle: number): SpokeRef
	return { Name = spoke.Name, Angle = normalize(angle), Thickness = spoke.Thickness, Openings = spoke.Openings or {} }
end

-- Riegel (Hälfte A samt Spiegelung, Mittelriegel einmal) je Gang. Nur Riegel, die den Gang in der Höhe schliessen
-- (RingGeometry.spokeClosure = "Closes"), teilen ihn in Abschnitte; Plattformen wie die Heimbrücken (passierbarer
-- Raum darunter oder darüber) trennen nichts. Ein Riegel mit unpassierbarem Restspalt ist ein Fehler, nie still ignoriert.
local function collectSpokes(layout: ArenaLayout.ArenaLayout, rings: { ArenaLayout.RingWall }): { [number]: { SpokeRef } }
	local byCorridor: { [number]: { SpokeRef } } = {}
	local floor, clearance = layout.Floor, layout.CeilingClearance
	if not floor or not clearance then
		fail("Floor und CeilingClearance fehlen (nötig, um Riegelhöhen zu beurteilen)")
	end
	local bottomY = (floor :: ArenaLayout.FloorDisc).TopY
	local topY = ArenaConfig.MaxHeight + (clearance :: number)
	local contact = layout.ContactTolerance or ArenaLayout.DefaultContactTolerance
	local passable = layout.MinGateWidth or contact
	local function place(spoke: ArenaLayout.Spoke, ref: SpokeRef)
		local closure, free = RingGeometry.spokeClosure(spoke, bottomY, topY, contact, passable)
		if closure == "Gap" then
			fail("Riegel %s: %.1f Studs frei zu Boden oder Decke, weder geschlossen (≤ %.1f) noch passierbar (≥ %.1f)", spoke.Name, free, contact, passable)
		elseif closure == "Platform" then
			return
		end
		local middle = (spoke.RadiusFrom + spoke.RadiusTo) / 2
		local corridor = 1
		for _, ring in rings do
			if ring.Radius < middle then
				corridor += 1
			end
		end
		if corridor < 2 or corridor > #rings then
			return -- im Kern oder ausserhalb des äussersten Rings: kein Gang
		end
		local list = byCorridor[corridor]
		if not list then
			list = {}
			byCorridor[corridor] = list
		end
		table.insert(list, ref)
	end
	for _, spoke in layout.Spokes or {} do
		place(spoke, toSpokeRef(spoke, spoke.Angle))
		place(spoke, toSpokeRef(spoke, RingGeometry.mirrorAngle(layout.MirrorPlane, spoke.Angle)))
	end
	for _, spoke in layout.CenterSpokes or {} do
		place(spoke, toSpokeRef(spoke, spoke.Angle))
	end
	for _, list in byCorridor do
		table.sort(list, function(a: SpokeRef, b: SpokeRef)
			return a.Angle < b.Angle
		end)
	end
	return byCorridor
end

function MazeGraph.check(layout: ArenaLayout.ArenaLayout)
	local ringList = layout.RingWalls
	if not ringList or #ringList == 0 then
		return
	end
	local rings = table.clone(ringList)
	table.sort(rings, function(a: ArenaLayout.RingWall, b: ArenaLayout.RingWall)
		return a.Radius < b.Radius
	end)
	local ringCount = #rings
	local maxDeadEnd = layout.MaxDeadEndLength or ArenaLayout.DefaultMaxDeadEndLength

	-- Gänge: 1 = Kern, i = Raum zwischen Ring i-1 und Ring i.
	local corridors: { Corridor } = {}
	for index = 1, ringCount do
		local inner = if index == 1 then 0 else rings[index - 1].Radius + rings[index - 1].Thickness / 2
		local outer = rings[index].Radius - rings[index].Thickness / 2
		table.insert(corridors, { Inner = inner, Outer = outer, Center = if index == 1 then 0 else (inner + outer) / 2, Sections = {} })
	end

	local function corridorName(index: number): string
		if index == 1 then
			return "Kern"
		end
		return string.format("Gang %s/%s", rings[index - 1].Name, rings[index].Name)
	end

	-- Abschnitte: Gang geteilt an den Riegeln (auch mit Durchlass; der Durchlass ist dann eine Verbindung).
	local spokesByCorridor = collectSpokes(layout, rings)
	local sections: { Section } = {}
	for corridorIndex, corridor in corridors do
		local spokes = spokesByCorridor[corridorIndex] or {}
		local count = #spokes
		local function add(from: number, to: number, full: boolean, fromSpoke: SpokeRef?, toSpoke: SpokeRef?)
			local name = corridorName(corridorIndex)
			if not full then
				name = string.format("%s %s-%s Grad", name, formatAngle(from), formatAngle(to))
			end
			table.insert(sections, {
				Name = name,
				Corridor = corridorIndex,
				Center = corridor.Center,
				From = from,
				To = to,
				Full = full,
				FromSpoke = fromSpoke,
				ToSpoke = toSpoke,
				Gates = {},
				Connections = 0,
				Links = {},
			})
			table.insert(corridor.Sections, #sections)
		end
		if count == 0 then
			add(0, FULL_TURN, true, nil, nil)
		else
			for i = 1, count do
				local nextIndex = if i < count then i + 1 else 1
				local to = if i < count then spokes[nextIndex].Angle else spokes[1].Angle + FULL_TURN
				add(spokes[i].Angle, to, false, spokes[i], spokes[nextIndex])
			end
		end
	end

	local function locate(corridorIndex: number, angle: number): number?
		for _, sectionIndex in corridors[corridorIndex].Sections do
			local section = sections[sectionIndex]
			if unwrap(section, angle) <= section.To + ANGLE_EPSILON then
				return sectionIndex
			end
		end
		return nil
	end

	local function corridorAt(radius: number): number?
		for index, corridor in corridors do
			if radius >= corridor.Inner and radius <= corridor.Outer then
				return index
			end
		end
		return nil
	end

	-- Knoten und Verbindungen
	local nodes: { Node } = {}
	local crossings: { [number]: Crossing } = {}
	local sectionNodes: { [number]: { number } } = {}
	local connectionCount = 0
	for index = 1, #sections do
		sectionNodes[index] = {}
	end

	local function addNode(sectionIndex: number, angle: number, radius: number): number
		table.insert(nodes, { Section = sectionIndex, Angle = angle, Radius = radius })
		table.insert(sectionNodes[sectionIndex], #nodes)
		return #nodes
	end

	local function connect(a: number, b: number, nodeA: number, nodeB: number, cost: number, full: boolean)
		connectionCount += 1
		crossings[nodeA] = { Partner = nodeB, Cost = cost, Full = full }
		crossings[nodeB] = { Partner = nodeA, Cost = cost, Full = full }
		sections[a].Connections += 1
		sections[b].Connections += 1
		table.insert(sections[a].Links, b)
		table.insert(sections[b].Links, a)
	end

	-- Tore und Fenster verbinden die Gänge beiderseits des Rings (Weg: von Gangmitte zu Gangmitte).
	for _, passage in collectPassages(layout, rings) do
		local inside, outside = passage.Ring, passage.Ring + 1
		if outside <= ringCount then
			local a, b = locate(inside, passage.Angle), locate(outside, passage.Angle)
			if not a or not b then
				fail("%s: Winkel %.1f liegt in keinem Abschnitt", passage.Name, passage.Angle)
			end
			local sectionA, sectionB = sections[a :: number], sections[b :: number]
			local angleA, angleB = unwrap(sectionA, passage.Angle), unwrap(sectionB, passage.Angle)
			table.insert(sectionA.Gates, { Center = angleA, Half = passage.Half })
			table.insert(sectionB.Gates, { Center = angleB, Half = passage.Half })
			local nodeA = addNode(a :: number, angleA, sectionA.Center)
			local nodeB = addNode(b :: number, angleB, sectionB.Center)
			connect(a :: number, b :: number, nodeA, nodeB, sectionB.Center - sectionA.Center, passage.Full)
		end
	end

	-- Riegel-Durchlässe verbinden die Abschnitte beiderseits des Riegels (Weg: Riegeldicke).
	for _, corridor in corridors do
		local count = #corridor.Sections
		if count > 0 and not sections[corridor.Sections[1]].Full then
			for i = 1, count do
				local after = sections[corridor.Sections[i]] -- Riegel am Anfang dieses Abschnitts
				local before = sections[corridor.Sections[if i > 1 then i - 1 else count]]
				local spoke = after.FromSpoke :: SpokeRef
				local offset = math.deg(math.asin(spoke.Thickness / 2 / after.Center))
				for _ = 1, #spoke.Openings do
					local beforeIndex = corridor.Sections[if i > 1 then i - 1 else count]
					local afterIndex = corridor.Sections[i]
					local nodeBefore = addNode(beforeIndex, before.To - offset, before.Center)
					local nodeAfter = addNode(afterIndex, after.From + offset, after.Center)
					connect(beforeIndex, afterIndex, nodeBefore, nodeAfter, spoke.Thickness, false)
				end
			end
		end
	end

	-- Spawns und Horte (Hälfte A aus dem Layout, Hälfte B gespiegelt)
	local center = ArenaConfig.Center
	local function polar(position: Vector3): (number, number)
		local dx, dz = position.X - center.X, position.Z - center.Z
		return Vector2.new(dx, dz).Magnitude, normalize(math.deg(math.atan2(dz, dx)))
	end
	local function pointNode(label: string, position: Vector3, mirrored: boolean): number
		local radius, angle = polar(position)
		if mirrored then
			angle = normalize(RingGeometry.mirrorAngle(layout.MirrorPlane, angle))
		end
		local corridorIndex = corridorAt(radius)
		local sectionIndex = if corridorIndex then locate(corridorIndex :: number, angle) else nil
		if not sectionIndex then
			fail("%s bei Radius %.1f, Winkel %.1f liegt in keinem Gang", label, radius, angle)
		end
		return addNode(sectionIndex :: number, unwrap(sections[sectionIndex :: number], angle), radius)
	end
	local vaultPosition = layout.SpawnPosition + layout.VaultOffset
	local spawnA = pointNode("Spawn A", layout.SpawnPosition, false)
	local spawnB = pointNode("Spawn B", layout.SpawnPosition, true)
	local vaultA = pointNode("Hort A", vaultPosition, false)
	local vaultB = pointNode("Hort B", vaultPosition, true)

	-- 1. Erreichbarkeit: jeder Abschnitt von beiden Spawns über beliebige Verbindungen
	local function reachable(startSection: number): { [number]: boolean }
		local seen: { [number]: boolean } = { [startSection] = true }
		local queue = { startSection }
		local head = 1
		while head <= #queue do
			for _, linked in sections[queue[head]].Links do
				if not seen[linked] then
					seen[linked] = true
					table.insert(queue, linked)
				end
			end
			head += 1
		end
		return seen
	end
	for _, spawn in { { Label = "Spawn A", Node = spawnA }, { Label = "Spawn B", Node = spawnB } } do
		local startSection = nodes[spawn.Node].Section
		local seen = reachable(startSection)
		for index, section in sections do
			if not seen[index] then
				local total = 0
				for _ in seen do
					total += 1
				end
				fail(
					"Abschnitt %s ist von %s nicht erreichbar (%s erreicht nur %d von %d Abschnitten)",
					section.Name,
					spawn.Label,
					sections[startSection].Name,
					total,
					#sections
				)
			end
		end
	end

	-- 2. Sackgassen: geschlossenes Ende (Riegel ohne Durchlass) bis zur nächsten Öffnungskante entlang der Gangmitte
	for _, section in sections do
		if not section.Full then
			local rc = section.Center
			local fromSpoke, toSpoke = section.FromSpoke :: SpokeRef, section.ToSpoke :: SpokeRef
			local fromFace = section.From + math.deg(math.asin(fromSpoke.Thickness / 2 / rc))
			local toFace = section.To - math.deg(math.asin(toSpoke.Thickness / 2 / rc))
			local function measure(label: string, closed: boolean, otherOpen: boolean, nearest: number)
				if not closed then
					return
				end
				local degrees = nearest
				if otherOpen then
					degrees = math.min(degrees, toFace - fromFace)
				end
				local length = math.rad(degrees) * rc
				if length > maxDeadEnd then
					fail("Abschnitt %s: Sackgasse am %s, %.1f bis zur nächsten Öffnung, erlaubt %.1f", section.Name, label, length, maxDeadEnd)
				end
			end
			local nearestFrom, nearestTo = math.huge, math.huge
			for _, gate in section.Gates do
				nearestFrom = math.min(nearestFrom, gate.Center - gate.Half - fromFace)
				nearestTo = math.min(nearestTo, toFace - (gate.Center + gate.Half))
			end
			local fromClosed, toClosed = #fromSpoke.Openings == 0, #toSpoke.Openings == 0
			measure(string.format("Ende bei %s Grad (Riegel %s)", formatAngle(section.From), fromSpoke.Name), fromClosed, not toClosed, nearestFrom)
			measure(string.format("Ende bei %s Grad (Riegel %s)", formatAngle(section.To), toSpoke.Name), toClosed, not fromClosed, nearestTo)
		end
	end

	-- 3. Mindestens 2 Verbindungen je Abschnitt (ausser Kern)
	for _, section in sections do
		if section.Corridor > 1 and section.Connections < MIN_CONNECTIONS then
			fail("Abschnitt %s hat %d Verbindung(en), nötig %d", section.Name, section.Connections, MIN_CONNECTIONS)
		end
	end

	-- Weglängen: kürzeste Wege (Dijkstra, Gangmitte, Höhe ignoriert). `onlyFull`: nur ganz hohe Öffnungen (Tore).
	local function sectionCost(a: Node, b: Node): number
		local section = sections[a.Section]
		local rc = section.Center
		local delta = math.abs(a.Angle - b.Angle)
		if section.Full and delta > HALF_TURN then
			delta = FULL_TURN - delta
		end
		return math.abs(a.Radius - rc) + math.abs(b.Radius - rc) + math.rad(delta) * rc
	end
	local function distances(source: number, onlyFull: boolean): { number }
		local dist: { number } = table.create(#nodes, math.huge)
		local done: { boolean } = table.create(#nodes, false)
		dist[source] = 0
		for _ = 1, #nodes do
			local current, best = 0, math.huge
			for index = 1, #nodes do
				if not done[index] and dist[index] < best then
					current, best = index, dist[index]
				end
			end
			if current == 0 then
				break
			end
			done[current] = true
			for _, other in sectionNodes[nodes[current].Section] do
				if not done[other] then
					dist[other] = math.min(dist[other], best + sectionCost(nodes[current], nodes[other]))
				end
			end
			local crossing = crossings[current]
			if crossing and (crossing.Full or not onlyFull) and not done[crossing.Partner] then
				dist[crossing.Partner] = math.min(dist[crossing.Partner], best + crossing.Cost)
			end
		end
		return dist
	end

	local speed = FlightConfig.Move.BaseSpeed
	local lines: { string } = {}
	local function row(label: string, length: number)
		table.insert(lines, string.format("  %-44s %7.1f Studs  %5.1f s", label, length, length / speed))
	end

	local floorFromVault = distances(vaultA, true)
	local anyFromVault = distances(vaultA, false)
	local fromSpawn = distances(spawnA, false)
	row("Spawn -> Hort", fromSpawn[vaultA])
	local kernMid = math.huge
	for _, nodeIndex in sectionNodes[corridors[1].Sections[1]] do
		kernMid = math.min(kernMid, floorFromVault[nodeIndex])
	end
	row("Hort -> Kernrand (Boden)", kernMid - corridors[1].Outer)
	row("Hort -> Kernmitte (Boden)", kernMid)
	row("Hort A -> Hort B (Boden, nur Tore)", floorFromVault[vaultB])
	row("Hort A -> Hort B (alle Öffnungen)", anyFromVault[vaultB])
	print(
		string.format(
			"MazeGraph: %d Abschnitte, %d Verbindungen, Weglängen (Gangmitte, Höhe ignoriert, Grundtempo %d Studs/s)\n%s",
			#sections,
			connectionCount,
			speed,
			table.concat(lines, "\n")
		)
	)
end

return MazeGraph
