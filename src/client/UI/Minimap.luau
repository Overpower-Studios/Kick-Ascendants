--!strict
-- Minimap (T-030): 2D-Draufsicht (X/Z, Y wird ignoriert) in der oberen rechten Ecke.
-- Nordfest (keine Rotation nach Blickrichtung), aber fuer das eigene Team so gedreht, dass der eigene
-- Hort immer links liegt. Marker kommen aus Pools und werden mit fester Rate (MinimapUpdateRate) gesetzt.
-- Platzhalter-Formen (Quadrate/Kreise/Raute), keine Assets.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalData = require(Shared.Data.CrystalMode)
local ActiveArena = require(Shared.Data.Arenas.Active)
local ArenaLayout = require(Shared.Data.Arenas.ArenaLayout)
local ArenaConfig = require(Shared.Data.ArenaConfig)
local HudConfig = require(Shared.Data.HudConfig)
local RingGeometry = require(Shared.Arena.RingGeometry)

local TAG_CRYSTAL = "Crystal"
local TAG_VAULT = "Vault"
local ATTR_TEAM = "Team"
local ATTR_STORED = "Stored"
local ATTR_CARRIED = "CarriedCrystals"
local ATTR_IS_DROP = "IsDrop"

-- Layout. Oben rechts: T-028 (Timer/Scores) liegt mittig oben, Trage-Anzeige/Hinweise unten bzw. mittig;
-- Mobile-Sprung-/Aktionsknoepfe liegen unten rechts.
local GUI_NAME = "Minimap"
local GUI_DISPLAY_ORDER = 5
local ANCHOR_MARGIN = 8 -- px zum Bildschirmrand
local WIDTH_SCALE = 0.17 -- Anteil der Bildschirmbreite
local MAX_WIDTH = 300 -- px
local MIN_WIDTH = 130 -- px
local MAX_HEIGHT_SCALE = 0.35 -- Karte belegt hoechstens diesen Anteil der Bildschirmhoehe (Abstand zu Mobile-Knoepfen)
local MAP_PADDING = 20 -- Studs Rand um die Arena-Bounds

local PANEL_COLOR = Color3.fromRGB(15, 18, 25)
local PANEL_TRANSPARENCY = 0.35
local PANEL_STROKE_COLOR = Color3.fromRGB(200, 200, 210)
local DIVIDER_COLOR = Color3.fromRGB(120, 120, 135)
local CRYSTAL_COLOR = Color3.fromRGB(150, 235, 255)
local DROP_COLOR = Color3.fromRGB(255, 255, 255)
local SELF_COLOR = Color3.fromRGB(255, 255, 255)
local CARRIER_OUTLINE = Color3.fromRGB(255, 220, 60)
local FALLBACK_TEAM_COLOR = Color3.fromRGB(170, 170, 170)

-- Marker-Groessen: Anteil der Kartenbreite, mit Mindestgroesse in px (bleibt auf kleinen Karten lesbar,
-- ohne dass ein Hort-Marker ein Drittel der Kartenhoehe belegt). Bei 227 px Breite ca. 4/8/10/18/20 px.
local SIZE_FRACTION = {
	Crystal = 0.016,
	Mate = 0.035,
	Self = 0.045,
	Vault = 0.08,
	Carrier = 0.09,
}
local SIZE_MIN = {
	Crystal = 3,
	Mate = 6,
	Self = 8,
	Vault = 14,
	Carrier = 16,
}
local EMPTY_VAULT_TRANSPARENCY = 0.45 -- Teamfarbe bleibt erkennbar
local EMPTY_VAULT_TEXT_TRANSPARENCY = 0.35

local Config = HudConfig.Minimap
local SHAPES_NAME = "ArenaShapes"
local MARKER_MIN_ZINDEX = 2 -- Marker und Divider liegen darueber (auch bei ZIndexBehavior.Global)
local SHAPE_ZINDEX = 1 -- wie das Kartenpanel (Map, ZIndex 1): als Nachfahre ueber dem Hintergrund, unter den Markern
local SHAPES_CONTAINER_ZINDEX = 1

local Minimap = {}

