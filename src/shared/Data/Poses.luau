--!strict
-- Posen als Daten (T-107, T-126: athletische Ueberarbeitung der Bodenposen; eigene Daten, keine Vorlage).
-- Eine Pose = Gelenkname -> { rot, pos }. Nicht genannte Gelenke bleiben auf 0 (Grundstellung).
-- rot: Vector3 in Grad, angewandt als CFrame.Angles(x, y, z) (Reihenfolge XYZ) auf Gelenk.Transform (Motor6D oder AnimationConstraint).
-- pos: Vector3 in Studs, Versatz im Gelenk (vor der Drehung, im Raum des Gelenks); nil = 0.
-- Achsen (Figur blickt nach -Z, rechts = +X): Schulter z negativ = linker Arm nach aussen/oben, z positiv = rechter Arm;
--   Schulter/Huefte x positiv = Arm/Bein nach vorn; Taille x negativ = Rumpf nach vorn geneigt; Knie x negativ = gebeugt;
--   Fuss (Ankle) x positiv = Zehen hoch.
-- Neue Posen (T-110 ff.) werden nur hier als Daten ergaenzt (Gegenseite per Mirror). Nur R15-Gelenknamen.
-- Alle Rumpf-Winkel (Root/Waist/Neck) sind klein gehalten, damit Pose + Athletik-Schicht unter TorsoJointMaxAngle bleiben.

local AnimationConfig = require(script.Parent.AnimationConfig)

export type JointPose = {
	rot: Vector3,
	pos: Vector3?,
}

export type Pose = { [string]: JointPose }

-- Alle Gelenke der R15-Figur, die Posen steuern duerfen (Gelenknamen; Gelenk = Motor6D oder AnimationConstraint).
local jointNames: { string } = table.freeze({
	"Root",
	"Waist",
	"Neck",
	"LeftShoulder",
	"LeftElbow",
	"LeftWrist",
	"RightShoulder",
	"RightElbow",
	"RightWrist",
	"LeftHip",
	"LeftKnee",
	"LeftAnkle",
	"RightHip",
	"RightKnee",
	"RightAnkle",
})

-- Spiegelt eine Pose links/rechts (Gelenknamen Left<->Right, Drehung (x, -y, -z), Versatz x negiert). So wird die rechte
-- Seite eines Schritts nie doppelt eingetippt.
local function mirror(pose: Pose): Pose
	local result: Pose = {}
	for jointName, joint in pose do
		local mirroredName = jointName
		if string.sub(jointName, 1, 4) == "Left" then
			mirroredName = "Right" .. string.sub(jointName, 5)
		elseif string.sub(jointName, 1, 5) == "Right" then
			mirroredName = "Left" .. string.sub(jointName, 6)
		end
		local pos = joint.pos
		result[mirroredName] = {
			rot = Vector3.new(joint.rot.X, -joint.rot.Y, -joint.rot.Z),
			pos = if pos then Vector3.new(-pos.X, pos.Y, pos.Z) else nil,
		}
	end
	return result
end

local groundNames = AnimationConfig.Ground.PoseNames

-- Lauf-Zyklus: je Gelenk die Werte (Grad) des RECHTEN Beins/Arms an 8 gleichmaessig verteilten Schluesseln eines Doppelschritts:
-- Kontakt L, Tiefpunkt L, Durchgang L, Hochpunkt L, Kontakt R, Tiefpunkt R, Durchgang R, Hochpunkt R.
-- Die linke Seite ist dieselbe Reihe um 4 Schluessel verschoben. Daraus werden die vier L-Schluessel gebaut; die R-Schluessel
-- entstehen per mirror() und stimmen damit mit der verschobenen Reihe ueberein. Die Werte sind so abgestuft, dass zwischen
-- zwei Schluesseln hoechstens ca. 35 Grad liegen (Schritt pro Frame bei 2 Doppelschritten/s und 60 FPS < 12 Grad).
local runSeries = {
	Hip = { -28, -14, 18, 36, 42, 30, 5, -18 }, -- Abdruckbein hinten bei Kontakt L, Schwungbein vorn bei Kontakt R
	Knee = { -25, -55, -75, -48, -14, -35, -20, -12 }, -- deutlicher Knie-Hub im Durchgang, gestrecktes Abdruckbein im Hochpunkt
	Ankle = { -30, -15, 5, 10, 12, 5, -5, -20 }, -- aktiv beim Abdruck (negativ) und beim Aufsetzen (positiv)
	Shoulder = { 50, 33, 2, -30, -45, -32, 0, 32 }, -- Arm-Gegenschwung: rechter Arm vorn, wenn das linke Bein vorn ist
	Elbow = { 92, 88, 82, 78, 75, 80, 85, 90 }, -- Ellbogen ca. 80-90 Grad gebeugt
}

