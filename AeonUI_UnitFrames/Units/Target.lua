---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local CastBar = UF.CastBar
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Absorbs = UF.Absorbs
local Pixel = AUI.Pixel
local Test = UF.Test
local Texts = UF.Texts
local Indicators = UF.Indicators

-- The power strip's height and the part of it the line on top takes, in layout pixels.
local STRIP_HEIGHT = 6
local LINE_HEIGHT = 1

-- The power percent's color, #7FB2FF.
local PERCENT_COLOR = { 127 / 255, 178 / 255, 1 }

-- The texts' font size, and how far they stay from the bar's sides, in units. The hanging row reaches as far inside the
-- frame's top edge.
local TEXT_SIZE = 20
local TEXT_SPACING = 6

-- The cast bar's fill, #D9A11B.
local CAST_COLOR = { 217 / 255, 161 / 255, 27 / 255 }

-- Target Auras: the holder's size, an icon's size and how many icons there are, in layout pixels. The first icon is the
-- slot of a buff the player can steal, and the others are the player's own debuffs.
local AURAS_WIDTH = 146
local AURAS_HEIGHT = 35
local AURA_SIZE = 35
local AURA_COUNT = 4

-- Test mode's content: health and power, each out of 100.
local TEST_HEALTH = 65
local TEST_POWER = 40

---A frame's power strip: the bar, which oUF's Power element fills, with its backing and the line above it as its own
---regions. oUF shows the bar with every update, so for a unit without power its alpha is zero, which takes all of them
---off the screen.
---@class UFPowerBar : StatusBar
---@field backing Texture
---@field line Texture the black line along the bar's top, outside it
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
	-- The health, the hanging row of level and name, whose width is the frame's less its two margins, and the power
	-- percent on the strip.
	texts = Texts:Settings({
		{ tag = "[curhp:abbr] | [perhp]%", size = 24, point = "LEFT", x = TEXT_SPACING },
		{
			tag = "[levelcolor][level][shortclassification]|r [name]",
			size = TEXT_SIZE,
			point = "BOTTOMLEFT",
			relativePoint = "TOPLEFT",
			x = TEXT_SPACING,
			y = -TEXT_SPACING,
			width = 268,
			outline = "OUTLINE",
		},
		{
			tag = "[perpp<$%]",
			size = TEXT_SIZE,
			point = "RIGHT",
			x = -TEXT_SPACING,
			color = PERCENT_COLOR,
			outline = "OUTLINE",
		},
	}),
	indicators = Indicators:Settings({
		marker = { enabled = true, size = 22, point = "CENTER", relativePoint = "TOP" },
		leader = { enabled = true, size = 16, point = "CENTER", relativePoint = "TOPRIGHT", x = -10 },
	}),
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
---@field auraHolder Frame? `AeonUITargetAuras`, a child of the frame, created the first time Target Auras are on
---@field auras UFAuraSet? created with the holder
local Target = AUI.Features:New("target", settings) --[[@as UFTarget]]
UF.Target = Target
Frames:Attach(Target)
Absorbs:Attach(Target)
Texts:Attach(Target, settings.texts)
Indicators:Attach(Target, settings.indicators)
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
		Texts:Tab(Target),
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

---Takes the strip off the screen when the unit's maximum power is zero. A secret maximum counts as power. oUF calls it
---with every update of the element.
---@param bar UFPowerBar
---@param max number
local function UpdatePower(bar, _, _, _, max)
	local hasPower = AUI:Readable(max, 1) ~= 0

	if hasPower ~= bar.hasPower then
		bar.hasPower = hasPower
		bar:SetAlpha(hasPower and 1 or 0)
	end
end

---Creates the power strip. `LayoutPower` gives it its place.
---@param frame UFUnitFrame
---@return UFPowerBar
local function CreatePower(frame)
	local bar = HealthBar:CreateBar(frame) --[[@as UFPowerBar]]

	-- Above the health bar, one level over the frame, and what covers its parts, up to `BarText.level` over that.
	bar:SetFrameLevel(frame:GetFrameLevel() + UF.BarText.level + 2)

	local backing = HealthBar:CreateBacking(bar)
	local line = Pixel:Texture(bar)

	line:SetColorTexture(0, 0, 0)
	line:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 0)
	line:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 0)

	bar.backing, bar.line = backing, line
	bar.UpdateColor = UpdatePowerColor
	bar.PostUpdate = UpdatePower

	return bar
end

---Lays the strip along the bottom of the health bar, in whole physical pixels. Needed again after the screen or the
---scale has changed.
---@param frame UFUnitFrame
local function LayoutPower(frame)
	local health, bar = frame.Health, frame.Power
	---@cast bar -nil
	local line = Pixel:Count(LINE_HEIGHT, bar)

	bar:SetPoint("BOTTOMLEFT", health, "BOTTOMLEFT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", health, "BOTTOMRIGHT", 0, 0)
	bar:SetHeight(Pixel:Count(STRIP_HEIGHT, bar) - line)
	bar.line:SetHeight(line)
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
	owner:On("PLAYER_TARGET_CHANGED", self.PlayTargetSound)
	owner:AfterCombat(self.SetOn, true)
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
	self:ApplyTexts()
	Indicators.Sync(self)
end

---@param frame UFUnitFrame
function Target:Build(frame)
	-- Kept at once, so the frame can be turned off when a later line raises an error.
	self.frame = frame

	local power = CreatePower(frame)
	local health = HealthBar:Create(frame)
	Absorbs:Build(self, frame, health)
	Indicators:Build(self, frame, health, Texts:Build(self, frame, health))
	local border = health.border

	-- The strip lies along the health bar's bottom, where an art border cuts the corners.
	border:Mask(power.backing, true)
	border:Mask(power:GetStatusBarTexture(), true)
	border:Mask(power.line, true)

	-- Named last, since oUF registers events for a widget it finds, also on a frame whose build raised an error.
	frame.Health, frame.Power = health, power
	frame.PreUpdate = HealthBar.ClearColor
	-- Also after a loading screen and when the frame shows.
	frame.PostUpdate = function()
		-- The target may be another unit.
		if self.auras then
			self.auras:Refresh()
		end

		Indicators:Update(frame)
	end
end

---@param bar UFCastBar
function Target:BuildCastBar(bar)
	CastBar:BuildNamed(bar, TARGET)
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
	Texts.Sync(self)
	Indicators.Sync(self)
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

---Writes test mode's content: part health, part power, the texts, the indicators, and half a cast while the cast bar is
---on. The colors are a hostile unit's and mana's.
function Target:FillTest()
	local frame = self.frame
	---@cast frame -nil
	local health, power, cast = frame.Health, frame.Power, frame.Castbar --[[@as UFNamedCastBar?]]
	---@cast power -nil
	local r, g, b = frame.colors.reaction[2]:GetRGB()

	Test:FillBar(health, TEST_HEALTH)
	Absorbs:FillTest(health)
	HealthBar:SetColor(health, r, g, b)

	Test:FillBar(power, TEST_POWER)
	power:SetStatusBarColor(frame.colors.power.MANA:GetRGB())
	power:SetAlpha(1)
	-- The next unit's first update then sets the strip's alpha, whatever the last unit had.
	power.hasPower = nil
	Texts.Sync(self)
	Indicators.Sync(self)

	if cast then
		CastBar:FillNamed(cast)
	end
end
