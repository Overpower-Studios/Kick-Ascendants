--!strict
-- Orientierungszeichen der Ringmauer (T-052): Leuchtstreifen an Toren, Fenstern und Riegel-Durchlässen sowie das
-- Kernfeuer. Alle Teile kommen aus den Daten (Layout.Markers) und liegen in Workspace.Arena.Markers. Sie kollidieren
-- nicht, sind nicht abfragbar (Kamera, Raycasts, Drops) und tragen keinen Tag ArenaSolid.
-- Die Streifen liegen parallel zu den echten Wandsegmenten (gleiche Segmentberechnung wie ArenaBuilder), im Abstand
-- StripeStandoff vor der Fläche; so schweben sie nicht und stecken nicht in der Mauer.
-- Hälfte A wird aus den Daten gebaut, Hälfte B ist die Spiegelung mit Farbe von Team B; Teile auf der Mittelebene
-- (Mitteltore) sind neutral.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArenaConfig = require(Shared.Data.ArenaConfig)
local ArenaLayout = require(Shared.Data.Arenas.ArenaLayout)
local RingGeometry = require(Shared.Arena.RingGeometry)

local FOLDER_NAME = "Markers"
local STRIPE_MATERIAL = Enum.Material.Neon
local CYLINDER_UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- Roblox-Zylinder liegt auf der X-Achse
local FULL_TURN = 360 -- Grad
-- Lokale Z-Achse eines Wandsegments zeigt zum Ringmittelpunkt (CFrame.fromMatrix(pos, tangent, up)).
local FACE_INNER = 1
local FACE_OUTER = -1
local FACES = { Innen = FACE_INNER, Aussen = FACE_OUTER }
local SPOKE_SIDES = { Plus = 1, Minus = -1 } -- Seiten eines Riegels (lokal ±X)

type Segment = RingGeometry.Segment
type Mode = "Halves" | "Neutral"

-- Alles, was zum Bauen nötig ist.
type Context = {
	Layout: ArenaLayout.ArenaLayout,
	Markers: ArenaLayout.Markers,
	Folder: Folder,
	BottomY: number,
	TopY: number,
}

local ArenaMarkers = {}

local function mirror(plane: "X" | "Z", position: Vector3): Vector3
	if plane == "X" then
		return Vector3.new(-position.X, position.Y, position.Z)
	end
	return Vector3.new(position.X, position.Y, -position.Z)
end

local function mirrorCFrame(plane: "X" | "Z", cframe: CFrame): CFrame
	return CFrame.fromMatrix(mirror(plane, cframe.Position), mirror(plane, cframe.RightVector), mirror(plane, cframe.UpVector))
end

local function applyMarkerProperties(part: Part, color: Color3)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = color
	part.Material = STRIPE_MATERIAL
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function newStripe(name: string, cframe: CFrame, size: Vector3, color: Color3, parent: Instance)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	applyMarkerProperties(part, color)
	part.Parent = parent
end

-- "Halves": Hälfte A (Farbe Team A) und gespiegelt Hälfte B (Farbe Team B). "Neutral": einmal, neutrale Farbe.
local function place(context: Context, name: string, cframe: CFrame, size: Vector3, mode: Mode)
	local markers, layout = context.Markers, context.Layout
	if mode == "Neutral" then
		newStripe(name, cframe, size, markers.NeutralColor, context.Folder)
		return
	end
	newStripe(name .. "_A", cframe, size, layout.Teams.A.Color, context.Folder)
	newStripe(name .. "_B", mirrorCFrame(layout.MirrorPlane, cframe), size, layout.Teams.B.Color, context.Folder)
end

-- Liegt der Winkel auf der Mittelebene (Spiegelung ergibt denselben Winkel)?
local function isOnPlane(layout: ArenaLayout.ArenaLayout, angle: number): boolean
	local delta = (RingGeometry.mirrorAngle(layout.MirrorPlane, angle) - angle) % FULL_TURN
	return delta < RingGeometry.AngleTolerance or FULL_TURN - delta < RingGeometry.AngleTolerance
end

-- Streifen auf einer Wandfläche eines Segments: `x` = Mitte entlang des Segments (lokal), `length` = Länge,
-- Höhe von yMin bis yMax (Welt-Y), `face` = FACE_INNER/FACE_OUTER.
local function stripeOnSegment(
	context: Context,
	segment: Segment,
	face: number,
	x: number,
	length: number,
	yMin: number,
	yMax: number
): (CFrame, Vector3)
	local markers = context.Markers
	local normal = segment.Size.Z / 2 + markers.StripeStandoff + markers.StripeDepth / 2
	local localY = (yMin + yMax) / 2 - segment.CFrame.Position.Y
	return segment.CFrame * CFrame.new(x, localY, face * normal), Vector3.new(length, yMax - yMin, markers.StripeDepth)
end

