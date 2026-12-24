---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local CastBar = UF.CastBar
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Absorbs = UF.Absorbs
local Pixel = AUI.Pixel
local Test = UF.Test
local BarText = UF.BarText

-- How many boss frames there are, and what lies between two of them, in layout pixels.
local COUNT = 5
local GAP = 2

-- The cast bar's height, in layout pixels, and its fill, the Target Cast Bar's: #D9A11B.
local CAST_HEIGHT = 26
local CAST_COLOR = { 217 / 255, 161 / 255, 27 / 255 }

-- The texts' font size, how far they stay from the bar's sides, and how far the middle of each of the two rows lies
-- from the bar's own, in units.
local TEXT_SIZE = 20
local TEXT_SPACING = 6
local ROW_OFFSET = 11

-- The power percent's color, #7FB2FF.
local PERCENT_COLOR = { 127 / 255, 178 / 255, 1 }

-- The width kept for the boss's target at the right end of the upper row, in units, and what it reads: a double angle,
-- white whatever color the text is given, and the name.
local TARGET_WIDTH = 96
local TARGET_FORMAT = "|cffffffff\194\187|r %s"

-- The raid marker's size, in units, and the client's sheet of the eight markers.
local MARKER_SIZE = 22
local MARKERS = [[Interface\TargetingFrame\UI-RaidTargetingIcons]]

-- Test mode's content: health and power, each out of 100, and the marker, a skull.
local TEST_HEALTH = 65
local TEST_POWER = 40
local TEST_MARKER = 8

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
	border = AUI.General:FrameBorder("Place"),
	absorbs = Absorbs:Setting(),
}

---A boss frame: the health bar with two rows of text, over its cast bar, which keeps its place while there is no cast.
---@class UFBossFrame : UFUnitFrame
---@field body Frame the part over the cast bar; it has the border and holds the health bar
---@field percent FontString the power percent, at the right end of the lower row
---@field hasPower boolean? whether the unit's maximum power is above zero; nil until the first update
---@field target FontString the name of the boss's target, at the right end of the upper row
---@field targetUnit string the unit that target is
---@field marker Texture the raid marker, in the middle of the lower row
---@field Castbar UFNamedCastBar

---The Boss Frames: a frame for each of the client's five boss units, in a column that grows upward from Boss 1. The
---column has one position, the frames one size, and edit mode one mover for them. The client's unit watch shows a
---frame while its unit exists, always at full alpha.
---@class UFBoss : UFFeature
---@field frames UFBossFrame[]
local Boss = AUI.Features:New("boss", settings) --[[@as UFBoss]]
UF.Boss = Boss
Frames:Attach(Boss)
Absorbs:Attach(Boss)
Boss.frames = {}

AUI.Pages:Add({
	id = "boss",
	group = UNITFRAME_LABEL,
	label = BOSS,
	glyph = "nameplates-icon-elite-gold",
	gate = settings.enabled,
	test = { "boss" },
	rows = {
		settings.enabled,
		settings.position,
		settings.width,
		settings.height,
		settings.border,
		settings.absorbs,
	},
})

---Writes the unit's name.
---@param frame UFBossFrame
local function UpdateName(frame)
	UF:WriteName(frame.Health.name --[[@as FontString]], frame.__unit)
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

---Writes the name of the boss's target in its class color, or in white when it is neither a player nor a follower, and
---nothing without a target. The name and the color may be secret and go to the client unread. On Forever the name is
---without its surname, for the width of its box.
---@param frame UFBossFrame
local function UpdateTarget(frame)
	local text, unit = frame.target, frame.targetUnit

	if not UnitExists(unit) then
		text:SetText("")

		return
	end

	local r, g, b = 1, 1, 1

	if UnitIsPlayer(unit) or UnitInPartyIsAI(unit) then
		local color = HealthBar:ClassColor(unit, frame.colors)

		if color then
			r, g, b = color:GetRGB()
		end
	end

	text:SetFormattedText(TARGET_FORMAT, (UnitName(unit)))
	text:SetTextColor(r, g, b)
end

---Shows the unit's raid marker, or hides it for a unit without one. The index may be secret. Its test is one of a
---number against nil, which the client allows on a secret, and the index goes to the client unread.
---@param frame UFBossFrame
local function UpdateMarker(frame)
	local marker = frame.marker
	local index = GetRaidTargetIndex(frame.__unit)

	if index then
		SetRaidTargetIconTexture(marker, index)
		marker:Show()
	else
		marker:Hide()
	end
end

