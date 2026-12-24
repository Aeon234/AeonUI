---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local Frames = UF.Frames
local HealthBar = UF.HealthBar
local Test = UF.Test

-- The absorb's alpha.
local DAMAGE_ALPHA = 0.8

-- How many frame levels over its health bar a part lies. The bar's texts lie `BarText.level` over it. The over-absorb's
-- bar lies one over its own.
local DAMAGE_LEVEL = 1
local OVER_LEVEL = 1
local HEAL_LEVEL = 3
local INCOMING_LEVEL = 1

-- The parts oUF gives the health bar's width.
local SIZED = { "incoming", "damage", "heal" }

-- Test mode's content, out of 100.
local TEST_DAMAGE = 12
local TEST_HEAL = 8
local TEST_INCOMING = 10

---A feature whose health bars show absorbs.
---@class UFAbsorbFeature : UFFeature
---@field absorbBars UFHealthBar[] the health bars built so far
---@field ToggleAbsorbs fun(self: UFAbsorbFeature) brings the bars in line with the settings, now or when combat ends

---A health bar's parts, each made the first time it is wanted and kept from then on.
---@class UFAbsorbParts
---@field incoming StatusBar? the incoming heals, from the fill's edge on
---@field damage StatusBar? the damage absorb, from the fill's edge on, or from the incoming heals' while they show
---@field over Frame? covers the fill and clips `overBar` to it
---@field overBar StatusBar? all of the unit's absorbs, from the health bar's far end back
---@field heal StatusBar? the heal absorb, from the fill's edge back over the fill

---The absorbs on a health bar, which oUF's Health element fills for the widgets a bar names: the heals on their way to
---the unit and then its damage absorb from the fill's edge, over the fill the part of that absorb the bar has no room
---for, and its heal absorb back from the fill's edge. The amounts are secret and go from the client to the bars unread.
---The client holds each amount inside the room the bar has for it, so nothing is clipped.
---@class UFAbsorbs
---@field settings table the declared tree of the `absorbs` group, which no feature owns
---@field features UFAbsorbFeature[] every feature `Attach` was called for
---@field frames table<UFHealthBar, UFUnitFrame> the frame whose Health element fills a bar, once the bar is built
---@field parts table<UFHealthBar, UFAbsorbParts> the parts of every bar built
local Absorbs = {}
UF.Absorbs = Absorbs
Absorbs.features, Absorbs.frames, Absorbs.parts = {}, {}, {}

---Creates one of a health bar's parts, hidden: a bar of the health bar's width with the fill every bar has, which an art
---border cuts as it cuts the health fill. The caller anchors it.
---@param health UFHealthBar
---@param level integer how many frame levels over the health bar it lies
---@param parent Frame? the health bar when nil
---@return StatusBar
local function CreatePart(health, level, parent)
	local part = HealthBar:CreateBar(parent or health)

	part:SetFrameLevel(health:GetFrameLevel() + level)
	part:SetWidth(health:GetWidth())
	part:Hide()
	health.border:Mask(part:GetStatusBarTexture(), true)

	return part
end

---Gives a health bar's parts its new width. oUF does so with the element's next update, which a bar resized at rest or
---in test mode does not get.
---@param health UFHealthBar
---@param width number
local function Resize(health, width)
	local parts = Absorbs.parts[health]

	for _, key in ipairs(SIZED) do
		if parts[key] then
			parts[key]:SetWidth(width)
		end
	end
end

---Names a part on the element, or takes the name off and hides the part that had it.
---@param health UFHealthBar
---@param key string the name oUF knows the widget by
---@param part Region? nil to take the name off
---@return boolean changed
local function Name(health, key, part)
	local old = health[key]

	if old == part then
		return false
	end

	health[key] = part

	if old then
		old:Hide()
	end

	return true
end

---Colors a health bar's parts from the group.
---@param health UFHealthBar
local function Color(health)
	local db, parts = AUI.db.absorbs, Absorbs.parts[health]
	local r, g, b = db.damageColor[1], db.damageColor[2], db.damageColor[3]

	if parts.damage then
		parts.damage:SetStatusBarColor(r, g, b, DAMAGE_ALPHA)
	end

	if parts.overBar then
		parts.overBar:SetStatusBarColor(r, g, b, DAMAGE_ALPHA)
	end

	if parts.heal then
		parts.heal:SetStatusBarColor(db.healColor[1], db.healColor[2], db.healColor[3])
	end

	if parts.incoming then
		parts.incoming:SetStatusBarColor(db.incomingColor[1], db.incomingColor[2], db.incomingColor[3])
	end
