--!strict
-- Berechnet die Quader-Segmente eines Windtors (T-043). Gemeinsam genutzt von ArenaBuilder (Bauen),
-- ArenaValidator (Layout-Prüfung) und Minimap (T-049), damit alle dieselbe Geometrie sehen.

local ArenaLayout = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Data.Arenas.ArenaLayout)

local MIN_SEGMENTS = 3

export type Segment = {
	Index: number,
	CFrame: CFrame,
	Size: Vector3, -- X = Tiefe entlang der Achse, Y = tangential, Z = radial
}

local RingGeometry = {}

-- `center`: Mitte des Rings (bereits gespiegelt, falls Hälfte B).
function RingGeometry.segments(ring: ArenaLayout.Ring, center: Vector3): { Segment }
	assert(ring.Segments >= MIN_SEGMENTS, "Ring " .. ring.Name .. ": zu wenige Segmente")
	assert(ring.InnerDiameter > 0 and ring.Thickness > 0, "Ring " .. ring.Name .. ": ungültige Masse")

	local innerRadius = ring.InnerDiameter / 2
	local outerRadius = innerRadius + ring.Thickness
	-- Länge so, dass die Aussenkanten ohne Lücke aneinanderstossen (Innenfläche bleibt ausserhalb des freien Kreises).
	local tangentialLength = 2 * outerRadius * math.tan(math.pi / ring.Segments)
	local axis = if ring.Axis == "X" then Vector3.xAxis else Vector3.zAxis
	local planeU = Vector3.yAxis
	local planeV = if ring.Axis == "X" then Vector3.zAxis else Vector3.xAxis

	local result: { Segment } = {}
	for i = 0, ring.Segments - 1 do
		local angle = 2 * math.pi * i / ring.Segments
		local radial = planeU * math.cos(angle) + planeV * math.sin(angle)
		local tangent = axis:Cross(radial)
		local position = center + radial * (innerRadius + ring.Thickness / 2)
		table.insert(result, {
			Index = i + 1,
			CFrame = CFrame.fromMatrix(position, axis, tangent),
			Size = Vector3.new(ring.Thickness, tangentialLength, ring.Thickness),
		})
	end
	return result
end

-- ---------------------------------------------------------------------------------------------
-- Waagrechte Bögen und Riegel (Ringmauer, T-046). Winkel in Grad, X/Z-Ebene, 0° = +X, 90° = +Z:
-- Position = Center + (r·cos θ, y, r·sin θ). Segment-Size: X = tangential, Y = Höhe, Z = radial.
-- ---------------------------------------------------------------------------------------------

export type ArcSpec = {
	Center: Vector3, -- nur X/Z zählen
	Radius: number, -- Mittellinie
	Thickness: number,
	AngleFrom: number, -- Grad, < AngleTo
	AngleTo: number,
	YMin: number,
	YMax: number,
	MaxLength: number, -- Bogenlänge pro Segment auf der Mittellinie
	MaxAngle: number, -- Grad pro Segment
	CutStart: boolean?, -- Bogenende ist eine Torkante (Innenecke genau auf der radialen Kante), sonst Stoss
	CutEnd: boolean?,
}

local ANGLE_EPSILON = 1e-6 -- gegen Rundungsfehler beim Aufrunden (10.000000001 Segmente)

-- Anzahl Segmente eines Bogens: Länge und Winkel begrenzen (grössere Zahl gewinnt).
function RingGeometry.arcSegmentCount(radius: number, spanDegrees: number, maxLength: number, maxAngle: number): number
	assert(radius > 0 and spanDegrees > 0 and maxLength > 0 and maxAngle > 0, "arcSegmentCount: ungültige Werte")
	local byLength = math.ceil(radius * math.rad(spanDegrees) / maxLength - ANGLE_EPSILON)
	local byAngle = math.ceil(spanDegrees / maxAngle - ANGLE_EPSILON)
	return math.max(byLength, byAngle, 1)
end

