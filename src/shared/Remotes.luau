--!strict
-- Zentrales Remotes-Modul. Server legt ReplicatedStorage.Remotes beim ersten Require an
-- (und ergänzt fehlende Remotes einzeln), Client wartet darauf.
-- Neues Remote eintragen: Feld in `RemotesMap` UND Eintrag im Literal unten (PascalCase).
-- Der Strict-Typecheck meldet es, falls beides auseinanderläuft.
--   MatchEnded      Server -> Client: Ergebnis { winner: string?, scores: { [Teamname]: number }, reason: string,
--                   players: { { UserId, Name, DisplayName, TeamName: string?, Stats: { [StatId]: number } } }
--                   (Werte beim Abpfiff, inkl. waehrend des Matches gegangener Spieler),
--                   best: number? (UserId des besten Spielers, nil = keiner) }
--   CrystalFeedback Server -> Client: Art (Pickup/Deposit/Dropped/Released) + Menge + Position
--   VaultAlert      Server -> Team-Clients: eigener Hort nimmt Schaden
--   MovementCorrection Server -> Client: Ziel-CFrame + Grund "Correction" (Verstoss, Zustand bleibt) / "Teleport" (Server-Versetzung, Zustand Ground, Tempo 0), T-012
--   MovementFxState Client -> Server: rein kosmetische Meldung FireServer(kind: string, active: boolean, payload: { dir: Vector3?, speed: number? }?).
--                   Arten: FlightConfig.Effects.Net.Kinds (Zustaende, Schalter Boost/Brake, Ereignisse). Server prueft und setzt Fx-Attribute am Character (T-013, T-108)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"
local CLIENT_WAIT_TIMEOUT = 10 -- Sekunden, bis der Client einen Fehler wirft

export type RemotesMap = {
	MatchEnded: RemoteEvent,
	CrystalFeedback: RemoteEvent,
	VaultAlert: RemoteEvent,
	MovementFxState: RemoteEvent,
	MovementCorrection: RemoteEvent,
}

local isServer = RunService:IsServer()

local folder: Folder
if isServer then
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing then
		folder = existing :: Folder
	else
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
else
	local found = ReplicatedStorage:WaitForChild(FOLDER_NAME, CLIENT_WAIT_TIMEOUT)
	assert(found, `Remotes: Ordner '{FOLDER_NAME}' fehlt - hat der Server das Remotes-Modul nicht geladen?`)
	folder = found :: Folder
end

local function getRemote(name: string): RemoteEvent
	if isServer then
		local existing = folder:FindFirstChild(name)
		if existing then
			return existing :: RemoteEvent
		end
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		return remote
	end
	local found = folder:WaitForChild(name, CLIENT_WAIT_TIMEOUT)
	assert(found, `Remotes: RemoteEvent '{name}' fehlt im Ordner '{FOLDER_NAME}'`)
	return found :: RemoteEvent
end

local remotes: RemotesMap = {
	MatchEnded = getRemote("MatchEnded"),
	CrystalFeedback = getRemote("CrystalFeedback"),
	VaultAlert = getRemote("VaultAlert"),
	MovementFxState = getRemote("MovementFxState"),
	MovementCorrection = getRemote("MovementCorrection"),
}

return table.freeze(remotes)
