--!strict
-- Posen als Daten (T-107). Eine Pose = Gelenkname -> { rot, pos }. Nicht genannte Gelenke bleiben auf 0 (Grundstellung).
-- rot: Vector3 in Grad, angewandt als CFrame.Angles(x, y, z) (Reihenfolge XYZ) auf Gelenk.Transform (Motor6D oder AnimationConstraint).
-- pos: Vector3 in Studs, Versatz im Gelenk (vor der Drehung, im Raum des Gelenks); nil = 0.
-- Achsen (Figur blickt nach -Z, rechts = +X): Schulter z negativ = linker Arm nach aussen/oben, z positiv = rechter Arm;
--   Hueftgelenk x positiv = Bein nach vorn; Taille x negativ = Rumpf nach vorn geneigt.
-- Neue Posen (T-109 ff.) werden nur hier als Daten ergaenzt. Nur R15-Gelenknamen.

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

local poses: { [string]: Pose } = {
	Neutral = {},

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

	-- Test-Flat (T-124): Superhelden-Haltung; Rumpf 90 Grad nach vorn (Wurzelgelenk, x negativ = vor), Beine hängen am
	-- Rumpf und zeigen damit gestreckt nach hinten, linker Arm nach vorn. Nur Debug. Vorzeichen im Playtest pruefen.
	TestFlat = {
		Root = { rot = Vector3.new(-90, 0, 0) },
		LeftShoulder = { rot = Vector3.new(180, 0, 0) },
	},
}

for _, pose in poses do
	for jointName in pose do
		assert(table.find(jointNames, jointName) ~= nil, "Poses: unbekannter Gelenkname " .. jointName)
	end
end
assert(poses[AnimationConfig.NeutralPose] ~= nil, "Poses: Grundpose fehlt")

return table.freeze({
	JointNames = jointNames,
	Poses = poses,
})