-- Segmente eines waagrechten Bogens. Stösse zwischen Segmenten (und an der Mittelebene) schliessen
-- an der Aussenkante ohne Lücke (wie beim Windtor). An Torkanten (CutStart/CutEnd) endet das Segment
-- mit der Innenecke auf der radialen Kante: die Öffnung ist innen exakt so breit wie gewünscht und
-- nach aussen nur breiter, nie schmaler.
function RingGeometry.arcSegments(spec: ArcSpec): { Segment }
	assert(spec.AngleTo > spec.AngleFrom, "arcSegments: AngleTo muss grösser als AngleFrom sein")
	assert(spec.YMax > spec.YMin and spec.Thickness > 0 and spec.Radius > spec.Thickness / 2, "arcSegments: ungültige Masse")

	local span = spec.AngleTo - spec.AngleFrom
	local count = RingGeometry.arcSegmentCount(spec.Radius, span, spec.MaxLength, spec.MaxAngle)
	local step = span / count
	local halfStep = math.rad(step / 2)
	local innerRadius = spec.Radius - spec.Thickness / 2
	local outerRadius = spec.Radius + spec.Thickness / 2
	local jointExtent = outerRadius * math.tan(halfStep)
	local cutExtent = innerRadius * math.tan(halfStep)
	local height = spec.YMax - spec.YMin
	local midY = (spec.YMax + spec.YMin) / 2

	local result: { Segment } = {}
	for i = 0, count - 1 do
		local midAngle = math.rad(spec.AngleFrom + step * (i + 0.5))
		local radial = Vector3.new(math.cos(midAngle), 0, math.sin(midAngle))
		local tangent = Vector3.new(-math.sin(midAngle), 0, math.cos(midAngle)) -- Richtung wachsender Winkel
		local startExtent = if i == 0 and spec.CutStart then cutExtent else jointExtent
		local endExtent = if i == count - 1 and spec.CutEnd then cutExtent else jointExtent
		local position = Vector3.new(spec.Center.X, midY, spec.Center.Z)
			+ radial * spec.Radius
			+ tangent * ((endExtent - startExtent) / 2)
		table.insert(result, {
			Index = i + 1,
			CFrame = CFrame.fromMatrix(position, tangent, Vector3.yAxis),
			Size = Vector3.new(startExtent + endExtent, height, spec.Thickness),
		})
	end
	return result
end

-- Riegel: gedrehter Quader entlang der radialen Linie bei `angle`, von `radiusFrom` bis `radiusTo`.
-- Der Aufrufer legt die Überlappung in die Ringe fest (T-046: ±1 Stud).
function RingGeometry.spokeBox(
	center: Vector3,
	angle: number,
	radiusFrom: number,
	radiusTo: number,
	thickness: number,
	yMin: number,
	yMax: number
): Segment
	assert(radiusTo > radiusFrom and yMax > yMin and thickness > 0, "spokeBox: ungültige Masse")
	local rad = math.rad(angle)
	local radial = Vector3.new(math.cos(rad), 0, math.sin(rad))
	local tangent = Vector3.new(-math.sin(rad), 0, math.cos(rad))
	local position = Vector3.new(center.X, (yMin + yMax) / 2, center.Z) + radial * ((radiusFrom + radiusTo) / 2)
	return {
		Index = 1,
		CFrame = CFrame.fromMatrix(position, tangent, Vector3.yAxis),
		Size = Vector3.new(thickness, yMax - yMin, radiusTo - radiusFrom),
	}
end

-- Winkelbereich der Hälfte A (Grad) für die Spiegelebene.
function RingGeometry.halfRange(plane: "X" | "Z"): (number, number)
	if plane == "X" then
		return 90, 270
	end
	return 180, 360
end

-- Spiegelt einen Winkel an der Ebene ("X": θ -> 180 - θ, "Z": θ -> -θ).
function RingGeometry.mirrorAngle(plane: "X" | "Z", angle: number): number
	if plane == "X" then
		return 180 - angle
	end
	return -angle
end

RingGeometry.SpokeRingOverlap = 1 -- Studs, die ein Riegel in die Ringe hineinragt (keine Lichtspalte)
RingGeometry.AngleTolerance = 1e-6 -- Grad; Vergleich von Winkeln

-- Halber Öffnungswinkel (Grad) eines Durchgangs: Die Sehne zwischen den beiden Innenkanten ist genau `width`
-- (schmalste Stelle des Durchgangs, T-047). Nach aussen wird die Öffnung nur breiter.
function RingGeometry.gateHalfAngle(width: number, innerRadius: number): number
	assert(width > 0 and width / 2 < innerRadius, "gateHalfAngle: ungültige Breite")
	return math.deg(math.asin(width / 2 / innerRadius))
end

export type Arc = {
	From: number,
	To: number,
	YMin: number,
	YMax: number,
	CutStart: boolean,
	CutEnd: boolean,
	IsWindowPiece: boolean, -- Stück unter/über einem Fenster
}

type Blocked = { From: number, To: number, Window: ArenaLayout.RingWindow? }

