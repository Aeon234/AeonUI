local AUI, UF = AeonUI, select(2, ...)

local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Pixel = AUI.Pixel

-- The power strip's height and the part of it the line on top takes, in layout pixels.
local STRIP_HEIGHT = 6
local LINE_HEIGHT = 1

-- The power percent's font size, in units, and its color, #7FB2FF.
local PERCENT_SIZE = 20
local PERCENT_COLOR = { 127 / 255, 178 / 255, 1 }

-- The hanging row's font size, and how far it reaches inside the frame's top edge, stays from each side and keeps its
-- two texts apart, in units.
local ROW_SIZE = 20
local ROW_SPACING = 6

-- What a classification adds to the level.
local SUFFIXES = { elite = "+", rare = "R", rareelite = "R+", worldboss = "B" }

---A frame's power strip: the bar, which oUF's Power element fills, with its backing, the line above it and the power
---percent as its own regions. oUF shows the bar with every update, so for a unit without power its alpha is zero,
---which takes all of them off the screen.
---@class UFPowerBar : StatusBar
---@field line Texture the black line along the bar's top, outside it
---@field percent FontString
---@field hasPower boolean? whether the strip is on screen; nil until the first update
---@field UpdateColor fun(frame: UFUnitFrame, event: string)
---@field PostUpdate fun(bar: UFPowerBar, unit: string, power: number, min: number, max: number)

---The Target Frame. The client's unit watch shows it while there is a target, always at full alpha.
---@class UFTarget : UFFeature
---@field level FontString! the hanging row's level tag, set together with `name`
---@field name FontString? the hanging row's name; nothing reads or anchors to it, since its text may be secret
local Target = AUI.Features:New("target", {
	enabled = { kind = "boolean", default = true, label = ENABLE },
	position = { kind = "position", default = { "BOTTOMLEFT", "BOTTOM", 201, 469 }, layout = true, apply = "Place" },
	width = { kind = "number", default = 280, min = 100, max = 800, step = 1, layout = true, apply = "Place" },
	height = { kind = "number", default = 36, min = 10, max = 200, step = 1, layout = true, apply = "Place" },
}) --[[@as UFTarget]]
UF.Target = Target

---Colors the power bar by the unit's power type. oUF calls it with every update of the element, and an amount of power
---changes no color.
---@param frame UFUnitFrame
---@param event string
local function UpdatePowerColor(frame, event)
	if event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" then
		return
	end

	local bar, colors = frame.Power, frame.colors.power
	---@cast bar -nil
	local kind, token, r, g, b = UnitPowerType(frame.__unit)
	local color = colors[token]

	-- A power the table does not name comes with a color of its own.
	if not color and not r then
		color = colors[kind] or colors.MANA
	end

	if color then
		r, g, b = color:GetRGB()
	elseif r > 1 or g > 1 or b > 1 then
		-- As oUF has it, the client may give that color from 0 to 255.
		r, g, b = r / 255, g / 255, b / 255
	end

	bar:SetStatusBarColor(r, g, b)
end

---Writes the power percent, and takes the strip off the screen when the unit's maximum power is zero. A secret maximum
---counts as power. The percent may be secret and goes to the client unread. oUF calls it with every update of the element.
---@param bar UFPowerBar
---@param unit string
---@param max number
local function UpdatePower(bar, unit, _, _, max)
	local hasPower = AUI:Readable(max, 1) ~= 0

	if hasPower then
		bar.percent:SetFormattedText(
			"%.0f%%",
			UnitPowerPercent(unit, nil, false, CurveConstants.ScaleTo100) --[[@as number]]
		)
	end

	if hasPower ~= bar.hasPower then
		bar.hasPower = hasPower
		bar:SetAlpha(hasPower and 1 or 0)
	end
end

---Creates the power strip and the percent. `LayoutPower` gives them their places.
---@param frame UFUnitFrame
---@return UFPowerBar
local function CreatePower(frame)
	local bar = HealthBar:CreateBar(frame) --[[@as UFPowerBar]]

	-- Above the health bar, one level over the frame, and its text, two levels over it.
	bar:SetFrameLevel(frame:GetFrameLevel() + 3)
	HealthBar:CreateBacking(bar)

	local line = Pixel:Texture(bar)

	line:SetColorTexture(0, 0, 0)
	line:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 0)
	line:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 0)

	local percent = bar:CreateFontString(nil, "OVERLAY")

	percent:SetFontObject(AUI.Fonts:Get(PERCENT_SIZE, "OUTLINE"))
	percent:SetTextColor(PERCENT_COLOR[1], PERCENT_COLOR[2], PERCENT_COLOR[3])
	bar.line, bar.percent = line, percent
	bar.UpdateColor = UpdatePowerColor
	bar.PostUpdate = UpdatePower

	return bar
end

---Lays the strip along the bottom of the health bar, in whole physical pixels, and the percent at its right end. Needed
---again after the screen or the scale has changed.
---@param frame UFUnitFrame
local function LayoutPower(frame)
	local health, bar = frame.Health, frame.Power
	---@cast bar -nil
	local line = Pixel:Count(LINE_HEIGHT, bar)

	bar:SetPoint("BOTTOMLEFT", health, "BOTTOMLEFT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", health, "BOTTOMRIGHT", 0, 0)
	bar:SetHeight(Pixel:Count(STRIP_HEIGHT, bar) - line)
	bar.line:SetHeight(line)
	bar.percent:SetPoint("RIGHT", health, "RIGHT", -6, 0)
