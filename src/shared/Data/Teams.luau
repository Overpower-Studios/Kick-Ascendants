--!strict
-- Teamnamen und -farben (Platzhalter, Teamfarben in STYLE.md offen, GDD F8/M5).
-- A = Hälfte A der Arena, B = gespiegelte Hälfte.

export type TeamInfo = {
	Name: string,
	Color: Color3,
}

local teams: { A: TeamInfo, B: TeamInfo } = {
	A = { Name = "Rot", Color = Color3.fromRGB(200, 60, 60) },
	B = { Name = "Blau", Color = Color3.fromRGB(60, 100, 210) },
}

return table.freeze(teams)
