--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Legt ReplicatedStorage.Remotes früh an, damit Clients nicht auf den Ordner warten müssen.
require(ReplicatedStorage.Shared.Remotes)

local ArenaBuilder = require(script.Match.ArenaBuilder)

print("Hello world, from server!")
ArenaBuilder.build()
