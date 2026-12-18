---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local Fade = AUI.Fade
local CastBar = UF.CastBar
local FadeRule = UF.FadeRule
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Test = UF.Test

-- The frame's alpha by the share of health left. `WriteAlpha` sets its points.
local FADE_CURVE = C_CurveUtil.CreateCurve()
FADE_CURVE:SetType(Enum.LuaCurveType.Step)

-- The cast bar's fill, #D6D6D6.
local CAST_COLOR = { 214 / 255, 214 / 255, 214 / 255 }

-- Test mode's content: health and the cast, each out of 100.
local TEST_HEALTH = 65
local TEST_CAST = 50

---@type table
local settings = {
	enabled = { kind = "boolean", default = true, label = ENABLE, layout = true },
	position = {
		kind = "position",
		default = { "BOTTOMRIGHT", "BOTTOM", -200, 469 },
		label = L["Position"],
		layout = true,
		apply = "Place",
	},
	width = {
		kind = "number",
		default = 280,
		min = 100,
		max = 800,
		step = 1,
		label = L["Width"],
		layout = true,
		apply = "Place",
	},
	height = {
		kind = "number",
		default = 36,
		min = 10,
		max = 200,
		step = 1,
		label = L["Height"],
		layout = true,
		apply = "Place",
	},
	castbar = {
		enabled = { kind = "boolean", default = true, label = ENABLE, layout = true, apply = "ToggleCastBar" },
		position = {
			kind = "position",
			default = { "BOTTOM", "BOTTOM", 0, 413 },
			label = L["Position"],
			layout = true,
			apply = "PlaceCastBar",
		},
		width = {
			kind = "number",
			default = 369,
			min = 100,
			max = 800,
			step = 1,
			label = L["Width"],
			layout = true,
			apply = "PlaceCastBar",
		},
		height = {
			kind = "number",
			default = 17,
			min = 10,
			max = 200,
			step = 1,
			label = L["Height"],
			layout = true,
			apply = "PlaceCastBar",
		},
	},
}

---The Player Frame. It is whole in combat and with a target, which can be read. Whether health is full cannot be
---read, so otherwise each health update shows the frame and starts the hold again, and the curve keeps it whole while
---health is below full.
---@class UFPlayer : UFFeature
local Player = AUI.Features:New("player", settings) --[[@as UFPlayer]]
UF.Player = Player

AUI.Pages:Add({
	id = "player",
	group = UNITFRAME_LABEL,
	label = PLAYER,
	glyph = "UI-HUD-UnitFrame-Player-Group-LeaderIcon",
	gate = settings.enabled,
	test = { "player" },
	tabs = {
		{
			id = "frame",
			label = L["Frame"],
			rows = { settings.enabled, settings.position, settings.width, settings.height },
		},
		{
			id = "castbar",
			label = HUD_EDIT_MODE_CAST_BAR_LABEL,
			gate = settings.castbar.enabled,
			rows = {
				settings.castbar.enabled,
				settings.castbar.position,
				settings.castbar.width,
				settings.castbar.height,
			},
		},
	},
})

---Writes the engine's value as the frame's alpha: below full health the frame is whole whatever the value, and at
---full health it has the value. A step curve gives a point's own value at the point and keeps it up to the next.
---@param frame UFUnitFrame
---@param value number
local function WriteAlpha(frame, value)
	if value == 1 then
		frame:SetAlpha(1)

		return
	end

	FADE_CURVE:ClearPoints()
	FADE_CURVE:AddPoint(0, 1)
	FADE_CURVE:AddPoint(1, value)
	frame:SetAlpha(UnitHealthPercent(frame.__unit, true, FADE_CURVE) --[[@as number]])
end

function Player:Enable()
	local owner = self.owner

	Frames:Mover(self, settings, HUD_EDIT_MODE_PLAYER_FRAME_LABEL)
	CastBar:Mover(self, settings.castbar, L["Player Cast Bar"])
	owner:Test(self.SetTest)
	owner:On("PLAYER_REGEN_DISABLED", self.UpdateFade)
	owner:On("PLAYER_REGEN_ENABLED", self.UpdateFade)
	owner:On("PLAYER_TARGET_CHANGED", self.UpdateFade)
	owner:AfterCombat(self.SetOn, true)
	-- A frame that is still on from before gets no update.
	self:UpdateFade()
end

function Player:Disable()
	FadeRule:Drop(self)
	self.owner:AfterCombat(self.SetOn, false)
end

function Player:Apply()
	self:Place()
	self:ToggleCastBar()
	self:PlaceCastBar()
end

---Places the frame now, or when combat ends.
function Player:Place()
	self.owner:AfterCombat(self.PlaceNow)
end

---Brings the cast bar in line with its `enabled` setting now, or when combat ends.
function Player:ToggleCastBar()
	self.owner:AfterCombat(self.ToggleCastBarNow)
end

---Places the cast bar at once, also in combat.
function Player:PlaceCastBar()
	CastBar:Place(self)
end

---@param frame UFUnitFrame
function Player:Build(frame)
	-- Kept at once, so the frame can be turned off when a later line raises an error.
	self.frame = frame
	Fade:Sink(frame, WriteAlpha)
	frame.Health = HealthBar:Create(frame, "RIGHT", -6, true)

	frame.Health.PreUpdate = function()
		self:OnHealth(frame)
	end
	-- Also after a loading screen and when the frame shows.
	frame.PostUpdate = function()
		self:UpdateFade()
	end
end

---Follows combat and the target.
function Player:UpdateFade()
	FadeRule:Follow(self, FadeRule:InCombat() or UnitExists("target"))
end

---Shows the frame and starts the hold again, unless the rule holds it whole. A frame turned off in combat still has
---its health updated until combat ends.
---@param frame UFUnitFrame
function Player:OnHealth(frame)
	if self.held or not self.running then
		return
	end

	Fade:Set(frame, 1)
	FadeRule:FadeOut(frame)
end

---Brings the frame to on or off. `Enable` and `Disable` ask for it by this one method, so the later request in a
---fight replaces the earlier one.
---@param on boolean
function Player:SetOn(on)
	Frames:Toggle(self, "player", "AeonUIPlayer", on)
	-- The setting may have changed while the frame was off or still to be made.
	self:ToggleCastBarNow()
end

function Player:PlaceNow()
	if self.frame then
		Frames:Place(self.frame, self)
	end
end

function Player:ToggleCastBarNow()
	CastBar:Toggle(self, "AeonUIPlayerCastBar", CAST_COLOR)
end

---Shows the frame with sample content, or gives it back to the game.
---@param on boolean
function Player:SetTest(on)
	Test:Set(self, on)
end

---Writes test mode's content: part health with its text, and half a cast while the cast bar is on.
function Player:FillTest()
	local frame = self.frame
	---@cast frame -nil
	local health, cast = frame.Health, frame.Castbar

	Test:FillBar(health, TEST_HEALTH)
	health.text:SetFormattedText("%d | %d%%", TEST_HEALTH, TEST_HEALTH)
	-- The low-health edge shows from 40% down.
	health.edge--[[@as Frame]]:SetAlpha(0)

	if cast then
		Test:FillBar(cast, TEST_CAST)
		cast.root:Show()
	end
end
