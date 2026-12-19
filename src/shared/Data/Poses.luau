--!strict
-- Posen als Daten (T-107). Eine Pose = Gelenkname -> { rot, pos }. Nicht genannte Gelenke bleiben auf 0 (Grundstellung).
-- rot: Vector3 in Grad, angewandt als CFrame.Angles(x, y, z) (Reihenfolge XYZ) auf Gelenk.Transform (Motor6D oder AnimationConstraint).
-- pos: Vector3 in Studs, Versatz im Gelenk (vor der Drehung, im Raum des Gelenks); nil = 0.
-- Achsen (Figur blickt nach -Z, rechts = +X): Schulter z negativ = linker Arm nach aussen/oben, z positiv = rechter Arm;
--   Hueftgelenk x positiv = Bein nach vorn; Taille x negativ = Rumpf nach vorn geneigt.
-- Neue Posen (T-109 ff.) werden nur hier als Daten ergaenzt (Gegenseite per Mirror). Nur R15-Gelenknamen.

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
local runContactL: Pose = {
	-- Linkes Bein vorn (Kontakt), rechtes hinten abgestossen; rechter Arm vorn, linker hinten
	Waist = { rot = Vector3.new(-12, 0, 0) },
	LeftHip = { rot = Vector3.new(40, 0, 0) },
	LeftKnee = { rot = Vector3.new(-10, 0, 0) },
	RightHip = { rot = Vector3.new(-30, 0, 0) },
	RightKnee = { rot = Vector3.new(-40, 0, 0) },
	LeftShoulder = { rot = Vector3.new(-40, 0, -8) },
	LeftElbow = { rot = Vector3.new(70, 0, 0) },
	RightShoulder = { rot = Vector3.new(45, 0, 8) },
	RightElbow = { rot = Vector3.new(70, 0, 0) },
}
local runPassL: Pose = {
	-- Linkes Bein tragt unter dem Koerper, rechtes Knie schwingt hoch nach vorn; Arme etwa neben dem Rumpf
	Waist = { rot = Vector3.new(-12, 0, 0) },
	LeftHip = { rot = Vector3.new(5, 0, 0) },
	LeftKnee = { rot = Vector3.new(-15, 0, 0) },
	RightHip = { rot = Vector3.new(25, 0, 0) },
	RightKnee = { rot = Vector3.new(-85, 0, 0) },
	LeftShoulder = { rot = Vector3.new(0, 0, -8) },
	LeftElbow = { rot = Vector3.new(80, 0, 0) },
	RightShoulder = { rot = Vector3.new(0, 0, 8) },
	RightElbow = { rot = Vector3.new(80, 0, 0) },
}

local poses: { [string]: Pose } = {
	Neutral = {},

	-- Bodengang (T-109), eigene Posen; Namen aus AnimationConfig.Ground.PoseNames
	-- Stehen: zwei leicht verschiedene Haltungen (Arme, Knie, Rumpf), im Wechsel
	[groundNames.IdleA] = {
		LeftShoulder = { rot = Vector3.new(0, 0, -8) },
		RightShoulder = { rot = Vector3.new(0, 0, 8) },
		LeftElbow = { rot = Vector3.new(10, 0, 0) },
		RightElbow = { rot = Vector3.new(10, 0, 0) },
	},
	[groundNames.IdleB] = {
		Waist = { rot = Vector3.new(-3, 0, 0) },
		LeftShoulder = { rot = Vector3.new(4, 0, -13) },
		RightShoulder = { rot = Vector3.new(4, 0, 13) },
		LeftElbow = { rot = Vector3.new(18, 0, 0) },
		RightElbow = { rot = Vector3.new(18, 0, 0) },
		LeftKnee = { rot = Vector3.new(-6, 0, 0) },
		RightKnee = { rot = Vector3.new(-6, 0, 0) },
	},
	-- Laufen: ein Doppelschritt = Kontakt L, Uebergang L, Kontakt R, Uebergang R (rechts = gespiegelt)
	RunContactL = runContactL,
	RunPassL = runPassL,
	RunContactR = mirror(runContactL),
	RunPassR = mirror(runPassL),
	-- Sprung: Steigen (Arme hoch, Beine angezogen), Scheitel (Arme seitlich, Beine gehockt), Fallen (Arme weit oben, Beine gestreckt)
	[groundNames.JumpRise] = {
		Waist = { rot = Vector3.new(-5, 0, 0) },
		LeftShoulder = { rot = Vector3.new(140, 0, 0) },
		RightShoulder = { rot = Vector3.new(140, 0, 0) },
		LeftElbow = { rot = Vector3.new(10, 0, 0) },
		RightElbow = { rot = Vector3.new(10, 0, 0) },
		LeftHip = { rot = Vector3.new(30, 0, 0) },
		LeftKnee = { rot = Vector3.new(-60, 0, 0) },
		RightHip = { rot = Vector3.new(-10, 0, 0) },
		RightKnee = { rot = Vector3.new(-30, 0, 0) },
	},
	[groundNames.JumpApex] = {
		LeftShoulder = { rot = Vector3.new(0, 0, -70) },
		RightShoulder = { rot = Vector3.new(0, 0, 70) },
		LeftElbow = { rot = Vector3.new(20, 0, 0) },
		RightElbow = { rot = Vector3.new(20, 0, 0) },
		LeftHip = { rot = Vector3.new(15, 0, 0) },
		LeftKnee = { rot = Vector3.new(-45, 0, 0) },
		RightHip = { rot = Vector3.new(15, 0, 0) },
		RightKnee = { rot = Vector3.new(-45, 0, 0) },
	},
	[groundNames.JumpFall] = {
		Waist = { rot = Vector3.new(5, 0, 0) },
		LeftShoulder = { rot = Vector3.new(0, 0, -140) },
		RightShoulder = { rot = Vector3.new(0, 0, 140) },
		LeftElbow = { rot = Vector3.new(5, 0, 0) },
		RightElbow = { rot = Vector3.new(5, 0, 0) },
		LeftHip = { rot = Vector3.new(10, 0, 0) },
		LeftKnee = { rot = Vector3.new(-15, 0, 0) },
		RightHip = { rot = Vector3.new(-10, 0, 0) },
		RightKnee = { rot = Vector3.new(-15, 0, 0) },
	},
	-- Weiche Landung: Knie gebeugt, Rumpf nach vorn, Arme vorn
	[groundNames.LandSoft] = {
		Waist = { rot = Vector3.new(-20, 0, 0) },
		LeftShoulder = { rot = Vector3.new(50, 0, -10) },
		RightShoulder = { rot = Vector3.new(50, 0, 10) },
		LeftElbow = { rot = Vector3.new(20, 0, 0) },
		RightElbow = { rot = Vector3.new(20, 0, 0) },
		LeftHip = { rot = Vector3.new(35, 0, 0) },
		LeftKnee = { rot = Vector3.new(-50, 0, 0) },
		RightHip = { rot = Vector3.new(35, 0, 0) },
		RightKnee = { rot = Vector3.new(-50, 0, 0) },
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
for _, poseName in groundNames.RunCycle do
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
