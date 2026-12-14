--!strict
-- Zentrales Remotes-Modul. Server legt ReplicatedStorage.Remotes beim ersten Require an,
-- Client wartet darauf. Neue Remotes nur hier in REMOTE_NAMES eintragen (PascalCase).
--   MatchEnded      Server -> Client: Ergebnis (Sieger-Team/Unentschieden, Endscores)
--   CrystalFeedback Server -> Client: Art (Pickup/Deposit/Dropped/Released) + Menge + Position
--   VaultAlert      Server -> Team-Clients: eigener Hort nimmt Schaden

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local REMOTE_NAMES = {
	"MatchEnded",
	"CrystalFeedback",
	"VaultAlert",
}

export type RemotesMap = {
	MatchEnded: RemoteEvent,
	CrystalFeedback: RemoteEvent,
	VaultAlert: RemoteEvent,
}

local function getFolderServer(): Folder
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing then
		return existing :: Folder
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in REMOTE_NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
	return folder
end

local folder: Folder
if RunService:IsServer() then
	folder = getFolderServer()
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

local remotes = {}
for _, name in REMOTE_NAMES do
	remotes[name] = folder:WaitForChild(name)
end

return (table.freeze(remotes) :: any) :: RemotesMap
