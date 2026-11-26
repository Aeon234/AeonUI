-- Checks AeonUI_BlizzardFrames outside the game: the settings fields' defaults, the page and its place, the player's
-- name centered in its banner and given back to Blizzard's anchor, each text's font set and given back, the health fill's
-- class color and the health texts' position set and given back, Hide Resource's layouts (two and three rows, a druid's
-- shapeshift, the wait for combat to end, Blizzard's art swaps resetting the bars), the vehicle art's and the oUF player
-- frame's stand-down. Drawing and the real player frame are not exercised; a texture stands in for the health mask.
-- Run from any directory with Lua 5.1: lua Tools/check_blizzardframes.lua
-- Loads the real files against the shared stub client. Exits non-zero on the first failed check.

local root = (arg and arg[0] or ""):match("^(.-)[^/\\]*$") .. "../"
local client = assert(loadfile(root .. "Tools/stub_client.lua"))({ project = "forever" })
local Equal = client.Equal

-- Environment ---------------------------------------------------------------------------------------------

NAME, HEALTH, PLAYER = "Name", "Health", "Player"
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
for _, key in ipairs({ "ManaBarText", "LeftText", "RightText" }) do
	mana[key] = mana:CreateFontString()
	mana[key]:SetFontObject(STATUS)
end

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
	main.HealthBarsContainer.HealthBarMask:SetHeight(32)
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

-- Addon ---------------------------------------------------------------------------------------------------

local AUI = {}
assert(loadfile(root .. "AeonUI/Core/Core.lua"))("AeonUI", AUI)

for _, file in ipairs({ "AeonUI/Core/Callbacks.lua", "AeonUI/Core/Events.lua", "AeonUI/Profile/Schema.lua" }) do
	assert(loadfile(root .. file))("AeonUI", AUI)
end

AUI.L = setmetatable({}, { __index = function(_, key)
	return key
end })
AUI.Media = {
	sidebar = { unitPlayer = "SidebarUnitPlayer" },
	Font = function(_, name)
		return "font:" .. name
	end,
	FontFlags = function(_, outline)
		return outline == "SLUG" and "SLUG" or ""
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

for _, file in ipairs({ "AeonUI_BlizzardFrames/PlayerFrame/Options.lua",
	"AeonUI_BlizzardFrames/PlayerFrame/PlayerFrame.lua" }) do
	assert(loadfile(root .. file))("AeonUI", AUI)
end

local Options, Module = AUI.BlizzardPlayerOptions, AUI.BlizzardPlayerFrame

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
for _, text in ipairs(Options.TEXTS) do
	Equal(text .. " keeps Blizzard's font", Default(Options:TextPath(text, "custom")), false)
	Equal(text .. "'s outline starts at Slug", Default(Options:TextPath(text, "outline")), "SLUG")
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

	for _, kind in ipairs({ "Checkbox", "Dropdown", "Slider" }) do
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
		rows[index] = ("%s %s=%s%s"):format(row.kind, row.label, row.path, row.depends and " if " .. row.depends or "")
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
	"Name Health Power Text")
Equal("the Health card", Rows(page.sections[2]), "Checkbox Class-Colored Health=blizzardFrames.player.classColor | "
	.. "Checkbox Hide Resource=blizzardFrames.player.hideResource | "
	.. "Dropdown Text Position=blizzardFrames.player.health.position | "
	.. "Checkbox Custom Font=blizzardFrames.player.health.custom | "
	.. "Dropdown Font=blizzardFrames.player.health.font if healthCustomFont | "
	.. "Slider Size=blizzardFrames.player.health.size if healthCustomFont | "
	.. "Dropdown Outline=blizzardFrames.player.health.outline if healthCustomFont")
Equal("the positions in order", ("%s=%s %s=%s %s=%s"):format(page.sections[2].rows[3].options[1].value,
	page.sections[2].rows[3].options[1].text, page.sections[2].rows[3].options[2].value,
	page.sections[2].rows[3].options[2].text, page.sections[2].rows[3].options[3].value,
	page.sections[2].rows[3].options[3].text), "TOP=Top MIDDLE=Middle BOTTOM=Bottom")
Equal("the Name card", Rows(page.sections[1]), "Checkbox Center Name=blizzardFrames.player.centerName | "
	.. "Checkbox Custom Font=blizzardFrames.player.name.custom | "
	.. "Dropdown Font=blizzardFrames.player.name.font if nameCustomFont | "
	.. "Slider Size=blizzardFrames.player.name.size if nameCustomFont | "
	.. "Dropdown Outline=blizzardFrames.player.name.outline if nameCustomFont")
Equal("the Power Text card", Rows(page.sections[3]), "Checkbox Custom Font=blizzardFrames.player.power.custom | "
	.. "Dropdown Font=blizzardFrames.player.power.font if powerCustomFont | "
	.. "Slider Size=blizzardFrames.player.power.size if powerCustomFont | "
	.. "Dropdown Outline=blizzardFrames.player.power.outline if powerCustomFont")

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
Equal("three hooks", client.hooks, 3)
Equal("the name centered in its banner", Anchor(), CENTERED)
Equal("the name centered both ways", PlayerName.justifyH .. " " .. PlayerName.justifyV, "CENTER MIDDLE")
Equal("Blizzard's fonts kept by default", PlayerName:GetFontObject(), SMALL)

PlayerFrame_UpdatePlayerNameTextAnchor()
Equal("centered again after Blizzard's update", Anchor(), CENTERED)

Set(Options.CENTER_NAME_PATH, false)
Equal("Blizzard's anchor back when off", Anchor(), BLIZZARD)
Set(Options.CENTER_NAME_PATH, true)
Equal("centered when on again", Anchor(), CENTERED)

Set(Options:TextPath("health", "size"), 14)
Set(Options:TextPath("health", "custom"), true)
Equal("the health texts take the font", table.concat(health.LeftText.font, " "), "font:Friz Quadrata TT 14 SLUG")
Equal("the center text too", table.concat(health.HealthBarText.font, " "), "font:Friz Quadrata TT 14 SLUG")
Equal("the power texts keep Blizzard's", mana.RightText:GetFontObject(), STATUS)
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

Set(Options:TextPath("health", "custom"), false)
Equal("Blizzard's font object back when off", health.LeftText:GetFontObject(), STATUS)
Equal("Blizzard's size back when off", health.LeftText.font[2], 10)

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
Set(Options.HEALTH_TEXT_PATH, "MIDDLE")
Equal("Blizzard's anchors back in the middle", Points(), MIDDLE)

-- Hide Resource.
local mask = health.HealthBarMask
local function Heights()
	return ("%s/%s/%s"):format(health.height, health.HealthBar.height, mask.height)
end
local BLIZZARD_HEIGHTS, GROWN = "15/20/32", "26/31/43"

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

Set(Options:TextPath("name", "custom"), true)
Equal("the name takes its font", table.concat(PlayerName.font, " "), "font:Friz Quadrata TT 10 SLUG")

Equal("no errors", #errors, 0)

print(("check_blizzardframes: %d checks passed"):format(client.checks))
