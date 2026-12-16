--!strict
-- Berechnet die Quader-Segmente eines Windtors (T-043). Gemeinsam genutzt von ArenaBuilder (Bauen)
-- und ArenaValidator (Layout-Prüfung), damit beide dieselbe Geometrie sehen.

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
