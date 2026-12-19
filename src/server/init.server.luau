--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Legt ReplicatedStorage.Remotes früh an, damit Clients nicht auf den Ordner warten müssen.
require(ReplicatedStorage.Shared.Remotes)
require(script.Movement.MovementFxService).start()
require(script.Movement.CharacterPhysicsService).start() -- T-124; vor RespawnService.start(), das die Charaktere laedt

local ArenaBuilder = require(script.Match.ArenaBuilder)
local MatchService = require(script.Match.MatchService)
local RespawnService = require(script.Match.RespawnService)
local MatchStats = require(script.Match.MatchStats)

local CrystalMode = require(script.Modes.CrystalMode)
local VaultService = require(script.Modes.CrystalMode.VaultService)
local VaultDefense = require(script.Modes.CrystalMode.VaultDefense)
local DebugCommands = require(script.Modes.CrystalMode.DebugCommands)

print("Hello world, from server!")
ArenaBuilder.build()
MatchService.start()
RespawnService.start()
require(script.Movement.FlightValidator).start()
MatchStats.start()
CrystalMode.start()
VaultService.start()
VaultDefense.start()
DebugCommands.start()
