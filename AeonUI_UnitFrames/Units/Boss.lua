---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Pixel = AUI.Pixel
local Test = UF.Test
local TwoInk = UF.TwoInk

-- How many boss frames there are, and what lies between two of them, in layout pixels.
local COUNT = 5
local GAP = 2

-- The height of the slot under the health bar, which the cast bar takes, in layout pixels.
local CAST_HEIGHT = 26

-- The texts' font size, how far they stay from the bar's sides, and how far the middle of each of the two rows lies
-- from the bar's own, in units.
local TEXT_SIZE = 20
local TEXT_SPACING = 6
local ROW_OFFSET = 11

-- The power percent's color, #7FB2FF.
local PERCENT_COLOR = { 127 / 255, 178 / 255, 1 }

-- Test mode's content: health and power, each out of 100.
local TEST_HEALTH = 65
local TEST_POWER = 40

---@type table
local settings = {
	enabled = { kind = "boolean", default = true, label = ENABLE, layout = true },
	position = {
		kind = "position",
		default = { "BOTTOMLEFT", "BOTTOM", 497, 432 },
		label = L["Position"],
		layout = true,
		apply = "Place",
	},
	width = {
		kind = "number",
		default = 248,
		min = 100,
		max = 800,
		step = 1,
		label = L["Width"],
		layout = true,
		apply = "Place",
	},
	height = {
		kind = "number",
		default = 72,
		-- The cast bar's 26 and a body of 14.
		min = 40,
		max = 200,
		step = 1,
		label = L["Height"],
		layout = true,
		apply = "Place",
	},
}

---A boss frame: the health bar with two rows of text, over the slot of its cast bar.
---@class UFBossFrame : UFUnitFrame
---@field body Frame the part over the cast bar's slot; it has the border and holds the health bar
---@field percent FontString the power percent, at the right end of the lower row
---@field hasPower boolean? whether the unit's maximum power is above zero; nil until the first update

---The Boss Frames: a frame for each of the client's five boss units, in a column that grows upward from Boss 1. The
---column has one position, the frames one size, and edit mode one mover for them. The client's unit watch shows a
---frame while its unit exists, always at full alpha.
---@class UFBoss : UFFeature
---@field frames UFBossFrame[]
local Boss = AUI.Features:New("boss", settings) --[[@as UFBoss]]
UF.Boss = Boss
Frames:Attach(Boss)
Boss.frames = {}

AUI.Pages:Add({
	id = "boss",
	group = UNITFRAME_LABEL,
	label = BOSS,
	glyph = "nameplates-icon-elite-gold",
	gate = settings.enabled,
	test = { "boss" },
	rows = { settings.enabled, settings.position, settings.width, settings.height },
})

---Writes the unit's name.
---@param frame UFBossFrame
local function UpdateName(frame)
	UF:WriteName(frame.Health.name --[[@as UFTwoInkText]], frame.__unit)
end

---Writes the power percent, which may be secret and goes to the client unread, and hides it for a unit whose maximum
---power is zero. A secret maximum counts as power. An amount of power changes no maximum.
---@param frame UFBossFrame
---@param event string? nil for an update of the whole frame
local function UpdatePower(frame, event)
	local percent, unit = frame.percent, frame.__unit

	if event ~= "UNIT_POWER_UPDATE" then
		frame.hasPower = AUI:Readable(UnitPowerMax(unit), 1) --[[@as number]] ~= 0
		percent:SetShown(frame.hasPower)
	end

	if frame.hasPower then
		percent:SetFormattedText(
			"%.0f%%",
			UnitPowerPercent(unit, nil, false, CurveConstants.ScaleTo100) --[[@as number]]
		)
	end
end

-- A frame's own events, each registered for its unit.
local EVENTS = {
	UNIT_NAME_UPDATE = UpdateName,
	UNIT_POWER_UPDATE = UpdatePower,
	UNIT_MAXPOWER = UpdatePower,
	UNIT_DISPLAYPOWER = UpdatePower,
}

