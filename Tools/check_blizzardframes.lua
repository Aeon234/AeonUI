-- Checks AeonUI_BlizzardFrames outside the game: the settings fields' defaults, the page and its place, the player's
-- name centered in its banner and given back to Blizzard's anchor, each text's font set and given back, the bars' custom
-- textures, bar atlases and colors (the power type's, again after Blizzard's update), the Text and Slots details rows
-- and their summaries, the health fill's class color, and the health
-- texts' position and the bar texts' inset set and given back, Hide Resource's layouts (two and three rows, a druid's
-- shapeshift, the wait for combat to end, Blizzard's art swaps resetting the bars), the vehicle art's and the oUF player
-- frame's stand-down, the spell tray's rules (each slot's item, the healthstone's warlock rule, mana users, First Aid
-- ranks, packing) and the tray itself (nothing made while off, its place under two or three rows, icons, counts,
-- desaturation, cooldowns, tooltips, events only while shown, hidden in a vehicle), the ammo gauge's rules (ammo and
-- thrown levels, an empty slot, ammo that does not fit) and the gauge itself (nothing made while off, its place and
-- size, icon, count and color, the tooltip and the other ammo carried, events only while on, hidden in a vehicle).
-- Drawing and the real player frame are not exercised; a texture stands in for the health mask.
-- Run from any directory with Lua 5.1: lua Tools/check_blizzardframes.lua
-- Loads the real files against the shared stub client. Exits non-zero on the first failed check.

local root = (arg and arg[0] or ""):match("^(.-)[^/\\]*$") .. "../"
local client = assert(loadfile(root .. "Tools/stub_client.lua"))({ project = "forever" })
local Equal = client.Equal

-- Environment ---------------------------------------------------------------------------------------------

NAME, HEALTH, POWER_TYPE_POWER, PLAYER = "Name", "Health", "Power", "Player"
function UnitPowerType(unit)
	assert(unit == "player")

	return 3, "ENERGY"
end
PowerBarColor = { MANA = { r = 0, g = 0, b = 1 }, ENERGY = { r = 1, g = 1, b = 0 } }
-- The atlases the client has: the party's portrait-off health bar, not the player's.
local ATLASES = { ["UI-HUD-UnitFrame-Party-PortraitOff-Bar-Health"] = true,
	["UI-HUD-UnitFrame-Player-PortraitOff-Bar-Mana"] = true }
C_Texture = { GetAtlasInfo = function(atlas)
	return ATLASES[atlas] and {} or nil
end }
function UnitClass(unit)
	assert(unit == "player")

	return "Mage", "MAGE"
end
C_ClassColor = { GetClassColor = function(class)
	return class == "MAGE" and { GetRGB = function()
		return 0.25, 0.78, 0.92
	end } or nil
end }
SlashCmdList = {}
LibStub = function()
	return { OUTLINES = { { value = "SLUG", text = "Slug" } } }
end

-- The game the tray reads: race, spells, bags, items, group and First Aid.
local race, known, carried, levels, cooldowns = "Dwarf", {}, {}, {}, {}
local groupClasses, inRaid, playerLevel, firstAidRank = {}, false, 60, 300
local requests = 0
function UnitRace(unit)
	assert(unit == "player")

	return race, race
end
function UnitLevel(unit)
	assert(unit == "player")

	return playerLevel
end
function IsInRaid()
	return inRaid
end
function GetNumGroupMembers()
	return #groupClasses
end
C_SpellBook = { IsSpellKnown = function(id)
	return known[id] == true
end }
C_Spell = {
	GetSpellTexture = function(id)
		return "spell" .. id
	end,
	GetSpellCooldownDuration = function(id, ignoreGCD)
		assert(ignoreGCD == true)

		return cooldowns[id]
	end,
}
C_Item = {
	GetItemCount = function(id)
		return carried[id] or 0
	end,
	GetItemInfo = function(id)
		return nil, nil, nil, nil, levels[id]
	end,
	GetItemIconByID = function(id)
		return "item" .. id
	end,
	GetItemCooldown = function(id)
		return cooldowns[id] and 100 or 0, cooldowns[id] or 0, true
	end,
	RequestLoadItemDataByID = function()
		requests = requests + 1
	end,
}
C_SkillInfo = { GetSkillLineInfoByID = function(id)
	assert(id == 2942)

	return { rank = firstAidRank }
end }
function CooldownFrame_Set(cooldown, start, duration, enabled)
	if enabled and start > 0 and duration > 0 then
		cooldown:SetCooldown(start, duration)
	else
		cooldown:Clear()
	end
end
GameTooltip = CreateFrame("GameTooltip", "GameTooltip")

local loadedAddOns = {}
C_AddOns = {
	IsAddOnLoaded = function(name)
		return loadedAddOns[name] == true
	end,
	GetAddOnMetadata = function(_, field)
		return field == "Version" and "dev" or "AeonUI"
	end,
}