end

---Brings a health bar's parts in line with its feature's Absorbs setting and the group: creates a part the first time
---it is wanted, names the wanted ones on the element and takes the others off. oUF registers a part's event only for a
---widget it finds as the element is turned on, so the element of a frame that is on is turned off and on again when the
---names changed. Refused in combat lockdown with every other change of an element; a feature calls it through the combat
---queue.
---@param feature UFAbsorbFeature
---@param health UFHealthBar
local function SyncBar(feature, health)
	local db, parts = AUI.db.absorbs, Absorbs.parts[health]
	local on = feature.db.absorbs
	local damage = on and db.damage
	local over = damage and db.over
	local heal = on and db.heal
	local incoming = on and db.incoming
	local frame = Absorbs.frames[health]
	local fill = health:GetStatusBarTexture()
	local changed = false

	if damage and not parts.damage then
		parts.damage = CreatePart(health, DAMAGE_LEVEL)
	end

	if incoming and not parts.incoming then
		local bar = CreatePart(health, INCOMING_LEVEL)

		bar:SetPoint("TOPLEFT", fill, "TOPRIGHT")
		bar:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
		parts.incoming = bar
	end

	-- The absorb starts where the heals end, and the client then leaves it the room they do not take.
	if parts.damage then
		local heals = incoming and parts.incoming
		local edge = heals and heals:GetStatusBarTexture() or fill

		parts.damage:SetPoint("TOPLEFT", edge, "TOPRIGHT")
		parts.damage:SetPoint("BOTTOMLEFT", edge, "BOTTOMRIGHT")
	end

	if over and not parts.over then
		local clip = CreateFrame("Frame", nil, health)

		clip:SetPoint("TOPLEFT")
		clip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
		clip:SetClipsChildren(true)
		clip:SetFrameLevel(health:GetFrameLevel() + OVER_LEVEL)
		clip:Hide()

		-- Made after the clip has its level, which a child follows.
		local bar = CreatePart(health, OVER_LEVEL + 1, clip)

		-- The health bar's size, whatever the clip's is: what reaches back past the fill's edge is what shows.
		-- shortcut: drawn from the health bar's end, so incoming heals shown before the absorb hide as much of it;
		-- anchor it to the absorb's end if the two are to add up.
		bar:SetAllPoints(health)
		bar:SetReverseFill(true)
		bar:Show()
		parts.over, parts.overBar = clip, bar
	end

	if heal and not parts.heal then
		local bar = CreatePart(health, HEAL_LEVEL)

		bar:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
		bar:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
		bar:SetReverseFill(true)
		parts.heal = bar
	end

	changed = Name(health, "DamageAbsorb", damage and parts.damage or nil) or changed
	changed = Name(health, "OverDamageAbsorbIndicator", over and parts.over or nil) or changed
	changed = Name(health, "HealAbsorb", heal and parts.heal or nil) or changed
	changed = Name(health, "HealingAll", incoming and parts.incoming or nil) or changed
	health.overAbsorb = over and parts.overBar or nil
	health.damageAbsorbClampMode = incoming and Enum.UnitDamageAbsorbClampMode.MissingHealth
		or Enum.UnitDamageAbsorbClampMode.MissingHealthWithoutIncomingHeals
	Color(health)

	if changed and frame and frame.Health == health and not Frames.parked[frame] then
		Frames:SetElement(frame, "Health", false)
		Frames:SetElement(frame, "Health", true)

		-- oUF updates a frame's elements for a unit that exists alone.
		if UnitExists(frame.__unit) then
			health:ForceUpdate()
		end
	end

	-- A frame in test mode is off for the game and shows the sample.
	if feature.testing then
		Absorbs:FillTest(health)
	end
end

---Brings the health bars a feature has built in line with the settings. Refused in combat lockdown. A feature calls it
---as its frame is turned on, since a setting may have changed while the frame was off.
---@param feature UFFeature
function Absorbs.Sync(feature)
	---@cast feature UFAbsorbFeature
	for _, health in ipairs(feature.absorbBars) do
		SyncBar(feature, health)
	end
end

---@param feature UFAbsorbFeature
local function ToggleAbsorbs(feature)
	feature.owner:AfterCombat(Absorbs.Sync)
end