-- Segmente eines Bogens der Wandplanung, genau wie sie der ArenaBuilder baut.
local function arcSegmentsOf(context: Context, ring: ArenaLayout.RingWall, arc: RingGeometry.Arc): { Segment }
	local layout = context.Layout
	return RingGeometry.arcSegments({
		Center = ArenaConfig.Center,
		Radius = ring.Radius,
		Thickness = ring.Thickness,
		AngleFrom = arc.From,
		AngleTo = arc.To,
		YMin = arc.YMin,
		YMax = arc.YMax,
		MaxLength = layout.SegmentMaxLength or ArenaLayout.DefaultSegmentMaxLength,
		MaxAngle = layout.SegmentMaxAngle or ArenaLayout.DefaultSegmentMaxAngle,
		CutStart = arc.CutStart,
		CutEnd = arc.CutEnd,
	})
end

local function sameAngle(a: number, b: number): boolean
	return math.abs(a - b) < RingGeometry.AngleTolerance
end

-- Senkrechte Streifen neben einer Torkante. `atEnd`: Torkante liegt am +X-Ende des Segments (Wand unterhalb des
-- Tors), sonst am -X-Ende. Streifen k liegt EdgeMargin + k * (Breite + Abstand) von der Kante entfernt.
local function gateEdgeStripes(
	context: Context,
	namePrefix: string,
	segment: Segment,
	atEnd: boolean,
	count: number,
	mode: Mode,
	mirroredPrefix: string? -- Mitteltor: Spiegelbild der Kante unter diesem Namen (neutral)
)
	local markers = context.Markers
	local pitch = markers.StripeWidth + markers.StripeSpacing
	local yMin = context.BottomY + markers.StripeBottomOffset
	for k = 0, count - 1 do
		local fromEdge = markers.EdgeMargin + k * pitch + markers.StripeWidth / 2
		assert(fromEdge + markers.StripeWidth / 2 <= segment.Size.X, "ArenaMarkers: Wandsegment zu kurz für " .. namePrefix)
		local x = if atEnd then segment.Size.X / 2 - fromEdge else fromEdge - segment.Size.X / 2
		for faceName, face in FACES do
			local cframe, size = stripeOnSegment(context, segment, face, x, markers.StripeWidth, yMin, markers.StripeTopY)
			local name = string.format("%s_%s_%d", namePrefix, faceName, k + 1)
			place(context, name, cframe, size, mode)
			if mirroredPrefix then
				local mirroredName = string.format("%s_%s_%d", mirroredPrefix, faceName, k + 1)
				place(context, mirroredName, mirrorCFrame(context.Layout.MirrorPlane, cframe), size, mode)
			end
		end
	end
end