-- Statischer Umriss: Weltmitte (X/Z) und Weltgroesse (X/Z).
type Shape = {
	frame: Frame,
	center: Vector3,
	sizeX: number,
	sizeZ: number,
	rotation: number, -- Grad, im Uhrzeigersinn auf dem Bildschirm (Hälfte-A-Orientierung; Team-Drehung ändert sie nicht)
}

type Pool = {
	kind: string, -- Schluessel in SIZE_FRACTION / SIZE_MIN
	items: { Frame },
	used: number,
	shown: number,
	create: () -> Frame,
}

local mapWidth = MIN_WIDTH -- aktuelle Kartengroesse in px (siehe layout())
local mapHeight = MIN_WIDTH
local started = false
local connections: { RBXScriptConnection } = {}
local gui: ScreenGui? = nil
local mapFrame: Frame? = nil

local bounds = ActiveArena.Bounds
local minX = bounds.Min.X - MAP_PADDING
local maxX = bounds.Max.X + MAP_PADDING
local minZ = bounds.Min.Z - MAP_PADDING
local maxZ = bounds.Max.Z + MAP_PADDING
local centerX = (bounds.Min.X + bounds.Max.X) / 2

local flipped = false -- 180 Grad gedreht (eigener Hort lag rechts)

local crystalPool: Pool
local matePool: Pool
local vaultPool: Pool
local selfMarker: Frame
local carrierMarker: Frame
local carrierLabel: TextLabel
local carrierHolder: Player? = nil
local shapes: { Shape } = {}
local shapesFlipped = false -- Drehung, mit der die Umrisse zuletzt platziert wurden
local vaultList: { BasePart } = {} -- pro Tick einmal gefuellt, wiederverwendet

local function markerSize(kind: string): number
	return math.max(SIZE_MIN[kind], math.round(mapWidth * SIZE_FRACTION[kind]))
end

local function newPool(kind: string, create: () -> Frame): Pool
	return { kind = kind, items = {}, used = 0, shown = 0, create = create }
end

local function acquire(pool: Pool): Frame
	pool.used += 1
	local item = pool.items[pool.used]
	if not item then
		item = pool.create()
		pool.items[pool.used] = item
	end
	item.Visible = true
	return item
end

-- Blendet alle in diesem Durchlauf nicht benutzten Eintraege aus.
local function finish(pool: Pool)
	for i = pool.used + 1, pool.shown do
		pool.items[i].Visible = false
	end
	pool.shown = pool.used
	pool.used = 0
end

-- `sizeX`/`sizeY` (px, Rückfall `sizeX`): geklemmte Teile bleiben vollstaendig innerhalb der Karte, je Achse getrennt.
local function toScale(position: Vector3, sizeX: number, sizeY: number?): UDim2
	local marginU = sizeX / 2 / mapWidth
	local marginV = (sizeY or sizeX) / 2 / mapHeight
	local u = math.clamp((position.X - minX) / (maxX - minX), marginU, 1 - marginU)
	local v = math.clamp((position.Z - minZ) / (maxZ - minZ), marginV, 1 - marginV)
	if flipped then
		u = 1 - u
		v = 1 - v
	end
	return UDim2.fromScale(u, v)
end

local function makeFrame(kind: string, color: Color3, round: boolean): Frame
	local size = markerSize(kind)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size, size)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.ZIndex = MARKER_MIN_ZINDEX
	if round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
	end
	frame.Parent = mapFrame
	return frame
end

