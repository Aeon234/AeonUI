---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local Fade = AUI.Fade
local CastBar = UF.CastBar
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Pixel = AUI.Pixel
local Test = UF.Test
local TwoInk = UF.TwoInk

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

-- The cast bar's fill, #D9A11B.
local CAST_COLOR = { 217 / 255, 161 / 255, 27 / 255 }

-- The cast bar's font sizes, how far its texts stay from the bar's ends and from each other, and the width kept free for
-- the time, in units. The time cannot be measured: 40 units hold `55.5`, the widest it is below a minute.
local CAST_NAME_SIZE = 22
local CAST_TIME_SIZE = 20
local CAST_SPACING = 6
local CAST_TIME_WIDTH = 40

-- What the cast bar's name reads: the source, a middle dot and the spell.
local CAST_FORMAT = "%s \194\183 %s"

-- The stripes over the fill of a cast that cannot be interrupted, and how opaque their black is. The dark ink keeps a
-- contrast of 4.7 to 1 on them.
local HATCH = [[Interface\AddOns\AeonUI_UnitFrames\Media\Textures\Hatch]]
local HATCH_ALPHA = 0.25

-- How long a cast that cannot be interrupted takes to appear, in seconds.
local CAST_FADE_IN = 0.2

-- Test mode's content: health, power and the cast, each out of 100, the level and the cast's time.
local TEST_HEALTH = 65
local TEST_POWER = 40
local TEST_CAST = 50
local TEST_LEVEL = "60"
local TEST_TIME = "1.5"

---A frame's power strip: the bar, which oUF's Power element fills, with its backing, the line above it and the power
---percent as its own regions. oUF shows the bar with every update, so for a unit without power its alpha is zero,
---which takes all of them off the screen.
---@class UFPowerBar : StatusBar
---@field line Texture the black line along the bar's top, outside it
---@field percent FontString
---@field hasPower boolean? whether the strip is on screen; nil until the first update
---@field UpdateColor fun(frame: UFUnitFrame, event: string)
---@field PostUpdate fun(bar: UFPowerBar, unit: string, power: number, min: number, max: number)

---The target's cast bar, with a name, a time and the hatch. The spell's name, its times and whether it can be interrupted
---may be secret and go to the client unread.
---@class UFTargetCastBar : UFCastBar
---@field name UFTwoInkText
---@field time UFTwoInkText written by the client, through the bindings
---@field bindings table[] the client's duration text bindings, one per copy of the time
---@field hatch Texture
---@field castID number? the cast on screen; nil while there is none and when the client gives none
---@field notInterruptible boolean whether that cast could not be interrupted as it appeared; may be secret
---@field PostCastUpdate fun(bar: UFTargetCastBar, unit: string, spellID: number, duration: LuaDurationObject)
---@field PostCastInterruptible fun(bar: UFTargetCastBar, unit: string, spellID: number, notInterruptible: boolean)

---@type table
local settings = {
	enabled = { kind = "boolean", default = true, label = ENABLE, layout = true },
	position = {
		kind = "position",
		default = { "BOTTOMLEFT", "BOTTOM", 201, 469 },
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
			default = { "BOTTOM", "BOTTOM", 0, 545 },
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
			default = 26,
			min = 10,
			max = 200,
			step = 1,
			label = L["Height"],
			layout = true,
			apply = "PlaceCastBar",
		},
	},
}

---The Target Frame. The client's unit watch shows it while there is a target, always at full alpha.
---@class UFTarget : UFFeature
---@field level FontString! the hanging row's level tag, set together with `name`
---@field name FontString? the hanging row's name; nothing reads or anchors to it, since its text may be secret
local Target = AUI.Features:New("target", settings) --[[@as UFTarget]]
UF.Target = Target

