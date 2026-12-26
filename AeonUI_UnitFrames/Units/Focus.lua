---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local CastBar = UF.CastBar
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Absorbs = UF.Absorbs
local Test = UF.Test
local Texts = UF.Texts
local Indicators = UF.Indicators

-- The texts' font size and how far they stay from the bar's ends, in units.
local TEXT_SIZE = 20
local TEXT_SPACING = 6

-- The cast bar's fill, #8F6FE0.
local CAST_COLOR = { 143 / 255, 111 / 255, 224 / 255 }

-- Test mode's content: health out of 100.
local TEST_HEALTH = 65

---@type table
local settings = {
	enabled = { kind = "boolean", default = true, label = ENABLE, layout = true },
	position = {
		kind = "position",
		default = { "BOTTOMLEFT", "BOTTOM", 201, 535 },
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
		default = 26,
		min = 10,
		max = 200,
		step = 1,
		label = L["Height"],
		layout = true,
		apply = "Place",
	},
	border = AUI.General:FrameBorder("Place"),
	absorbs = Absorbs:Setting(),
	castbar = CastBar:Settings(573, 26),
	-- The name, in the width the percent leaves of the frame's: 44 units hold `100%`, with a margin on each side.
	texts = Texts:Settings({
		{ tag = "[name]", size = TEXT_SIZE, point = "LEFT", x = TEXT_SPACING, width = 218 },
		{ tag = "[perhp]%", size = TEXT_SIZE, point = "RIGHT", x = -TEXT_SPACING },
	}),
	indicators = Indicators:Settings({
		marker = { enabled = true, size = 18, point = "CENTER", relativePoint = "TOP" },
	}),
}

---The Focus Frame. The client's unit watch shows it while there is a focus, always at full alpha.
---@class UFFocus : UFCastBarFeature
local Focus = AUI.Features:New("focus", settings) --[[@as UFFocus]]
UF.Focus = Focus
Frames:Attach(Focus)
Absorbs:Attach(Focus)
Texts:Attach(Focus, settings.texts)
Indicators:Attach(Focus, settings.indicators)
CastBar:Attach(Focus, "AeonUIFocusCastBar", CAST_COLOR)

AUI.Pages:Add({
	id = "focus",
	group = UNITFRAME_LABEL,
	label = FOCUS,
	glyph = "groupfinder-eye-single",
	gate = settings.enabled,
	test = { "focus" },
	tabs = {
		{
			id = "frame",
			label = L["Frame"],
			rows = {
				settings.enabled,
				settings.position,
				settings.width,
				settings.height,
				settings.border,
				settings.absorbs,
			},
		},
		Texts:Tab(Focus),
		CastBar:Tab(settings.castbar),
	},
})

function Focus:Enable()
	local owner = self.owner

	Frames:Mover(self, settings, HUD_EDIT_MODE_FOCUS_FRAME_LABEL)
	CastBar:Mover(self, settings.castbar, L["Focus Cast Bar"])
	owner:Test(self.SetTest)
	owner:AfterCombat(self.SetOn, true)
end

function Focus:Disable()
	self.owner:AfterCombat(self.SetOn, false)
end

function Focus:Apply()
	self:Place()
	self:ToggleCastBar()
	self:PlaceCastBar()
	self:ApplyTexts()
	Indicators.Sync(self)
end

---@param frame UFUnitFrame
function Focus:Build(frame)
	-- Kept at once, so the frame can be turned off when a later line raises an error.
	self.frame = frame

	local health = HealthBar:Create(frame)
	Absorbs:Build(self, frame, health)
	Indicators:Build(self, frame, health, Texts:Build(self, frame, health))

	frame.PreUpdate = HealthBar.ClearColor
	-- Also after a loading screen and when the frame shows: the focus may be another unit.
	frame.PostUpdate = function()
		Indicators:Update(frame)
	end
	-- Named last, since oUF registers events for a widget it finds, also on a frame whose build raised an error.
	frame.Health = health
end

---@param bar UFCastBar
function Focus:BuildCastBar(bar)
	CastBar:BuildNamed(bar, FOCUS)
end

---Brings the frame to on or off. `Enable` and `Disable` ask for it by this one method, so the later request in a
---fight replaces the earlier one.
---@param on boolean
function Focus:SetOn(on)
	-- A setting may have changed while the frame was off. A frame still to be made has no bar yet.
	Absorbs.Sync(self)
	Frames:Toggle(self, "focus", "AeonUIFocus", on)
	-- The setting may have changed while the frame was off or still to be made.
	self:ToggleCastBarNow()
	Texts.Sync(self)
	Indicators.Sync(self)
end

---Writes test mode's content: part health in a hostile unit's color, the texts, the raid marker, and half a cast
---while the cast bar is on.
function Focus:FillTest()
	local frame = self.frame
	---@cast frame -nil
	local health, cast = frame.Health, frame.Castbar --[[@as UFNamedCastBar?]]
	local r, g, b = frame.colors.reaction[2]:GetRGB()

	Test:FillBar(health, TEST_HEALTH)
	Absorbs:FillTest(health)
	HealthBar:SetColor(health, r, g, b)
	Texts.Sync(self)
	Indicators.Sync(self)

	if cast then
		CastBar:FillNamed(cast)
	end
end