local function runKey(index: number): Pose -- index 0..3 = Kontakt, Tiefpunkt, Durchgang, Hochpunkt (links)
	local function right(series: { number }): number
		return series[index + 1]
	end
	local function left(series: { number }): number
		return series[(index + 4) % 8 + 1]
	end
	return {
		LeftHip = { rot = Vector3.new(left(runSeries.Hip), 0, 0) },
		RightHip = { rot = Vector3.new(right(runSeries.Hip), 0, 0) },
		LeftKnee = { rot = Vector3.new(left(runSeries.Knee), 0, 0) },
		RightKnee = { rot = Vector3.new(right(runSeries.Knee), 0, 0) },
		LeftAnkle = { rot = Vector3.new(left(runSeries.Ankle), 0, 0) },
		RightAnkle = { rot = Vector3.new(right(runSeries.Ankle), 0, 0) },
		LeftShoulder = { rot = Vector3.new(left(runSeries.Shoulder), 0, -8) },
		RightShoulder = { rot = Vector3.new(right(runSeries.Shoulder), 0, 8) },
		LeftElbow = { rot = Vector3.new(left(runSeries.Elbow), 0, 0) },
		RightElbow = { rot = Vector3.new(right(runSeries.Elbow), 0, 0) },
	}
end

local runKeysL: { Pose } = { runKey(0), runKey(1), runKey(2), runKey(3) }