-- Zerlegt einen Ring der Hälfte A in Bögen: Wand zwischen den Durchgängen (Tore und Fenster enden mit
-- Torkante) plus Stücke unter und über jedem Fenster (stossen an die Wand, keine Lichtspalte).
function RingGeometry.planRingArcs(ring: ArenaLayout.RingWall, plane: "X" | "Z", bottomY: number, topY: number): { Arc }
	local low, high = RingGeometry.halfRange(plane)
	local tolerance = RingGeometry.AngleTolerance
	local innerRadius = ring.Radius - ring.Thickness / 2
	local blocked: { Blocked } = {}

	for _, gap in ring.Gaps do
		local halfAngle = RingGeometry.gateHalfAngle(gap.Width, innerRadius)
		local from, to = gap.Angle - halfAngle, gap.Angle + halfAngle
		local onLow = math.abs(gap.Angle - low) < tolerance
		local onHigh = math.abs(gap.Angle - high) < tolerance
		assert(onLow or onHigh or (from >= low and to <= high), "Arena: Tor " .. ring.Name .. "/" .. gap.Name .. " ragt über die Hälfte hinaus")
		assert(gap.Angle >= low - tolerance and gap.Angle <= high + tolerance, "Arena: Tor " .. gap.Name .. " liegt nicht in Hälfte A")
		table.insert(blocked, { From = math.max(from, low), To = math.min(to, high) })
	end
	for _, window in ring.Windows do
		local halfAngle = RingGeometry.gateHalfAngle(window.Width, innerRadius)
		local from, to = window.Angle - halfAngle, window.Angle + halfAngle
		assert(from >= low and to <= high, "Arena: Fenster " .. ring.Name .. "/" .. window.Name .. " ragt über die Hälfte hinaus")
		table.insert(blocked, { From = from, To = to, Window = window })
	end
	table.sort(blocked, function(a: Blocked, b: Blocked)
		return a.From < b.From
	end)

	local arcs: { Arc } = {}
	local cursor = low
	local cursorIsCut = false
	for _, block in blocked do
		assert(block.From >= cursor - tolerance, "Arena: Durchgänge in Ring " .. ring.Name .. " überlappen")
		if block.From > cursor + tolerance then
			table.insert(arcs, { From = cursor, To = block.From, YMin = bottomY, YMax = topY, CutStart = cursorIsCut, CutEnd = true, IsWindowPiece = false })
		end
		local window = block.Window
		if window then
			if window.YMin > bottomY then
				table.insert(arcs, { From = block.From, To = block.To, YMin = bottomY, YMax = window.YMin, CutStart = false, CutEnd = false, IsWindowPiece = true })
			end
			if window.YMax < topY then
				table.insert(arcs, { From = block.From, To = block.To, YMin = window.YMax, YMax = topY, CutStart = false, CutEnd = false, IsWindowPiece = true })
			end
		end
		cursor = block.To
		cursorIsCut = true
	end
	if high > cursor + tolerance then
		table.insert(arcs, { From = cursor, To = high, YMin = bottomY, YMax = topY, CutStart = cursorIsCut, CutEnd = false, IsWindowPiece = false })
	end
	return arcs
end

export type WallPiece = {
	Segment: Segment,
	IsWindowPiece: boolean,
	Stack: number, -- Anzahl Wandteile über demselben Winkelbereich (Fenster: Stück unten und oben = 2), sonst 1
}

-- Alle Wandteile eines Rings der Hälfte A (dieselben Segmente wie im ArenaBuilder).
function RingGeometry.ringWallPieces(
	ring: ArenaLayout.RingWall,
	plane: "X" | "Z",
	center: Vector3,
	bottomY: number,
	topY: number,
	maxLength: number,
	maxAngle: number
): { WallPiece }
	local pieces: { WallPiece } = {}
	local arcs = RingGeometry.planRingArcs(ring, plane, bottomY, topY)
	local stacks: { [string]: number } = {}
	for _, arc in arcs do
		local key = arc.From .. ":" .. arc.To
		stacks[key] = (stacks[key] or 0) + 1
	end
	for _, arc in arcs do
		local segments = RingGeometry.arcSegments({
			Center = center,
			Radius = ring.Radius,
			Thickness = ring.Thickness,
			AngleFrom = arc.From,
			AngleTo = arc.To,
			YMin = arc.YMin,
			YMax = arc.YMax,
			MaxLength = maxLength,
			MaxAngle = maxAngle,
			CutStart = arc.CutStart,
			CutEnd = arc.CutEnd,
		})
		for _, segment in segments do
			table.insert(pieces, {
				Segment = segment,
				IsWindowPiece = arc.IsWindowPiece,
				Stack = stacks[arc.From .. ":" .. arc.To],
			})
		end
	end
	return pieces
end

-- Höhenstücke eines Riegels: Gesamthöhe minus die Durchlässe (Openings), von unten nach oben.
function RingGeometry.spokeHeightPieces(spoke: ArenaLayout.Spoke, bottomY: number, topY: number): { { YMin: number, YMax: number } }
	local yMin, yMax = spoke.YMin or bottomY, spoke.YMax or topY
	local openings = table.clone(spoke.Openings or {})
	table.sort(openings, function(a: ArenaLayout.SpokeOpening, b: ArenaLayout.SpokeOpening)
		return a.YMin < b.YMin
	end)
	local pieces: { { YMin: number, YMax: number } } = {}
	local cursor = yMin
	for _, opening in openings do
		if opening.YMin > cursor then
			table.insert(pieces, { YMin = cursor, YMax = math.min(opening.YMin, yMax) })
		end
		cursor = math.max(cursor, opening.YMax)
	end
	if yMax > cursor then
		table.insert(pieces, { YMin = cursor, YMax = yMax })
	end
	return pieces
