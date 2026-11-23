-- Checks AeonUI_BlizzardFrames outside the game: the settings fields' defaults, the page and its place, the player's
-- name centered in its banner and given back to Blizzard's anchor, each text's font set and given back, the vehicle art's
-- and the oUF player frame's stand-down. Drawing and the real player frame are not exercised.
-- Run from any directory with Lua 5.1: lua Tools/check_blizzardframes.lua
-- Loads the real files against the shared stub client. Exits non-zero on the first failed check.

local root = (arg and arg[0] or ""):match("^(.-)[^/\\]*$") .. "../"
local client = assert(loadfile(root .. "Tools/stub_client.lua"))({ project = "forever" })
local Equal = client.Equal

-- Environment ---------------------------------------------------------------------------------------------

NAME = "Name"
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
main.ManaBarArea = CreateFrame("Frame", nil, main)
main.ManaBarArea.ManaBar = CreateFrame("StatusBar", nil, main.ManaBarArea)

local health, mana = main.HealthBarsContainer, main.ManaBarArea.ManaBar
for _, key in ipairs({ "HealthBarText", "LeftText", "RightText" }) do
	health[key] = health:CreateFontString()
	health[key]:SetFontObject(STATUS)
end
for _, key in ipairs({ "ManaBarText", "LeftText", "RightText" }) do
	mana[key] = mana:CreateFontString()
	mana[key]:SetFontObject(STATUS)
end

function PlayerFrame_GetHealthBarContainer()
	return health
end
function PlayerFrame_GetManaBar()
	return mana
end
-- Forever's own anchor, as Camelot/PlayerFrame.lua sets it.
function PlayerFrame_UpdatePlayerNameTextAnchor()
	PlayerName:ClearAllPoints()
	PlayerName:SetPoint("CENTER", main, "TOPLEFT", 149, -37)
end
function PlayerFrame_ToPlayerArt()
	PlayerFrame.state = "player"
	PlayerFrame_UpdatePlayerNameTextAnchor()
end
function PlayerFrame_ToVehicleArt()
	PlayerFrame.state = "vehicle"
	PlayerFrame_UpdatePlayerNameTextAnchor()
end
PlayerFrame_UpdatePlayerNameTextAnchor()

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
Equal("its title", pageInfo.title, "Player Frame")
Equal("under Blizzard Frames", pageInfo.under, "blizzardFramesHeader")
Equal("the module's group", declared.group, "blizzardFrames")
Equal("three cards", ("%s %s %s"):format(page.sections[1].title, page.sections[2].title, page.sections[3].title),
	"Name Health Text Power Text")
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

Set(Options:TextPath("name", "custom"), true)
Equal("the name takes its font", table.concat(PlayerName.font, " "), "font:Friz Quadrata TT 10 SLUG")

Equal("no errors", #errors, 0)

print(("check_blizzardframes: %d checks passed"):format(client.checks))
