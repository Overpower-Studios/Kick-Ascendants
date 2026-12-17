--!strict
-- Physik-Werte des Spieler-Koerpers (T-124). Gemeinsam genutzt (shared): Server-Dienst CharacterPhysicsService.

export type PhysicsConfig = {
	Enabled: boolean,
	BodyGroup: string,
	DefaultGroup: string,
	RestoreGroupOnDeath: boolean,
}

local config: PhysicsConfig = {
	-- bool; Hauptschalter, EIGENER Schalter (nicht AnimationConfig.PosesEnabled): Die Aenderung wirkt auf Server-Physik und
	-- Tod-Optik jedes Spielers, auch ohne Posen. false = Charakter-Physik wie bisher (main bleibt unveraendert spielbar, bis der
	-- T-124-Playtest gemacht ist). Fuer den Playtest zusammen mit AnimationConfig.PosesEnabled auf true setzen; die Einschaltung
	-- im Repo macht der Reviewer/Planner nach dem Playtest (oder T-110).
	Enabled = false,
	-- Kollisionsgruppe aller Koerperteile ausser HumanoidRootPart; kollidiert mit nichts.
	-- HINWEIS (Fabian u. a.): Jede neu registrierte Kollisionsgruppe muss mit BodyGroup auf nicht kollidierbar gesetzt werden
	-- (CollisionGroupSetCollidable(BodyGroup, neu, false)) oder CharacterPhysicsService.isolateGroup(name) aufrufen.
	BodyGroup = "CharacterBody",
	DefaultGroup = "Default", -- Gruppe des HumanoidRootPart (traegt allein die Welt-Kollision)
	-- bool; Koerperteile gehen beim Tod zurueck in die Standardgruppe, damit die zerfallenden Teile nicht durch den Boden fallen.
	RestoreGroupOnDeath = true,
}

assert(config.BodyGroup ~= config.DefaultGroup, "PhysicsConfig: BodyGroup muss sich von DefaultGroup unterscheiden")

return table.freeze(config)
