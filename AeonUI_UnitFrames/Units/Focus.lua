---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local CastBar = UF.CastBar
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Absorbs = UF.Absorbs
local Test = UF.Test
local BarText = UF.BarText

-- The texts' font size, how far they stay from the bar's ends and from each other, and the width kept free for the
-- percent, in units. The percent cannot be measured: 44 units hold `100%`.
local TEXT_SIZE = 20
local TEXT_SPACING = 6
local PERCENT_WIDTH = 44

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
}

---The Focus Frame. The client's unit watch shows it while there is a focus, always at full alpha.
---@class UFFocus : UFCastBarFeature
---@field name FontString? the unit's name, at the bar's left end
local Focus = AUI.Features:New("focus", settings) --[[@as UFFocus]]
UF.Focus = Focus
Frames:Attach(Focus)
Absorbs:Attach(Focus)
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
		CastBar:Tab(settings.castbar),
	},
})

---Writes how many percent of its maximum the unit's health is. It is secret and goes to the client unread. It is the
---health bar's `Write`.
---@param bar UFHealthBar
---@param unit string
local function UpdateHealth(bar, unit)
	bar.text:SetFormattedText("%.0f%%", UnitHealthPercent(unit, true, CurveConstants.ScaleTo100) --[[@as number]])
end

function Focus:Enable()
	local owner = self.owner

	Frames:Mover(self, settings, HUD_EDIT_MODE_FOCUS_FRAME_LABEL)
	CastBar:Mover(self, settings.castbar, L["Focus Cast Bar"])
	owner:Test(self.SetTest)
	owner:OnUnit("UNIT_NAME_UPDATE", self.UpdateName, "focus")
	owner:AfterCombat(self.SetOn, true)
	-- A frame that is still on from before gets no update.
	self:UpdateName()
end

function Focus:Disable()
	self.owner:AfterCombat(self.SetOn, false)
end

function Focus:Apply()
	self:Place()
	self:ToggleCastBar()
	self:PlaceCastBar()
end

---@param frame UFUnitFrame
function Focus:Build(frame)
	-- Kept at once, so the frame can be turned off when a later line raises an error.
	self.frame = frame

	local health = HealthBar:Create(frame)
	Absorbs:Build(self, frame, health)
	local name = BarText:Create(health, TEXT_SIZE, "LEFT", TEXT_SPACING)

	BarText:EndAt(name, health, -(TEXT_SPACING + PERCENT_WIDTH + TEXT_SPACING), "LEFT")
	health.text = BarText:Create(health, TEXT_SIZE, "RIGHT", -TEXT_SPACING)
	health.Write = UpdateHealth
	self.name = name

	frame.PreUpdate = HealthBar.ClearColor
	-- Also after a loading screen and when the frame shows.
	frame.PostUpdate = function()
		self:UpdateName()
	end
	-- Named last, since oUF registers events for a widget it finds, also on a frame whose build raised an error.
	frame.Health = health
end

---@param bar UFCastBar
function Focus:BuildCastBar(bar)
	CastBar:BuildNamed(bar, FOCUS)
end

---Writes the name. An event may come before the frame is made or with no focus: the name is then written with the
---frame's update as it shows. In test mode the frame keeps its sample content.
function Focus:UpdateName()
	-- The client's unit watch shows the frame on the same two tests.
	if self.name and not self.testing and (UnitExists("focus") or UnitIsVisible("focus")) then
		UF:WriteName(self.name, "focus")
	end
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
end

---Writes test mode's content: part health with its percent and a name, in a hostile unit's color, and half a cast while
---the cast bar is on.
function Focus:FillTest()
	local frame, name = self.frame, self.name
	---@cast frame -nil
	---@cast name -nil
	local health, cast = frame.Health, frame.Castbar --[[@as UFNamedCastBar?]]
	local r, g, b = frame.colors.reaction[2]:GetRGB()

	Test:FillBar(health, TEST_HEALTH)
	Absorbs:FillTest(health)
	HealthBar:SetColor(health, r, g, b)
	health.text:SetFormattedText("%d%%", TEST_HEALTH)
	name:SetText(FOCUS)

	if cast then
		CastBar:FillNamed(cast)
	end
end