local function buildGate(context: Context, ring: ArenaLayout.RingWall, gap: ArenaLayout.RingGap, arcs: { RingGeometry.Arc })
	local count = context.Markers.StripesPerRing[ring.Name]
	assert(count and count > 0, "ArenaMarkers: StripesPerRing fehlt für Ring " .. ring.Name)
	local halfAngle = RingGeometry.gateHalfAngle(gap.Width, ring.Radius - ring.Thickness / 2)
	local from, to = gap.Angle - halfAngle, gap.Angle + halfAngle
	local onPlane = isOnPlane(context.Layout, gap.Angle)
	local mode: Mode = if onPlane then "Neutral" else "Halves"
	local prefix = string.format("Gate_%s_%s", ring.Name, gap.Name)

	local found = 0
	for _, arc in arcs do
		if arc.IsWindowPiece then
			continue
		end
		if arc.CutEnd and sameAngle(arc.To, from) then
			local segments = arcSegmentsOf(context, ring, arc)
			gateEdgeStripes(context, prefix .. "_Lo", segments[#segments], true, count, mode, if onPlane then prefix .. "_Hi" else nil)
			found += 1
		elseif arc.CutStart and sameAngle(arc.From, to) then
			gateEdgeStripes(context, prefix .. "_Hi", arcSegmentsOf(context, ring, arc)[1], false, count, mode, if onPlane then prefix .. "_Lo" else nil)
			found += 1
		end
	end
	-- Mitteltor: nur eine Kante liegt in Hälfte A (die andere ist ihr Spiegelbild); sonst beide.
	assert(found == (if onPlane then 1 else 2), "ArenaMarkers: Torkanten von " .. ring.Name .. "/" .. gap.Name .. " nicht gefunden")
end

-- Waagrechte Streifen über und unter einem Fenster, auf den Wandstücken über und unter der Öffnung.
local function buildWindow(context: Context, ring: ArenaLayout.RingWall, window: ArenaLayout.RingWindow, arcs: { RingGeometry.Arc })
	local markers = context.Markers
	local halfAngle = RingGeometry.gateHalfAngle(window.Width, ring.Radius - ring.Thickness / 2)
	local from, to = window.Angle - halfAngle, window.Angle + halfAngle
	local onPlane = isOnPlane(context.Layout, window.Angle)
	local mode: Mode = if onPlane then "Neutral" else "Halves"
	local trim = markers.EdgeMargin * 2 -- Enden der Segmente ragen über die Fensterkante hinaus: kürzen
	local prefix = string.format("Window_%s_%s", ring.Name, window.Name)

	for _, arc in arcs do
		if not (arc.IsWindowPiece and sameAngle(arc.From, from) and sameAngle(arc.To, to)) then
			continue
		end
		local above = sameAngle(arc.YMin, window.YMax) -- Wandstück über dem Fenster, sonst darunter
		local yMin, yMax
		if above then
			yMin = window.YMax + markers.EdgeMargin
			yMax = yMin + markers.StripeWidth
		else
			yMax = window.YMin - markers.EdgeMargin
			yMin = yMax - markers.StripeWidth
		end
		if yMin < arc.YMin or yMax > arc.YMax then
			continue
		end
		local segments = arcSegmentsOf(context, ring, arc)
		for index, segment in segments do
			local startTrim = if index == 1 then trim else 0
			local endTrim = if index == #segments then trim else 0
			local length = segment.Size.X - startTrim - endTrim
			local x = (startTrim - endTrim) / 2
			for faceName, face in FACES do
				local cframe, size = stripeOnSegment(context, segment, face, x, length, yMin, yMax)
				local name = string.format("%s_%s_%s_%d", prefix, if above then "Oben" else "Unten", faceName, index)
				place(context, name, cframe, size, mode)
			end
		end
	end
end

-- Durchlässe eines Riegels: waagrechte Streifen über und unter dem Durchlass auf beiden Riegelseiten. Der Streifen
-- entfällt, wenn er ausserhalb von Boden und Decke läge (Durchlass reicht bis zum Boden).
local function buildSpoke(context: Context, spoke: ArenaLayout.Spoke)
	local markers = context.Markers
	local onPlane = isOnPlane(context.Layout, spoke.Angle)
	local mode: Mode = if onPlane then "Neutral" else "Halves"
	for k, opening in spoke.Openings or {} do
		local box = RingGeometry.spokeBox(
			ArenaConfig.Center,
			spoke.Angle,
			spoke.RadiusFrom,
			spoke.RadiusTo,
			spoke.Thickness,
			opening.YMin,
			opening.YMax
		)
		local rows = {
			Oben = { YMin = opening.YMax + markers.EdgeMargin, YMax = opening.YMax + markers.EdgeMargin + markers.StripeWidth },
			Unten = { YMin = opening.YMin - markers.EdgeMargin - markers.StripeWidth, YMax = opening.YMin - markers.EdgeMargin },
		}
		for rowName, row in rows do
			if row.YMin < context.BottomY or row.YMax > context.TopY then
				continue
			end
			for sideName, side in SPOKE_SIDES do
				-- spokeBox: lokal X = Dicke, Z = radial; der Streifen liegt auf der Dickenfläche (±X) und läuft radial.
				local normal = spoke.Thickness / 2 + markers.StripeStandoff + markers.StripeDepth / 2
				local center = box.CFrame * CFrame.new(side * normal, (row.YMin + row.YMax) / 2 - box.CFrame.Position.Y, 0)
				local radialSize = Vector3.new(markers.StripeDepth, markers.StripeWidth, box.Size.Z - 2 * markers.EdgeMargin)
				place(context, string.format("Spoke_%s_%d_%s_%s", spoke.Name, k, rowName, sideName), center, radialSize, mode)
			end
		end
	end
end

local function buildCoreFire(context: Context)
	local fire = context.Markers.CoreFire
	if not fire then
		return
	end
	local height = fire.YMax - fire.YMin
	local center = Vector3.new(ArenaConfig.Center.X, fire.YMin + height / 2, ArenaConfig.Center.Z)
	local part = Instance.new("Part")
	part.Name = "Kernfeuer"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(height, fire.Diameter, fire.Diameter)
	part.CFrame = CFrame.new(center) * CYLINDER_UPRIGHT
	applyMarkerProperties(part, fire.Color)
	part.Transparency = fire.Transparency
	part.Parent = context.Folder
end

-- Baut alle Marker des Layouts unter `parent` (Ordner "Markers"). Liefert nil, wenn das Layout keine Marker hat
-- oder Markers.Enabled aus ist.
function ArenaMarkers.build(layout: ArenaLayout.ArenaLayout, parent: Instance): Folder?
	local markers = layout.Markers
	if not markers or not markers.Enabled then
		return nil
	end
	local floor = layout.Floor
	local clearance = layout.CeilingClearance
	assert(floor and clearance, "ArenaMarkers: Floor und CeilingClearance nötig")

	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	local context: Context = {
		Layout = layout,
		Markers = markers,
		Folder = folder,
		BottomY = floor.TopY,
		TopY = ArenaConfig.MaxHeight + clearance,
	}

	for _, ring in layout.RingWalls or {} do
		local arcs = RingGeometry.planRingArcs(ring, layout.MirrorPlane, context.BottomY, context.TopY)
		for _, gap in ring.Gaps do
			buildGate(context, ring, gap, arcs)
		end
		for _, window in ring.Windows do
			buildWindow(context, ring, window, arcs)
		end
	end
	for _, spoke in layout.Spokes or {} do
		buildSpoke(context, spoke)
	end
	for _, spoke in layout.CenterSpokes or {} do
		buildSpoke(context, spoke)
	end
	buildCoreFire(context)

	folder.Parent = parent
	return folder
end

return ArenaMarkers