end

export type Closure = "Closes" | "Platform" | "Gap"

-- Schliesst ein Riegel seinen Gang in der Höhe (T-050)? Gemessen wird der freie Raum zwischen Riegel und Boden
-- (`bottomY`) bzw. Decke (`topY`), die Durchlässe (Openings) zählen nicht:
--   Beide Seiten höchstens `contact` frei  -> "Closes": echte Trennwand, teilt den Gang in Abschnitte.
--   Eine Seite mindestens `passable` frei und keine im Zwischenbereich -> "Platform": man fliegt darunter oder
--     darüber durch, der Riegel trennt nichts (Brücke).
--   Eine Seite zwischen `contact` und `passable` frei -> "Gap": zu eng zum Durchfliegen, aber nicht geschlossen.
--     Das ist ein Layoutfehler und darf nie still als Wand oder Plattform durchgehen; der Aufrufer meldet es.
-- `passable` ist die kleinste erlaubte Durchflughöhe (MinGateWidth), `contact` die Kontakt-Toleranz.
-- Liefert zusätzlich die freie Höhe der kritischen Seite (bei "Gap": die zu enge).
function RingGeometry.spokeClosure(
	spoke: ArenaLayout.Spoke,
	bottomY: number,
	topY: number,
	contact: number,
	passable: number
): (Closure, number)
	local below = (spoke.YMin or bottomY) - bottomY
	local above = topY - (spoke.YMax or topY)
	local result: Closure = "Closes"
	local critical = math.max(below, above)
	for _, free in { below, above } do
		if free > contact then
			if free < passable then
				return "Gap", free
			end
			result = "Platform"
		end
	end
	return result, critical
end

export type LedgeSpec = {
	Center: Vector3,
	MaxLength: number,
	MaxAngle: number,
}

-- Segmente einer Bogen-Plattform (Hälfte A bzw. Mittelebene). Winkelbereich: Angle ± halbe Bogenlänge auf der
-- Mittellinie. Stösse und Enden ohne Schnitt, Mitte symmetrisch zu Angle.
function RingGeometry.ledgeSegments(ledge: ArenaLayout.Ledge, spec: LedgeSpec): { Segment }
	assert(ledge.RadiusTo > ledge.RadiusFrom and ledge.RadiusFrom > 0, "Plattform " .. ledge.Name .. ": ungültige Radien")
	assert(ledge.ArcLength > 0 and ledge.YMax > ledge.YMin, "Plattform " .. ledge.Name .. ": ungültige Masse")
	local middleRadius = (ledge.RadiusFrom + ledge.RadiusTo) / 2
	local halfSpan = math.deg(ledge.ArcLength / 2 / middleRadius)
	return RingGeometry.arcSegments({
		Center = spec.Center,
		Radius = middleRadius,
		Thickness = ledge.RadiusTo - ledge.RadiusFrom,
		AngleFrom = ledge.Angle - halfSpan,
		AngleTo = ledge.Angle + halfSpan,
		YMin = ledge.YMin,
		YMax = ledge.YMax,
		MaxLength = spec.MaxLength,
		MaxAngle = spec.MaxAngle,
	})
end

-- Halber Winkel (Grad) einer Plattform auf der Mittellinie.
function RingGeometry.ledgeHalfSpan(ledge: ArenaLayout.Ledge): number
	return math.deg(ledge.ArcLength / 2 / ((ledge.RadiusFrom + ledge.RadiusTo) / 2))
end

-- Achsen-ausgerichtete Hüllbox (Mitte, Grösse) eines gedrehten Segments.
function RingGeometry.boundingBox(segment: Segment): (Vector3, Vector3)
	local extent = segment.Size / 2
	local r = segment.CFrame.RightVector
	local u = segment.CFrame.UpVector
	local l = segment.CFrame.LookVector
	local half = Vector3.new(
		math.abs(r.X) * extent.X + math.abs(u.X) * extent.Y + math.abs(l.X) * extent.Z,
		math.abs(r.Y) * extent.X + math.abs(u.Y) * extent.Y + math.abs(l.Y) * extent.Z,
		math.abs(r.Z) * extent.X + math.abs(u.Z) * extent.Y + math.abs(l.Z) * extent.Z
	)
	return segment.CFrame.Position, half * 2
end

return RingGeometry
