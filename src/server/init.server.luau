--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Legt ReplicatedStorage.Remotes früh an, damit Clients nicht auf den Ordner warten müssen.
require(ReplicatedStorage.Shared.Remotes)

print("Hello world, from server!")
