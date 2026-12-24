---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local CastBar = UF.CastBar
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Absorbs = UF.Absorbs
local Pixel = AUI.Pixel
local Test = UF.Test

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

-- Target Auras: the holder's size, an icon's size and how many icons there are, in layout pixels. The first icon is the
-- slot of a buff the player can steal, and the others are the player's own debuffs.
local AURAS_WIDTH = 146
local AURAS_HEIGHT = 35
local AURA_SIZE = 35
local AURA_COUNT = 4

-- Test mode's content: health and power, each out of 100, and the level.
local TEST_HEALTH = 65
local TEST_POWER = 40
local TEST_LEVEL = "60"

---A frame's power strip: the bar, which oUF's Power element fills, with its backing, the line above it and the power
---percent as its own regions. oUF shows the bar with every update, so for a unit without power its alpha is zero,
---which takes all of them off the screen.
---@class UFPowerBar : StatusBar
---@field backing Texture
---@field line Texture the black line along the bar's top, outside it
---@field percent FontString
---@field hasPower boolean? whether the strip is on screen; nil until the first update
---@field UpdateColor fun(frame: UFUnitFrame, event: string)
---@field PostUpdate fun(bar: UFPowerBar, unit: string, power: number, min: number, max: number)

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
	border = AUI.General:FrameBorder("Place"),
	absorbs = Absorbs:Setting(),
	castbar = CastBar:Settings(545, 26),
	auras = {
		enabled = { kind = "boolean", default = true, label = ENABLE, layout = true, apply = "ToggleAuras" },
		position = {
			kind = "position",
			default = { "BOTTOMRIGHT", "BOTTOM", 481, 432 },
			label = L["Position"],
			layout = true,
			apply = "PlaceAuras",
		},
	},
}

---The Target Frame. The client's unit watch shows it while there is a target, always at full alpha.
---@class UFTarget : UFCastBarFeature
---@field level FontString! the hanging row's level tag, set together with `name`
---@field name FontString? the hanging row's name; nothing reads or anchors to it, since its text may be secret
---@field auraHolder Frame? `AeonUITargetAuras`, a child of the frame, created the first time Target Auras are on
---@field auras UFAuraSet? created with the holder
local Target = AUI.Features:New("target", settings) --[[@as UFTarget]]
UF.Target = Target
Frames:Attach(Target)
Absorbs:Attach(Target)
CastBar:Attach(Target, "AeonUITargetCastBar", CAST_COLOR)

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
		{
			id = "auras",
			label = AURAS,
			gate = settings.auras.enabled,
			rows = { settings.auras.enabled, settings.auras.position },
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

	-- Above the health bar, one level over the frame, and its texts, `BarText.level` over that.
	bar:SetFrameLevel(frame:GetFrameLevel() + UF.BarText.level + 2)

	local backing = HealthBar:CreateBacking(bar)
	local line = Pixel:Texture(bar)

	line:SetColorTexture(0, 0, 0)
	line:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 0)
	line:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 0)

	local percent = bar:CreateFontString(nil, "OVERLAY")

	percent:SetFontObject(AUI.Fonts:Get(PERCENT_SIZE, "OUTLINE"))
	percent:SetTextColor(PERCENT_COLOR[1], PERCENT_COLOR[2], PERCENT_COLOR[3])
	bar.backing, bar.line, bar.percent = backing, line, percent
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
---They are regions of the health bar's overlay, so they lie over its fill, its parts and the border, and under the health
---text.
---@param frame UFUnitFrame
---@param bar UFHealthBar
---@return FontString level
---@return FontString name
local function CreateRow(frame, bar)
	local overlay = HealthBar:Overlay(bar)
	local level, name = overlay:CreateFontString(nil, "OVERLAY"), overlay:CreateFontString(nil, "OVERLAY")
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

function Target:Enable()
	local owner = self.owner

	Frames:Mover(self, settings, HUD_EDIT_MODE_TARGET_FRAME_LABEL)
	CastBar:Mover(self, settings.castbar, L["Target Cast Bar"])
	owner:Mover({
		GetFrame = function()
			return self.db.auras.enabled and self.auraHolder or nil
		end,
		label = L["Target Auras"],
		position = settings.auras.position,
		width = AURAS_WIDTH,
		height = AURAS_HEIGHT,
		page = "target",
		tab = "auras",
	})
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
	self:ToggleAuras()
	self:PlaceAuras()