local function addStroke(frame: Frame, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = frame
end

local function addLabel(parent: Frame, name: string): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.ZIndex = parent.ZIndex + 1
	label.Text = ""
	label.Parent = parent
	return label
end

local function createVaultMarker(): Frame
	local frame = makeFrame("Vault", FALLBACK_TEAM_COLOR, false)
	frame.ZIndex = 2
	addStroke(frame, Color3.new(1, 1, 1), 1)
	addLabel(frame, "Count")
	return frame
end

local function createCarrierMarker(): Frame
	local holder = makeFrame("Carrier", Color3.new(1, 1, 1), false)
	holder.BackgroundTransparency = 1
	holder.ZIndex = 6
	-- Raute (45 Grad gedrehtes Quadrat) mit auffaelligem Rand; Zahl bleibt ungedreht darueber.
	local diamond = Instance.new("Frame")
	diamond.Name = "Diamond"
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.fromScale(0.5, 0.5)
	diamond.Size = UDim2.fromScale(0.75, 0.75)
	diamond.Rotation = 45
	diamond.BorderSizePixel = 0
	diamond.ZIndex = 6
	diamond.Parent = holder
	addStroke(diamond, CARRIER_OUTLINE, 2)
	carrierLabel = addLabel(holder, "Count")
	carrierLabel.ZIndex = 7
	return holder
end

local function teamColor(teamName: unknown, fallback: Color3?): Color3
	if type(teamName) == "string" then
		local team = Teams:FindFirstChild(teamName)
		if team and team:IsA("Team") then
			return team.TeamColor.Color
		end
	end
	return fallback or FALLBACK_TEAM_COLOR
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function carriedOf(player: Player): number
	local value = player:GetAttribute(ATTR_CARRIED)
	return if type(value) == "number" then value else 0
end

local function updateVaults(localTeam: Team?)
	local ownVaultX: number? = nil
	table.clear(vaultList)
	for _, instance in CollectionService:GetTagged(TAG_VAULT) do
		if not instance:IsA("BasePart") then
			continue
		end
		table.insert(vaultList, instance)
		local teamName = instance:GetAttribute(ATTR_TEAM)
		if localTeam and teamName == localTeam.Name then
			ownVaultX = instance.Position.X
		end
	end
	-- Drehung nur anhand des eigenen Horts; ohne Team bleibt die Ausrichtung unveraendert.
	if ownVaultX ~= nil then
		flipped = ownVaultX > centerX
	end

	local vaultSize = markerSize("Vault")
	for _, instance in vaultList do
		local marker = acquire(vaultPool)
		local stored = instance:GetAttribute(ATTR_STORED)
		local count = if type(stored) == "number" then stored else 0
		local label = marker:FindFirstChild("Count") :: TextLabel
		marker.BackgroundColor3 = teamColor(instance:GetAttribute(ATTR_TEAM), instance.Color)
		marker.Position = toScale(instance.Position, vaultSize)
		label.Text = tostring(count)
		-- Leerer Hort: blasser
		marker.BackgroundTransparency = if count > 0 then 0 else EMPTY_VAULT_TRANSPARENCY
		label.TextTransparency = if count > 0 then 0 else EMPTY_VAULT_TEXT_TRANSPARENCY
	end
	finish(vaultPool)
end

local function updateCrystals()
	local crystalSize = markerSize("Crystal")
	for _, instance in CollectionService:GetTagged(TAG_CRYSTAL) do
		if not instance:IsA("BasePart") then
			continue
		end
		local marker = acquire(crystalPool)
		marker.Position = toScale(instance.Position, crystalSize)
		marker.BackgroundColor3 = if instance:GetAttribute(ATTR_IS_DROP) == true then DROP_COLOR else CRYSTAL_COLOR
	end
	finish(crystalPool)
end

local function updatePlayers(localPlayer: Player, localTeam: Team?)
	local mateSize = markerSize("Mate")
	local bestPlayer: Player? = nil
	local bestCarried = 0
	for _, player in Players:GetPlayers() do
		if player == localPlayer then
			continue
		end
		local team = player.Team
		if team == nil then
			continue
		end
		if team == localTeam then
			local root = getRoot(player)
			if root then
				local marker = acquire(matePool)
				marker.BackgroundColor3 = team.TeamColor.Color
				marker.Position = toScale(root.Position, mateSize)
			end
		else
			local carried = carriedOf(player)
			-- Bei Gleichstand bleibt der bisherige Traeger markiert (kein Flackern).
			if carried > bestCarried or (carried == bestCarried and carried > 0 and player == carrierHolder) then
				if getRoot(player) then
					bestPlayer = player
					bestCarried = carried
				end
			end
		end
	end
	finish(matePool)

	carrierHolder = bestPlayer
	if bestPlayer then
		local root = getRoot(bestPlayer)
		if root then
			carrierMarker.Visible = true
			carrierMarker.Position = toScale(root.Position, markerSize("Carrier"))
			carrierLabel.Text = tostring(bestCarried)
			local diamond = carrierMarker:FindFirstChild("Diamond") :: Frame
			diamond.BackgroundColor3 = if bestPlayer.Team then bestPlayer.Team.TeamColor.Color else FALLBACK_TEAM_COLOR
		else
			carrierMarker.Visible = false
		end
	else
		carrierMarker.Visible = false
	end

	local ownRoot = getRoot(localPlayer)
	if ownRoot then
		selfMarker.Visible = true
		selfMarker.Position = toScale(ownRoot.Position, markerSize("Self"))
	else
		selfMarker.Visible = false
	end
end

-- Spiegelt eine Position der Hälfte A an der Mittelebene (wie ArenaBuilder).
local function mirrorPosition(position: Vector3): Vector3
	if ActiveArena.MirrorPlane == "X" then
		return Vector3.new(-position.X, position.Y, position.Z)
	end
	return Vector3.new(position.X, position.Y, -position.Z)
end

local function keepPosition(position: Vector3): Vector3
	return position
end

local function shapeTransparency(topY: number): number
	local range = bounds.Max.Y - bounds.Min.Y
	local t = if range > 0 then math.clamp((topY - bounds.Min.Y) / range, 0, 1) else 0
	return Config.ShapeTransparencyLow + (Config.ShapeTransparencyHigh - Config.ShapeTransparencyLow) * t
end

local function addShape(
	container: Frame,
	name: string,
	center: Vector3,
	sizeX: number,
	sizeZ: number,
	topY: number,
	round: boolean
): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Config.ShapeColor
	frame.BackgroundTransparency = shapeTransparency(topY)
	frame.BorderSizePixel = 0
	frame.ZIndex = SHAPE_ZINDEX
	if round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
	end
	frame.Parent = container
	table.insert(shapes, { frame = frame, center = center, sizeX = sizeX, sizeZ = sizeZ, rotation = 0 })
	return frame
end

-- Mauerteil (Ringmauer, T-049): gedrehtes Rechteck. `sizeX` liegt entlang der lokalen X-Achse des Teils
-- (`rotation`: Winkel dieser Achse in Grad auf dem Bildschirm), `sizeZ` quer dazu. Farbe/Transparenz aus der Config,
-- nicht nach Hoehe abgestuft.
local function addWall(
	container: Frame,
	name: string,
	center: Vector3,
	sizeX: number,
	sizeZ: number,
	rotation: number,
	transparency: number
)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Config.WallColor
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.ZIndex = SHAPE_ZINDEX
	frame.Parent = container
	table.insert(shapes, { frame = frame, center = center, sizeX = sizeX, sizeZ = sizeZ, rotation = rotation })
end

-- Teile, die auf derselben Stelle uebereinander liegen (Fenster: Stueck unten und oben), addieren ihre Deckkraft.
-- Je Teil so viel Transparenz, dass der Stapel insgesamt `target` ergibt.
local function stackedTransparency(target: number, stack: number): number
	return target ^ (1 / math.max(stack, 1))
end

-- Mauerteil der Hälfte A (`mirrored` = false) oder dessen Spiegelbild (Hälfte B).
local function addWallSegment(
	container: Frame,
	name: string,
	segment: RingGeometry.Segment,
	mirrored: boolean,
	transparency: number
)
	local right = segment.CFrame.RightVector
	local position = segment.CFrame.Position
	if mirrored then
		position = mirrorPosition(position)
		right = mirrorPosition(right)
	end
	local rotation = math.deg(math.atan2(right.Z, right.X))
	addWall(container, name, position, segment.Size.X, segment.Size.Z, rotation, transparency)
end

-- Plattform (T-050): gedrehtes Rechteck wie ein Mauerteil, aber in Umrissfarbe und nach Oberkante `topY` abgestuft
-- (wie Inseln und Pfeiler, T-044). Heimbruecken und Frontkanzeln.
local function addPlatformSegment(
	container: Frame,
	name: string,
	segment: RingGeometry.Segment,
	mirrored: boolean,
	topY: number
)
	local right = segment.CFrame.RightVector
	local position = segment.CFrame.Position
	if mirrored then
		position = mirrorPosition(position)
		right = mirrorPosition(right)
	end
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Config.ShapeColor
	frame.BackgroundTransparency = shapeTransparency(topY)
	frame.BorderSizePixel = 0
	frame.ZIndex = SHAPE_ZINDEX
	frame.Parent = container
	table.insert(shapes, {
		frame = frame,
		center = position,
		sizeX = segment.Size.X,
		sizeZ = segment.Size.Z,
		rotation = math.deg(math.atan2(right.Z, right.X)),
	})
end

local function addRingWalls(container: Frame)
	local floor = ActiveArena.Floor
	local clearance = ActiveArena.CeilingClearance
	if not floor or not clearance then
		return
	end
	local bottomY = floor.TopY
	local topY = ArenaConfig.MaxHeight + clearance
	local maxLength = ActiveArena.SegmentMaxLength or ArenaLayout.DefaultSegmentMaxLength
	local maxAngle = ActiveArena.SegmentMaxAngle or ArenaLayout.DefaultSegmentMaxAngle

	for _, ring in ActiveArena.RingWalls or {} do
		for _, piece in
			RingGeometry.ringWallPieces(
				ring,
				ActiveArena.MirrorPlane,
				ArenaConfig.Center,
				bottomY,
				topY,
				maxLength,
				maxAngle
			)
		do
			local transparency = if piece.IsWindowPiece
				then stackedTransparency(Config.WindowTransparency, piece.Stack)
				else Config.WallTransparency
			local name = if piece.IsWindowPiece then "WallWindow" else "Wall"
			addWallSegment(container, name, piece.Segment, false, transparency)
			addWallSegment(container, name, piece.Segment, true, transparency)
		end
	end

	local contact = ActiveArena.ContactTolerance or ArenaLayout.DefaultContactTolerance
	local passable = ActiveArena.MinGateWidth or contact

	local function addSpoke(spoke: ArenaLayout.Spoke, onPlane: boolean)
		-- Riegel mit passierbarem Raum darunter oder darueber (Heimbruecke) sind Plattformen, keine Mauern (T-050).
		local platform = RingGeometry.spokeClosure(spoke, bottomY, topY, contact, passable) ~= "Closes"
		local pieces = RingGeometry.spokeHeightPieces(spoke, bottomY, topY)
		if platform then
			for _, piece in pieces do
				local box = RingGeometry.spokeBox(
					ArenaConfig.Center,
					spoke.Angle,
					spoke.RadiusFrom - RingGeometry.SpokeRingOverlap,
					spoke.RadiusTo + RingGeometry.SpokeRingOverlap,
					spoke.Thickness,
					piece.YMin,
					piece.YMax
				)
				addPlatformSegment(container, "Platform", box, false, piece.YMax)
				if not onPlane then
					addPlatformSegment(container, "Platform", box, true, piece.YMax)
				end
			end
			return
		end
		local hasOpening = spoke.Openings ~= nil and #spoke.Openings > 0
		local transparency = if hasOpening
			then stackedTransparency(Config.OpeningTransparency, #pieces)
			else Config.WallTransparency
		local name = if hasOpening then "SpokeGate" else "Spoke"
		for _, piece in pieces do
			local box = RingGeometry.spokeBox(
				ArenaConfig.Center,
				spoke.Angle,
				spoke.RadiusFrom - RingGeometry.SpokeRingOverlap,
				spoke.RadiusTo + RingGeometry.SpokeRingOverlap,
				spoke.Thickness,
				piece.YMin,
				piece.YMax
			)
			addWallSegment(container, name, box, false, transparency)
			if not onPlane then
				addWallSegment(container, name, box, true, transparency)
			end
		end
	end
	for _, spoke in ActiveArena.Spokes or {} do
		addSpoke(spoke, false)
	end
	for _, spoke in ActiveArena.CenterSpokes or {} do
		addSpoke(spoke, true)
	end

	-- Bogen-Plattformen (Frontkanzeln): dieselben Segmente wie der Builder
	local function addLedge(ledge: ArenaLayout.Ledge, onPlane: boolean)
		for _, segment in RingGeometry.ledgeSegments(ledge, { Center = ArenaConfig.Center, MaxLength = maxLength, MaxAngle = maxAngle }) do
			addPlatformSegment(container, "Platform", segment, false, ledge.YMax)
			if not onPlane then
				addPlatformSegment(container, "Platform", segment, true, ledge.YMax)
			end
		end
	end
	for _, ledge in ActiveArena.Ledges or {} do
		addLedge(ledge, false)
	end
	for _, ledge in ActiveArena.CenterLedges or {} do
		addLedge(ledge, true)
	end
end

-- Groesse und Lage aller Umrisse (px). Aufruf bei Groessenaenderung und wenn `flipped` wechselt.
local function placeShapes()
	local spanX = maxX - minX
	local spanZ = maxZ - minZ
	for _, shape in shapes do
		local w = math.max(Config.MinShapePx, math.round(shape.sizeX / spanX * mapWidth))
		local h = math.max(Config.MinShapePx, math.round(shape.sizeZ / spanZ * mapHeight))
		shape.frame.Size = UDim2.fromOffset(w, h)
		shape.frame.Rotation = shape.rotation
		-- achsenparallele Huelle des gedrehten Rechtecks klemmen
		local r = math.rad(shape.rotation)
		local cosR, sinR = math.abs(math.cos(r)), math.abs(math.sin(r))
		shape.frame.Position = toScale(shape.center, w * cosR + h * sinR, w * sinR + h * cosR)
	end
	shapesFlipped = flipped
end

-- Erzeugt alle Umrisse einmal aus dem Layout (Hälfte A, gespiegelte Hälfte B, Mittelstücke).
local function buildShapes(container: Frame)
	table.clear(shapes)
	local halves = {
		{ transform = keepPosition, team = ActiveArena.Teams.A },
		{ transform = mirrorPosition, team = ActiveArena.Teams.B },
	}

	addRingWalls(container)

	local function addPillar(name: string, pillar: ArenaLayout.Pillar, position: Vector3)
		local platform = pillar.TopPlatformSize
		local topY = pillar.Position.Y + pillar.Height
		if platform and pillar.TopPlatformShape == "Cylinder" then
			-- ein Kreis in Plattformgroesse (Achsturm)
			addShape(container, name, position, platform.X, platform.X, topY + platform.Y, true)
			return
		end
		addShape(container, name, position, pillar.Diameter, pillar.Diameter, topY, true)
		if platform then
			addShape(container, name .. "Platform", position, platform.X, platform.Z, topY + platform.Y, false)
		end
	end

	for _, half in halves do
		for _, island in ActiveArena.Islands do
			addShape(
				container,
				"Island",
				half.transform(island.Position),
				island.Size.X,
				island.Size.Z,
				island.Position.Y + island.Size.Y / 2,
				false
			)
		end

		for _, pillar in ActiveArena.Pillars or {} do
			addPillar("Pillar", pillar, half.transform(pillar.Position))
		end

		local spawnSize = ActiveArena.SpawnMarkerSize
		addShape(
			container,
			"Spawn",
			half.transform(ActiveArena.SpawnPosition),
			spawnSize.X,
			spawnSize.Z,
			ActiveArena.SpawnPosition.Y + spawnSize.Y / 2,
			false
		)

		for _, ring in ActiveArena.Rings or {} do
			local outerDiameter = ring.InnerDiameter + 2 * ring.Thickness
			-- schmal quer zur Durchflugachse: Tiefe entlang der Achse, Aussendurchmesser quer dazu
			local sizeX = if ring.Axis == "X" then ring.Thickness else outerDiameter
			local sizeZ = if ring.Axis == "X" then outerDiameter else ring.Thickness
			addShape(
				container,
				"Ring",
				half.transform(ring.Center),
				sizeX,
				sizeZ,
				ring.Center.Y + outerDiameter / 2,
				false
			)
		end

		for _, beacon in ActiveArena.Beacons or {} do
			local diameter = math.max(beacon.ShaftDiameter, beacon.HeadSize.X, beacon.HeadSize.Z)
			local frame = addShape(
				container,
				"Beacon",
				half.transform(beacon.Position),
				diameter,
				diameter,
				beacon.Position.Y + beacon.ShaftHeight + beacon.HeadSize.Y,
				true
			)
			addStroke(frame, half.team.Color, Config.BeaconStrokePx)
		end
	end

	for _, piece in ActiveArena.CenterPieces or {} do
		addPillar("CenterPiece", piece, piece.Position)
	end
end

local function update()
	local localPlayer = Players.LocalPlayer
	local localTeam = localPlayer.Team
	updateVaults(localTeam) -- zuerst: setzt `flipped`
	if flipped ~= shapesFlipped then
		placeShapes()
	end
	updateCrystals()
	updatePlayers(localPlayer, localTeam)
end

local function setSquare(frame: Frame, size: number)
	frame.Size = UDim2.fromOffset(size, size)
end

-- Kartengroesse aus der Bildschirmgroesse: `WIDTH_SCALE` der Breite (min MIN_WIDTH, max MAX_WIDTH), Seitenverhaeltnis
-- der Arena, Hoehe hoechstens MAX_HEIGHT_SCALE der Bildschirmhoehe. Danach Marker neu skalieren.
local function layout()
	if not gui or not mapFrame then
		return
	end
	local screenSize = gui.AbsoluteSize
	if screenSize.X <= 0 or screenSize.Y <= 0 then
		return
	end
	local aspect = (maxX - minX) / (maxZ - minZ)
	local width = math.clamp(screenSize.X * WIDTH_SCALE, MIN_WIDTH, MAX_WIDTH)
	width = math.max(MIN_WIDTH, math.min(width, screenSize.Y * MAX_HEIGHT_SCALE * aspect))
	mapWidth = math.floor(width)
	mapHeight = math.floor(width / aspect)
	mapFrame.Size = UDim2.fromOffset(mapWidth, mapHeight)

	for _, pool in { crystalPool, matePool, vaultPool } do
		local size = markerSize(pool.kind)
		for _, item in pool.items do
			setSquare(item, size)
		end
	end
	setSquare(selfMarker, markerSize("Self"))
	setSquare(carrierMarker, markerSize("Carrier"))
	placeShapes()
end

local function buildGui()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local screen = Instance.new("ScreenGui")
	screen.Name = GUI_NAME
	screen.ResetOnSpawn = false
	screen.DisplayOrder = GUI_DISPLAY_ORDER
	screen.IgnoreGuiInset = false -- unterhalb der Roblox-Topbar

	local frame = Instance.new("Frame")
	frame.Name = "Map"
	frame.AnchorPoint = Vector2.new(1, 0)
	frame.Position = UDim2.new(1, -ANCHOR_MARGIN, 0, ANCHOR_MARGIN)
	frame.Size = UDim2.fromOffset(mapWidth, mapHeight) -- wird in layout() gesetzt
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = PANEL_TRANSPARENCY
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true

	addStroke(frame, PANEL_STROKE_COLOR, 1)

	-- Mittellinie als Orientierung fuer die gespiegelte Karte
	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.AnchorPoint = Vector2.new(0.5, 0)
	divider.Position = UDim2.fromScale(0.5, 0)
	divider.Size = UDim2.new(0, 1, 1, 0)
	divider.BackgroundColor3 = DIVIDER_COLOR
	divider.BackgroundTransparency = 0.5
	divider.BorderSizePixel = 0
	divider.ZIndex = MARKER_MIN_ZINDEX
	divider.Parent = frame

	if Config.ShowArenaShapes then
		local container = Instance.new("Frame")
		container.Name = SHAPES_NAME
		container.BackgroundTransparency = 1
		container.BorderSizePixel = 0
		container.Size = UDim2.fromScale(1, 1)
		container.ZIndex = SHAPES_CONTAINER_ZINDEX
		container.Parent = frame
		buildShapes(container)
	end

	frame.Parent = screen
	screen.Parent = playerGui
	gui = screen
	mapFrame = frame
end

function Minimap.Start()
	if started then
		return
	end
	started = true
	buildGui()

	crystalPool = newPool("Crystal", function()
		return makeFrame("Crystal", CRYSTAL_COLOR, false)
	end)
	matePool = newPool("Mate", function()
		local marker = makeFrame("Mate", FALLBACK_TEAM_COLOR, true)
		marker.ZIndex = 3
		return marker
	end)
	vaultPool = newPool("Vault", createVaultMarker)

	selfMarker = makeFrame("Self", SELF_COLOR, true)
	selfMarker.ZIndex = 4
	addStroke(selfMarker, Color3.fromRGB(20, 20, 20), 2)
	carrierMarker = createCarrierMarker()
	layout()
	if gui then
		table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	end

	local interval = 1 / CrystalData.MinimapUpdateRate
	local elapsed = interval -- erster Durchlauf sofort
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt: number)
			elapsed += dt
			if elapsed >= interval then
				elapsed %= interval
				update()
			end
		end)
	)
end

function Minimap.Stop()
	if not started then
		return
	end
	started = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if gui then
		gui:Destroy()
		gui = nil
	end
	mapFrame = nil
end

return Minimap