---Has the bars follow the group: after a write, and when all settings were resolved again. A color is set on the bars
---as they are. Anything else may change which parts a bar has; a feature that has built no bar is left alone.
---@param setting AUISetting? the setting written; nil when all were resolved
local function Follow(setting)
	if setting and setting.kind == "color" then
		for health in pairs(Absorbs.parts) do
			Color(health)
		end

		return
	end

	for _, feature in ipairs(Absorbs.features) do
		if feature.absorbBars[1] then
			feature:ToggleAbsorbs()
		end
	end
end

Absorbs.settings = AUI.Store:Declare("absorbs", {
	damage = { kind = "boolean", default = true, label = ABSORB },
	damageColor = {
		kind = "color",
		default = { 0.5, 0.75, 1 },
		label = L["Absorb Color"],
		off = function()
			return not AUI.db.absorbs.damage
		end,
	},
	over = {
		kind = "boolean",
		default = true,
		label = L["Over-Absorb"],
		off = function()
			return not AUI.db.absorbs.damage
		end,
	},
	heal = { kind = "boolean", default = true, label = L["Heal Absorb"] },
	healColor = {
		kind = "color",
		default = { 0.5, 0.25, 1 },
		label = L["Heal Absorb Color"],
		off = function()
			return not AUI.db.absorbs.heal
		end,
	},
	incoming = { kind = "boolean", default = false, label = L["Incoming Heals"] },
	incomingColor = {
		kind = "color",
		default = { 0.25, 1, 0.25 },
		label = L["Incoming Heals Color"],
		off = function()
			return not AUI.db.absorbs.incoming
		end,
	},
}, Follow)

---Returns the declaration of a frame's own Absorbs setting, which turns every part off on that frame.
---@return AUISetting
function Absorbs:Setting()
	return {
		kind = "boolean",
		default = true,
		label = DAMAGE_METER_TYPE_ABSORBS,
		tip = L["Shows absorbs and incoming heals on this frame, as the General page sets them."],
		apply = "ToggleAbsorbs",
	} --[[@as AUISetting]]
end

---Gives a feature the method its Absorbs setting calls. The feature's settings hold `Setting` under `absorbs`.
---@param feature UFFeature
function Absorbs:Attach(feature)
	---@cast feature UFAbsorbFeature
	feature.absorbBars = {}
	feature.ToggleAbsorbs = ToggleAbsorbs
	self.features[#self.features + 1] = feature
end

---Keeps a health bar a feature has built and names its parts. A feature calls it as it builds the frame, before oUF
---turns the frame's elements on.
---@param feature UFFeature
---@param frame UFUnitFrame the frame whose Health element fills the bar
---@param health UFHealthBar
function Absorbs:Build(feature, frame, health)
	---@cast feature UFAbsorbFeature
	feature.absorbBars[#feature.absorbBars + 1] = health
	self.parts[health] = {}
	-- All of a heal absorb, held inside the health the unit has.
	health.healAbsorbClampMode = Enum.UnitHealAbsorbClampMode.CurrentHealth
	health.healAbsorbMode = Enum.UnitHealAbsorbMode.Total
	-- Incoming heals end at the bar's end.
	health.incomingHealClampMode = Enum.UnitIncomingHealClampMode.MissingHealth
	health.incomingHealOverflow = 1
	health:HookScript("OnSizeChanged", Resize)
	-- The element is still off, and oUF finds the names as it turns it on.
	SyncBar(feature, health)
	self.frames[health] = frame
end

---Shows a health bar's parts with test mode's content, which has no absorb past the bar's room.
---@param health UFHealthBar
function Absorbs:FillTest(health)
	if health.HealingAll then
		Test:FillBar(health.HealingAll, TEST_INCOMING)
	end

	if health.DamageAbsorb then
		Test:FillBar(health.DamageAbsorb, TEST_DAMAGE)
	end

	if health.HealAbsorb then
		Test:FillBar(health.HealAbsorb, TEST_HEAL)
	end
end

local tabs = AUI.General.tabs

tabs[#tabs + 1] = {
	id = "absorbs",
	label = DAMAGE_METER_TYPE_ABSORBS,
	rows = {
		Absorbs.settings.damage,
		Absorbs.settings.damageColor,
		Absorbs.settings.over,
		Absorbs.settings.heal,
		Absorbs.settings.healColor,
		Absorbs.settings.incoming,
		Absorbs.settings.incomingColor,
	},
}
