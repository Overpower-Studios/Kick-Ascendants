--!strict
-- Debug-Overlay: Tempo (Studs/s), Hoehe, Zustand, Beschleunigung, Sprung-Zaehler (T-104), Schwung-Zeilen (T-106). Nur aktiv bei FlightConfig.Debug.ShowOverlay.

local Players = game:GetService("Players")

local FlightConfig = require(game:GetService("ReplicatedStorage").Shared.Data.FlightConfig)
local SpeedScale = require(script.Parent.SpeedScale)

local OVERLAY_NAME = "FlightDebugOverlay"
local TEXT_SIZE = 18
local PADDING_OFFSET = UDim2.fromOffset(12, 12)
local LABEL_SIZE = UDim2.fromOffset(460, 310)

local FlightDebugOverlay = {}
FlightDebugOverlay.__index = FlightDebugOverlay

-- Zusatzzeile(n) von anderen Modulen (T-102: Bodenabstand, Horizontal-/Vertikaltempo); ueberlebt Respawn.
local extraProvider: (() -> string)? = nil
-- Weitere Zusatzzeilen (T-004: Schubenergie); werden nach dem Haupt-Provider angehaengt.
local extraProviders: { () -> string } = {}

function FlightDebugOverlay.AddExtraProvider(provider: () -> string)
	table.insert(extraProviders, provider)
end

function FlightDebugOverlay.SetExtraProvider(provider: (() -> string)?)
	extraProvider = provider
end

export type Overlay = typeof(setmetatable(
	{} :: {
		_gui: ScreenGui,
		_label: TextLabel,
	},
	FlightDebugOverlay
))

-- Liefert nil, wenn das Overlay in der Config ausgeschaltet ist.
function FlightDebugOverlay.new(): Overlay?
	if not FlightConfig.Debug.ShowOverlay then
		return nil
	end
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui

	local gui = Instance.new("ScreenGui")
	gui.Name = OVERLAY_NAME
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 0.5
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Font = Enum.Font.Code
	label.TextSize = TEXT_SIZE
	label.Position = PADDING_OFFSET
	label.Size = LABEL_SIZE
	label.Text = ""
	label.Parent = gui
	gui.Parent = playerGui

	return setmetatable({ _gui = gui, _label = label }, FlightDebugOverlay)
end

-- accel: Soll-Aenderungsrate |d currentVelocity|/dt dieses Frames (Studs/s^2); peakAccel: Spitze der nicht als
-- Impuls markierten Frames seit dem letzten Zuruecksetzen; jumps: Frames ueber der Glattheits-Grenze ohne Impuls.
function FlightDebugOverlay.Update(
	self: Overlay,
	speed: number,
	height: number,
	state: string,
	movementState: string,
	accel: number,
	peakAccel: number,
	jumps: number,
	momentumText: string?
)
	local text = string.format(
		"Tempo: %.1f studs/s\nHoehe: %.1f\nZustand: %s\nBewegung: %s\nBeschleunigung: %.0f studs/s2 (Spitze %.0f)\nSprünge: %d\nTempo-Faktor: %.2f",
		speed,
		height,
		state,
		movementState,
		accel,
		peakAccel,
		jumps,
		SpeedScale.Get()
	)
	if momentumText then
		text ..= "\n" .. momentumText
	end
	local provider = extraProvider
	if provider then
		text ..= "\n" .. provider()
	end
	for _, additional in extraProviders do
		text ..= "\n" .. additional()
	end
	self._label.Text = text
end

function FlightDebugOverlay.Destroy(self: Overlay)
	self._gui:Destroy()
end

return FlightDebugOverlay
