--!strict
-- Sichtbarer Randschleier (T-042, Platzhalter): markiert, wo die Randzone (Rückdruck) beginnt.
-- Lage aus ArenaConfig (nur lesen), Optik aus ArenaLayout.BoundaryVisual. Rein optisch:
-- kein Collide/Query/Touch, kein Tag ArenaSolid. Material SmoothPlastic: Transparenz und Farbe
-- bleiben exakt steuerbar und es gibt keine animierte Textur, die Rechenzeit kostet.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArenaConfig = require(Shared.Data.ArenaConfig)
local ArenaLayout = require(Shared.Data.Arenas.ArenaLayout)

local FOLDER_NAME = "Boundary"
local MIN_SEGMENTS = 3
local CYLINDER_UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- Roblox-Zylinder liegt auf der X-Achse

local BoundaryVisual = {}

local function style(part: Part, visual: ArenaLayout.BoundaryVisual)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = visual.Color
	part.Transparency = visual.Transparency
end

function BoundaryVisual.build(layout: ArenaLayout.ArenaLayout, arena: Folder): Folder?
	local visual = layout.BoundaryVisual
	if not visual or not visual.Enabled then
		return nil
	end
	assert(visual.Segments >= MIN_SEGMENTS, "BoundaryVisual: zu wenige Segmente")

	local center = ArenaConfig.Center
	local innerRadius = ArenaConfig.Radius - ArenaConfig.SoftZoneWidth
	local topY = ArenaConfig.MaxHeight - ArenaConfig.SoftZoneWidth
	local floor = layout.SafetyFloor
	local bottomY = if floor and floor.Enabled then floor.Y else layout.Bounds.Min.Y
	assert(topY > bottomY and innerRadius > 0, "BoundaryVisual: ungültige Randzone")

	local height = topY - bottomY
	local midY = (topY + bottomY) / 2
	local width = 2 * innerRadius * math.tan(math.pi / visual.Segments) + visual.SegmentOverlap
	-- Innenfläche liegt genau auf dem Innenradius, die Dicke zeigt nach aussen.
	local centerRadius = innerRadius + visual.Thickness / 2

	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME

	if visual.ShowWalls ~= false then
		for i = 0, visual.Segments - 1 do
			local angle = 2 * math.pi * i / visual.Segments
			local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local position = Vector3.new(center.X, midY, center.Z) + direction * centerRadius
			local part = Instance.new("Part")
			part.Name = string.format("Wall_%02d", i + 1)
			part.Size = Vector3.new(width, height, visual.Thickness)
			part.CFrame = CFrame.lookAt(position, Vector3.new(center.X, midY, center.Z))
			style(part, visual)
			part.Parent = folder
		end
	end

	if visual.ShowCeiling then
		local disc = Instance.new("Part")
		disc.Name = "Ceiling"
		disc.Shape = Enum.PartType.Cylinder
		-- Durchmesser über die Ecken des Vielecks (Innenradius ist nur der Abstand zur Wandmitte), sonst bleibt oben eine Lücke.
		local cornerDiameter = 2 * innerRadius / math.cos(math.pi / visual.Segments)
		disc.Size = Vector3.new(visual.Thickness, cornerDiameter, cornerDiameter)
		disc.CFrame = CFrame.new(center.X, topY, center.Z) * CYLINDER_UPRIGHT
		style(disc, visual)
		disc.Parent = folder
	end

	folder.Parent = arena
	return folder
end

return BoundaryVisual