AUI.Pages:Add({
	id = "target",
	group = UNITFRAME_LABEL,
	label = TARGET,
	glyph = "Adventures-Target-Indicator",
	gate = settings.enabled,
	test = { "target", "targettarget" },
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

-- The time in seconds: with one decimal below a minute, and whole above it.
local timeFormatter = C_StringUtil.CreateSecondsFormatter()
timeFormatter:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
timeFormatter:SetStripIntervalWhitespace(Enum.SecondsFormatterIntervalWhitespace.Strip)
timeFormatter:SetMinInterval(Enum.SecondsFormatterInterval.Seconds)
timeFormatter:SetMaxInterval(Enum.SecondsFormatterInterval.Seconds)
timeFormatter:SetMillisecondsThreshold(60)

---Returns the ID of the cast a unit has and its duration object. Both may be nil. Only values that are never secret are
---tested.
---@param unit string
---@return number? castID
---@return LuaDurationObject? duration
local function ReadCast(unit)
	local _, _, _, _, _, isTradeSkill, _, _, _, castID = UnitCastingInfo(unit)

	if isTradeSkill ~= nil then
		return castID, (UnitCastingDuration(unit))
	end

	local _, _, _, _, _, _, _, _, isEmpowered, _, channelID = UnitChannelInfo(unit)

	if isEmpowered then
		return channelID, (UnitEmpoweredChannelDuration(unit))
	end

	return channelID, (UnitChannelDuration(unit))
end

---Has the client write what is left of a duration into both copies of the time, or ends that and empties them.
---@param bar UFTargetCastBar
---@param duration LuaDurationObject?
local function SetCastTime(bar, duration)
	for _, binding in ipairs(bar.bindings) do
		if duration then
			binding:SetDuration(duration)
			binding:SetEnabled(true)
			-- Not left to the client's next tick, which would draw the last cast's time until then.
			binding:UpdateFontString()
		else
			binding:SetEnabled(false)
		end
	end

	if not duration then
		bar.time:SetText("")
	end
end

---Writes a cast's name, time and hatch. A cast that can be interrupted is there at once, and any other fades in. The bar
---is updated again with every update of the frame, and a cast that is on screen does not fade in again.
---@param bar UFTargetCastBar
---@param unit string
---@param notInterruptible boolean?
---@param name string
local function StartCast(bar, unit, notInterruptible, name)
	local castID, duration = ReadCast(unit)

	-- The client may give nil. A secret cannot be compared.
	if not issecretvalue(notInterruptible) and notInterruptible == nil then
		notInterruptible = false
	end
	---@cast notInterruptible -nil

	bar.name:SetFormattedText(CAST_FORMAT, TARGET, name)
	SetCastTime(bar, duration)
	bar.hatch:SetAlphaFromBoolean(notInterruptible, HATCH_ALPHA, 0)

	if castID and castID == bar.castID then
		return
	end

	bar.castID, bar.notInterruptible = castID, notInterruptible
	Fade:Set(bar.root, 0)
	Fade:To(bar.root, 1, CAST_FADE_IN)
end

---Ends a cast's time and its fade. Its name and hatch are hidden with the bar, and the next cast writes its own first.
---@param bar UFTargetCastBar
local function EndCast(bar)
	bar.castID = nil
	SetCastTime(bar, nil)
	Fade:Drop(bar.root)
end

---Follows a cast that was delayed or whose times changed.
---@param bar UFTargetCastBar
---@param duration LuaDurationObject
local function UpdateCast(bar, _, _, duration)
	SetCastTime(bar, duration)
end

---Follows a cast that can or cannot be interrupted from now on. The value is oUF's own and can be read. A cast that can be
---interrupted is whole at once, and one that no longer can be keeps the alpha it has.
---@param bar UFTargetCastBar
---@param notInterruptible boolean
local function ChangeInterruptible(bar, _, _, notInterruptible)
	bar.hatch:SetAlphaFromBoolean(notInterruptible, HATCH_ALPHA, 0)

	if not notInterruptible then
		Fade:Set(bar.root, 1)
	end
end

function Target:Enable()
	local owner = self.owner

	Frames:Mover(self, settings, HUD_EDIT_MODE_TARGET_FRAME_LABEL)
	CastBar:Mover(self, settings.castbar, L["Target Cast Bar"])
	owner:Test(self.SetTest)
	owner:OnUnit("UNIT_NAME_UPDATE", self.UpdateRow, "target")
	owner:OnUnit("UNIT_LEVEL", self.UpdateRow, "target")
	owner:OnUnit("UNIT_CLASSIFICATION_CHANGED", self.UpdateRow, "target")
	-- Either side's faction decides whether the player can attack the target.
	owner:OnUnit("UNIT_FACTION", self.UpdateRow, "target", "player")
	-- PLAYER_LEVEL_UP fires before the new level is applied.
	owner:On("PLAYER_LEVEL_CHANGED", self.UpdateRow)
	owner:On("PLAYER_TARGET_CHANGED", self.PlayTargetSound)
	owner:AfterCombat(self.SetOn, true)
	-- A frame that is still on from before gets no update.
	self:UpdateRow()
end

function Target:Disable()
	self.owner:AfterCombat(self.SetOn, false)
end

function Target:Apply()
	self:Place()
	self:ToggleCastBar()
	self:PlaceCastBar()
end

---Places the frame now, or when combat ends.
function Target:Place()
	self.owner:AfterCombat(self.PlaceNow)
end

---Brings the cast bar in line with its `enabled` setting now, or when combat ends.
function Target:ToggleCastBar()
	self.owner:AfterCombat(self.ToggleCastBarNow)
end

---Places the cast bar at once, also in combat.
function Target:PlaceCastBar()
	CastBar:Place(self)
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
	frame.PreUpdate = HealthBar.ClearColor
	-- Also after a loading screen and when the frame shows.
	frame.PostUpdate = function()
		self:UpdateRow()
	end
end

---Adds the cast bar's texts and hatch. They share two clip frames: the hatch covers the whole bar and is cut at the end of
---the fill, so its stripes stand still while the bar fills.
---@param bar UFTargetCastBar
function Target:BuildCastBar(bar)
	local root = bar.root
	local clips = TwoInk:CreateClips(bar)
	local hatch = Pixel:Texture(clips.fill, "BACKGROUND")

	hatch:SetAllPoints(bar)
	hatch:SetHorizTile(true)
	hatch:SetVertTile(true)
	hatch:SetTexture(HATCH, "REPEAT", "REPEAT")
	hatch:SetVertexColor(0, 0, 0)

	local name = TwoInk:Create(bar, CAST_NAME_SIZE, "LEFT", CAST_SPACING, clips)
	local time = TwoInk:Create(bar, CAST_TIME_SIZE, "RIGHT", -CAST_SPACING, clips)

	name:EndAt(bar, -(CAST_SPACING + CAST_TIME_WIDTH + CAST_SPACING), "LEFT")
	name:SetFillColor(CAST_COLOR[1], CAST_COLOR[2], CAST_COLOR[3])
	time:SetFillColor(CAST_COLOR[1], CAST_COLOR[2], CAST_COLOR[3])

	bar.hatch, bar.name, bar.time, bar.bindings = hatch, name, time, {}
	bar.notInterruptible = false

	for index, copy in ipairs({ time.onFill, time.onEmpty }) do
		local binding = C_DurationUtil.CreateDurationTextBinding()

		binding:SetFormatter(timeFormatter)
		binding:SetFontString(copy)
		binding:SetEnabled(false)
		bar.bindings[index] = binding
	end

	-- A cast that can be interrupted has full alpha whatever the value.
	Fade:Sink(root, function(_, value)
		root:SetAlphaFromBoolean(bar.notInterruptible, value, 1)
	end)

	bar.OnCast, bar.OnEnd = StartCast, EndCast
	bar.PostCastUpdate, bar.PostCastInterruptible = UpdateCast, ChangeInterruptible
end

---Writes the hanging row. An event may come before the frame is made or with no target: the row is then written with
---the frame's update as it shows. In test mode the row keeps its sample content.
function Target:UpdateRow()
	-- The client's unit watch shows the frame on the same two tests.
	if self.name and not self.testing and (UnitExists("target") or UnitIsVisible("target")) then
		UF:WriteName(self.name, "target")
		WriteLevel(self.level, "target")
	end
end

---Plays the sound for a target taken or lost, which the client has only in the event code of its own target frame.
function Target:PlayTargetSound()
	if not UnitExists("target") then
		-- A soft target that goes away is silent.
		if not IsTargetLoose() then
			PlaySound(SOUNDKIT.INTERFACE_SOUND_LOST_TARGET_UNIT, nil, true)
		end
	elseif not C_PlayerInteractionManager.IsReplacingUnit() then
		if UnitIsEnemy("target", "player") then
			PlaySound(SOUNDKIT.IG_CREATURE_AGGRO_SELECT)
		elseif UnitIsFriend("player", "target") then
			PlaySound(SOUNDKIT.IG_CHARACTER_NPC_SELECT)
		else
			PlaySound(SOUNDKIT.IG_CREATURE_NEUTRAL_SELECT)
		end
	end
end

---Brings the frame to on or off. `Enable` and `Disable` ask for it by this one method, so the later request in a
---fight replaces the earlier one.
---@param on boolean
function Target:SetOn(on)
	Frames:Toggle(self, "target", "AeonUITarget", on)
	-- The setting may have changed while the frame was off or still to be made.
	self:ToggleCastBarNow()
end

function Target:PlaceNow()
	local frame = self.frame

	if frame then
		Frames:Place(frame, self)
		LayoutPower(frame)
	end
end

function Target:ToggleCastBarNow()
	CastBar:Toggle(self, "AeonUITargetCastBar", CAST_COLOR)
end

---Shows the frame with sample content, or gives it back to the game.
---@param on boolean
function Target:SetTest(on)
	Test:Set(self, on)
end

---Writes test mode's content: part health with its text, part power, a level and a name, and half a cast while the cast
---bar is on. The colors are a hostile unit's and mana's.
function Target:FillTest()
	local frame, name = self.frame, self.name
	---@cast frame -nil
	---@cast name -nil
	local health, power, cast = frame.Health, frame.Power, frame.Castbar --[[@as UFTargetCastBar?]]
	---@cast power -nil
	local r, g, b = frame.colors.reaction[2]:GetRGB()

	Test:FillBar(health, TEST_HEALTH)
	health:SetStatusBarColor(r, g, b)
	health.text:SetFillColor(r, g, b)
	health.text:SetFormattedText("%d | %d%%", TEST_HEALTH, TEST_HEALTH)

	Test:FillBar(power, TEST_POWER)
	power:SetStatusBarColor(frame.colors.power.MANA:GetRGB())
	power.percent:SetFormattedText("%d%%", TEST_POWER)
	power:SetAlpha(1)
	-- The next unit's first update then sets the strip's alpha, whatever the last unit had.
	power.hasPower = nil

	name:SetText(TARGET)
	self.level:SetText(TEST_LEVEL)
	self.level:SetTextColor(1, 0.82, 0)

	if cast then
		Test:FillBar(cast, TEST_CAST)
		cast.name:SetFormattedText(CAST_FORMAT, TARGET, STAT_CATEGORY_SPELL)
		cast.time:SetText(TEST_TIME)
		cast.hatch:SetAlpha(0)
		-- The last cast's may be secret, and decides the root's alpha.
		cast.notInterruptible = false
		Fade:Drop(cast.root)
		cast.root:Show()
	end
end
