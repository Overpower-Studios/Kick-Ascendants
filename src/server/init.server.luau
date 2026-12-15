--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Legt ReplicatedStorage.Remotes früh an, damit Clients nicht auf den Ordner warten müssen.
require(ReplicatedStorage.Shared.Remotes)

local ArenaBuilder = require(script.Match.ArenaBuilder)
local MatchService = require(script.Match.MatchService)
local RespawnService = require(script.Match.RespawnService)
local CrystalMode = require(script.Modes.CrystalMode)

print("Hello world, from server!")
ArenaBuilder.build()
MatchService.start()
RespawnService.start()
CrystalMode.start()
