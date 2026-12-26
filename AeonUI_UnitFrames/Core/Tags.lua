---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local oUF = UF.oUF
local Methods, Events = oUF.Tags.Methods, oUF.Tags.Events

---The tags AeonUI adds to oUF's, and the check of a tag string. A tag returns what the client gave it, or that value
---through a function that takes a secret one, so its result reaches the text unread.
---@class UFTags
local Tags = {}
UF.Tags = Tags

-- What a classification adds to the level.
local SUFFIXES = { elite = "+", rare = "R", rareelite = "R+", worldboss = "B" }

-- The color of a level the player cannot attack, as Blizzard's target frame has it.
local GOLD = "|cffffd100"

-- The tags a text may name: AeonUI's, and those of oUF's whose functions put no value the client may keep secret
-- through Lua. oUF's others compare a threat state or a class resource, which raises an error while it is restricted.
local SAFE = {}

for name in ([[
	absorbs:abbr curhp:abbr curpp:abbr levelcolor maxhp:abbr name:target name:target:color perhp perpp
	shortclassification
	affix arenaspec class classification creature curhp curmana curpp dead difficulty faction group happiness leader
	leaderlong level maxhp maxmana maxpp missinghp missingpp name offline plus powercolor race raidcolor rare resting
	sex smartclass smartlevel status
]]):gmatch("%S+") do
	SAFE[name] = true
end

Methods["curhp:abbr"] = function(unit)
	return AbbreviateNumbers(UnitHealth(unit))
end
Events["curhp:abbr"] = "UNIT_HEALTH UNIT_MAXHEALTH"

Methods["maxhp:abbr"] = function(unit)
	return AbbreviateNumbers(UnitHealthMax(unit))
end
Events["maxhp:abbr"] = "UNIT_MAXHEALTH"

Methods["curpp:abbr"] = function(unit)
	return AbbreviateNumbers(UnitPower(unit))
end
Events["curpp:abbr"] = "UNIT_POWER_UPDATE UNIT_MAXPOWER"

Methods["absorbs:abbr"] = function(unit)
	return AbbreviateNumbers(UnitGetTotalAbsorbs(unit))
end
Events["absorbs:abbr"] = "UNIT_ABSORB_AMOUNT_CHANGED"

-- In place of oUF's, which cuts the fraction off.
Methods.perhp = function(unit)
	return string.format("%.0f", UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
end

-- In place of oUF's: rounded, and nothing for a unit whose maximum power is zero, so a suffix goes with it. A secret
-- maximum counts as power.
Methods.perpp = function(unit)
	if AUI:Readable(UnitPowerMax(unit), 1) --[[@as number]] ~= 0 then
		return string.format("%.0f", UnitPowerPercent(unit, nil, false, CurveConstants.ScaleTo100))
	end
end
Events.perpp = "UNIT_MAXPOWER UNIT_POWER_UPDATE UNIT_DISPLAYPOWER"

-- In place of oUF's, which marks a minor unit too.
Methods.shortclassification = function(unit)
	return SUFFIXES[UnitClassification(unit)]
end

-- The color of the text that follows: the difficulty's when the player can attack the unit, otherwise gold. A battle
-- pet on Retail is always in gold.
Methods.levelcolor = function(unit)
	local isPet = AUI.isRetail and (UnitIsWildBattlePet(unit) or UnitIsBattlePetCompanion(unit))

	if not isPet and UnitCanAttack("player", unit) then
		local color = GetDifficultyColor(C_PlayerInfo.GetContentDifficultyCreatureForPlayer(unit))

		return string.format("|cff%02x%02x%02x", color.r * 255, color.g * 255, color.b * 255)
	end

	return GOLD
end
-- PLAYER_LEVEL_UP fires before the new level is applied.
Events.levelcolor = "UNIT_FACTION UNIT_LEVEL PLAYER_LEVEL_CHANGED"
oUF.Tags.SharedEvents.PLAYER_LEVEL_CHANGED = true
-- Whom the player can attack also changes with the player's own faction.
oUF.Tags.SharedEvents.UNIT_FACTION = true

-- The name of the unit's target, without a surname or a realm; nothing without a target.
Methods["name:target"] = function(unit)
	local target = unit .. "target"

	if UnitExists(target) then
		return (UnitName(target))
	end
end
Events["name:target"] = "UNIT_TARGET"

-- The same in the target's class color, when it is a player or a follower. The name and the color may be secret.
Methods["name:target:color"] = function(unit)
	local target = unit .. "target"

	if not UnitExists(target) then
		return
	end

	local name = UnitName(target)
	local color = (UnitIsPlayer(target) or UnitInPartyIsAI(target)) and UF.HealthBar:ClassColor(target, oUF.colors)

	if color then
		return color:GenerateHexColorMarkup() .. name .. "|r"
	end

	return name
end
Events["name:target:color"] = "UNIT_TARGET"

---Returns the tag a bracket names, `[prefix$>name<$suffix(a,b)]`, read the way oUF's `getBracketData` reads it, so a
---bracket oUF would not understand names no tag here either.
---@param bracket string
---@return string
local function Name(bracket)
	local plain = bracket:sub(2, -2)

	if SAFE[plain] then
		return plain
	end

	-- A position capture is a number.
	local prefixEnd, prefixOffset = bracket:match("()$>") --[[@as integer?]], 1

	if prefixEnd then
		prefixEnd, prefixOffset = prefixEnd - 1, 3
	else
		prefixEnd = 1
	end

	local suffixEnd = (bracket:match("()%(", prefixOffset + 1) --[[@as integer?]] or -1) - 1
	local suffixStart, suffixOffset = bracket:match("<$()", prefixEnd) --[[@as integer?]], 3

	if not suffixStart then
		suffixStart, suffixOffset = suffixEnd + 1, 1
	end

	return bracket:sub(prefixEnd + prefixOffset, suffixStart - suffixOffset)
end

---Whether every tag a tag string names is one a text may name, and exists on this client.
---@param text string
---@return boolean
function Tags:Valid(text)
	for bracket in text:gmatch("%[..-%]+") do
		local name = Name(bracket)

		if not (SAFE[name] and Methods[name]) then
			return false
		end
	end

	return true
end