---Writes what no element of oUF's does. oUF calls it after an update of every element: as the frame shows, after a
---loading screen and when the unit has become another boss. In test mode the frame keeps its sample content.
---@param frame UFBossFrame
local function UpdateAll(frame)
	if Boss.testing then
		return
	end

	UpdateName(frame)
	UpdatePower(frame)
end

---Keeps the body over the cast bar's slot, in whole physical pixels, and the health bar clear of the border. Needed
---again after the frame's size, the screen or the scale has changed.
---@param frame UFBossFrame
local function Layout(frame)
	local body = frame.body

	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, Pixel:Count(CAST_HEIGHT, frame))
	HealthBar:Inset(body, frame.Health)
end

function Boss:Enable()
	local owner = self.owner

	owner:Mover({
		GetFrame = function()
			return self.frames[1]
		end,
		label = HUD_EDIT_MODE_BOSS_FRAMES_LABEL,
		position = settings.position,
		width = settings.width,
		height = settings.height,
		count = COUNT,
		gap = GAP,
		Place = function(position)
			self:PlaceAt(position)
		end,
		page = "boss",
	})
	owner:Test(self.SetTest)
	owner:AfterCombat(self.SetOn, true)
end

function Boss:Disable()
	self.owner:AfterCombat(self.SetOn, false)
end

---@param frame UFBossFrame
function Boss:Build(frame)
	local frames = self.frames

	-- Kept at once, so the frame can be turned off when a later line raises an error.
	frames[#frames + 1] = frame

	local body = CreateFrame("Frame", nil, frame)
	local health = HealthBar:Create(body --[[@as UFUnitFrame]])
	local clips = TwoInk:CreateClips(health)
	local name = TwoInk:Create(health, TEXT_SIZE, "LEFT", TEXT_SPACING, clips, ROW_OFFSET)
	local percent = health:CreateFontString(nil, "OVERLAY")

	name:EndAt(health, -TEXT_SPACING, "LEFT", ROW_OFFSET)
	health.name = name
	health.text = TwoInk:Create(health, TEXT_SIZE, "LEFT", TEXT_SPACING, clips, -ROW_OFFSET)
	health.PostUpdate = HealthBar.WriteHealth

	percent:SetFontObject(AUI.Fonts:Get(TEXT_SIZE, "OUTLINE"))
	percent:SetTextColor(PERCENT_COLOR[1], PERCENT_COLOR[2], PERCENT_COLOR[3])
	percent:SetPoint("RIGHT", health, "RIGHT", -TEXT_SPACING, -ROW_OFFSET)

	frame.body, frame.percent = body, percent
	frame.events = EVENTS
	frame.PreUpdate = HealthBar.ClearColor
	frame.PostUpdate = UpdateAll
	-- Named last, since oUF registers events for a widget it finds, also on a frame whose build raised an error.
	frame.Health = health
end

---Brings the frames to on or off. `Enable` and `Disable` ask for it by this one method, so the later request in a
---fight replaces the earlier one.
---@param on boolean
function Boss:SetOn(on)
	Frames:ToggleMembers(self, "boss", "AeonUIBoss", COUNT, on)
end

function Boss:PlaceNow()
	self:PlaceAt(self.db.position)

	for _, frame in ipairs(self.frames) do
		Layout(frame)
	end
end

---Places the frames as a column at a position: the stored one, or the one edit mode's mover is dragged to.
---@param position table
function Boss:PlaceAt(position)
	local db = self.db

	AUI.Placement:ApplyColumn(self.frames, position, db.width, db.height, GAP, COUNT)
end

---Writes test mode's content on every frame: part health with its text, a name and a power percent, in a hostile
---unit's color.
function Boss:FillTest()
	for index, frame in ipairs(self.frames) do
		local health = frame.Health
		local r, g, b = frame.colors.reaction[2]:GetRGB()

		Test:FillBar(health, TEST_HEALTH)
		HealthBar:SetColor(health, r, g, b)
		health.text:SetFormattedText("%d | %d%%", TEST_HEALTH, TEST_HEALTH)
		health.name--[[@as UFTwoInkText]]:SetFormattedText("%s %d", BOSS, index)
		frame.percent:SetFormattedText("%d%%", TEST_POWER)
		frame.percent:Show()
	end
end