end

---@param frame UFUnitFrame
function Target:Build(frame)
	-- Kept at once, so the frame can be turned off when a later line raises an error.
	self.frame = frame

	local power = CreatePower(frame)
	local health = HealthBar:Create(frame, "LEFT", 6)
	Absorbs:Build(self, frame, health)
	local border = health.border

	-- The strip lies along the health bar's bottom, where an art border cuts the corners.
	border:Mask(power.backing, true)
	border:Mask(power:GetStatusBarTexture(), true)
	border:Mask(power.line, true)

	self.level, self.name = CreateRow(frame, health)

	-- Named last, since oUF registers events for a widget it finds, also on a frame whose build raised an error.
	frame.Health, frame.Power = health, power
	frame.PreUpdate = HealthBar.ClearColor
	-- Also after a loading screen and when the frame shows.
	frame.PostUpdate = function()
		self:UpdateRow()

		-- The target may be another unit.
		if self.auras then
			self.auras:Refresh()
		end
	end
end

---@param bar UFCastBar
function Target:BuildCastBar(bar)
	CastBar:BuildNamed(bar, TARGET)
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
	-- A setting may have changed while the frame was off. A frame still to be made has no bar yet.
	Absorbs.Sync(self)
	Frames:Toggle(self, "target", "AeonUITarget", on)
	-- The settings may have changed while the frame was off or still to be made.
	self:ToggleCastBarNow()
	self:ToggleAuras()
end

---Brings Target Auras in line with their `enabled` setting, at once: their holder is a plain child of the frame, so it
---shows and hides with it and is not protected. The first time they are on, the holder and its icons are created. A
---frame that is still to be made or turned on gets them then, and one whose build raised an error gets none.
function Target:ToggleAuras()
	local frame, holder, on = self.frame, self.auraHolder, self.db.auras.enabled

	if not frame or not frame.Health or Frames.parked[frame] then
		return
	end

	if on and not holder then
		holder = CreateFrame("Frame", "AeonUITargetAuras", frame)
		self.auraHolder = holder
		self.auras = UF.Auras:Create(
			holder,
			"target",
			{ size = AURA_SIZE, perRow = AURA_COUNT, anchor = "BOTTOMLEFT", dispel = true }
		)
		self.auras:AddSlot("stealable", "HELPFUL", { isStealable = true })
		self.auras:AddGroup("debuffs", "HARMFUL|PLAYER", AURA_COUNT - 1)
		self:PlaceAuras()
	end

	if holder then
		holder:SetShown(on)
	end
end

---Places Target Auras at once, also in combat, when they have been made.
function Target:PlaceAuras()
	if self.auraHolder then
		AUI.Placement:Apply(self.auraHolder, self.db.auras.position, AURAS_WIDTH, AURAS_HEIGHT)
	end
end

function Target:PlaceNow()
	local frame = self.frame

	if frame then
		Frames:Place(frame, self)
		LayoutPower(frame)
	end
end

---Shows the frame with sample content, or gives it back to the game.
---@param on boolean
function Target:SetTest(on)
	Test:Set(self, on)

	if self.auras then
		self.auras:SetTest(on, AURA_COUNT)
	end
end

---Writes test mode's content: part health with its text, part power, a level and a name, and half a cast while the cast
---bar is on. The colors are a hostile unit's and mana's.
function Target:FillTest()
	local frame, name = self.frame, self.name
	---@cast frame -nil
	---@cast name -nil
	local health, power, cast = frame.Health, frame.Power, frame.Castbar --[[@as UFNamedCastBar?]]
	---@cast power -nil
	local r, g, b = frame.colors.reaction[2]:GetRGB()

	Test:FillBar(health, TEST_HEALTH)
	Absorbs:FillTest(health)
	HealthBar:SetColor(health, r, g, b)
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
		CastBar:FillNamed(cast)
	end
end