local errors = {}
function CallErrorHandler(message)
	errors[#errors + 1] = message
end

-- A Blizzard font object: what `SetFontObject` reads.
local function Font(file, size)
	return { GetFont = function()
		return file, size, ""
	end }
end
local SMALL, STATUS = Font("FRIZQT", 10), Font("ARIALN", 10)

-- Blizzard's player frame as Forever builds it: the content frame, the name, the bars' texts and the functions the
-- feature hooks.
PlayerFrame = CreateFrame("Button", "PlayerFrame")
PlayerFrame.state = "player"
PlayerFrame.PlayerFrameContent = CreateFrame("Frame", nil, PlayerFrame)
local main = CreateFrame("Frame", nil, PlayerFrame.PlayerFrameContent)
PlayerFrame.PlayerFrameContent.PlayerFrameContentMain = main
PlayerName = main:CreateFontString("PlayerName")
PlayerName:SetFontObject(SMALL)
PlayerName:SetWidth(116)
PlayerName:SetJustifyH("CENTER")
main.HealthBarsContainer = CreateFrame("Frame", nil, main)
main.HealthBarsContainer.HealthBar = CreateFrame("StatusBar", nil, main.HealthBarsContainer)
main.HealthBarsContainer.HealthBar:SetStatusBarTexture("health")
main.HealthBarsContainer.HealthBarMask = main.HealthBarsContainer:CreateTexture()
TextureKitConstants = { UseAtlasSize = true }
PlayerFrame.PlayerFrameContainer = CreateFrame("Frame", nil, PlayerFrame)
PlayerFrame.PlayerFrameContainer.FrameTexture = PlayerFrame.PlayerFrameContainer:CreateTexture()
PlayerFrame.PlayerFrameContainer.AlternatePowerFrameTexture = PlayerFrame.PlayerFrameContainer:CreateTexture()
local frameArt = PlayerFrame.PlayerFrameContainer.FrameTexture
local resourceArt = PlayerFrame.PlayerFrameContainer.AlternatePowerFrameTexture
frameArt:SetAtlas("UI-HUD-UnitFrame-Player-PortraitOn")
resourceArt:SetAtlas("UI-HUD-UnitFrame-Player-PortraitOn-ClassResource")
main.ManaBarArea = CreateFrame("Frame", nil, main)
main.ManaBarArea.ManaBar = CreateFrame("StatusBar", nil, main.ManaBarArea)

local health, mana = main.HealthBarsContainer, main.ManaBarArea.ManaBar
local BLIZZARD_POINTS = { HealthBarText = { "CENTER", 0, 0 }, LeftText = { "LEFT", 2, 0 }, RightText = { "RIGHT", -2, 0 } }
for key, point in pairs(BLIZZARD_POINTS) do
	health[key] = health:CreateFontString()
	health[key]:SetFontObject(STATUS)
	health[key]:SetPoint(point[1], point[2], point[3])
end
for key, point in pairs({ ManaBarText = { "CENTER", 0, 0 }, LeftText = { "LEFT", 2, 0 }, RightText = { "RIGHT", -2, 0 } }) do
	mana[key] = mana:CreateFontString()
	mana[key]:SetFontObject(STATUS)
	mana[key]:SetPoint(point[1], point[2], point[3])
end
-- Blizzard's power type update: its atlas, untinted.
function UnitFrameManaBar_UpdateType(manaBar)
	manaBar:SetStatusBarTexture("UI-HUD-UnitFrame-Player-PortraitOn-Bar-Energy")
	manaBar:SetStatusBarColor(1, 1, 1)
end
UnitFrameManaBar_UpdateType(mana)

function PlayerFrame_GetHealthBarContainer()
	return health
end
function PlayerFrame_GetHealthBar()
	return health.HealthBar
end
local alternatePowerBar
function PlayerFrame_GetAlternatePowerBar()
	return alternatePowerBar
end
-- Camelot's sizes; protected, so a call from AeonUI in combat fails.
function PlayerFrame_UpdateHealthBarVisuals()
	assert(not InCombatLockdown(), "PlayerFrame_UpdateHealthBarVisuals in combat")
	main.HealthBarsContainer:SetHeight(15)
	main.HealthBarsContainer.HealthBar:SetHeight(20)
	main.HealthBarsContainer.HealthBar:ClearAllPoints()
	main.HealthBarsContainer.HealthBar:SetPoint("TOPLEFT", main.HealthBarsContainer, "TOPLEFT", 0, 3)
	main.HealthBarsContainer.HealthBarMask:SetHeight(32)
	main.HealthBarsContainer.HealthBarMask:SetPoint("TOPLEFT", main.HealthBarsContainer.HealthBar, "TOPLEFT", -2, 6)
	main.HealthBarsContainer.HealthBarMask:SetAtlas("UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Mask")
end
function PlayerFrame_GetManaBar()
	return mana
end
-- Forever's own anchor, as Camelot/PlayerFrame.lua sets it.
function PlayerFrame_UpdatePlayerNameTextAnchor()
	PlayerName:ClearAllPoints()
	PlayerName:SetPoint("CENTER", main, "TOPLEFT", 149, -37)
end
-- Blizzard's art swap, secure even in combat: the frame's atlas and the bars' geometry reset.
function PlayerFrame_ToPlayerArt()
	PlayerFrame.state = "player"
	frameArt:SetAtlas("UI-HUD-UnitFrame-Player-PortraitOn")
	local combat = client.combat
	client.combat = false
	PlayerFrame_UpdateHealthBarVisuals()
	client.combat = combat
	PlayerFrame_UpdatePlayerNameTextAnchor()
end
function PlayerFrame_ToVehicleArt()
	PlayerFrame.state = "vehicle"
	PlayerFrame_UpdatePlayerNameTextAnchor()
end
PlayerFrame_UpdatePlayerNameTextAnchor()
PlayerFrame_UpdateHealthBarVisuals()

-- The game the ammo gauge reads: the ranged and ammo slots, the items and the bags.
INVSLOT_AMMO, INVSLOT_RANGED, BACKPACK_CONTAINER, NUM_BAG_SLOTS = 0, 18, 0, 4
AMMOSLOT, SPELL_FAILED_NO_AMMO = "Ammo", "Out of ammo"
local function Color(r, g, b)
	return { r = r, g = g, b = b }
end
HIGHLIGHT_FONT_COLOR, NORMAL_FONT_COLOR, RED_FONT_COLOR = Color(1, 1, 1), Color(1, 0.82, 0), Color(1, 0.1, 0.1)
ITEM_QUALITY_COLORS = { [1] = Color(1, 1, 1), [2] = Color(0.12, 1, 0) }
WhiteLargeNumberFont = Font("ARIALN", 16)
function AbbreviateNumbers(number)
	return number >= 1000 and ("%.1fk"):format(number / 1000) or tostring(number)
end
function BreakUpLargeNumbers(number)
	return tostring(number)
end
client.atlasSizes["UI-HUD-UnitFrame-SmallCircle"] = { 39, 39 }

local BOW, GUN, KNIVES, ARROWS, BULLETS, MORE_ARROWS = 1, 2, 3, 10, 11, 12
local ITEMS = {
	[BOW] = { 2, 2, "Bow" },
	[GUN] = { 2, 3, "Gun" },
	[KNIVES] = { 2, 16, "Knives", 2 },
	[ARROWS] = { 6, 2, "Rough Arrow", 1 },
	[BULLETS] = { 6, 3, "Light Shot", 1 },
	[MORE_ARROWS] = { 6, 2, "Sharp Arrow", 2 },
}
local equipped, bags = {}, {}
function GetInventoryItemID(unit, slot)
	assert(unit == "player")

	return equipped[slot] and equipped[slot].id
end
function GetInventoryItemTexture(unit, slot)
	assert(unit == "player")

	return equipped[slot] and equipped[slot].texture
end
function GetInventoryItemCount(unit, slot)
	assert(unit == "player")

	return equipped[slot] and equipped[slot].count or 0
end
function GetInventoryItemDurability(slot)
	local item = equipped[slot]

	if item then
		return item.durability, item.maxDurability
	end
end
C_Item.GetItemInfoInstant = function(id)
	local item = ITEMS[id]

	return id, "", "", "", "icon" .. id, item[1], item[2]
end
C_Item.GetItemNameByID = function(id)
	return ITEMS[id][3]
end
C_Item.GetItemQualityByID = function(id)
	return ITEMS[id][4]
end
C_Container = {
	GetContainerNumSlots = function(bag)
		return #(bags[bag] or {})
	end,
	GetContainerItemInfo = function(bag, slot)
		return bags[bag][slot]
	end,
}
C_PaperDollInfo = { GetInventorySlotInfo = function(name)
	assert(name == "AMMOSLOT")

	return 0, "emptyAmmo"
end }

-- Addon ---------------------------------------------------------------------------------------------------

local AUI = {}
assert(loadfile(root .. "AeonUI/Core/Core.lua"))("AeonUI", AUI)

for _, file in ipairs({ "AeonUI/Core/Callbacks.lua", "AeonUI/Core/Events.lua", "AeonUI/Core/Consumables.lua",
	"AeonUI/Profile/Schema.lua" }) do
	assert(loadfile(root .. file))("AeonUI", AUI)
end

AUI.can = { bandages = true }
AUI.L = setmetatable({}, { __index = function(_, key)
	return key
end })
AUI.Media = {
	sidebar = { unitPlayer = "SidebarUnitPlayer" },
	Font = function(_, name)
		return "font:" .. name
	end,
	FontFlags = function(_, outline)
		return ({ SLUG = "SLUG", SLUG_OUTLINE = "SLUG, OUTLINE" })[outline] or ""
	end,
	-- A name starting "Blizzard " stands for a Shared Media bar atlas.
	SetBarTexture = function(_, bar, choice)
		bar:SetStatusBarTexture("lsm:" .. choice)

		return choice:sub(1, 9) == "Blizzard "
	end,
}

local values = {}
AUI.Profile = {
	Get = function(_, path)
		local value = values[path]

		if value == nil then
			local field = AUI.Schema:Field(path)
			value = field and field.default
		end

		return value
	end,
}

for _, file in ipairs({ "AeonUI_BlizzardFrames/PlayerFrame/Options.lua", "AeonUI_BlizzardFrames/PlayerFrame/Tray.lua",
	"AeonUI_BlizzardFrames/PlayerFrame/Ammo.lua", "AeonUI_BlizzardFrames/PlayerFrame/PlayerFrame.lua" }) do
	assert(loadfile(root .. file))("AeonUI", AUI)
end

local Options, Module, Tray, Ammo = AUI.BlizzardPlayerOptions, AUI.BlizzardPlayerFrame, AUI.BlizzardTray,
	AUI.BlizzardAmmo

local function Default(path)
	return AUI.Schema:Field(path).default
end

-- Settings ------------------------------------------------------------------------------------------------

Equal("Center Name on", Default(Options.CENTER_NAME_PATH), true)
Equal("class color off", Default(Options.CLASS_COLOR_PATH), false)
Equal("health texts in the middle", Default(Options.HEALTH_TEXT_PATH), "MIDDLE")
Equal("Hide Resource off", Default(Options.HIDE_RESOURCE_PATH), false)
Equal("no layout while shown", Options:Layout(false, true), nil)
Equal("two rows merge without a third", Options:Layout(true, false), "MERGED")
Equal("rows 1 and 2 merge above a third", Options:Layout(true, true), "MERGED_RESOURCE")
Equal("the tray off", Default(Options.TRAY_PATH), false)
Equal("the ammo gauge off", Default(Options.AMMO_PATH), false)
Equal("no Custom Font switch for the ammo count", AUI.Schema:Field(Options:TextPath("ammo", "custom")), nil)
Equal("the ammo count's font: the level text's, outlined", ("%s %s %s"):format(Default(Options:TextPath("ammo", "font")),
	Default(Options:TextPath("ammo", "size")), Default(Options:TextPath("ammo", "outline"))), "Arial Narrow 9 SLUG_OUTLINE")

-- The ammo gauge's rules against fixture games.
local function Gauge(game)
	local state = Options:AmmoState(game)

	if not state then
		return "hidden"
	end

	local flags = (state.thrown and " thrown" or "") .. (state.empty and " empty" or "")
		.. (state.mismatch and " mismatch" or "")

	return ("%s %s%s"):format(tostring(state.count), state.level, flags)
end
local function Shooter(subclass, ammo, count)
	return { weaponClass = 2, weaponSubclass = subclass, ammoSubclass = ammo, count = count }
end
local function Thrower(durability, maximum)
	return { weaponClass = 2, weaponSubclass = 16, durability = durability, maxDurability = maximum }
end
Equal("no ranged weapon", Gauge({}), "hidden")
Equal("a wand", Gauge({ weaponClass = 2, weaponSubclass = 19 }), "hidden")
Equal("a bow's full quiver", Gauge(Shooter(2, 2, 200)), "200 NORMAL")
Equal("gold under 200", Gauge(Shooter(2, 2, 199)), "199 LOW")
Equal("gold at 50", Gauge(Shooter(2, 2, 50)), "50 LOW")
Equal("red under 50", Gauge(Shooter(2, 2, 49)), "49 CRITICAL")
Equal("a crossbow fires arrows", Gauge(Shooter(18, 2, 300)), "300 NORMAL")
Equal("a gun fires bullets", Gauge(Shooter(3, 3, 300)), "300 NORMAL")
Equal("no ammo equipped", Gauge(Shooter(2, nil, nil)), "0 CRITICAL empty")
Equal("arrows in a gun", Gauge(Shooter(3, 2, 300)), "0 CRITICAL mismatch")
Equal("an unreadable count", Gauge(Shooter(2, 2, nil)), "nil NORMAL")
Equal("a thrown weapon's throws", Gauge(Thrower(200, 200)), "200 NORMAL thrown")
Equal("thrown gold under a quarter", Gauge(Thrower(49, 200)), "49 LOW thrown")
Equal("thrown red under a tenth", Gauge(Thrower(19, 200)), "19 CRITICAL thrown")
Equal("a thrown weapon without durability", Gauge(Thrower(nil, nil)), "hidden")
Equal("each slot on", Default(Options:TrayPath("bandage")), true)

-- The tray's rules against fixture games.
local function Game(overrides)
	local game = {
		on = function()
			return true
		end,
		racial = 20594,
		class = "WARRIOR",
		warlockInGroup = false,
		count = function(id)
			return carried[id] or 0
		end,
		level = function(id)
			return levels[id]
		end,
		playerLevel = 60,
		firstAid = 300,
	}

	for key, value in pairs(overrides or {}) do
		game[key] = value
	end

	return game
end

local function Entries(game)
	local parts = {}

	for _, entry in ipairs(Options:TrayEntries(game)) do
		parts[#parts + 1] = ("%s:%s%s"):format(entry.slot, entry.spell or entry.item, entry.have and "" or "?")
	end

	return table.concat(parts, " ")
end

-- Required levels: Major Healing Potion 45, Superior 35, Major Mana 49, Major Healthstone 48, Heavy Runecloth 58.
levels[13446], levels[3928], levels[13444], levels[9421], levels[14530], levels[14529] = 45, 35, 49, 48, 58, 50
levels[1251] = 1

Equal("nothing carried: the racial, potion and bandage to buy, no healthstone for a warrior", Entries(Game()),
	"racial:20594 healing:13446? bandage:14530?")
carried[3928], carried[14529] = 3, 10
Equal("the best carried beats a better one not carried", Entries(Game()), "racial:20594 healing:3928 bandage:14529")
Equal("a mage gets mana potions", Entries(Game({ class = "MAGE" })),
	"racial:20594 healing:3928 mana:13444? bandage:14529")
Equal("a warlock sees the healthstone to make", Entries(Game({ class = "WARLOCK" })),
	"racial:20594 healthstone:9421? healing:3928 mana:13444? bandage:14529")
Equal("a warlock in the group shows it", Entries(Game({ warlockInGroup = true })),
	"racial:20594 healthstone:9421? healing:3928 bandage:14529")
carried[9421] = 1
Equal("a carried healthstone shows without a warlock", Entries(Game()),
	"racial:20594 healthstone:9421 healing:3928 bandage:14529")
Equal("too low for anything but linen", Entries(Game({ playerLevel = 20, firstAid = 300 })), "racial:20594 bandage:1251?")
Equal("First Aid too low for runecloth", Entries(Game({ firstAid = 1 })),
	"racial:20594 healthstone:9421 healing:3928 bandage:1251?")
Equal("no First Aid rank, no bandage", Entries(Game({ firstAid = false })),
	"racial:20594 healthstone:9421 healing:3928")
Equal("no racial known", Entries(Game({ racial = false })), "healthstone:9421 healing:3928 bandage:14529")
Equal("slots off pack the rest left", Entries(Game({ on = function(slot)
	return slot ~= "racial" and slot ~= "healthstone"
end })), "healing:3928 bandage:14529")
Equal("unknown levels show nothing to buy", Entries(Game({ level = function()
	return nil
end })), "racial:20594")
carried[9421], carried[3928], carried[14529] = nil, nil, nil
for _, text in ipairs(Options.TEXTS) do
	Equal(text .. " has no Custom Font switch", AUI.Schema:Field(Options:TextPath(text, "custom")), nil)
	Equal(text .. "'s font starts as Blizzard's", ("%s %s %s"):format(Default(Options:TextPath(text, "font")),
		Default(Options:TextPath(text, "size")), Default(Options:TextPath(text, "outline"))),
		"Friz Quadrata TT 10 " .. (text == "name" and "SLUG" or "SLUG_OUTLINE"))
end

AUI.Settings = { Default = function(_, path)
	return Default(path)
end }

local declared
AUI.Modules = { Register = function(_, module)
	declared = module
end }
assert(loadfile(root .. "AeonUI_BlizzardFrames/Settings/PlayerFrame.lua"))("AeonUI", AUI)

local page = { sections = {} }
page.Section = function(self, id, title)
	local section = { id = id, title = title, rows = {} }

	for _, kind in ipairs({ "Checkbox", "Dropdown", "Slider", "Details" }) do
		section[kind] = function(owner, row)
			row.kind = kind
			owner.rows[#owner.rows + 1] = row
		end
	end
	self.sections[#self.sections + 1] = section

	return section
end
local pageID, pageInfo
AUI.SettingsBlizzardPlayer:Declare({ Page = function(_, id, info)
	pageID, pageInfo = id, info

	return page
end })

local function Rows(section)
	local rows = {}

	for index, row in ipairs(section.rows) do
		rows[index] = ("%s %s=%s%s%s"):format(row.kind, row.label, row.path or row.id,
			row.details and " in " .. row.details or "", row.depends and " if " .. row.depends or "")
	end

	return table.concat(rows, " | ")
end

Equal("the page's ID", pageID, "blizzardPlayerFrame")
Equal("its title", pageInfo.title, PLAYER)
Equal("under Unit Frames", pageInfo.under, "unitFramesHeader")
Equal("the module's group", declared.group, "unitFrames")
Equal("after the Player page", declared.order, 25)
loadedAddOns.AeonUI_UnitFrames = true
AUI.SettingsBlizzardPlayer:Declare({ Page = function(_, id, info)
	pageID, pageInfo = id, info
end })
Equal("named apart from AeonUI's Player page", pageInfo.title, "Blizzard Player Frame")
loadedAddOns.AeonUI_UnitFrames = nil
Equal("three cards", ("%s %s %s"):format(page.sections[1].title, page.sections[2].title, page.sections[3].title),
	"Name Health Power")
local function Row(section, id)
	for _, row in ipairs(section.rows) do
		if row.id == id then
			return row
		end
	end
end

Equal("the Health card", Rows(page.sections[2]), "Checkbox Class-Colored Health=blizzardFrames.player.classColor | "
	.. "Checkbox Hide Resource=blizzardFrames.player.hideResource | "
	.. "Dropdown Texture=blizzardFrames.player.health.texture | "
	.. "Details Text=healthText | "
	.. "Dropdown Position=blizzardFrames.player.health.position in healthText | "
	.. "Slider Text Inset=blizzardFrames.player.health.inset in healthText | "
	.. "Dropdown Font=blizzardFrames.player.health.font in healthText | "
	.. "Slider Size=blizzardFrames.player.health.size in healthText | "
	.. "Dropdown Outline=blizzardFrames.player.health.outline in healthText")
local positions = Row(page.sections[2], "healthTextPosition").options
Equal("the positions in order", ("%s=%s %s=%s %s=%s"):format(positions[1].value, positions[1].text, positions[2].value,
	positions[2].text, positions[3].value, positions[3].text), "TOP=Top MIDDLE=Middle BOTTOM=Bottom")
local textureRow = Row(page.sections[2], "healthTexture")
Equal("a texture picker", textureRow.picker, "texture")
Equal("Blizzard's fill its own first choice", ("%s=%s %s"):format(textureRow.options[1].value,
	textureRow.options[1].text, textureRow.options[1].atlas), "BLIZZARD=Blizzard Health UI-HUD-UnitFrame-Party-PortraitOff-Bar-Health")
Equal("the power bar's Blizzard fill", ("%s %s"):format(Row(page.sections[3], "powerTexture").options[1].text,
	Row(page.sections[3], "powerTexture").options[1].atlas), "Blizzard Power UI-HUD-UnitFrame-Player-PortraitOff-Bar-Mana")
Equal("the frame's own fill without a portrait-off sample", Options:SampleAtlas("health", function() end),
	Options.BAR_ATLASES.health)
Equal("the Name card", Rows(page.sections[1]), "Checkbox Center Name=blizzardFrames.player.centerName | "
	.. "Details Text=nameText | "
	.. "Dropdown Font=blizzardFrames.player.name.font in nameText | "
	.. "Slider Size=blizzardFrames.player.name.size in nameText | "
	.. "Dropdown Outline=blizzardFrames.player.name.outline in nameText")
Equal("the Power card", Rows(page.sections[3]), "Dropdown Texture=blizzardFrames.player.power.texture | "
	.. "Details Text=powerText | "
	.. "Slider Text Inset=blizzardFrames.player.power.inset in powerText | "
	.. "Dropdown Font=blizzardFrames.player.power.font in powerText | "
	.. "Slider Size=blizzardFrames.player.power.size in powerText | "
	.. "Dropdown Outline=blizzardFrames.player.power.outline in powerText")
Equal("the Spell Tray card", Rows(page.sections[4]), "Checkbox Show Spell Tray=blizzardFrames.player.tray.enabled | "
	.. "Details Slots=traySlots if tray | "
	.. "Checkbox Racial=blizzardFrames.player.tray.racial in traySlots | "
	.. "Checkbox Healthstone=blizzardFrames.player.tray.healthstone in traySlots | "
	.. "Checkbox Healing Potion=blizzardFrames.player.tray.healing in traySlots | "
	.. "Checkbox Mana Potion=blizzardFrames.player.tray.mana in traySlots | "
	.. "Checkbox Bandage=blizzardFrames.player.tray.bandage in traySlots")
Equal("the Ammo Gauge card", Rows(page.sections[5]), "Checkbox Show Ammo Gauge=blizzardFrames.player.ammo.enabled | "
	.. "Details Text=ammoText if ammo | "
	.. "Dropdown Font=blizzardFrames.player.ammo.font in ammoText | "
	.. "Slider Size=blizzardFrames.player.ammo.size in ammoText | "
	.. "Dropdown Outline=blizzardFrames.player.ammo.outline in ammoText")
Equal("the ammo Text summary always names the font", Row(page.sections[5], "ammoText").summary(), "Arial Narrow, 9")

local nameSummary, slotsSummary = Row(page.sections[1], "nameText").summary, Row(page.sections[4], "traySlots").summary
Equal("the Text summary names the font and size", nameSummary(), "Friz Quadrata TT, 10")
Equal("every slot shown", slotsSummary(), "5/5")
values[Options:TrayPath("mana")] = false
Equal("a slot hidden", slotsSummary(), "4/5")
values[Options:TrayPath("mana")] = nil

-- Behavior ------------------------------------------------------------------------------------------------

local function Set(path, value)
	values[path] = value
	AUI.Callbacks:Fire("Profile", path)
	client:RunTimers()
end

local function Anchor()
	local parts = {}

	for index, point in ipairs(PlayerName.points) do
		parts[index] = ("%s %s,%s"):format(point[1], tostring(point[4]), tostring(point[5]))
	end

	return table.concat(parts, "; ")
end

local BLIZZARD, CENTERED = "CENTER 149,-37", "TOPLEFT 91,-28.5; BOTTOMRIGHT 207,-42.5"

-- The oUF player frame on: nothing hooked or changed.
loadedAddOns.AeonUI_UnitFrames = true
values[Options.OUF_PLAYER_PATH] = true
client.hooks = 0
declared.start()
Equal("stands down for the oUF player frame", Module.standDown, true)
Equal("nothing hooked while standing down", client.hooks, 0)
Equal("the name left to Blizzard", Anchor(), BLIZZARD)

-- On: started fresh with the oUF frame off.
Module.active, values[Options.OUF_PLAYER_PATH] = false, false
declared.start()
Equal("not standing down", Module.standDown, false)
Equal("four hooks", client.hooks, 4)
Equal("the name centered in its banner", Anchor(), CENTERED)
Equal("the name centered both ways", PlayerName.justifyH .. " " .. PlayerName.justifyV, "CENTER MIDDLE")
Equal("Blizzard's fonts kept by default", PlayerName:GetFontObject(), SMALL)

PlayerFrame_UpdatePlayerNameTextAnchor()
Equal("centered again after Blizzard's update", Anchor(), CENTERED)

Set(Options.CENTER_NAME_PATH, false)
Equal("Blizzard's anchor back when off", Anchor(), BLIZZARD)
Set(Options.CENTER_NAME_PATH, true)
Equal("centered when on again", Anchor(), CENTERED)

Equal("the power texts take their font", table.concat(mana.RightText.font, " "),
	"font:Friz Quadrata TT 10 SLUG, OUTLINE")
Set(Options:TextPath("health", "size"), 14)
Equal("the health texts take the size", table.concat(health.LeftText.font, " "),
	"font:Friz Quadrata TT 14 SLUG, OUTLINE")
Equal("the center text too", table.concat(health.HealthBarText.font, " "), "font:Friz Quadrata TT 14 SLUG, OUTLINE")
Equal("the power texts keep their size", mana.RightText.font[2], 10)
Set(Options:TextPath("health", "font"), "Expressway")
Equal("a new font face", health.RightText.font[1], "font:Expressway")

-- The vehicle art: Blizzard's look until the player art returns.
PlayerFrame_ToVehicleArt()
Equal("Blizzard's anchor in a vehicle", Anchor(), BLIZZARD)
Equal("Blizzard's font in a vehicle", health.LeftText:GetFontObject(), STATUS)
Equal("Blizzard's size in a vehicle", health.LeftText.font[2], 10)
PlayerFrame_ToPlayerArt()
Equal("centered after the vehicle", Anchor(), CENTERED)
Equal("the font back after the vehicle", health.LeftText.font[1], "font:Expressway")


-- Class color: Blizzard's fill untouched until turned on.
local fill = health.HealthBar:GetStatusBarTexture()
Equal("Blizzard's fill untouched while off", fill.desaturated, nil)
Equal("no tint while off", health.HealthBar.statusColor, nil)
Set(Options.CLASS_COLOR_PATH, true)
Equal("the fill desaturated", fill.desaturated, true)
Equal("tinted with the class color", table.concat(health.HealthBar.statusColor, " "), "0.25 0.78 0.92")
PlayerFrame_ToVehicleArt()
Equal("Blizzard's fill in a vehicle", fill.desaturated, false)
Equal("untinted in a vehicle", table.concat(health.HealthBar.statusColor, " "), "1 1 1")
PlayerFrame_ToPlayerArt()
Equal("tinted again after the vehicle", table.concat(health.HealthBar.statusColor, " "), "0.25 0.78 0.92")
Set(Options.CLASS_COLOR_PATH, false)
Equal("Blizzard's fill back when off", fill.desaturated, false)

-- Textures: Blizzard's fill until another is chosen.
Equal("Blizzard's fill by default", Default(Options:TextPath("power", "texture")), Options.BLIZZARD_TEXTURE)
Equal("the inset starts at none", Default(Options:TextPath("power", "inset")), 0)
Equal("Blizzard's health atlas while Blizzard's", fill.file, "health")
Set(Options:TextPath("health", "texture"), "Aeon")
Equal("the health texture", health.HealthBar:GetStatusBarTexture().file, "lsm:Aeon")
Equal("health green on a bar texture", table.concat(health.HealthBar.statusColor, " "), "0 1 0")
Set(Options.CLASS_COLOR_PATH, true)
Equal("the class color on a bar texture", table.concat(health.HealthBar.statusColor, " "), "0.25 0.78 0.92")
Set(Options.CLASS_COLOR_PATH, false)
Equal("green again without the class color", table.concat(health.HealthBar.statusColor, " "), "0 1 0")
Set(Options:TextPath("health", "texture"), "Blizzard Rage")
Equal("a bar atlas", health.HealthBar:GetStatusBarTexture().file, "lsm:Blizzard Rage")
Equal("a bar atlas keeps its own color", table.concat(health.HealthBar.statusColor, " "), "1 1 1")
Set(Options.CLASS_COLOR_PATH, true)
Equal("a bar atlas takes the class color", table.concat(health.HealthBar.statusColor, " "), "0.25 0.78 0.92")
Set(Options.CLASS_COLOR_PATH, false)
Set(Options:TextPath("health", "texture"), "Aeon")
PlayerFrame_ToVehicleArt()
Equal("Blizzard's health atlas in a vehicle", health.HealthBar:GetStatusBarTexture().file, Options.BAR_ATLASES.health)
Equal("untinted in a vehicle", table.concat(health.HealthBar.statusColor, " "), "1 1 1")
PlayerFrame_ToPlayerArt()
Equal("the health texture after the vehicle", health.HealthBar:GetStatusBarTexture().file, "lsm:Aeon")
Set(Options:TextPath("health", "texture"), Options.BLIZZARD_TEXTURE)
Equal("Blizzard's health atlas back", health.HealthBar:GetStatusBarTexture().file, Options.BAR_ATLASES.health)
Equal("untinted when back", table.concat(health.HealthBar.statusColor, " "), "1 1 1")

local ENERGY_ATLAS = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Energy"
Set(Options:TextPath("power", "texture"), "Solid")
Equal("the power texture", mana:GetStatusBarTexture().file, "lsm:Solid")
Equal("in the power type's color", table.concat(mana.statusColor, " "), "1 1 0")
UnitFrameManaBar_UpdateType(mana)
Equal("the power texture again after Blizzard's update", mana:GetStatusBarTexture().file, "lsm:Solid")
Equal("the power color again after Blizzard's update", table.concat(mana.statusColor, " "), "1 1 0")
Set(Options:TextPath("power", "texture"), "Blizzard Mana")
Equal("a power bar atlas", mana:GetStatusBarTexture().file, "lsm:Blizzard Mana")
Equal("a power bar atlas untinted", table.concat(mana.statusColor, " "), "1 1 1")
Set(Options:TextPath("power", "texture"), Options.BLIZZARD_TEXTURE)
Equal("Blizzard's power atlas back", mana:GetStatusBarTexture().file, ENERGY_ATLAS)
Equal("Blizzard's power color back", table.concat(mana.statusColor, " "), "1 1 1")
UnitFrameManaBar_UpdateType(mana)
Equal("Blizzard's update left alone", mana:GetStatusBarTexture().file, ENERGY_ATLAS)

-- Health text position: Blizzard's middle anchors untouched until moved.
local function Points()
	local parts = {}

	for _, key in ipairs({ "LeftText", "HealthBarText", "RightText" }) do
		local point = health[key].points[1]
		parts[#parts + 1] = ("%s %s,%s"):format(point[1], tostring(point[4] or point[2]), tostring(point[5] or point[3]))
	end

	return table.concat(parts, "; ")
end

local MIDDLE = "LEFT 2,0; CENTER 0,0; RIGHT -2,0"
Equal("Blizzard's anchors while in the middle", Points(), MIDDLE)
Set(Options.HEALTH_TEXT_PATH, "TOP")
Equal("texts at the top", Points(), "TOPLEFT 2,-1; TOP 0,-1; TOPRIGHT -2,-1")
Equal("one anchor each", #health.LeftText.points, 1)
Set(Options.HEALTH_TEXT_PATH, "BOTTOM")
Equal("texts at the bottom", Points(), "BOTTOMLEFT 2,1; BOTTOM 0,1; BOTTOMRIGHT -2,1")
PlayerFrame_ToVehicleArt()
Equal("Blizzard's anchors in a vehicle", Points(), MIDDLE)
PlayerFrame_ToPlayerArt()
Equal("at the bottom again after the vehicle", Points(), "BOTTOMLEFT 2,1; BOTTOM 0,1; BOTTOMRIGHT -2,1")
Set(Options:TextPath("health", "inset"), 6)
Equal("the side texts inset at the bottom", Points(), "BOTTOMLEFT 8,1; BOTTOM 0,1; BOTTOMRIGHT -8,1")
Set(Options.HEALTH_TEXT_PATH, "MIDDLE")
Equal("the side texts inset in the middle", Points(), "LEFT 8,0; CENTER 0,0; RIGHT -8,0")
Set(Options:TextPath("health", "inset"), 0)
Equal("Blizzard's anchors back in the middle", Points(), MIDDLE)

local function PowerPoints()
	local parts = {}

	for _, key in ipairs({ "LeftText", "ManaBarText", "RightText" }) do
		local point = mana[key].points[1]
		parts[#parts + 1] = ("%s %s,%s"):format(point[1], tostring(point[4] or point[2]), tostring(point[5] or point[3]))
	end

	return table.concat(parts, "; ")
end

Equal("Blizzard's power text anchors", PowerPoints(), MIDDLE)
Set(Options:TextPath("power", "inset"), 4)
Equal("the power side texts inset", PowerPoints(), "LEFT 6,0; CENTER 0,0; RIGHT -6,0")
Equal("on the power bar", mana.LeftText.points[1][2], mana)
PlayerFrame_ToVehicleArt()
Equal("Blizzard's power text anchors in a vehicle", PowerPoints(), MIDDLE)
PlayerFrame_ToPlayerArt()
Equal("inset again after the vehicle", PowerPoints(), "LEFT 6,0; CENTER 0,0; RIGHT -6,0")
Set(Options:TextPath("power", "inset"), 0)
Equal("Blizzard's power text anchors back", PowerPoints(), MIDDLE)

-- Hide Resource.
local mask = health.HealthBarMask
local function Heights()
	return ("%s/%s/%s %s/%s"):format(health.height, health.HealthBar.height, mask.height, health.HealthBar.points[1][5],
		mask.points[1][5])
end
local BLIZZARD_HEIGHTS, GROWN = "15/20/32 3/6", "26/38/60 6/11"

Equal("Blizzard's heights while off", Heights(), BLIZZARD_HEIGHTS)
Set(Options.HIDE_RESOURCE_PATH, true)
Equal("health grown into the power row", Heights(), GROWN)
Equal("the merged art", frameArt.file, Options.LAYOUTS.MERGED.texture)
Equal("the art's full texture", table.concat(frameArt.coords, ","), "0,1,0,1")
Equal("the power bar faded out", mana:GetAlpha(), 0)

-- A druid shifts to an animal form out of combat: Blizzard's three-row art, then rows 1 and 2 merged.
alternatePowerBar = CreateFrame("StatusBar")
PlayerFrame_ToPlayerArt()
Equal("health grown above the third row", Heights(), GROWN)
Equal("the merged three-row art", resourceArt.file, Options.LAYOUTS.MERGED_RESOURCE.texture)
Equal("the two-row art back to Blizzard's", frameArt.atlas, "UI-HUD-UnitFrame-Player-PortraitOn")
Equal("the form's resource faded out", mana:GetAlpha(), 0)

-- Back to caster form in combat: Blizzard resets the bars, AeonUI waits.
client:SetCombat(true)
alternatePowerBar = nil
PlayerFrame_ToPlayerArt()
Equal("Blizzard's heights in combat", Heights(), BLIZZARD_HEIGHTS)
Equal("the three-row art back to Blizzard's", resourceArt.atlas, "UI-HUD-UnitFrame-Player-PortraitOn-ClassResource")
Equal("the power bar shown in combat", mana:GetAlpha(), 1)
Equal("waiting for combat to end", Module.waiting, true)
client:SetCombat(false)
client:Fire("PLAYER_REGEN_ENABLED")
Equal("merged once combat ends", Heights(), GROWN)
Equal("no longer waiting", Module.waiting, false)
Equal("the two-row merged art again", frameArt.file, Options.LAYOUTS.MERGED.texture)

-- Turned off in combat: nothing protected changes until it ends.
client:SetCombat(true)
Set(Options.HIDE_RESOURCE_PATH, false)
Equal("still merged in combat", Heights(), GROWN)
client:SetCombat(false)
client:Fire("PLAYER_REGEN_ENABLED")
Equal("Blizzard's heights once combat ends", Heights(), BLIZZARD_HEIGHTS)
Equal("Blizzard's art back", frameArt.atlas, "UI-HUD-UnitFrame-Player-PortraitOn")
Equal("Blizzard's mask back", mask.atlas, "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Mask")
Equal("the power bar back", mana:GetAlpha(), 1)

-- The vehicle art: Blizzard's layout, merged again after.
Set(Options.HIDE_RESOURCE_PATH, true)
PlayerFrame_ToVehicleArt()
Equal("no layout in a vehicle", Module.layout, nil)
Equal("the power bar shown in a vehicle", mana:GetAlpha(), 1)
PlayerFrame_ToPlayerArt()
Equal("merged after the vehicle", Heights(), GROWN)
Set(Options.HIDE_RESOURCE_PATH, false)
Equal("Blizzard's heights when off", Heights(), BLIZZARD_HEIGHTS)

-- The spell tray.
known[20594] = true
Equal("nothing made while off", Tray.frame, nil)
Equal("no tray events while off", Tray.shown, false)
Set(Options.TRAY_PATH, true)
local trayFrame = Tray.frame
Equal("made when turned on", trayFrame ~= nil, true)
Equal("its size", ("%sx%s"):format(trayFrame.width, trayFrame.height), "126.5x29.5")
Equal("under two rows", ("%s %s,%s"):format(trayFrame.points[1][1], trayFrame.points[1][4], trayFrame.points[1][5]),
	"TOPLEFT 86,-70.5")
Equal("item data asked for once", requests, #AUI.Consumables.HEALTHSTONES + #AUI.Consumables.HEALING_POTIONS
	+ #AUI.Consumables.MANA_POTIONS + #AUI.Consumables.BANDAGES)
local first, second = Tray.slots[1], Tray.slots[2]
Equal("the racial first", first.icon.file, "spell20594")
Equal("the racial in color", first.icon.desaturated, false)
Equal("no count on a spell", first.count.text, "")
Equal("the potion to buy, desaturated", second.icon.file .. " " .. tostring(second.icon.desaturated), "item13446 true")
Equal("a mage's mana potion third", Tray.slots[3].icon.file, "item13444")
Equal("the bandage fourth", Tray.slots[4].icon.file, "item14530")
Equal("the empty socket hidden", Tray.slots[5].shown, false)
Equal("hover only", tostring(first.mouseMotion) .. " " .. tostring(first.mouseClick), "true false")

carried[13446] = 2
client:Fire("BAG_UPDATE_DELAYED")
client:RunTimers()
Equal("a carried potion in color", second.icon.desaturated, false)
Equal("its count", second.count.text, "2")

cooldowns[20594], cooldowns[13446] = "racialDuration", 120
client:Fire("SPELL_UPDATE_COOLDOWN")
client:RunTimers()
Equal("the racial's cooldown from its duration", first.cooldown.duration, "racialDuration")
Equal("the potion's cooldown", second.cooldown.duration, 120)

first.scripts.OnEnter(first)
Equal("the racial's tooltip", GameTooltip.tooltipType .. " " .. GameTooltip.tooltipData, "spell 20594")
second.scripts.OnEnter(second)
Equal("the potion's tooltip", GameTooltip.tooltipType .. " " .. GameTooltip.tooltipData, "item 13446")

carried[13446] = 0
client:Fire("BAG_UPDATE_DELAYED")
client:RunTimers()
Equal("the last potion used: desaturated at once", second.icon.desaturated, true)

alternatePowerBar = CreateFrame("StatusBar")
PlayerFrame_ToPlayerArt()
Equal("under three rows", trayFrame.points[1][5], -81.5)
alternatePowerBar = nil
PlayerFrame_ToPlayerArt()
Equal("back under two rows", trayFrame.points[1][5], -70.5)

PlayerFrame_ToVehicleArt()
Equal("hidden in a vehicle", trayFrame.shown, false)
PlayerFrame_ToPlayerArt()
Equal("shown after the vehicle", trayFrame.shown, true)

Set(Options.TRAY_PATH, false)
Equal("hidden when off", trayFrame.shown, false)
carried[13446] = 1
client:Fire("BAG_UPDATE_DELAYED")
client:RunTimers()
Equal("no updates while off", second.icon.desaturated, true)
Set(Options.TRAY_PATH, true)
Equal("on again, updated", second.icon.desaturated, false)
Equal("the same frame again", Tray.frame, trayFrame)

-- The ammo gauge.
local function Shots()
	local count = Ammo.frame.count

	return ("%s %s,%s,%s"):format(count.text, count.textColor[1], count.textColor[2], count.textColor[3])
end
local function Lines()
	local parts = {}

	for index, line in ipairs(GameTooltip.lines) do
		parts[index] = line.left .. (line.right and "=" .. line.right or "")
	end

	return table.concat(parts, "; ")
end
local function Changed(event)
	client:Fire(event)
	client:RunTimers()
end

Equal("no gauge made while off", Ammo.frame, nil)
Set(Options.AMMO_PATH, true)
local gauge = Ammo.frame
Equal("made when turned on", gauge ~= nil, true)
Equal("hidden without a ranged weapon", gauge.shown, false)
Equal("the level circle's size", ("%sx%s"):format(gauge.width, gauge.height), "39x39")
Equal("on the portrait's top left", ("%s %s,%s"):format(gauge.points[1][1], gauge.points[1][4], gauge.points[1][5]),
	"TOPLEFT 13,-5")
local iconMask = Ammo.frame.icon.masks[1]
Equal("the icon masked round", iconMask.file, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
Equal("the mask on the ring's interior", ("%s,%s %s,%s"):format(iconMask.points[1][4], iconMask.points[1][5],
	iconMask.points[2][4], iconMask.points[2][5]), "6.5,-6.5 -6.5,6.5")
Equal("the icon wider, its frame outside the mask", ("%s,%s"):format(Ammo.frame.icon.points[1][4],
	Ammo.frame.icon.points[1][5]), "4,-4")
Equal("the count's font", table.concat(Ammo.frame.count.font, " "), "font:Arial Narrow 9 SLUG, OUTLINE")
Set(Options:TextPath("ammo", "font"), "Friz Quadrata TT")
Set(Options:TextPath("ammo", "size"), 12)
Equal("a font picked applies at once", table.concat(Ammo.frame.count.font, " "), "font:Friz Quadrata TT 12 SLUG, OUTLINE")
Set(Options:TextPath("ammo", "font"), nil)
Set(Options:TextPath("ammo", "size"), nil)
Equal("hover only", tostring(gauge.mouseMotion) .. " " .. tostring(gauge.mouseClick), "true false")

equipped[INVSLOT_RANGED] = { id = BOW, texture = "bowIcon" }
equipped[INVSLOT_AMMO] = { id = ARROWS, texture = "arrowIcon", count = 172 }
Changed("PLAYER_EQUIPMENT_CHANGED")
Equal("shown with a bow", gauge.shown, true)
Equal("the arrows' icon", Ammo.frame.icon.file, "arrowIcon")
Equal("gold under 200", Shots(), "172 1,0.82,0")

equipped[INVSLOT_AMMO].count = 1240
Changed("BAG_UPDATE_DELAYED")
Equal("abbreviated and white", Shots(), "1.2k 1,1,1")

bags[0] = {
	{ itemID = ARROWS, stackCount = 200, itemName = "Rough Arrow", quality = 1 },
	{ itemID = MORE_ARROWS, stackCount = 200, itemName = "Sharp Arrow", quality = 2 },
	{ itemID = BULLETS, stackCount = 200, itemName = "Light Shot", quality = 1 },
}
bags[1] = { { itemID = MORE_ARROWS, stackCount = 40, itemName = "Sharp Arrow", quality = 2 } }
GameTooltip:ClearLines()
gauge.scripts.OnEnter(gauge)
Equal("the tooltip: name, shots, the other arrows", Lines(), "Rough Arrow; 1240 left; Sharp Arrow=240")
Equal("the other ammo in its quality color", table.concat(GameTooltip.lines[3].label, ","), "0.12,1,0")

equipped[INVSLOT_AMMO].texture = nil
Changed("BAG_UPDATE_DELAYED")
Equal("an empty slot's icon", Ammo.frame.icon.file, "emptyAmmo")
Equal("a red 0", Shots(), "0 1,0.1,0.1")
GameTooltip:ClearLines()
gauge.scripts.OnEnter(gauge)
Equal("out of ammo", Lines(), "Ammo; Out of ammo; Rough Arrow=200; Sharp Arrow=240")

equipped[INVSLOT_RANGED] = { id = GUN, texture = "gunIcon" }
equipped[INVSLOT_AMMO] = { id = ARROWS, texture = "arrowIcon", count = 172 }
Changed("PLAYER_EQUIPMENT_CHANGED")
Equal("arrows in a gun: their icon", Ammo.frame.icon.file, "arrowIcon")
Equal("arrows in a gun: a red 0", Shots(), "0 1,0.1,0.1")
GameTooltip:ClearLines()
gauge.scripts.OnEnter(gauge)
Equal("the mismatch named, the bullets listed", Lines(),
	"Rough Arrow; This ammo doesn't fit your weapon.; Light Shot=200")

equipped[INVSLOT_RANGED] = { id = KNIVES, texture = "knivesIcon", durability = 40, maxDurability = 200 }
Changed("UPDATE_INVENTORY_DURABILITY")
Equal("the knives' icon", Ammo.frame.icon.file, "knivesIcon")
Equal("throws in gold", Shots(), "40 1,0.82,0")
GameTooltip:ClearLines()
gauge.scripts.OnEnter(gauge)
Equal("the knives' tooltip", Lines(), "Knives; 40 throws left")

PlayerFrame_ToVehicleArt()
Equal("hidden in a vehicle", gauge.shown, false)
PlayerFrame_ToPlayerArt()
Equal("shown after the vehicle", gauge.shown, true)

Set(Options.AMMO_PATH, false)
Equal("hidden when off", gauge.shown, false)
equipped[INVSLOT_RANGED].durability = 10
Changed("UPDATE_INVENTORY_DURABILITY")
Equal("no updates while off", Ammo.frame.count.text, "40")
Set(Options.AMMO_PATH, true)
Equal("on again, updated", Shots(), "10 1,0.1,0.1")
Equal("the same gauge again", Ammo.frame, gauge)

Equal("the name takes its font", table.concat(PlayerName.font, " "), "font:Friz Quadrata TT 10 SLUG")

Equal("no errors", #errors, 0)

print(("check_blizzardframes: %d checks passed"):format(client.checks))