local poses: { [string]: Pose } = {
	Neutral = {},

	-- Stehen: lockere Bereitschaftshaltung (Knie leicht gebeugt, Gewicht minimal links). Ausgeatmet (A) und eingeatmet (B);
	-- GroundPoses mischt die beiden nach einer Sinuskurve (Atem). Der Rumpf-Ausschlag des Atmens kommt aus der Athletik-Schicht.
	[groundNames.IdleA] = {
		LeftHip = { rot = Vector3.new(6, 0, 0) },
		RightHip = { rot = Vector3.new(4, 0, 0) },
		LeftKnee = { rot = Vector3.new(-12, 0, 0) },
		RightKnee = { rot = Vector3.new(-8, 0, 0) },
		LeftShoulder = { rot = Vector3.new(4, 0, -9) },
		RightShoulder = { rot = Vector3.new(4, 0, 9) },
		LeftElbow = { rot = Vector3.new(16, 0, 0) },
		RightElbow = { rot = Vector3.new(16, 0, 0) },
	},
	[groundNames.IdleB] = {
		LeftHip = { rot = Vector3.new(6, 0, 0) },
		RightHip = { rot = Vector3.new(4, 0, 0) },
		LeftKnee = { rot = Vector3.new(-12, 0, 0) },
		RightKnee = { rot = Vector3.new(-8, 0, 0) },
		LeftShoulder = { rot = Vector3.new(2, 0, -11) },
		RightShoulder = { rot = Vector3.new(2, 0, 11) },
		LeftElbow = { rot = Vector3.new(19, 0, 0) },
		RightElbow = { rot = Vector3.new(19, 0, 0) },
	},
	-- Laufen: acht Schluessel (L-Haelfte hier, R-Haelfte gespiegelt); GroundPoses interpoliert zyklisch (Catmull-Rom).
	-- Der Rumpf (Vorneigung, Gegendrehung) kommt aus der Athletik-Schicht, nicht aus den Schluesseln.
	[groundNames.RunKeys[1]] = runKeysL[1],
	[groundNames.RunKeys[2]] = runKeysL[2],
	[groundNames.RunKeys[3]] = runKeysL[3],
	[groundNames.RunKeys[4]] = runKeysL[4],
	[groundNames.RunKeysMirror[1]] = mirror(runKeysL[1]),
	[groundNames.RunKeysMirror[2]] = mirror(runKeysL[2]),
	[groundNames.RunKeysMirror[3]] = mirror(runKeysL[3]),
	[groundNames.RunKeysMirror[4]] = mirror(runKeysL[4]),
	-- Sprung: Steigen (ein Knie hoch, Arme schwingen hoch), Scheitel (kompakt), Fallen (Beine greifen nach unten, Arme balancieren)
	[groundNames.JumpRise] = {
		Waist = { rot = Vector3.new(-4, 0, 0) },
		LeftShoulder = { rot = Vector3.new(115, 0, -10) },
		RightShoulder = { rot = Vector3.new(125, 0, 10) },
		LeftElbow = { rot = Vector3.new(25, 0, 0) },
		RightElbow = { rot = Vector3.new(20, 0, 0) },
		LeftHip = { rot = Vector3.new(-12, 0, 0) },
		LeftKnee = { rot = Vector3.new(-40, 0, 0) },
		LeftAnkle = { rot = Vector3.new(-30, 0, 0) },
		RightHip = { rot = Vector3.new(58, 0, 0) },
		RightKnee = { rot = Vector3.new(-80, 0, 0) },
		RightAnkle = { rot = Vector3.new(10, 0, 0) },
	},
	[groundNames.JumpApex] = {
		Waist = { rot = Vector3.new(-8, 0, 0) },
		LeftShoulder = { rot = Vector3.new(30, 0, -60) },
		RightShoulder = { rot = Vector3.new(30, 0, 60) },
		LeftElbow = { rot = Vector3.new(45, 0, 0) },
		RightElbow = { rot = Vector3.new(45, 0, 0) },
		LeftHip = { rot = Vector3.new(42, 0, 0) },
		LeftKnee = { rot = Vector3.new(-70, 0, 0) },
		LeftAnkle = { rot = Vector3.new(-10, 0, 0) },
		RightHip = { rot = Vector3.new(38, 0, 0) },
		RightKnee = { rot = Vector3.new(-65, 0, 0) },
		RightAnkle = { rot = Vector3.new(-10, 0, 0) },
	},
	[groundNames.JumpFall] = {
		Waist = { rot = Vector3.new(4, 0, 0) },
		LeftShoulder = { rot = Vector3.new(15, 0, -95) },
		RightShoulder = { rot = Vector3.new(15, 0, 95) },
		LeftElbow = { rot = Vector3.new(15, 0, 0) },
		RightElbow = { rot = Vector3.new(15, 0, 0) },
		LeftHip = { rot = Vector3.new(14, 0, 0) },
		LeftKnee = { rot = Vector3.new(-18, 0, 0) },
		LeftAnkle = { rot = Vector3.new(14, 0, 0) },
		RightHip = { rot = Vector3.new(-6, 0, 0) },
		RightKnee = { rot = Vector3.new(-26, 0, 0) },
		RightAnkle = { rot = Vector3.new(14, 0, 0) },
	},
	-- Weiche Landung (additives Delta ueber Stand/Lauf, Gewicht = Lande-Feder): Huefte/Knie tiefer, Rumpf vor, Arme vorn-unten.
	-- Das Absenken des Wurzelgelenks (RootDrop) wirkt erst, wenn TorsoJointMaxOffset.Root > 0 (nach T-124).
	[groundNames.LandSoft] = {
		Root = { rot = Vector3.zero, pos = Vector3.new(0, -AnimationConfig.Ground.Land.RootDrop, 0) },
		Waist = { rot = Vector3.new(-16, 0, 0) },
		LeftShoulder = { rot = Vector3.new(35, 0, -6) },
		RightShoulder = { rot = Vector3.new(35, 0, 6) },
		LeftElbow = { rot = Vector3.new(25, 0, 0) },
		RightElbow = { rot = Vector3.new(25, 0, 0) },
		LeftHip = { rot = Vector3.new(30, 0, 0) },
		LeftKnee = { rot = Vector3.new(-42, 0, 0) },
		LeftAnkle = { rot = Vector3.new(14, 0, 0) },
		RightHip = { rot = Vector3.new(30, 0, 0) },
		RightKnee = { rot = Vector3.new(-42, 0, 0) },
		RightAnkle = { rot = Vector3.new(14, 0, 0) },
	},

	-- Testpose A: beide Arme waagrecht
	TestA = {
		LeftShoulder = { rot = Vector3.new(0, 0, -90) },
		RightShoulder = { rot = Vector3.new(0, 0, 90) },
	},

	-- Testpose B: linkes Bein vorn, rechtes leicht hinten, Rumpf 30 Grad vorgeneigt
	TestB = {
		Waist = { rot = Vector3.new(-30, 0, 0) },
		LeftHip = { rot = Vector3.new(50, 0, 0) },
		RightHip = { rot = Vector3.new(-20, 0, 0) },
	},

	-- Test-Smear: rechter Arm waagrecht und um SmearStretch nach aussen gedehnt
	TestSmear = {
		RightShoulder = { rot = Vector3.new(0, 0, 90), pos = Vector3.new(AnimationConfig.SmearStretch, 0, 0) },
	},
}

for _, pose in poses do
	for jointName in pose do
		assert(table.find(jointNames, jointName) ~= nil, "Poses: unbekannter Gelenkname " .. jointName)
	end
end
assert(poses[AnimationConfig.NeutralPose] ~= nil, "Poses: Grundpose fehlt")
local requiredGroundPoses: { string } = {
	groundNames.IdleA,
	groundNames.IdleB,
	groundNames.JumpRise,
	groundNames.JumpApex,
	groundNames.JumpFall,
	groundNames.LandSoft,
}
for _, poseName in groundNames.RunKeys do
	table.insert(requiredGroundPoses, poseName)
end
for _, poseName in groundNames.RunKeysMirror do
	table.insert(requiredGroundPoses, poseName)
end
for _, poseName in requiredGroundPoses do
	assert(poses[poseName] ~= nil, "Poses: Bodengang-Pose fehlt: " .. poseName)
end

return table.freeze({
	JointNames = jointNames,
	Poses = poses,
	Mirror = mirror,
})