end

---Takes the last target's color off the health bar before an update of every element, since a unit with no reaction to
---the player gives it no color.
---@param frame UFUnitFrame
local function ClearColor(frame)
	local bar = frame.Health

	bar:SetStatusBarColor(1, 1, 1)
	bar.text:SetFillColor(1, 1, 1)
end

---Creates the hanging row: the level tag at the left, and the name in the rest of the width, where the client cuts it.
---They are regions of the health bar, so they lie over its fill and the border, and under the health text.
---@param frame UFUnitFrame
---@param bar UFHealthBar
---@return FontString level
---@return FontString name
local function CreateRow(frame, bar)
	local level, name = bar:CreateFontString(nil, "OVERLAY"), bar:CreateFontString(nil, "OVERLAY")
	local family = AUI.Fonts:Get(ROW_SIZE, "OUTLINE")

	-- Held at one point, so it is as wide as its text.
	level:SetFontObject(family)
	level:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", ROW_SPACING, -ROW_SPACING)

	name:SetFontObject(family)
	name:SetPoint("BOTTOMLEFT", level, "BOTTOMRIGHT", ROW_SPACING, 0)
	name:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -ROW_SPACING, -ROW_SPACING)
	name:SetJustifyH("LEFT")
	name:SetWordWrap(false)
	name:SetTextColor(1, 1, 1)

	return level, name
end

---Writes a unit's level and classification, colored by difficulty when the player can attack the unit, otherwise gold, as
---Blizzard's target frame has it. `??` is colored the same way. A battle pet on Retail has its own level, always in gold.
---@param text FontString
---@param unit string
local function WriteLevel(text, unit)
	local level = UnitEffectiveLevel(unit)
	local r, g, b = 1, 0.82, 0

	if AUI.isRetail and (UnitIsWildBattlePet(unit) or UnitIsBattlePetCompanion(unit)) then
		level = UnitBattlePetLevel(unit) or 0
	elseif UnitCanAttack("player", unit) then
		local color = GetDifficultyColor(C_PlayerInfo.GetContentDifficultyCreatureForPlayer(unit))

		r, g, b = color.r, color.g, color.b
	end

	text:SetText((level > 0 and level or "??") .. (SUFFIXES[UnitClassification(unit)] or ""))
	text:SetTextColor(r, g, b)
end

---Writes a unit's name, which may be secret and goes to the client unread. The second value is a surname on Forever
---and a realm on Retail, where it is left out.
---@param text FontString
---@param unit string
local function WriteName(text, unit)
	local name, surname = UnitName(unit)

	-- A secret surname counts as one.
	if AUI.isForever and type(surname) == "string" and (issecretvalue(surname) or surname ~= "") then
		text:SetFormattedText("%s %s", name, surname)
	else
		text:SetText(name)
	end
end

function Target:Enable()
	local owner = self.owner

	owner:OnUnit("UNIT_NAME_UPDATE", self.UpdateRow, "target")
	owner:OnUnit("UNIT_LEVEL", self.UpdateRow, "target")
	owner:OnUnit("UNIT_CLASSIFICATION_CHANGED", self.UpdateRow, "target")
	-- Either side's faction decides whether the player can attack the target.
	owner:OnUnit("UNIT_FACTION", self.UpdateRow, "target", "player")
	-- PLAYER_LEVEL_UP fires before the new level is applied.
	owner:On("PLAYER_LEVEL_CHANGED", self.UpdateRow)
	owner:AfterCombat(self.SetOn, true)
	-- A frame that is still on from before gets no update.
	self:UpdateRow()
end

function Target:Disable()
	self.owner:AfterCombat(self.SetOn, false)
end

function Target:Apply()
	self:Place()
end

---Places the frame now, or when combat ends.
function Target:Place()
	self.owner:AfterCombat(self.PlaceNow)
end

---@param frame UFUnitFrame
function Target:Build(frame)
	-- Kept at once, so the frame can be turned off when a later line raises an error.
	self.frame = frame

	local power = CreatePower(frame)
	local health = HealthBar:Create(frame, "LEFT", 6)

	self.level, self.name = CreateRow(frame, health)

	-- Named last, since oUF registers events for a widget it finds, also on a frame whose build raised an error.
	frame.Health, frame.Power = health, power
	frame.PreUpdate = ClearColor
	-- Also after a loading screen and when the frame shows.
	frame.PostUpdate = function()
		self:UpdateRow()
	end
end

---Writes the hanging row. An event may come before the frame is made or with no target: the row is then written with
---the frame's update as it shows.
function Target:UpdateRow()
	-- The client's unit watch shows the frame on the same two tests.
	if self.name and (UnitExists("target") or UnitIsVisible("target")) then
		WriteName(self.name, "target")
		WriteLevel(self.level, "target")
	end
end

---Brings the frame to on or off. `Enable` and `Disable` ask for it by this one method, so the later request in a
---fight replaces the earlier one.
---@param on boolean
function Target:SetOn(on)
	Frames:Toggle(self, "target", "AeonUITarget", on)
end

function Target:PlaceNow()
	local frame = self.frame

	if frame then
		Frames:Place(frame, self)
		LayoutPower(frame)
	end
end