-- A frame's own events, each registered for its unit. A boss's target has no events of its own, and its name changes
-- only when the boss takes another target.
local EVENTS = {
	UNIT_NAME_UPDATE = UpdateName,
	UNIT_POWER_UPDATE = UpdatePower,
	UNIT_MAXPOWER = UpdatePower,
	UNIT_DISPLAYPOWER = UpdatePower,
	UNIT_TARGET = UpdateTarget,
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
	UpdateTarget(frame)
	UpdateMarker(frame)
end

---Keeps the body over the cast bar and the cast bar along the frame's bottom, in whole physical pixels, and both bars
---clear of their borders. Needed again after the frame's size, the screen or the scale has changed.
---@param frame UFBossFrame
local function Layout(frame)
	local body, cast = frame.body, frame.Castbar
	local root = cast.root
	local height = Pixel:Count(CAST_HEIGHT, frame)

	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, height)
	HealthBar:Inset(body, frame.Health, Boss.db.border)

	root:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
	root:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	root:SetHeight(height)
	HealthBar:Inset(root, cast)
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
	owner:On("RAID_TARGET_UPDATE", self.UpdateMarkers)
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
	Absorbs:Build(self, frame, health)
	local name = BarText:Create(health, TEXT_SIZE, "LEFT", TEXT_SPACING, ROW_OFFSET)
	local overlay = HealthBar:Overlay(health)
	local percent, target = overlay:CreateFontString(nil, "OVERLAY"), overlay:CreateFontString(nil, "OVERLAY")
	local marker = overlay:CreateTexture(nil, "OVERLAY")
	local outlined = AUI.Fonts:Get(TEXT_SIZE, "OUTLINE")

	BarText:EndAt(name, health, -(TEXT_SPACING + TARGET_WIDTH + TEXT_SPACING), "LEFT", ROW_OFFSET)
	health.name = name
	health.text = BarText:Create(health, TEXT_SIZE, "LEFT", TEXT_SPACING, -ROW_OFFSET)
	health.Write = HealthBar.WriteHealth

	percent:SetFontObject(outlined)
	percent:SetTextColor(PERCENT_COLOR[1], PERCENT_COLOR[2], PERCENT_COLOR[3])
	percent:SetPoint("RIGHT", health, "RIGHT", -TEXT_SPACING, -ROW_OFFSET)

	-- A box of fixed width, where the client cuts a longer name.
	target:SetFontObject(outlined)
	target:SetPoint("RIGHT", health, "RIGHT", -TEXT_SPACING, ROW_OFFSET)
	target:SetWidth(TARGET_WIDTH)
	target:SetJustifyH("RIGHT")
	target:SetWordWrap(false)

	marker:SetTexture(MARKERS)
	marker:SetSize(MARKER_SIZE, MARKER_SIZE)
	marker:SetPoint("CENTER", health, "CENTER", 0, -ROW_OFFSET)
	marker:Hide()

	local cast = CastBar:Create(self, frame, CreateFrame("Frame", nil, frame), CAST_COLOR) --[[@as UFNamedCastBar]]

	frame.body, frame.percent, frame.target, frame.marker = body, percent, target, marker
	frame.targetUnit = frame.__unit .. "target"
	frame.events = EVENTS
	frame.PreUpdate = HealthBar.ClearColor
	frame.PostUpdate = UpdateAll
	-- Named last, since oUF registers events for a widget it finds, also on a frame whose build raised an error.
	frame.Health, frame.Castbar = health, cast
end

---@param bar UFCastBar
function Boss:BuildCastBar(bar)
	CastBar:BuildNamed(bar, nil, TEXT_SIZE, true)
end

---Follows a raid marker set or cleared, on the frames that show. A frame that shows later is updated then, and in test
---mode the frames keep their sample content.
function Boss:UpdateMarkers()
	if self.testing then
		return
	end

	for _, frame in ipairs(self.frames) do
		if frame:IsShown() then
			UpdateMarker(frame)
		end
	end
end

---Brings the frames to on or off. `Enable` and `Disable` ask for it by this one method, so the later request in a
---fight replaces the earlier one.
---@param on boolean
function Boss:SetOn(on)
	-- A setting may have changed while the frame was off. A frame still to be made has no bar yet.
	Absorbs.Sync(self)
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

---Writes test mode's content on every frame: part health with its text, a name, the player as the target, a marker, a
---power percent and half a cast. The health bar has a hostile unit's color.
function Boss:FillTest()
	-- The player's own class can be read.
	local _, class = UnitClass("player")

	for index, frame in ipairs(self.frames) do
		local health = frame.Health
		local r, g, b = frame.colors.reaction[2]:GetRGB()

		Test:FillBar(health, TEST_HEALTH)
		Absorbs:FillTest(health)
		HealthBar:SetColor(health, r, g, b)
		health.text:SetFormattedText("%d | %d%%", TEST_HEALTH, TEST_HEALTH)
		health.name--[[@as FontString]]:SetFormattedText("%s %d", BOSS, index)
		frame.percent:SetFormattedText("%d%%", TEST_POWER)
		frame.percent:Show()
		frame.target:SetFormattedText(TARGET_FORMAT, PLAYER)
		frame.target:SetTextColor(frame.colors.class[class]:GetRGB())
		SetRaidTargetIconTexture(frame.marker, TEST_MARKER)
		frame.marker:Show()
		CastBar:FillNamed(frame.Castbar)
	end
end
