-- Checks Settings/*.lua and Core/Broker.lua outside the game: which pages the window declares in each profile mode,
-- the declaration's store and write hooks, the Profiles adapter's translation between names and profile IDs, the
-- Damaged Profiles section, the Recovery page's export and reset, and the minimap button's saved state.
-- Run from any directory with Lua 5.1: lua Tools/check_settings.lua
-- Loads the real files against the shared stub client and a stand-in for LibAeonSettings that records declarations and
-- refuses fields the library does not accept. It proves the declarations and adapters, not the library's drawing.

local root = (arg and arg[0] or ""):match("^(.-)[^/\\]*$") .. "../"
local client = assert(loadfile(root .. "Tools/stub_client.lua"))({ project = "retail" })
local Equal = client.Equal

-- Environment ---------------------------------------------------------------------------------------------

UNKNOWN = "Unknown"
GUILD = "Guild"
ACTIONBARS_LABEL = "Action Bars"
HIDE = "Hide"
RAID_TARGET_8 = "Skull"
APPLY = "Apply"
RELOADUI = "Reload UI"
TRACKING = "Tracking"
function UnitClass()
	return "Hunter", "HUNTER"
end
function UnitRace()
	return "Orc", "Orc"
end
UI_SCALE = "UI Scale"
CHOOSE = "Choose"
OFF = "Off"
VIDEO_OPTIONS_LOW = "Low"
VIDEO_OPTIONS_MEDIUM = "Good"
VIDEO_OPTIONS_HIGH = "High"
MAXIMUM = "Maximum"
MAX_FOLLOW_DIST = "Max Camera Distance"
OPTION_TOOLTIP_MAX_FOLLOW_DIST = "Adjust the maximum distance the camera will follow behind you."
MERCHANT = "Merchant"
BAG_FILTER_QUEST_ITEMS = "Quest Items"
AUCTION_HOUSE_FILTER_CURRENTEXPANSION_ONLY = "Current Expansion Only"
AUTO_LOOT_DEFAULT_TEXT = "Auto Loot"
BLOCK_TRADES = "Block Trades"
BLOCK_GUILD_INVITES = "Block Guild Invites"
BLOCK_CHAT_CHANNEL_INVITE = "Block Chat Channel Invites"
local cvars = {
	autoLootDefault = "0",
	weatherDensity = "3",
	cameraDistanceMaxZoomFactor = "1.9",
	blockTrades = "0",
	blockChannelInvites = "0",
}
C_CVar = {
	GetCVarInfo = function(name)
		return cvars[name]
	end,
}
GENERAL = "General"
DELETE = "Delete"
RESET = "Reset"
CANCEL = "Cancel"
CLOSE = "Close"
NONE = "None"
BACKGROUND = "Background"
MINIMAP_LABEL = "Minimap"
WORLDMAP_BUTTON = "World Map"
DUNGEONS = "Dungeons"
RAIDS = "Raids"
BATTLEGROUNDS = "Battlegrounds"
MAIL_LABEL = "Mail"
TRACKING = "Tracking"
ZONE = "Zone"
FONT_SIZE = "Font Size"
OTHER = "Other"
PLAYER_DIFFICULTY1 = "Normal"
PLAYER_DIFFICULTY2 = "Heroic"
PLAYER_DIFFICULTY3 = "Raid Finder"
PLAYER_DIFFICULTY6 = "Mythic"
TIMEMANAGER_TITLE = "Clock"
TIMEMANAGER_24HOURMODE = "24 Hour Mode"
TIMEMANAGER_LOCALTIME = "Use Local Time"
HUD_EDIT_MODE_SETTING_ACTION_BAR_NUM_ROWS = "# of Rows"
HUD_EDIT_MODE_SETTING_ACTION_BAR_NUM_COLUMNS = "# of Columns"
SlashCmdList = {}
StaticPopupDialogs = {}
local cliqueLoaded = false
C_AddOns = {
	GetAddOnMetadata = function() end,
	IsAddOnLoaded = function(name) return name == "Clique" and cliqueLoaded end,
}
UIParent:SetScale(0.8)
CreateFrame("Frame", "GameMenuFrame", UIParent)
function GetPhysicalScreenSize()
	return 2560, 1440
end

function CallErrorHandler(message)
	error(message, 0)
end

function strcmputf8i(a, b)
	a, b = a:lower(), b:lower()

	return a == b and 0 or (a < b and -1 or 1)
end

function strlenutf8(text)
	local _, count = text:gsub("[^\128-\191]", "")

	return count
end

local popups = {}
function StaticPopup_Show(which, text, _, data)
	popups[#popups + 1] = { which = which, text = text, data = data }
end

function StaticPopup_StandardEditBoxOnEscapePressed() end

local confirmations = {}
function StaticPopup_StandardConfirmationTextHandler(editBox, expected)
	confirmations[#confirmations + 1] = { editBox = editBox, expected = expected }
end

local reloads = 0
function ReloadUI()
	reloads = reloads + 1
end

-- LibAeonSettings stand-in ----------------------------------------------------------------------------------

-- Fields the library accepts, from its Source/Model.lua, Sidebar.lua, Window.lua and Profiles.lua; control fields
-- from each control's RegisterControl call.
local SETTING_FIELDS = {
	id = true, label = true, description = true, path = true, default = true, get = true, set = true, depends = true,
	blocked = true, show = true, wide = true, inherits = true, keywords = true, tooltip = true, redraws = true,
	resettable = true, details = true,
}
local CONTROL_FIELDS = {
	Checkbox = {},
	Button = { verb = true, confirm = true, run = true },
	Slider = { min = true, max = true, step = true, format = true },
	Dropdown = { options = true, picker = true, placeholder = true, titleCase = true, confirm = true, verb = true,
		width = true, action = true, multiple = true },
	Color = { hasOpacity = true, classColor = true },
	Toggle = {},
	Details = { summary = true },
	TextInput = { allowEmpty = true, maxLetters = true, validate = true },
	OrderedList = { title = true, items = true, enabled = true },
	Custom = { width = true, height = true, create = true, refresh = true },
}
local PAGE_FIELDS = { title = true, description = true, under = true, icon = true, iconTint = true, slot = true,
	switch = true, show = true }
local DECLARATION_FIELDS = {
	title = true, version = true, store = true, write = true, account = true, width = true, height = true,
	footer = true, frameName = true, reloadNeeded = true,
}
local ADAPTER_REQUIRED = { "List", "Active", "Switch", "New", "Copy", "Rename", "Delete", "Reset", "Export", "Decode",
	"Import" }

local function Allowed(where, info, allowed, extra)
	for field in pairs(info or {}) do
		if not allowed[field] and not (extra and extra[field]) then
			error(("%s: unknown field %s"):format(where, tostring(field)), 2)
		end
	end
end

local function NewSection(id, title)
	local section = { id = id, title = title, settings = {}, notes = {} }

	for kind in pairs(CONTROL_FIELDS) do
		section[kind] = function(self, info)
			Allowed(kind .. " " .. tostring(info.id), info, SETTING_FIELDS, CONTROL_FIELDS[kind])
			info.kind = kind
			self.settings[#self.settings + 1] = info
			self.settings[info.id] = info

			return info
		end
	end

	function section:Note(text, small)
		self.notes[#self.notes + 1] = { text = text, small = small }
	end

	function section:LinkMenu(info)
		Allowed("link menu " .. id, info, { text = true, build = true, show = true })
		self.linkMenu = info

		return info
	end

	return section
end

local function NewPage(id, info)
	Allowed("page " .. id, info, PAGE_FIELDS)

	local page = { id = id, info = info, sections = {}, settings = {} }

	function page:Preview(previewInfo)
		Allowed("preview " .. id, previewInfo, { height = true, states = true, create = true, refresh = true,
			caption = true, pick = true, stop = true })
		self.preview = previewInfo

		return previewInfo
	end

	function page:Section(sectionID, title, sectionInfo)
		Allowed("section " .. sectionID, sectionInfo, { show = true, reveal = true, columns = true })

		local section = NewSection(sectionID, title)

		section.info = sectionInfo or {}
		self.sections[#self.sections + 1] = section
		self.sections[sectionID] = section

		return section
	end

	return page
end

local lib = {
	OUTLINES = { { value = "NONE" }, { value = "OUTLINE" }, { value = "THICKOUTLINE" }, { value = "SLUG" },
		{ value = "SLUG_OUTLINE" }, { value = "SLUG_THICKOUTLINE" } },
}

-- CallbackHandler's embedded registration: one handler per owner and event, called with the event's name first.
local callbacks = {}
function lib.RegisterCallback(owner, event, handler)
	callbacks[event] = callbacks[event] or {}
	callbacks[event][owner] = handler
end

function lib:Fire(event, ...)
	for _, handler in pairs(callbacks[event] or {}) do
		handler(event, ...)
	end
end

function lib:Settings(name, declaration)
	Allowed("declaration", declaration, DECLARATION_FIELDS)

	local window = { name = name, declaration = declaration, order = {}, pages = {}, refreshed = 0 }

	function window:Page(id, info)
		local page = NewPage(id, info)

		self.pages[id] = page
		self.order[#self.order + 1] = id

		return page
	end

	function window:Divider()
		self.order[#self.order + 1] = "-"
	end

	function window:Header(id)
		self.order[#self.order + 1] = "#" .. id
	end

	function window:ProfilesPage(id, info)
		for _, method in ipairs(ADAPTER_REQUIRED) do
			assert(type(info.adapter[method]) == "function", "adapter needs " .. method)
		end

		local page = self:Page(id, { title = info.title, description = info.description, icon = info.icon,
			iconTint = info.iconTint })

		page.adapter = info.adapter

		if info.sections then
			info.sections(page)
		end

		return page
	end

	function window:Refresh()
		self.refreshed = self.refreshed + 1
	end

	function window:IsShown()
		return self.shown == true
	end

	-- A page shown while the window is open is reported, as the library does.
	function window:SelectPage(id)
		self.page = id

		if self.shown then
			lib:Fire("OnPageShown", name, id)
		end
	end

	-- Opening shows the last page; the frame is built on the first opening, and Escape hides it without Close.
	function window:Open()
		if not self.frame then
			local frame = {}

			function frame:Hide()
				window.shown = false
				lib:Fire("OnClose", name)
			end

			self.frame = frame
		end

		self.shown = true
		lib:Fire("OnOpen", name)
		self:SelectPage(self.page)
	end

	self.window = window

	return window
end

lib.editModeOpened = {}
function lib:OpenEditMode(name)
	self.editModeOpened[#self.editModeOpened + 1] = name
end

local placements = {}
function lib:Placement(name, declaration)
	local registration = { name = name, declaration = declaration, applied = 0 }

	function registration:Apply()
		self.applied = self.applied + 1
	end

	placements[name] = registration

	return registration
end

-- LibDataBroker and LibDBIcon stand-ins.
local launchers = {}
local LDB = {
	NewDataObject = function(_, name, object)
		launchers[name] = object

		return object
	end,
}
local icon = { registered = {}, hidden = {}, compartment = {} }
function icon:Register(name, _, db)
	self.registered[name] = db
end
function icon:Hide(name)
	self.hidden[name] = true
end
function icon:Show(name)
	self.hidden[name] = false
end
Mixin(CreateFrame("Frame", "AddonCompartmentFrame", UIParent), {
	RegisterAddon = function(_, entry)
		icon.compartment[#icon.compartment + 1] = entry
	end,
})

DEFAULT = "Default"
COLOR = "Color"
INTERRUPTED = "Interrupted"
function CreateAtlasMarkup(atlas) return "|A:" .. atlas .. "|a" end

local LSM = {
	MediaType = { BORDER = "border", FONT = "font", SOUND = "sound", STATUSBAR = "statusbar" },
	Register = function() end,
	Fetch = function() end,
}

local LIBRARIES = { ["LibAeonSettings-1.0"] = lib, ["LibDataBroker-1.1"] = LDB, ["LibDBIcon-1.0"] = icon,
	["LibSharedMedia-3.0"] = LSM }
function LibStub(name)
	return assert(LIBRARIES[name], name)
end

ALWAYS, COLOR, OPACITY = "Always", "Color", "Opacity"
COMBAT, PET, CHARACTER = "Combat", "Pet", "Character"
READY_CHECK, PLAYER_COUNTDOWN_BUTTON, KEY_BINDINGS, NONE = "Ready Check", "Countdown", "Key Bindings", "None"
MACROS, HEALTH = "Macros", "Health"
RAID_TARGET_1, RAID_TARGET_8 = "Star", "Skull"

local AUI = {}
DEAD, PLAYER, NONE = "Dead", "Player", "None"
assert(loadfile(root .. "AeonUI/Core/Core.lua"))("AeonUI", AUI)
AUI.L = setmetatable({}, { __index = function(_, key)
	return key
end })
-- The pages load in Settings.xml's order, which sets the order they register in.
-- oUF's reaction colors, which the health settings show until set.
AUI.oUF = { colors = { reaction = {}, power = {} } }

for level = 1, 8 do
	AUI.oUF.colors.reaction[level] = { r = level / 10, g = 0, b = 0 }
end

for _, file in ipairs({ "AeonUI/Core/Callbacks.lua", "AeonUI/Core/Capabilities.lua", "AeonUI/Core/Modules.lua", "AeonUI/Core/Broker.lua",
	"AeonUI/Profile/Schema.lua", "AeonUI/Profile/Store.lua", "AeonUI/Profile/Profile.lua", "AeonUI/Media/Media.lua", "AeonUI/UI/Border.lua",
	"AeonUI_Maps/Minimap/Layout.lua", "AeonUI_Maps/Minimap/Elements.lua", "AeonUI_Maps/Minimap/Rows.lua", "AeonUI_Maps/Minimap/Fade.lua", "AeonUI_Maps/Minimap/Text.lua",
	"AeonUI_Maps/Minimap/Difficulty.lua", "AeonUI_Maps/Minimap/Buttons.lua", "AeonUI_Maps/Minimap/Map.lua", "AeonUI_Maps/WorldMap/Markers.lua", "AeonUI_Maps/WorldMap/Options.lua",
	"AeonUI_Tooltip/Tooltip/Options.lua", "AeonUI_Tooltip/Tooltip/Tooltip.lua", "AeonUI/Interface/UIScale.lua", "AeonUI/Interface/GameMenuScale.lua",
	"AeonUI_QoL/Automation/Options.lua", "AeonUI_QoL/Automation/GameSettings.lua", "AeonUI_QoL/Menus/Options.lua", "AeonUI_QoL/Input/Options.lua",
	"AeonUI_QoL/Input/FocusShortcut.lua", "AeonUI_QoL/Alerts/Options.lua", "AeonUI_QoL/Interface/Options.lua", "AeonUI_QoL/Interface/LootRolls.lua", "AeonUI_QoL/Interface/Interface.lua", "AeonUI_QoL/ScreenText/Options.lua",
	"AeonUI_QoL/ScreenText/ScreenText.lua", "AeonUI_QoL/Cursor/Options.lua", "AeonUI_QoL/Cursor/CursorRing.lua", "AeonUI_FrameKit/Frames/Options.lua", "AeonUI_FrameKit/Frames/Tags.lua", "AeonUI_FrameKit/Frames/Text.lua", "AeonUI_FrameKit/Frames/HealthColor.lua", "AeonUI_UnitFrames/Frames/Overlays.lua", "AeonUI_UnitFrames/Frames/AuraCategories.lua", "AeonUI_UnitFrames/Frames/Auras.lua", "AeonUI_UnitFrames/Frames/Portrait.lua", "AeonUI_FrameKit/Frames/Indicators.lua", "AeonUI_UnitFrames/Frames/Indicators.lua", "AeonUI_FrameKit/Frames/Fading.lua", "AeonUI_FrameKit/Frames/PowerColor.lua", "AeonUI_PlayerBars/Resources/PlayerPower.lua", "AeonUI_PlayerBars/Resources/ClassPower.lua", "AeonUI_PlayerBars/Resources/Resources.lua", "AeonUI_FrameKit/Frames/UnitFrame.lua", "AeonUI_UnitFrames/Frames/UnitFrame.lua", "AeonUI_UnitFrames/Frames/Frames.lua", "AeonUI_FrameKit/CastBar/Options.lua",
	"AeonUI_FrameKit/CastBar/TickData.lua", "AeonUI_FrameKit/CastBar/BlizzardBar.lua", "AeonUI_FrameKit/CastBar/CastBar.lua", "AeonUI_UnitFrames/CastBar/UnitCastBar.lua", "AeonUI_PlayerBars/SwingTimer/Options.lua", "AeonUI_PlayerBars/SwingTimer/SwingTimer.lua", "AeonUI_QoL/Notifications/Options.lua",
	"AeonUI_QoL/Notifications/Notifications.lua", "AeonUI_QoL/Markers/Options.lua", "AeonUI_QoL/Markers/Bar.lua", "AeonUI_QoL/Markers/Cycler.lua",
	"AeonUI_QoL/Markers/Markers.lua", "AeonUI_QoL/DeleteCheapestItem/Options.lua", "AeonUI/Core/AuctionPrices.lua",
	"AeonUI_QoL/MerchantWindow/Options.lua", "AeonUI_QoL/MerchantWindow/BottomBar.lua", "AeonUI_QoL/MerchantWindow/MerchantWindow.lua",
	"AeonUI_QoL/HiddenSettings/Options.lua", "AeonUI_QoL/HiddenSettings/CVarHolder.lua", "AeonUI_QoL/HiddenSettings/HiddenSettings.lua",
	"AeonUI_QoL/Macros/Options.lua", "AeonUI_QoL/Macros/Macros.lua", "AeonUI/Settings/Window.lua", "AeonUI/Settings/General.lua", "AeonUI_FrameKit/Settings/FrameCopy.lua", "AeonUI_FrameKit/Settings/AllFrames.lua", "AeonUI_FrameKit/Settings/FramePage.lua", "AeonUI_UnitFrames/Settings/AllFrames.lua", "AeonUI_UnitFrames/Settings/Previews.lua", "AeonUI_UnitFrames/Settings/FramePage.lua", "AeonUI_PlayerBars/Settings/ResourcePreview.lua", "AeonUI_PlayerBars/Settings/PlayerResources.lua", "AeonUI_PlayerBars/Settings/CastBar.lua", "AeonUI_PlayerBars/Settings/SwingTimer.lua", "AeonUI_UnitFrames/Settings/FramePages.lua",
	"AeonUI_Maps/Settings/MinimapEditor.lua", "AeonUI_Maps/Settings/Minimap.lua", "AeonUI_Maps/Settings/WorldMap.lua", "AeonUI_Tooltip/Settings/Tooltip.lua",
	"AeonUI_QoL/Settings/Automation.lua", "AeonUI_QoL/Settings/DeleteCheapestItem.lua", "AeonUI_QoL/Settings/MerchantWindow.lua",
	"AeonUI_QoL/Settings/HiddenSettings.lua", "AeonUI_QoL/Settings/Macros.lua", "AeonUI_QoL/Settings/PlayerMenu.lua", "AeonUI_QoL/Settings/Input.lua",
	"AeonUI_QoL/Settings/Alerts.lua", "AeonUI_QoL/Settings/Notifications.lua", "AeonUI_QoL/Settings/RaidMarkers.lua", "AeonUI_QoL/Settings/Interface.lua",
	"AeonUI_QoL/Settings/ScreenText.lua", "AeonUI_QoL/Settings/Cursor.lua", "AeonUI/Settings/Profiles.lua", "AeonUI/Settings/Recovery.lua",
	"AeonUI/Settings/EditTargets.lua" }) do
	assert(loadfile(root .. file))("AeonUI", AUI)
end

local Settings, Profile, Store, Broker = AUI.Settings, AUI.Profile, AUI.Store, AUI.Broker

AUI.Schema:Number("fixture.width", 270, 40, 800, true)

function Profile:Save(data)
	AeonUIDB = data
end

local function Load(data)
	AeonUIDB = data
	Profile.root, Profile.quarantined = nil, {}
	Profile:Initialize(data, "Player-1")
	Settings.window = nil

	return Settings:Window()
end

-- Normal mode ------------------------------------------------------------------------------------------------

local window = Load(nil)
local declaration = window.declaration
Equal("registered under the addon's name", window.name, "AeonUI")
Equal("named root frame", declaration.frameName, "AeonUISettings")
local minimapWaits, scaleWaits = AUI.Minimap.ReloadNeeded, AUI.UIScale.ReloadNeeded
local function Footer(minimap, scale)
	AUI.Minimap.ReloadNeeded = function()
		return minimap
	end
	AUI.UIScale.ReloadNeeded = function()
		return scale
	end

	return tostring(declaration.reloadNeeded())
end
Equal("the footer's reload notice follows the Minimap and UI Scale", table.concat({ Footer(false, false),
	Footer(true, false), Footer(false, true) }, " "), "false true true")
AUI.Minimap.ReloadNeeded, AUI.UIScale.ReloadNeeded = minimapWaits, scaleWaits
Equal("sidebar order", table.concat(window.order, " "), "general #unitFramesHeader unitFramesAll unitFramePlayer unitFrameResources unitFrameTarget unitFrameTargetTarget #mapsHeader minimap #tooltipHeader tooltipGeneral " ..
	"tooltipUnits tooltipItems #qualityOfLifeHeader automation alerts notifications - profiles")
Equal("General and Profiles carry their icons, tinted", tostring(window.pages.general.info.icon == AUI.Media.sidebar.general)
	.. " " .. tostring(window.pages.general.info.iconTint) .. " "
	.. tostring(window.pages.profiles.info.icon == AUI.Media.sidebar.profiles) .. " "
	.. tostring(window.pages.profiles.info.iconTint), "true true true true")
AUI.can.playerMenus, AUI.can.guildInvite, AUI.can.raiderIOLinks, AUI.can.warcraftLogsLinks = true, true, true, true
window = Load(nil)
Equal("Player Menu follows Automation", table.concat(window.order, " "), "general #unitFramesHeader unitFramesAll unitFramePlayer unitFrameResources unitFrameTarget unitFrameTargetTarget #mapsHeader minimap " ..
	"#tooltipHeader tooltipGeneral tooltipUnits tooltipItems #qualityOfLifeHeader automation playerMenu alerts notifications - profiles")
local playerMenuPage = window.pages.playerMenu
local playerMenuIDs = {}
for _, section in ipairs(playerMenuPage.sections) do
	for _, setting in ipairs(section.settings) do
		playerMenuIDs[#playerMenuIDs + 1] = section.title .. ":" .. setting.id .. "=" .. tostring(setting.default)
	end
end
Equal("cards named as the menu shows them, every entry on", table.concat(playerMenuIDs, " "),
	"Guild:guildInvite=true External Links:raiderIOLink=true External Links:warcraftLogsLink=true")
Equal("the links as a choice card", playerMenuPage.sections.playerMenuLinks.info.columns, 2)
Equal("under the Quality of Life header", playerMenuPage.info.under, "qualityOfLifeHeader")
AUI.can.raiderIOLinks, AUI.can.warcraftLogsLinks = nil, nil
window = Load(nil)
Equal("Forever: the Guild card alone", window.pages.playerMenu.sections[1].id .. " "
	.. tostring(window.pages.playerMenu.sections.playerMenuLinks), "playerMenuGuild nil")
AUI.can.playerMenus, AUI.can.guildInvite = nil, nil
window = Load(nil)
Equal("no Player Menu page without player menus", window.pages.playerMenu, nil)
AUI.can.clickDown, AUI.can.focusShortcut = true, true
window = Load(nil)
Equal("Input follows Player Menu's place", table.concat(window.order, " "), "general #unitFramesHeader unitFramesAll unitFramePlayer unitFrameResources unitFrameTarget unitFrameTargetTarget #mapsHeader minimap " ..
	"#tooltipHeader tooltipGeneral tooltipUnits tooltipItems #qualityOfLifeHeader automation input alerts notifications - profiles")
local inputPage = window.pages.input
local inputIDs = {}
for _, section in ipairs(inputPage.sections) do
	for _, setting in ipairs(section.settings) do
		inputIDs[#inputIDs + 1] = section.id .. ":" .. setting.id .. "=" .. tostring(setting.default)
	end
end
Equal("a card for each, every setting at its default", table.concat(inputIDs, " "),
	"inputClickDown:clickDown=UNMANAGED inputFocusShortcut:focusShortcut=false inputFocusShortcut:focusModifier=shift "
	.. "inputFocusShortcut:focusButton=1 inputFocusShortcut:focusWorld=true inputFocusShortcut:focusMark=false "
	.. "inputFocusShortcut:focusMarker=8")
Equal("under the Quality of Life header", inputPage.info.under, "qualityOfLifeHeader")
local clickDown = inputPage.sections.inputClickDown.settings.clickDown
local clickDownTexts = {}
for _, option in ipairs(clickDown.options) do
	clickDownTexts[#clickDownTexts + 1] = option.value .. "=" .. option.text
end
Equal("Click Down's choices", table.concat(clickDownTexts, " "),
	"UNMANAGED=Not Managed ON=Always On COMBAT=In Combat Only OFF=Always Off")
Equal("named for what it does, with no second line", clickDown.label .. " " .. tostring(clickDown.description),
	"Cast on Key Down nil")
Equal("cards titled", inputPage.sections.inputClickDown.title .. " | " .. inputPage.sections.inputFocusShortcut.title,
	"Action Bars | Focus Keybind")
local focusCard = inputPage.sections.inputFocusShortcut.settings
Equal("Focus Keybind is headed by its switch", focusCard.focusShortcut.kind .. " " .. focusCard.focusShortcut.label,
	"Toggle Focus on Click")
Equal("with no line while Clique is away", focusCard.focusShortcut.description, nil)
Equal("its settings follow it", focusCard.focusModifier.depends .. " " .. focusCard.focusButton.depends .. " "
	.. focusCard.focusWorld.depends .. " " .. focusCard.focusMark.depends, "focusShortcut focusShortcut focusShortcut "
	.. "focusShortcut")
Equal("the marker follows Mark Focus", focusCard.focusMarker.depends, "focusMark")
Equal("markers by Blizzard's names", focusCard.focusMarker.options[8].text, "Skull")
Equal("modifiers", #focusCard.focusModifier.options .. " " .. focusCard.focusModifier.options[4].text, "6 Ctrl + Shift")
cliqueLoaded = true
window = Load(nil)
Equal("with Clique, the switch says where to bind Focus",
	window.pages.input.sections.inputFocusShortcut.settings.focusShortcut.description,
	"Clique handles unit frames; bind Focus there.")
cliqueLoaded = false
AUI.can.clickDown = nil
window = Load(nil)
Equal("without the console variable, Focus Shortcut alone", window.pages.input.sections[1].id .. " "
	.. tostring(window.pages.input.sections.inputClickDown), "inputFocusShortcut nil")
AUI.can.focusShortcut = nil
window = Load(nil)
Equal("no Input page without either", window.pages.input, nil)
AUI.can.keyLabels = true
window = Load(nil)
local keyLabelIDs = {}
for _, setting in ipairs(window.pages.input.sections.inputClickDown.settings) do
	keyLabelIDs[#keyLabelIDs + 1] = setting.id .. "=" .. tostring(setting.default) .. ":" .. tostring(setting.depends)
end
Equal("key labels alone make the Action Bars card", table.concat(keyLabelIDs, " "), "keyLabels=false:nil "
	.. "keyLabelsFont=Arial Narrow:keyLabels keyLabelsSize=12:keyLabels keyLabelsOutline=SLUG:keyLabels")
local keyLabels = window.pages.input.sections.inputClickDown.settings.keyLabels
Equal("the switch shows an example", keyLabels.kind .. " " .. keyLabels.label .. ": " .. keyLabels.description,
	"Checkbox Short Key Labels: Shows Shift + Mouse Button 4 as SM4.")
AUI.can.keyLabels = nil
AUI.can.macroNames = true
window = Load(nil)
local hideMacroNames = window.pages.input.sections.inputClickDown.settings.hideMacroNames
Equal("macro names alone make the Action Bars card", hideMacroNames.kind .. " " .. hideMacroNames.label .. " "
	.. tostring(hideMacroNames.default), "Checkbox Hide Macro Names false")
AUI.can.macroNames = nil
local alertsPage = window.pages.alerts
local alertIDs = {}
for _, setting in ipairs(alertsPage.sections.alertsSound.settings) do
	alertIDs[#alertIDs + 1] = setting.id .. "=" .. tostring(setting.default)
end
Equal("Sound Alerts: one checkbox per group, each off", table.concat(alertIDs, " "),
	"queuePops=false readyChecks=false whispers=false partyInvites=false bossEmotes=false")
Equal("titled, as a choice card", alertsPage.sections.alertsSound.title .. " " .. alertsPage.sections.alertsSound.info.columns,
	"Sound Alerts 2")
Equal("under the Quality of Life header, before Notifications", alertsPage.info.under .. " " .. window.order[#window.order - 3],
	"qualityOfLifeHeader alerts")
Equal("its one footer, why it exists", alertsPage.sections.alertsSound.notes[1].text,
	"Also plays on the Master channel, so you hear them with sound effects off.")
Equal("no Group Finder card without the listing's APIs", alertsPage.sections.alertsGroupFinder, nil)
AUI.can.premadeJoined = true
window = Load(nil)
local groupFinder = window.pages.alerts.sections.alertsGroupFinder
Equal("the Group Finder card after Sound Alerts", window.pages.alerts.sections[2].title .. ": "
	.. groupFinder.settings[1].id .. "=" .. tostring(groupFinder.settings[1].default) .. " "
	.. groupFinder.settings[1].label .. tostring(groupFinder.settings[1].description),
	"Group Finder: premadeJoined=false Joined Group in Chatnil")
AUI.can.premadeJoined = nil
AUI.can.extraActionButton, AUI.can.helpTips, AUI.can.bossBanner, AUI.can.vaultOverlay = true, true, true, true
window = Load(nil)
Equal("Interface follows Alerts", table.concat(window.order, " "), "general #unitFramesHeader unitFramesAll unitFramePlayer unitFrameResources unitFrameTarget unitFrameTargetTarget #mapsHeader minimap #tooltipHeader "
	.. "tooltipGeneral tooltipUnits tooltipItems #qualityOfLifeHeader automation alerts notifications interface - profiles")
local interfacePage = window.pages.interface
local interfaceIDs = {}
for _, section in ipairs(interfacePage.sections) do
	for _, setting in ipairs(section.settings) do
		interfaceIDs[#interfaceIDs + 1] = section.title .. ":" .. setting.id .. "=" .. tostring(setting.default)
			.. (setting.description and "+" or "")
	end
end
Equal("two titled cards, everything off, lines only where justified", table.concat(interfaceIDs, " "),
	"Extra Action Button:clickThroughArt=false Extra Action Button:hideArt=false Hide:hideHelpTips=false+ "
	.. "Hide:hideBossBanner=false Hide:hideVaultOverlay=false+")
Equal("the extra action button as a choice card", interfacePage.sections.interfaceExtraActionButton.info.columns, 2)
Equal("under the Quality of Life header", interfacePage.info.under, "qualityOfLifeHeader")
AUI.can.vaultOverlay, AUI.can.extraActionButton = nil, nil
window = Load(nil)
Equal("Forever: no vault, and no extra action card without its frame", window.pages.interface.sections[1].id .. " "
	.. #window.pages.interface.sections.interfaceHide.settings, "interfaceHide 2")
AUI.can.helpTips, AUI.can.bossBanner = nil, nil
window = Load(nil)
Equal("no Interface page without any of them", window.pages.interface, nil)
AUI.can.releaseProtection = true
window = Load(nil)
Equal("Confirm Release Spirit alone keeps the page", window.pages.interface.sections[1].title .. ": "
	.. window.pages.interface.sections[1].settings[1].id, "Pop-ups: releaseProtection")
AUI.can.skipCountdown, AUI.can.confirmBind, AUI.can.clickThroughToasts = true, true, true
AUI.can.easyDestroy = true
DELETE_ITEM_CONFIRM_STRING = "DELETE"
window = Load(nil)
local popupIDs = {}
for _, setting in ipairs(window.pages.interface.sections.interfacePopups.settings) do
	popupIDs[#popupIDs + 1] = setting.id .. "=" .. tostring(setting.default) .. (setting.description and "+" or "")
		.. (setting.depends and ("<" .. setting.depends) or "")
end
Equal("the Pop-ups card alone, everything off", window.pages.interface.sections[1].title .. ": "
	.. table.concat(popupIDs, " "), "Pop-ups: skipCountdown=false+ skipKey=NONE<skipCountdown confirmBind=false "
	.. "easyDestroy=false+ toastClickThrough=false+ releaseProtection=false+")
Equal("Easy Item Destroy names the word", window.pages.interface.sections.interfacePopups.settings.easyDestroy
	.description, "No need to type \"DELETE\" to destroy an item.")
Equal("Confirm Release Spirit's label and line", window.pages.interface.sections.interfacePopups.settings
	.releaseProtection.label .. " / " .. window.pages.interface.sections.interfacePopups.settings.releaseProtection
	.description, "Confirm Release Spirit / Release Spirit stays disabled until you answer Yes.")
local skipKeys = {}
for _, option in ipairs(window.pages.interface.sections.interfacePopups.settings.skipKey.options) do
	skipKeys[#skipKeys + 1] = option.text
end
Equal("Hold to Skip's keys", table.concat(skipKeys, ","), "No Key,Shift,Ctrl,Alt")
AUI.can.skipCountdown, AUI.can.confirmBind, AUI.can.clickThroughToasts = nil, nil, nil
AUI.can.releaseProtection, AUI.can.easyDestroy = nil, nil
AUI.can.tradingPost = true
window = Load(nil)
local tradingPostCard = window.pages.interface.sections.interfaceTradingPost
Equal("Retail: the Trading Post card alone keeps the page", tradingPostCard.title .. ": "
	.. tradingPostCard.settings[1].label .. "=" .. tostring(tradingPostCard.settings[1].default) .. " / "
	.. tradingPostCard.settings[1].description,
	"Trading Post: Disable Combat Previews=false / Each item's preview starts without its combat animation.")
AUI.can.tradingPost = nil
AUI.can.screenText = true
window = Load(nil)
Equal("Screen Text follows Alerts", table.concat(window.order, " "), "general #unitFramesHeader unitFramesAll unitFramePlayer unitFrameResources unitFrameTarget unitFrameTargetTarget #mapsHeader minimap #tooltipHeader "
	.. "tooltipGeneral tooltipUnits tooltipItems #qualityOfLifeHeader automation alerts notifications screenText - profiles")
local screenTextPage = window.pages.screenText
Equal("under the Quality of Life header", screenTextPage.info.under, "qualityOfLifeHeader")
Equal("headed by the module's switch, off", screenTextPage.info.switch.path .. "=" .. tostring(
	screenTextPage.info.switch.default) .. " " .. screenTextPage.info.switch.label,
	"screenText.enabled=false Style Screen Text")
Equal("a sample of every line as its preview", type(screenTextPage.preview.refresh), "function")
local screenTextCard = screenTextPage.sections.screenTextLines
local screenTextIDs = {}
for _, setting in ipairs(screenTextCard.settings) do
	if setting.kind == "Details" then
		screenTextIDs[#screenTextIDs + 1] = setting.id .. ":" .. setting.label
	end
	Equal(setting.id .. " has no second line", setting.description, nil)
	if setting.path then
		local field = AUI.Schema:Field(setting.path)
		Equal(setting.id .. " names a setting", field ~= nil, true)
		Equal(setting.id .. " follows All Text, or is All Text", setting.inherits and setting.inherits.path or "shared",
			field.shared or "shared")
	end
end
Equal("one titled card: All Text, then each line", screenTextCard.title .. ": " .. table.concat(screenTextIDs, " "),
	"Text: allText:All Text messagesText:Errors and Objectives zoneText:Zone subZoneText:Subzone pvpText:PvP Status")
Equal("All Text can be reset", screenTextCard.settings.allText_size.resettable, true)
Equal("a line's size follows All Text", screenTextCard.settings.zoneText_size.inherits.from, "All Text")
Equal("sizes are percentages", screenTextCard.settings.allText_size.format .. " "
	.. screenTextCard.settings.allText_size.min .. "-" .. screenTextCard.settings.allText_size.max, "percent 50-200")
Equal("Slug by default", screenTextCard.settings.allText_outline.default, "SLUG")
-- The sample, drawn against font strings that measure 10 units per character and their size in height.
local function Color(r, g, b)
	return { GetRGB = function()
		return r, g, b
	end }
end
RED_FONT_COLOR, YELLOW_FONT_COLOR = Color(1, 0.1, 0.1), Color(1, 1, 0)
SANCTUARY_TERRITORY, ERR_OUT_OF_RANGE, ERR_QUEST_UNKNOWN_COMPLETE = "(Sanctuary)", "Out of range.", "Objective Complete."
GetZoneText = function()
	return "Silvermoon City"
end
GetSubZoneText = function()
	return ""
end
ErrorFont, ZoneTextFont, SubZoneTextFont, PVPInfoTextFont = {}, {}, {}, {}
for font, size in pairs({ [ErrorFont] = 16, [ZoneTextFont] = 32, [SubZoneTextFont] = 26, [PVPInfoTextFont] = 20 }) do
	font.GetFont = function()
		return "Fonts\\FRIZQT__.TTF", size, ""
	end
end
local sampleCanvas = CreateFrame("Frame", nil, UIParent)
hooksecurefunc(getmetatable(sampleCanvas:CreateFontString()), "SetText", function(self)
	self.stringWidth, self.stringHeight = #self.text * 10, self.font[2]
end)
local sampleParts = {}
local samplePreview = { Part = function(_, region, target, options)
	sampleParts[#sampleParts + 1] = region.text .. ">" .. target .. (options.text and "" or "!")
end }
screenTextPage.preview.create(sampleCanvas)
local sampleWidth, sampleHeight = screenTextPage.preview.refresh(sampleCanvas, nil, samplePreview)
Equal("the sample's lines find their rows", table.concat(sampleParts, " | "), "Silvermoon City>zoneText | "
	.. "Subzone>subZoneText | (Sanctuary)>pvpText | Out of range.>messagesText | Objective Complete.>messagesText")
Equal("the sample's size, the zone lines beside the messages", sampleWidth .. "x" .. sampleHeight, "380x78")
AUI.can.screenText = nil
window = Load(nil)
Equal("no Screen Text page without its frames", window.pages.screenText, nil)
AUI.can.cursorRing, AUI.can.castSwipe = true, true
window = Load(nil)
Equal("Cursor follows Alerts", table.concat(window.order, " "), "general #unitFramesHeader unitFramesAll unitFramePlayer unitFrameResources unitFrameTarget unitFrameTargetTarget #mapsHeader minimap #tooltipHeader "
	.. "tooltipGeneral tooltipUnits tooltipItems #qualityOfLifeHeader automation alerts notifications cursor - profiles")
local cursorPage = window.pages.cursor
Equal("under the Quality of Life header, with its icon", cursorPage.info.under .. " "
	.. tostring(cursorPage.info.icon == AUI.Media.sidebar.cursor), "qualityOfLifeHeader true")
Equal("headed by the module's switch, off", cursorPage.info.switch.path .. "=" .. tostring(
	cursorPage.info.switch.default) .. " " .. cursorPage.info.switch.label, "cursor.enabled=false Show Cursor Ring")
local cursorCards = {}
for _, section in ipairs(cursorPage.sections) do
	local ids = {}
	for _, setting in ipairs(section.settings) do
		ids[#ids + 1] = setting.id
		Equal(setting.id .. " has no second line", setting.description, nil)
		Equal(setting.id .. " names a setting", AUI.Schema:Field(setting.path) ~= nil, true)
	end
	cursorCards[#cursorCards + 1] = section.title .. ": " .. table.concat(ids, " ")
end
Equal("three titled cards", table.concat(cursorCards, " | "), "Ring: size thickness color opacity dot | "
	.. "Swipes: gcd casts | Visibility: show hideTurning")
Equal("Class Color beside the swatch", cursorPage.sections.cursorRing.settings.color.classColor.label .. " "
	.. cursorPage.sections.cursorRing.settings.color.classColor.path, "Class Color cursor.classColor")
local function OptionTexts(setting)
	local texts = {}
	for index, option in ipairs(setting.options) do
		texts[index] = option.text
	end

	return table.concat(texts, ",")
end
Equal("the thicknesses", OptionTexts(cursorPage.sections.cursorRing.settings.thickness), "Thin,Normal,Thick")
Equal("when it shows", OptionTexts(cursorPage.sections.cursorVisibility.settings.show), "Always,In Combat,In Instances")
Equal("opacity as a percentage", cursorPage.sections.cursorRing.settings.opacity.format .. " "
	.. cursorPage.sections.cursorRing.settings.opacity.min, "percent 10")
Equal("three preview states", table.concat(cursorPage.preview.states(), ","), "Idle,Global Cooldown,Casting")
AUI.can.castSwipe = nil
window = Load(nil)
Equal("without cast durations: no Casts, no Casting state", tostring(
	window.pages.cursor.sections.cursorSwipes.settings.casts) .. " " .. #window.pages.cursor.preview.states(), "nil 2")
AUI.can.cursorRing = nil
window = Load(nil)
Equal("no Cursor page without the cursor ring", window.pages.cursor, nil)
AUI.can.castBar, AUI.can.castTarget, AUI.can.empoweredCasts = true, true, true
window = Load(nil)
Equal("Cast Bar under Unit Frames, after General", table.concat(window.order, " "), "general #unitFramesHeader "
	.. "unitFramesAll unitFramePlayer unitFrameResources castBar unitFrameTarget unitFrameTargetTarget #mapsHeader minimap #tooltipHeader tooltipGeneral tooltipUnits tooltipItems #qualityOfLifeHeader "
	.. "automation alerts notifications - profiles")
do
	local castBarPage = window.pages.castBar
	Equal("its title, under the Unit Frames header", castBarPage.info.title .. " " .. castBarPage.info.under,
		"Cast Bar unitFramesHeader")
	Equal("with its icon, tinted", tostring(castBarPage.info.icon == AUI.Media.sidebar.castBar) .. " "
		.. tostring(castBarPage.info.iconTint), "true true")
	Equal("headed by the module's switch, off", castBarPage.info.switch.path .. "=" .. tostring(
		castBarPage.info.switch.default) .. " " .. castBarPage.info.switch.label, "castBar.enabled=false Show Cast Bar")
	local castBarCards = {}
	for _, section in ipairs(castBarPage.sections) do
		local ids = {}
		for _, setting in ipairs(section.settings) do
			ids[#ids + 1] = setting.id
			Equal(setting.id .. " names a setting", AUI.Schema:Field(setting.path) ~= nil, true)
		end
		castBarCards[#castBarCards + 1] = section.title .. ": " .. table.concat(ids, " ")
	end
	Equal("its cards", table.concat(castBarCards, " | "), "Bar: width height texture color gradient gradientColor "
		.. "gradientDirection notInterruptible background borderStyle border showShadow shadowSize shadowColor spark reverse smooth alwaysShow strata | "
		.. "Icon: icon iconSide | Text: font outline shadow | Spell Name: nameEnabled nameSize nameColor nameX nameY "
		.. "nameLength | Time: timeEnabled timeFormat timeSize timeColor timeX timeY | Cast Target: targetEnabled "
		.. "targetColor targetSize targetX targetY | Feedback: feedback interrupted holdTime fade | Latency: latency latencyColor "
		.. "latencyText | Pushback: pushback pushbackColor | Channel Ticks: ticks tickColor lastTick lastTickColor | "
		.. "Empowered Casts: empowerColors stageLabel stage1 stage2 stage3 stage4")
	local feedbackCard = castBarPage.sections.castBarFeedback.settings
	Equal("Interrupted's color and hold follow its switch", feedbackCard.interrupted.depends .. " "
		.. feedbackCard.holdTime.depends .. " " .. tostring(feedbackCard.fade.depends), "feedback feedback nil")
	Equal("Empowered Casts as a choice card", castBarPage.sections.castBarEmpowered.info.columns, 2)
	Equal("a preview of five states", #castBarPage.preview.states, 5)
end
AUI.can.castTarget, AUI.can.empoweredCasts = nil, nil
window = Load(nil)
Equal("no Cast Target card without the client's target names", window.pages.castBar.sections.castBarTarget, nil)
Equal("no Empowered Casts card or state where the client has none", tostring(
	window.pages.castBar.sections.castBarEmpowered) .. " " .. table.concat(window.pages.castBar.preview.states, ","),
	"nil Casting,Channeling,Not Interruptible,Interrupted")
AUI.can.castBar = nil
window = Load(nil)
Equal("no Cast Bar page without the client's timers", tostring(window.pages.castBar) .. " "
	.. tostring(window.order[2]), "nil #unitFramesHeader")
local function NoticeCards(page)
	local cards = {}
	for _, section in ipairs(page.sections) do
		local ids = {}
		for _, setting in ipairs(section.settings) do
			if not setting.details then
				ids[#ids + 1] = setting.id .. (setting.description and "+" or "")
			end
		end
		cards[#cards + 1] = section.title .. ": " .. table.concat(ids, " ")
	end

	return table.concat(cards, " | ")
end
window = Load(nil)
local notificationsPage = window.pages.notifications
Equal("Notifications follows Alerts, with its icon and no switch", notificationsPage.info.under .. " "
	.. tostring(notificationsPage.info.icon == AUI.Media.sidebar.notifications) .. " "
	.. tostring(notificationsPage.info.switch), "qualityOfLifeHeader true nil")
Equal("without the clients' extras: Text and Combat", NoticeCards(notificationsPage),
	"Text: font size outline | Combat: enter enterText leave leaveText duration")
for _, flag in ipairs({ "potionNotice", "petNotices", "petHealthNotice", "talentNotice", "legacyNotice", "durabilityNotice",
	"lowHealthNotice", "trackingNotice" }) do
	AUI.can[flag] = true
end
window = Load(nil)
notificationsPage = window.pages.notifications
AUI.can.flightPointNotice = true
window = Load(nil)
notificationsPage = window.pages.notifications
Equal("Forever's Flight Points after Tracking", NoticeCards(notificationsPage):match("tracking%+ .*$"),
	"tracking+ trackingText flightPoint+ flightPointText")
AUI.can.campNearbyNotice = true
window = Load(nil)
notificationsPage = window.pages.notifications
Equal("Forever's Camp Nearby last, its mark in minutes",
	tostring(NoticeCards(notificationsPage):match("flightPoint%+ .*$"))
	.. " " .. notificationsPage.sections.notificationsCharacter.settings.campNearbyText_under.default,
	"flightPoint+ flightPointText campNearby+ campNearbyText 2")
AUI.can.campNearbyNotice = nil
AUI.can.flightPointNotice = nil
window = Load(nil)
notificationsPage = window.pages.notifications
Equal("every card, a line only for a constraint", NoticeCards(notificationsPage),
	"Text: font size outline | Combat: enter enterText leave leaveText lowHealth lowHealthText potion potionText "
	.. "duration | Pet: petMissing+ petMissingText petPassive+ petPassiveText petHealth+ petHealthText | "
	.. "Character: talents+ talentsText legacyPoints+ legacyPointsText durability+ durabilityText tracking+ trackingText")
local combatCard, characterCard = notificationsPage.sections.notificationsCombat, notificationsPage.sections.notificationsCharacter
Equal("Low Health's mark, 35% by default", combatCard.settings.lowHealthText_below.min .. "-"
	.. combatCard.settings.lowHealthText_below.max .. " " .. combatCard.settings.lowHealthText_below.default, "5-90 35")
local remind = characterCard.settings.trackingText_remind
local remindKeys = {}
for index, option in ipairs(remind.options) do
	remindKeys[index] = option.value
end
Equal("Tracking: outside instances, Remind About listing the character's trackings, each on", characterCard.settings
	.tracking.description .. " " .. tostring(remind.multiple) .. " " .. remind.path .. " " .. remind.details .. " "
	.. table.concat(remindKeys, ",") .. " " .. tostring(remind.default.beasts), "Outside instances. true "
	.. "notifications.tracking.remind trackingText beasts,humanoids,undead,hidden,elementals,demons,giants,dragonkin,"
	.. "herbs,minerals true")
local petCard = notificationsPage.sections.notificationsPet
Equal("the pet lines", petCard.settings.petMissing.description, "In combat or in instances.")
Equal("a notice's Text row follows its checkbox and holds its text and color", petCard.settings.petHealthText.depends
	.. " " .. petCard.settings.petHealth_text.details .. " " .. petCard.settings.petHealth_color.details .. " "
	.. tostring(petCard.settings.petHealth_text.allowEmpty), "petHealth petHealthText petHealthText true")
Equal("Pet Low Health's mark, in its Text row", petCard.settings.petHealthText_below.label .. " "
	.. petCard.settings.petHealthText_below.min .. "-" .. petCard.settings.petHealthText_below.max .. " "
	.. petCard.settings.petHealthText_below.format, "Show Below 5-90 percent")
Equal("the Text row reads the notice's text", petCard.settings.petHealthText.summary(), "Pet Low Health")
Equal("Low Durability's mark", notificationsPage.sections.notificationsCharacter.settings.durabilityText_below.min, 10)
for _, flag in ipairs({ "potionNotice", "petNotices", "petHealthNotice", "talentNotice", "legacyNotice", "durabilityNotice",
	"lowHealthNotice", "trackingNotice" }) do
	AUI.can[flag] = nil
end
local function MarkerCards(page)
	local cards = {}
	for _, section in ipairs(page.sections) do
		local ids = {}
		for _, setting in ipairs(section.settings) do
			ids[#ids + 1] = setting.id .. (setting.description and "+" or "")
		end
		cards[#cards + 1] = section.title .. ": " .. table.concat(ids, " ")
	end

	return table.concat(cards, " | ")
end
AUI.can.raidMarkers, AUI.can.worldMarkers = true, true
window = Load(nil)
local markersPage = window.pages.raidMarkers
Equal("Raid Markers follows Notifications", table.concat(window.order, " "), "general #unitFramesHeader unitFramesAll unitFramePlayer unitFrameResources unitFrameTarget unitFrameTargetTarget #mapsHeader minimap "
	.. "#tooltipHeader tooltipGeneral tooltipUnits tooltipItems #qualityOfLifeHeader automation alerts notifications "
	.. "raidMarkers - profiles")
Equal("with its icon, a preview and no switch", markersPage.info.under .. " "
	.. tostring(markersPage.info.icon == AUI.Media.sidebar.raidMarkers) .. " " .. tostring(markersPage.preview ~= nil)
	.. " " .. tostring(markersPage.info.switch), "qualityOfLifeHeader true true nil")
Equal("every card titled, a line only where the keys are bound", MarkerCards(markersPage),
	"Bar: markersEnabled markersVisibility markersMouseover markersTooltips markersFeedback | "
	.. "Buttons: markersReadyCheck markersCountdown markersSeconds | "
	.. "Layout: markersOrientation markersSize markersSpacing | "
	.. "Border: markersBorderStyle markersBorderColor markersBorderThickness markersShowShadow markersShadowSize markersShadowColor | "
	.. "World Marker Cycle: markersKeys+ markersCycleOrder")
local barCard = markersPage.sections.markersBar
Equal("the bar's switch, off; its settings follow it", barCard.settings.markersEnabled.kind .. " "
	.. tostring(barCard.settings.markersEnabled.default) .. " " .. barCard.settings.markersFeedback.depends .. " "
	.. markersPage.sections.markersButtons.settings.markersSeconds.depends, "Toggle false markersEnabled markersCountdown")
local function BarCards()
	local shown = {}

	for _, id in ipairs({ "markersButtons", "markersLayout", "markersBorder", "markersCycle" }) do
		local show = markersPage.sections[id].info.show
		shown[#shown + 1] = tostring(show == nil or show() == true)
	end

	return table.concat(shown, " ")
end
Equal("the bar off: its cards hidden, the cycle kept", BarCards(), "false false false true")
Profile:Set("markers.enabled", true)
Equal("the bar on: its cards shown", BarCards(), "true true true true")
Profile:Set("markers.enabled", false)
Equal("the bar's hidden cards are found through Show Bar",
	tostring(barCard.settings.markersEnabled.keywords:find("Button Size", 1, true) ~= nil), "true")
local feedback = barCard.settings.markersFeedback
Equal("Button Feedback: several choices, each at its own path, Highlight Border opted into", tostring(feedback.multiple)
	.. " " .. feedback.path .. " " .. #feedback.options .. " " .. tostring(feedback.default.highlight) .. " "
	.. tostring(feedback.default.grow) .. " " .. tostring(feedback.default.press), "true markers.feedback 3 false true true")
local markerStyles = {}
for index, option in ipairs(markersPage.sections.markersBorder.settings.markersBorderStyle.options) do
	markerStyles[index] = option.value
end
Equal("the bar's border styles leave out Metal", table.concat(markerStyles, " "), "FOREVER_MINIMAL FOREVER SLATE THIN_LINE NONE")
local cycleCard = markersPage.sections.markersCycle
local cycleOrder = cycleCard.settings.markersCycleOrder
Equal("the cycle works without the bar", tostring(cycleOrder.depends) .. " "
	.. tostring(cycleCard.settings.markersKeys.depends), "nil nil")
Equal("its order: eight markers with their icons, each on", #cycleOrder.items() .. " " .. cycleOrder.items()[1].text
	.. " " .. table.concat(cycleOrder.default, ",", 1, 2) .. " " .. tostring(cycleOrder.enabled.default.SKULL) .. " "
	.. cycleOrder.enabled.path,
	"8 |TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:16|t Star STAR,CIRCLE true markers.cycle.show")
AUI.can.worldMarkers = nil
window = Load(nil)
Equal("without world markers: no cycle card", tostring(window.pages.raidMarkers.sections.markersCycle), "nil")
AUI.can.raidMarkers, AUI.can.worldMarkers = nil, true
window = Load(nil)
Equal("without the bar: the cycle card alone, no preview", MarkerCards(window.pages.raidMarkers) .. " "
	.. tostring(window.pages.raidMarkers.preview), "World Marker Cycle: markersKeys+ markersCycleOrder nil")
AUI.can.worldMarkers = nil
window = Load(nil)
Equal("no Raid Markers page without either", window.pages.raidMarkers, nil)
Equal("Settings:Window reuses the window", Settings:Window(), window)
Equal("the store is the active config", declaration.store(), Profile.config)
Equal("account settings are the store's", declaration.account(), AeonUIDB.global)
Equal("write saves through the owner", (declaration.write("fixture.width", 300)), true)
Equal("the value is saved", Profile:Get("fixture.width"), 300)
local ok, reason = declaration.write("fixture.width", 1)
Equal("write passes a refusal back", ok, false)
Equal("with its reason", type(reason), "string")
Equal("a setting's default", Settings:Default("fixture.width"), 270)
Equal("no default for an unknown path", Settings:Default("fixture.nothing"), nil)
local before = window.refreshed
Profile:Create("Hidden")
Equal("a profile change leaves a closed window alone", window.refreshed, before)
window.shown = true
Profile:Create("Refresh")
Equal("a profile change redraws an open window", window.refreshed > before, true)
window.shown = false

-- Minimap page --------------------------------------------------------------------------------------------------

local minimapPage = window.pages.minimap
local minimapSections = minimapPage.sections
local Media = AUI.Media
Equal("the Minimap sits under the Maps header", minimapPage.info.under, "mapsHeader")
Equal("with its icon", minimapPage.info.icon, Media.sidebar.minimap)
Equal("tinted as its title", minimapPage.info.iconTint, true)
Equal("it carries the module's switch", minimapPage.info.switch.path, "minimap.enabled")
Equal("which defaults off", minimapPage.info.switch.default, false)
Equal("the layout editor is its preview", type(minimapPage.preview.refresh), "function")
local minimapIDs = {}
for index, section in ipairs(minimapSections) do
	minimapIDs[index] = section.id
end
Equal("the map's cards, then each element's", table.concat(minimapIDs, " "),
	"map fade zoom border rows zone difficulty clock mail tracking coordinates calendar compartment")
Equal("the elements' cards are headed once", minimapSections.zone.title ~= nil and minimapSections.difficulty.title,
	nil)
local outlineChoices = {}
for index, option in ipairs(minimapSections.difficulty.settings.difficultyText_outline.options) do
	outlineChoices[index] = option.value
end
Equal("every outline the library offers is a valid choice", table.concat(outlineChoices, " "),
	table.concat(AUI.Schema.choices.fontOutline, " "))
Equal("icon size follows day and night", minimapSections.clock.settings.iconSize.depends, "dayNight")
Equal("the rows' text opens from its row", minimapSections.rows.settings.rowsText_size.details, "rowsText")
Equal("which reads the rows' text", minimapSections.rows.settings.rowsText_size.path, "minimap.text.size")
Equal("and sums it up", minimapSections.rows.settings.rowsText.summary(),
	("%s, %d"):format(Profile:Get("minimap.text.font"), Profile:Get("minimap.text.size")))
Equal("the zone offers no text color", minimapSections.zone.settings.zoneText_color, nil)
Equal("the clock does", minimapSections.clock.settings.clockText_color.inherits.path, "minimap.text.color")
Equal("an element's text follows its switch", minimapSections.clock.settings.clockText.depends, "clock")
local tiers = 0
for _, setting in ipairs(minimapSections.difficulty.settings) do
	tiers = tiers + (setting.details == "difficultyColors" and 1 or 0)
end
Equal("a color for each difficulty tier", tiers, 5)
Equal("the mail's card has no footer", #minimapSections.mail.notes, 0)

for _, section in ipairs(minimapSections) do
	local key = section.id
	local element = AUI.MinimapElements.byKey[key]

	if element then
		local switch = section.settings[1]

		Equal(key .. " is headed by its switch", switch.kind, "Toggle")
		Equal(key .. " switch is the element's", switch.path, AUI.MinimapElements:EnabledPath(key))
		Equal(key .. " switch defaults on", switch.default, true)

		for index = 2, #section.settings do
			local setting = section.settings[index]

			Equal(setting.id .. " follows something in its card", setting.depends ~= nil or setting.details ~= nil, true)
		end
	end

	for _, setting in ipairs(section.settings) do
		if setting.path then
			Equal(setting.id .. " names a setting", AUI.Schema:Field(setting.path) ~= nil, true)
			local field = AUI.Schema:Field(setting.path)
			local source = field.shared and AUI.Schema:Field(field.shared) or field

			Equal(setting.id .. " carries its default", setting.default == nil, source.default == nil)
			Equal(setting.id .. " follows what its field follows", setting.inherits and setting.inherits.path,
				field.shared)
		end
	end
end

local fade = minimapSections.fade.settings
Equal("mouseover opacity follows its fade", fade.fadeMouseoverOpacity.depends, "fadeMouseover")
Equal("combat opacity follows its fade", fade.fadeCombatOpacity.depends, "fadeCombat")
Equal("row height is on the page", minimapSections.rows.settings.rowHeight.path, "minimap.rows.height")
Equal("precision is a plain count of decimal places", minimapSections.coordinates.settings.precision.format, nil)

local borderSection = minimapSections.border
Equal("every border style is offered", #borderSection.settings.borderStyle.options, #AUI.Border.STYLES)
local borderSettings = borderSection.settings
Equal("border color is free with Metal", borderSettings.borderColor.blocked(), nil)
Equal("thickness is free with Metal", borderSettings.borderThickness.blocked(), nil)
Equal("the shadow is off by default", borderSettings.showShadow.default, false)
Equal("shadow size follows Show Shadow", borderSettings.shadowSize.depends, "showShadow")
Equal("shadow color follows Show Shadow", borderSettings.shadowColor.depends, "showShadow")
Profile:Set("minimap.border.style", "NONE")
Equal("border color needs a style", type(borderSettings.borderColor.blocked()), "string")
Equal("thickness needs an art style", type(borderSettings.borderThickness.blocked()), "string")
Profile:Set("minimap.border.style", "FOREVER")
Equal("Forever keeps its own colors", type(borderSettings.borderColor.blocked()), "string")
Equal("Forever takes a thickness", borderSettings.borderThickness.blocked(), nil)
Profile:Set("minimap.border.style", "FOREVER_MINIMAL")
Equal("Forever Minimal takes a color", borderSettings.borderColor.blocked(), nil)
Profile:Set("minimap.border.style", "METAL")
local resetSlider = minimapSections.zoom.settings.zoomReset
Equal("a zero reset reads Never", resetSlider.format(0), "Never")
Equal("a reset reads in seconds", resetSlider.format(15), "15 s")

-- Tooltip pages -------------------------------------------------------------------------------------------------

local TooltipOptions = AUI.TooltipOptions
local TOOLTIP_SWITCH = "tooltipGeneral/enabled"

for id in pairs(AUI.SettingsTooltip.pageIDs) do
	local page = window.pages[id]

	Equal(id .. " sits under the Tooltip header", page.info.under, "tooltipHeader")
	Equal(id .. " has its icon", page.info.icon, Media.sidebar[id])
	Equal(id .. " carries the switch only on General", page.info.switch ~= nil, id == "tooltipGeneral")

	for _, section in ipairs(page.sections) do
		for _, setting in ipairs(section.settings) do
			if setting.path then
				Equal(setting.id .. " names a setting", AUI.Schema:Field(setting.path) ~= nil, true)
				Equal(setting.id .. " carries its default", setting.default, AUI.Schema:Field(setting.path).default)
			else
				Equal(setting.id .. " reads and writes its own value", type(setting.get) == "function"
					and type(setting.set) == "function", true)
			end

			if id ~= "tooltipGeneral" then
				local parent = setting

				while parent and parent.depends and parent.depends ~= TOOLTIP_SWITCH do
					local depends = parent.depends

					parent = nil

					for _, other in ipairs(page.sections) do
						parent = parent or other.settings[depends]
					end
				end

				Equal(setting.id .. " follows the module's switch", parent and parent.depends, TOOLTIP_SWITCH)
			end
		end
	end
end

local general = window.pages.tooltipGeneral
Equal("the switch is the module's", general.info.switch.path, TooltipOptions.ENABLED_PATH)
Equal("which defaults on", general.info.switch.default, true)
Equal("and is named for the tooltip", general.info.switch.label, "Tooltip")
local function TooltipPagesShown()
	local units, items = window.pages.tooltipUnits.info.show, window.pages.tooltipItems.info.show

	return tostring(units()) .. " " .. tostring(items())
end
Equal("Units and Items show while the module is on", TooltipPagesShown(), "true true")
Profile:Set(TooltipOptions.ENABLED_PATH, false)
Equal("and leave the sidebar while it is off", TooltipPagesShown(), "false false")
Profile:Set(TooltipOptions.ENABLED_PATH, true)
Equal("their cards are found through the switch", tostring(general.info.switch.keywords:find("Extra Lines", 1, true) ~= nil)
	.. " " .. tostring(general.info.switch.keywords:find("ID Lines", 1, true) ~= nil), "true true")
local tooltipBar = general.sections.tooltipHealthBar.settings
Equal("every bar style is offered", #tooltipBar.barStyle.options, #TooltipOptions.BAR_STYLES)
Equal("one height for both styles", tooltipBar.barHeight.path, TooltipOptions.BAR_HEIGHT_PATH)
Equal("no second height", tooltipBar.stripHeight, nil)
local tooltipFont = general.sections.tooltipFont.settings
Equal("the font follows Custom Font", tooltipFont.fontFace.depends, "customFont")
Equal("the scale stands on its own", tooltipFont.fontScale.depends, nil)
Equal("the bar's style follows Show Health Bar", tooltipBar.barStyle.depends, "showHealthBar")
Equal("so does its height", tooltipBar.barHeight.depends, "showHealthBar")
local unitRoles = window.pages.tooltipUnits.sections.tooltipUnitRoles
Equal("the Role Icons card follows Specialization", unitRoles.settings.roleIcons.depends, "showSpecialization")
Equal("a style for each, the client's first", unitRoles.settings.roleIcons.options[1].value .. " "
	.. #unitRoles.settings.roleIcons.options, "DEFAULT 6")
Equal("each style shows its three icons", select(2, unitRoles.settings.roleIcons.options[6].text:gsub("|T", "")), 3)
local specializations = AUI.can.specializations
AUI.can.specializations = nil
Equal("no Role Icons card without specializations", unitRoles.info.show(), false)
AUI.can.specializations = true
Equal("the Role Icons card with them", unitRoles.info.show(), true)
AUI.can.specializations = specializations
local unitAdded = window.pages.tooltipUnits.sections.tooltipUnitAdded.settings
local mythicPlus, auraCasterNames = AUI.can.mythicPlus, AUI.can.auraCasterNames
AUI.can.mythicPlus, AUI.can.auraCasterNames = nil, nil
Equal("the rating is offered only where players have one", unitAdded.showRating.show(), false)
Equal("the caster names only where the client has them", unitAdded.auraCasters.show(), false)
AUI.can.mythicPlus, AUI.can.auraCasterNames = true, true
Equal("the rating on Retail", unitAdded.showRating.show(), true)
Equal("the caster names where the client has them", unitAdded.auraCasters.show(), true)
AUI.can.mythicPlus, AUI.can.auraCasterNames = mythicPlus, auraCasterNames
Equal("the Target line is offered everywhere", unitAdded.showTarget.show, nil)
Equal("titles are hidden by default", window.pages.tooltipUnits.sections.tooltipUnitLines.settings.showTitles.default,
	false)
local visibility = general.sections.tooltipVisibility.settings
local place = general.sections.tooltipPlace.settings
Equal("every show mode is offered", #visibility.showMode.options, #TooltipOptions.SHOW_MODES)
Equal("tooltips show always by default", visibility.showMode.default, "ALWAYS")
Equal("the show key needs a mode that hides", visibility.peekKey.blocked() ~= nil, true)
Equal("Action Bar Tooltips Here is the game's, not the profile's", place.enhancedTooltips.path, nil)
Equal("and is no longer a visibility setting", visibility.enhancedTooltips, nil)
Equal("the cursor anchor starts off", place.anchorCursor.default, false)
Equal("its place follows it", place.cursorPoint.depends, "anchorCursor")
Equal("so do its offsets", place.cursorX.depends .. " " .. place.cursorY.depends, "anchorCursor anchorCursor")
Equal("every place around the cursor is offered", #place.cursorPoint.options, #TooltipOptions.CURSOR_POINTS)
Equal("growth is free while the tooltip has a place", place.growth.blocked(), nil)
local items = window.pages.tooltipItems
local detailIDs = items.sections.tooltipDetailIDs.settings
Equal("the Items page has the Details preview", items.preview ~= nil, true)
Equal("the Units page has the samples' preview", window.pages.tooltipUnits.preview ~= nil, true)
Equal("every modifier is offered", #detailIDs.idModifier.options, #TooltipOptions.MODIFIERS)
Equal("the modifier has a card of its own", #items.sections.tooltipDetailIDs.settings, 1)
local idLines = items.sections.tooltipDetailIDLines.settings
Equal("one checkbox per ID line", #idLines, #TooltipOptions.ID_KEYS)
Equal("ID lines default on", idLines.showSpellID.default, true)
Equal("an ID line's scope is in its tooltip", idLines.showItemID.tooltip, "Items and toys.")
Equal("with no modifier", detailIDs.idModifier.default, "NONE")
local expansions = AUI.can.expansions
AUI.can.expansions = nil
Equal("the expansion is offered only where items have one",
	items.sections.tooltipDetailLines.settings.showExpansion.show(), false)
AUI.can.expansions = expansions
local auctionPrice = items.sections.tooltipDetailLines.settings.showAuctionPrice
Equal("Auction Prices after Max Stack, on by default", auctionPrice.label .. " " .. auctionPrice.path .. " "
	.. tostring(auctionPrice.default) .. " " .. items.sections.tooltipDetailLines.settings[4].id,
	"Auction Prices tooltip.details.auctionPrice true showAuctionPrice")
Equal("without an auction addon, its tooltip names them", auctionPrice.tooltip,
	"Auctionator, TSM or Oribos Exchange provides auction prices.")

-- Choice cards ---------------------------------------------------------------------------------------------------

-- The library draws a section asking for two columns one to a line unless every row is a checkbox or color swatch with
-- no second line; the pages must keep to that.
local function ChoiceCards(page)
	local cards = {}

	for _, section in ipairs(page.sections) do
		if section.info and section.info.columns == 2 then
			cards[#cards + 1] = section.id
			Equal(section.id .. " has two or more choices", #section.settings >= 2, true)

			for _, setting in ipairs(section.settings) do
				Equal(setting.id .. " is a checkbox or swatch", setting.kind == "Checkbox" or setting.kind == "Color", true)
				Equal(setting.id .. " has no second line", setting.description, nil)
			end
		end
	end

	return table.concat(cards, " ")
end

Equal("the Units page's choice cards", ChoiceCards(window.pages.tooltipUnits), "tooltipUnitLines tooltipUnitAdded")
Equal("the Items page's", ChoiceCards(window.pages.tooltipItems), "tooltipDetailLines tooltipDetailIDLines")
Equal("a unit line says what it adds in its tooltip",
	type(window.pages.tooltipUnits.sections.tooltipUnitLines.settings.colorLevels.tooltip), "string")
Equal("the layout editor's stage is as tall as the diagram", window.pages.minimap.preview.height,
	AUI.MinimapEditor:Height())
Equal("which is its margins, four rows and the map", AUI.MinimapEditor:Height(), 180)

-- Edit mode ----------------------------------------------------------------------------------------------------

AUI.EditTargets.registration = nil
AUI.EditTargets:Register()
local placement = placements.AeonUI
Equal("edit mode is registered", placement ~= nil, true)
Equal("no target while the module is off this session", #placement.declaration.targets(), 0)
AUI.Minimap.active, AUI.Minimap.holder = true, {}
local target = placement.declaration.targets()[1]
Equal("the minimap is a target", target and target.key, "minimap")
Equal("it moves the module's frame", target.frame, AUI.Minimap.holder)
Equal("it starts at the default place", target.default, AUI.Minimap.DEFAULT_POSITION)
Equal("Element Options lands on its page", target.settings.page, "minimap")
Equal("on the Map card, which offers Edit Position", target.settings.section, "map")
Equal("no stored position at first", placement.declaration.get("minimap"), nil)
placement.declaration.set("minimap", { point = "TOPLEFT", x = 12, y = -30 })
Equal("a moved position is saved in the profile", Profile:Get("minimap.position").point, "TOPLEFT")
Equal("and read back", placement.declaration.get("minimap").x, 12)
placement.declaration.set("minimap", { point = "NOWHERE", x = 0, y = 0 })
Equal("a malformed position is refused", Profile:Get("minimap.position").point, "TOPLEFT")
Equal("an unknown key reads nothing", placement.declaration.get("other"), nil)
AUI.Minimap.active, AUI.Minimap.holder = false, nil
AUI.CastBar.frame = {}
Equal("no Cast Bar target while it is off", #placement.declaration.targets(), 0)
Profile:Set("castBar.enabled", true)
AUI.can.castBar = true
do
	local castBarTarget = placement.declaration.targets()[1]
	Equal("the cast bar is a target while it is on", castBarTarget and castBarTarget.key, "castBar")
	Equal("it moves the bar", castBarTarget.frame, AUI.CastBar.frame)
	Equal("from its default place", castBarTarget.default, AUI.CastBarOptions.DEFAULT_POSITION)
	Equal("with a sample", type(castBarTarget.sample), "function")
	Equal("Element Options lands on its Bar card", castBarTarget.settings.page .. " " .. castBarTarget.settings.section, "castBar castBarBar")
end
placement.declaration.set("castBar", { point = "BOTTOM", x = 0, y = 180 })
Equal("its place is saved in the profile", Profile:Get("castBar.position").y, 180)
Profile:Set("castBar.enabled", false)
AUI.can.castBar, AUI.CastBar.frame = nil, nil

-- Profiles adapter --------------------------------------------------------------------------------------------

Load(nil)
local adapter = Settings:Window().pages.profiles.adapter
Equal("list names the default profile", adapter.List()[1], "Default")
Equal("active is the default", adapter.Active(), "Default")
Equal("new", (adapter.New("Raid")), true)
Equal("new activates", adapter.Active(), "Raid")
Equal("a refused name passes the reason", select(2, adapter.New("raid")) ~= nil, true)
Equal("copy", (adapter.Copy("Raid Copy")), true)
Equal("copy activates", adapter.Active(), "Raid Copy")
Equal("rename", (adapter.Rename("Raid Two")), true)
Equal("rename is kept", Profile:Name(Profile.activeID), "Raid Two")
Equal("switch by name", (adapter.Switch("Raid")), true)
Equal("switch selects the ID", Profile.activeID, Profile:Find("Raid"))
Equal("switch to a missing name is refused", (adapter.Switch("Nobody")), false)
Equal("delete by names", (adapter.Delete("Raid", "Default")), true)
Equal("delete removes it", Profile:Find("Raid"), nil)
Equal("delete moves the character", adapter.Active(), "Default")
Equal("list after delete", #adapter.List(), 2)
Profile:Set("fixture.width", 500)
Equal("reset", (adapter.Reset()), true)
Equal("reset restores defaults", Profile:Get("fixture.width"), 270)
Equal("no damaged section without damage", Settings:Window().pages.profiles.sections.damaged, nil)

-- Damaged profiles ----------------------------------------------------------------------------------------------

local damagedData = Store:NewRoot("Player-1")
damagedData.profilesByID.p00000002 = { name = "Broken", schemaVersion = AUI.Schema.VERSION,
	config = { fixture = { width = "x" } } }
damagedData.nextID = 3
local page = Load(damagedData).pages.profiles
local damaged = page.sections.damaged
Equal("a damaged section", damaged ~= nil, true)
Equal("it shows", damaged.info.show(), true)
local row = damaged.settings["delete.p00000002"]
Equal("a row per damaged profile", row ~= nil, true)
Equal("the row names it", row.label, "Broken")
Equal("the row says why", type(row.description), "string")
Equal("deleting has a replacement", row.blocked(), nil)
Equal("damaged profiles stay out of the list", #page.adapter.List(), 1)
Equal("delete runs", (row.run()), true)
Equal("the profile is gone", Profile:Name("p00000002"), nil)
Equal("its row hides", row.show(), false)
Equal("the section hides", damaged.info.show(), false)

-- Recovery ---------------------------------------------------------------------------------------------------

window = Load({})
Equal("recovery mode", Profile.mode, "recovery")
Equal("recovery is the only page", table.concat(window.order, " "), "recovery")
Equal("no account settings in recovery", window.declaration.account(), nil)
local section = window.pages.recovery.sections.recovery
Equal("the problem is noted", section.notes[1].small ~= nil and section.notes[1].small ~= "", true)

function Profile:RawExport()
	return "raw", false
end

section.settings.export.run()
Equal("export opens its dialog", popups[#popups].which, "AEONUI_DIAGNOSTIC_EXPORT")
Equal("an incomplete export says so", popups[#popups].text, "Diagnostic Export (Incomplete)")
Equal("the dialog holds the text", popups[#popups].data.text, "raw")
local reset = section.settings.reset
Equal("reset asks first", type(reset.confirm), "string")
reset.run()
Equal("then asks for the word", popups[#popups].which, "AEONUI_RESET_SAVED_SETTINGS")
local resetPopup = StaticPopupDialogs.AEONUI_RESET_SAVED_SETTINGS
resetPopup.EditBoxOnTextChanged("box")
Equal("the word is RESET", confirmations[#confirmations].expected, "RESET")
local clicked = {}
local resetButton = CreateFrame("Button", nil, UIParent)
local resetDialog = Mixin(CreateFrame("Frame", nil, UIParent), {
	GetButton1 = function()
		return resetButton
	end,
})
local resetBox = CreateFrame("EditBox", nil, resetDialog)
resetButton:Disable()
function StaticPopup_OnClick(dialog, index)
	clicked[#clicked + 1] = { dialog = dialog, index = index }
end
resetPopup.EditBoxOnEnterPressed(resetBox)
Equal("Enter does nothing before the word matches", #clicked, 0)
resetButton:Enable()
resetPopup.EditBoxOnEnterPressed(resetBox)
Equal("then Enter presses Reset", #clicked == 1 and clicked[1].dialog == resetDialog and clicked[1].index == 1, true)
StaticPopup_OnClick = nil
resetPopup.OnAccept()
Equal("reset leaves recovery", Profile.mode, "normal")
Equal("reset saves a new store", AeonUIDB, Profile.root)
Equal("reset reloads", reloads, 1)
Equal("the export dialog is registered", StaticPopupDialogs.AEONUI_DIAGNOSTIC_EXPORT.hasEditBox, true)
Equal("Escape on the reset dialog is harmless", resetPopup.button2, CANCEL)

-- The layout editor ----------------------------------------------------------------------------------------------

local Editor = AUI.MinimapEditor
window = Load(nil)
Equal("elements are named by their cards", AUI.SettingsMinimap:ElementTitle("difficulty"), "Instance Difficulty")
Equal("the calendar offers an icon size", window.pages.minimap.sections.calendar.settings.calendarIconSize.path,
	"minimap.calendar.iconSize")
Equal("the calendar's icon starts larger", AUI.Settings:Default("minimap.calendar.iconSize"), 100)
Equal("the compartment has no icon to size", window.pages.minimap.sections.compartment.settings.compartmentIconSize,
	nil)
local slots = {
	{ row = "TOP1", index = 1, x = 10, y = 11 }, { row = "TOP1", index = 2, x = 60, y = 11 },
	{ row = "TOP2", index = 1, x = 10, y = 39 }, { row = "TOP2", index = 2, x = 90, y = 39 },
}
local slot = Editor:NearestSlot(slots, 70, 30)
Equal("a drop goes to the nearest row", slot.row, "TOP2")
Equal("at the nearest place in it", slot.index, 2)
local function Shown(key)
	return key ~= "craftingOrders"
end
local top2 = { "mail", "craftingOrders", "tracking", "coordinates" }
Equal("a place among shown elements skips those the client cannot show",
	Editor:ListIndex(top2, "coordinates", 2, Shown), 3)
Equal("the dragged element is left out", Editor:ListIndex(top2, "mail", 1, Shown), 2)
Equal("past the last shown element is the end", Editor:ListIndex(top2, "mail", 9, Shown), 4)
local geometry = { left = 70, top = { TOP1 = 14, TOP2 = 42, BOTTOM1 = 116, BOTTOM2 = 144 } }
local rows = { TOP1 = { "zone", "clock" }, TOP2 = { "mail" }, BOTTOM1 = {}, BOTTOM2 = {} }
local widths = { zone = 40, clock = 30, mail = 20 }
local places = Editor:Positions(rows, widths, geometry)
Equal("pieces sit left to right", places.zone.x .. " " .. places.clock.x, "74 118")
Equal("inside their row", places.zone.y, 16)
places = Editor:Positions(rows, widths, geometry, { key = "clock", target = { row = "TOP2", index = 1 } })
Equal("a carried piece's target row opens a gap for it", places.mail.x, 108)
Equal("where it will land", places.clock.x .. " " .. places.clock.y, "74 44")
Equal("its own row closes up", places.zone.x, 74)
places = Editor:Positions(rows, widths, geometry, { key = "zone", target = { row = "TOP1", index = 2 } })
Equal("within its row it changes places", places.clock.x .. " " .. places.zone.x, "74 108")
places = Editor:Positions(rows, widths, geometry, { key = "zone" })
Equal("without a target everything keeps its place", places.zone.x .. " " .. places.clock.x, "74 118")
local dragSlots = Editor:Slots(rows, widths, geometry, "clock")
Equal("slots leave the carried piece out", #dragSlots, 2 + 2 + 1 + 1)
Equal("before the first piece", dragSlots[1].x .. " " .. dragSlots[1].index, "72 1")
Equal("and after the last", dragSlots[2].x .. " " .. dragSlots[2].index, "116 2")
Equal("at the row's middle", dragSlots[1].y, 25)

-- The minimap's preview ------------------------------------------------------------------------------------------

local Elements = AUI.MinimapElements
window = Settings:Window()
window.page = "minimap"
window:Open()
Equal("opening on the Minimap page shows the minimap's samples", Elements.previewers.settings, true)
window:SelectPage("general")
Equal("another page takes them away", Elements.previewers.settings, nil)
window:SelectPage("minimap")
Equal("the Minimap page brings them back", Elements.previewers.settings, true)
window.frame:Hide()
Equal("hiding the window takes them away", Elements.previewers.settings, nil)
window:Open()
Equal("opening it again on the Minimap page brings them back", Elements.previewers.settings, true)
window.frame:Hide()

-- Crafting orders, on a client with them --------------------------------------------------------------------------

AUI.can.craftingOrders = true
window = Load(nil)
local craftingCard = window.pages.minimap.sections.craftingOrders
Equal("crafting orders get a card after mail", window.pages.minimap.sections[10], craftingCard)
Equal("which turns the element on or off", craftingCard.settings[1].path, "minimap.elements.craftingOrders.enabled")
AUI.can.craftingOrders = nil

-- World Map, on a client with marker data -------------------------------------------------------------------------

Equal("no World Map page without marker data", window.pages.worldMap, nil)
AUI.can.worldMapMarkers = true
window = Load(nil)
Equal("the World Map follows the Minimap under Maps", table.concat(window.order, " "):match("#mapsHeader (.-) #"),
	"minimap worldMap")
local worldMap = window.pages.worldMap
Equal("the World Map sits under the Maps header", worldMap.info.under, "mapsHeader")
Equal("with its icon", worldMap.info.icon, Media.sidebar.worldMap)
Equal("with no page switch", worldMap.info.switch, nil)
local worldMapIDs = {}
for index, section in ipairs(worldMap.sections) do
	worldMapIDs[index] = section.id
end
Equal("the map's cards, then the markers'", table.concat(worldMapIDs, " "),
	"unexplored levels dungeonMaps markers places travel town minimap")
local switches = 0
for _, section in ipairs(worldMap.sections) do
	for _, setting in ipairs(section.settings) do
		if setting.kind ~= "Button" then
			local field = AUI.Schema:Field(setting.path)

			switches = switches + (setting.id:match("^marker_") and 1 or 0)
			Equal(setting.id .. " names a setting", field ~= nil, true)
			Equal(setting.id .. " carries its default", setting.default, field.default)
		end
		Equal(setting.id .. " has a label", type(setting.label), "string")
	end
end
Equal("a switch for every category", switches, #AUI.WorldMapMarkers.CATEGORIES)
Equal("the categories and pins are choice cards", ChoiceCards(worldMap), "places travel town minimap")
local darkness = worldMap.sections.unexplored.settings.darkness
Equal("darkness is a percentage", darkness.format, "percent")
Equal("which needs the unexplored areas on", darkness.depends, "unexplored")
Equal("fishing levels start off", worldMap.sections.levels.settings.fishingLevels.default, false)
local markers = worldMap.sections.markers
Equal("the markers' card is headed by their switch", markers.settings[1].kind, "Toggle")
Equal("which is the markers'", markers.settings[1].path, "worldMap.markers.enabled")
Equal("which defaults on", markers.settings[1].default, true)
Equal("and redraws the page", markers.settings[1].redraws, true)
Equal("the cities-only switch sits with the markers", markers.settings.capitalsOnly.path,
	"worldMap.markers.capitalsOnly")
Equal("and follows their switch", markers.settings.capitalsOnly.depends, "markers")
Equal("marker size is a percentage", markers.settings.markerSize.format, "percent")
Equal("the other faction stays hidden by default", markers.settings.otherFaction.default, false)
Equal("a minimap switch for each group", #worldMap.sections.minimap.settings, #AUI.WorldMapMarkers.MINIMAP)
Equal("the categories show while the markers are on", worldMap.sections.town.info.show(), true)
Profile:Set("worldMap.markers.enabled", false)
Equal("and leave while they are off", worldMap.sections.places.info.show(), false)
Equal("with the minimap pins", worldMap.sections.minimap.info.show(), false)
Profile:Set("worldMap.markers.enabled", true)
local leyLines = worldMap.sections.places.settings.marker_leyLines
local stables = worldMap.sections.town.settings.marker_stableMasters
AUI.WorldMap = { race = 1, class = "MAGE" }
Equal("ley lines are offered only to their race", leyLines.show(), false)
Equal("stable masters only to hunters", stables.show(), false)
AUI.WorldMap.race, AUI.WorldMap.class = 95, "HUNTER"
Equal("which sees them", leyLines.show(), true)
Equal("a hunter sees stable masters", stables.show(), true)
Equal("dungeons are offered to everyone", worldMap.sections.places.settings.marker_dungeons.show, nil)
local forget = markers.settings.forgetSpots
local forgotAll, anyLearned = false, false
AUI.WorldMapSpots = {
	AnyLearned = function() return anyLearned end,
	ForgetAll = function() forgotAll = true end,
}
Equal("Forget Learned Spots is a button", forget.kind, "Button")
Equal("which asks first", type(forget.confirm), "string")
Equal("and follows the markers' switch", forget.depends, "markers")
Equal("it is offered to a Skyborne race", forget.show(), true)
AUI.WorldMap.race = 96
Equal("either of them", forget.show(), true)
AUI.WorldMap.race = 1
Equal("not to other races", forget.show(), false)
Equal("with nothing found it is blocked", type(forget.blocked()), "string")
anyLearned = true
Equal("with spots found it is not", forget.blocked(), nil)
forget.run()
Equal("it forgets every learned spot", forgotAll, true)
AUI.WorldMapSpots = nil
AUI.WorldMap = nil
Equal("the page is listed as the World Map's", AUI.SettingsWorldMap.pageIDs.worldMap, true)
AUI.can.worldMapMarkers = nil

-- Tooltip upgrades, on a client with upgrade tracks ---------------------------------------------------------------

Equal("no upgrade card without upgrade tracks", window.pages.tooltipItems.sections.tooltipUpgradeLine, nil)
AUI.can.upgrades = true
window = Load(nil)
local upgradeSection = window.pages.tooltipItems.sections.tooltipUpgradeLine
Equal("the upgrade card ends the Items page", window.pages.tooltipItems.sections[#window.pages.tooltipItems.sections],
	upgradeSection)
local upgradeLine = upgradeSection.settings
Equal("the range color follows the range", upgradeLine.upgradeRangeColor.depends, "upgradeRange")
Equal("the range follows the module's switch", upgradeLine.upgradeRange.depends, TOOLTIP_SWITCH)
Equal("the range color defaults to white", upgradeLine.upgradeRangeColor.default.g, 1)
Equal("the rank and range are on by default", upgradeLine.upgradeRank.default and upgradeLine.upgradeRange.default,
	true)
Equal("the next crest is off", upgradeLine.upgradeCrest.default, false)
AUI.can.upgrades = nil

-- Minimap button -------------------------------------------------------------------------------------------------

window = Load(nil)
AUI.can.compartment = true
AeonUIDB.global.minimapButton = { hide = false, showInCompartment = true }
Broker:Create()
Equal("a launcher", launchers.AeonUI ~= nil, true)
Equal("the minimap button shows the logo", launchers.AeonUI.icon, AUI.Media.logo)
Equal("LibDBIcon keeps the saved table", icon.registered.AeonUI, AeonUIDB.global.minimapButton)
Equal("shown by default", Broker:Hidden(), false)
Equal("added to the compartment once", #icon.compartment, 1)
Equal("the compartment entry shows the brand", icon.compartment[1].text, AUI.brand)
Equal("the compartment entry shows the logo", icon.compartment[1].icon, AUI.Media.logo)
Equal("LibDBIcon adds no entry of its own", AeonUIDB.global.minimapButton.showInCompartment, nil)
local settingsOpen, realIsOpen, realOpen, realClose = false, Settings.IsOpen, Settings.Open, Settings.Close
Settings.IsOpen = function()
	return settingsOpen
end
Settings.Open = function()
	settingsOpen = true
end
Settings.Close = function()
	settingsOpen = false
end
launchers.AeonUI.OnClick(nil, "LeftButton")
Equal("a click opens the settings", settingsOpen, true)
Settings.Close()
icon.compartment[1].func(nil, { buttonName = "LeftButton" })
Equal("a compartment click opens the settings", settingsOpen, true)
launchers.AeonUI.OnClick(nil, "LeftButton")
Equal("a click while they are open closes them", settingsOpen, false)
launchers.AeonUI.OnClick(nil, "RightButton")
Equal("a right click opens edit mode for AeonUI", lib.editModeOpened[1], "AeonUI")
Equal("a right click leaves the settings closed", settingsOpen, false)
icon.compartment[1].func(nil, { buttonName = "RightButton" })
Equal("a compartment right click opens edit mode", #lib.editModeOpened, 2)
Equal("a compartment right click leaves the settings closed", settingsOpen, false)
Profile.mode = "recovery"
launchers.AeonUI.OnClick(nil, "RightButton")
Equal("in recovery a right click does not open edit mode", #lib.editModeOpened, 2)
Equal("in recovery a right click opens the settings", settingsOpen, true)
Profile.mode = "normal"
Settings.Close()
Settings.IsOpen, Settings.Open, Settings.Close = realIsOpen, realOpen, realClose
local checkbox = window.pages.general.sections.access.settings.minimapButton
Equal("the checkbox reads shown", checkbox.get(), true)
checkbox.set(false)
Equal("hiding is saved", AeonUIDB.global.minimapButton.hide, true)
Equal("hiding hides the button", icon.hidden.AeonUI, true)
Equal("the checkbox reads hidden", checkbox.get(), false)
Profile:Create("Keeps Button")
Equal("a profile change keeps the button's table", AeonUIDB.global.minimapButton, icon.registered.AeonUI)
checkbox.set(true)
Equal("showing shows the button", icon.hidden.AeonUI, false)
local keyBindings = window.pages.general.sections.access.settings.keyBindings
local openedBindings = 0
AUI.Bindings = {
	Open = function()
		openedBindings = openedBindings + 1
	end,
}
keyBindings.run()
Equal("Access: Key Bindings, one line, opening AeonUI's section", keyBindings.label .. " " .. keyBindings.verb .. " "
	.. tostring(keyBindings.description) .. " " .. openedBindings, "Key Bindings Open nil 1")

-- Scale section ----------------------------------------------------------------------------------------------

window = Load(nil)
local scale = window.pages.general.sections.scale
local order = {}
for _, setting in ipairs(scale.settings) do
	order[#order + 1] = setting.id
end
Equal("the Scale section's order", table.concat(order, " "), "uiScale uiScaleValue uiScalePixelPerfect " ..
	"uiScaleResolution gameMenuScale")
Equal("the section follows Access", window.pages.general.sections[2], scale)
Equal("UI Scale is on by default", scale.settings.uiScale.get(), true)
Equal("the slider reads the current scale with nothing saved", scale.settings.uiScaleValue.get(), 80)
for _, id in ipairs({ "uiScaleValue", "uiScalePixelPerfect", "uiScaleResolution" }) do
	Equal(id .. " follows UI Scale", scale.settings[id].depends, "uiScale")
	Equal(id .. " is not blocked", scale.settings[id].blocked(), nil)
end
scale.settings.uiScalePixelPerfect.run()
Equal("Pixel Perfect saves this screen's scale account-wide", math.floor(AeonUIDB.global.uiScale.scale * 100 + 0.5),
	5333)
local resolution = scale.settings.uiScaleResolution
Equal("the other resolutions are an action dropdown", resolution.action, true)
Equal("offering each preset", #resolution.options .. " " .. resolution.options[3].value, "3 4K")
Equal("with no choice of its own", resolution.get, nil)
resolution.set("4K")
Equal("4K saves its scale", math.floor(AeonUIDB.global.uiScale.scale * 100 + 0.5), 3556)
scale.settings.uiScaleValue.set(75)
Equal("the slider saves", AeonUIDB.global.uiScale.scale, 75)
Profile:Create("Keeps Scale")
Equal("a profile change keeps the scale", scale.settings.uiScaleValue.get(), 75)
local menu = scale.settings.gameMenuScale
Equal("the game menu reads 100% by default", menu.get(), 100)
Equal("its default", menu.default, 100)
menu.set(80)
Equal("the game menu's scale is saved account-wide", AeonUIDB.global.gameMenuScale, 80)
Equal("and applied", GameMenuFrame.scale, 0.8)

-- Details preview --------------------------------------------------------------------------------------------

---Delivers an event to a preview tooltip, as GameTooltipTemplate does: a data update only flags a refresh.
---@param tooltip table
---@param event string
local function PreviewEvent(tooltip, event)
	if event == "TOOLTIP_DATA_UPDATE" then
		tooltip.shouldRefreshData = true
	end

	tooltip.scripts.OnEvent(tooltip, event)
end

AUI.TooltipDetails = AUI.TooltipDetails or {}
window.pages.tooltipItems.preview.create(CreateFrame("Frame", nil, UIParent))
local itemPreview = AUI.TooltipDetails.previews[1]
Equal("three preview tooltips", #AUI.TooltipDetails.previews, 3)
PreviewEvent(itemPreview, "TOOLTIP_DATA_UPDATE")
Equal("an item that finishes loading rebuilds its tooltip", itemPreview.refreshes, 1)
Equal("and clears the flag", itemPreview.shouldRefreshData, false)
PreviewEvent(itemPreview, "MODIFIER_STATE_CHANGED")
Equal("other events rebuild nothing", itemPreview.refreshes, 1)
itemPreview.shown = false
PreviewEvent(itemPreview, "TOOLTIP_DATA_UPDATE")
Equal("a hidden preview waits", itemPreview.refreshes, 1)

-- Automation page ------------------------------------------------------------------------------------------

local function SettingIDs(section)
	local ids = {}
	for _, setting in ipairs(section.settings) do
		ids[#ids + 1] = setting.id
	end

	return table.concat(ids, " ")
end

AUI.can.mail, AUI.can.expansionFilter, AUI.can.autoDeclineGuildInvites = true, true, true
window = Load(nil)
local automation = window.pages.automation
Equal("under the Quality of Life header", automation.info.under, "qualityOfLifeHeader")
Equal("with its icon", automation.info.icon, AUI.Media.sidebar.automation)
local sectionIDs = {}
for index, section in ipairs(automation.sections) do
	sectionIDs[index] = section.id
end
Equal("the cards in order", table.concat(sectionIDs, " "), "automationMerchant automationMail automationAuctionHouse " ..
	"automationGameSettings automationBlocks")
local merchantCard = automation.sections.automationMerchant
Equal("the merchant card", SettingIDs(merchantCard), "sellJunk reportSales autoRepair repairFunds")
Equal("Report Sales follows Sell Junk", merchantCard.settings.reportSales.depends, "sellJunk")
Equal("Funds follows Auto Repair", merchantCard.settings.repairFunds.depends, "autoRepair")
Equal("selling is off by default", merchantCard.settings.sellJunk.default, false)
Equal("repairing is off by default", merchantCard.settings.autoRepair.default, false)
Equal("reports are on by default", merchantCard.settings.reportSales.default, true)
Equal("guild funds first by default", merchantCard.settings.repairFunds.default, "GUILD_FIRST")
Equal("three funds", #merchantCard.settings.repairFunds.options, 3)
Equal("the filter's windows follow it", automation.sections.automationAuctionHouse.settings.expansionAuctionHouse.depends,
	"expansionFilter")
Equal("the game settings card", SettingIDs(automation.sections.automationGameSettings),
	"managedautoLoot managedweather managedcameraDistance")
Equal("the blocks card", SettingIDs(automation.sections.automationBlocks),
	"managedtrades managedguildInvites managedchannelInvites managedduels")
local weather = automation.sections.automationGameSettings.settings.managedweather
Equal("weather offers Not Managed and four levels", #weather.options, 5)
Equal("managed settings start unmanaged", weather.default, "UNMANAGED")
Equal("the weather levels use Blizzard's names", weather.options[2].text .. " " .. weather.options[5].text, "Off High")
local camera = automation.sections.automationGameSettings.settings.managedcameraDistance
Equal("camera distance offers Not Managed and Maximum", camera.options[1].value .. " " .. camera.options[2].text,
	"UNMANAGED Maximum")
Equal("and uses Blizzard's label and description", camera.label .. ": " .. camera.description,
	"Max Camera Distance: Adjust the maximum distance the camera will follow behind you.")
Equal("a setting Blizzard also offers has no second line",
	automation.sections.automationBlocks.settings.managedtrades.description, nil)
Equal("the merchant card ends with the Shift note", merchantCard.notes[1].text,
	"Hold Shift as a merchant opens to skip both.")
Equal("a value is written to the profile", (declaration.write("automation.sellJunk", true)), true)
Equal("and read back", Profile:Get("automation.sellJunk"), true)

AUI.can.mail, AUI.can.expansionFilter, AUI.can.autoDeclineGuildInvites = nil, nil, nil
cvars.weatherDensity, cvars.cameraDistanceMaxZoomFactor = nil, nil
window = Load(nil)
automation = window.pages.automation
Equal("Forever: no Auction House card", automation.sections.automationAuctionHouse, nil)
Equal("no Mail card without the send form", automation.sections.automationMail, nil)
Equal("a setting the client lacks is left out", SettingIDs(automation.sections.automationGameSettings), "managedautoLoot")
Equal("as is the guild-invite block", SettingIDs(automation.sections.automationBlocks),
	"managedtrades managedchannelInvites managedduels")
cvars.weatherDensity, cvars.cameraDistanceMaxZoomFactor = "3", "1.9"

-- Delete Cheapest Item page ---------------------------------------------------------------------------------

ITEM_QUALITY0_DESC, ITEM_QUALITY1_DESC, ITEM_QUALITY2_DESC = "Poor", "Common", "Uncommon"
ITEM_QUALITY3_DESC, ITEM_QUALITY4_DESC = "Rare", "Epic"
AUI.can.mail, AUI.can.expansionFilter, AUI.can.autoDeclineGuildInvites = nil, nil, nil
AUI.can.deleteCheapestItem = true
window = Load(nil)
Equal("Delete Cheapest Item follows Automation", table.concat(window.order, " "), "general #unitFramesHeader unitFramesAll unitFramePlayer unitFrameResources unitFrameTarget unitFrameTargetTarget #mapsHeader minimap "
	.. "#tooltipHeader tooltipGeneral tooltipUnits tooltipItems #qualityOfLifeHeader automation deleteCheapestItem "
	.. "alerts notifications - profiles")
local dci = window.pages.deleteCheapestItem
Equal("titled, under Quality of Life, with its icon", dci.info.title .. " " .. dci.info.under .. " "
	.. tostring(dci.info.icon == AUI.Media.sidebar.deleteCheapestItem), "Delete Cheapest Item qualityOfLifeHeader true")
Equal("headed by its switch, off", dci.info.switch.path .. "=" .. tostring(dci.info.switch.default) .. " "
	.. dci.info.switch.label, "deleteCheapestItem.enabled=false Suggest Items to Delete")
local dciCards = {}
for _, section in ipairs(dci.sections) do
	dciCards[#dciCards + 1] = section.title .. ": " .. SettingIDs(section)
end
Equal("four titled cards", table.concat(dciCards, " | "), "Open Automatically: dciBagsFull dciFreeSlots dciMerchant "
	.. "dciQuest | List: dciMaxQuality dciPrice dciHideBound dciHideNoValue | Access: dciOpenWindow dciKeys | "
	.. "Ignored Items: dciIgnoredItems")
local dciSecondLines = {}
for _, section in ipairs(dci.sections) do
	for _, setting in ipairs(section.settings) do
		if setting.path then
			Equal(setting.id .. " names a setting", AUI.Schema:Field(setting.path) ~= nil, true)
		end

		if setting.description then
			dciSecondLines[#dciSecondLines + 1] = setting.id
		end
	end
end
Equal("second lines only on Price and Key Bindings", table.concat(dciSecondLines, " "), "dciPrice dciKeys")
local freeSlots = dci.sections.dciOpen.settings.dciFreeSlots
Equal("the threshold from Off to 20", freeSlots.format(0) .. " " .. freeSlots.format(5) .. " " .. freeSlots.max, "Off 5 20")
local function Texts(setting)
	local texts = {}
	for index, option in ipairs(setting.options) do
		texts[index] = option.text
	end

	return table.concat(texts, ",")
end
Equal("qualities by the client's names", Texts(dci.sections.dciList.settings.dciMaxQuality),
	"Poor,Common,Uncommon,Rare,Epic")
Equal("the prices", Texts(dci.sections.dciList.settings.dciPrice), "Vendor,Auction,Higher")
Equal("without an auction addon, Price says where auction prices come from",
	dci.sections.dciList.settings.dciPrice.description, "Auctionator, TSM or Oribos Exchange provides auction prices.")
local ignored = dci.sections.dciIgnored.settings.dciIgnoredItems
Equal("the ignore list across its card", tostring(ignored.wide) .. " " .. ignored.kind, "true Custom")
_G.TSM_API = { GetCustomPriceValue = function() end, ToItemString = function() end }
window = Load(nil)
Equal("with one, no second line", window.pages.deleteCheapestItem.sections.dciList.settings.dciPrice.description, nil)
_G.TSM_API = nil
AUI.can.deleteCheapestItem = nil
window = Load(nil)
Equal("no page without the feature's functions", window.pages.deleteCheapestItem, nil)

-- Merchant Window page --------------------------------------------------------------------------------------

AUI.can.merchantWindow = true
window = Load(nil)
Equal("Merchant Window under Windows, before Quality of Life", table.concat(window.order, " "), "general #unitFramesHeader unitFramesAll unitFramePlayer unitFrameResources unitFrameTarget unitFrameTargetTarget #mapsHeader minimap "
	.. "#tooltipHeader tooltipGeneral tooltipUnits tooltipItems #windowsHeader merchantWindow #qualityOfLifeHeader automation "
	.. "alerts notifications - profiles")
local merchantPage = window.pages.merchantWindow
Equal("titled, under Windows, with its icon and no page switch", merchantPage.info.title .. " "
	.. merchantPage.info.under .. " " .. tostring(merchantPage.info.icon == AUI.Media.sidebar.merchantWindow) .. " "
	.. tostring(merchantPage.info.switch), "Merchant Window windowsHeader true nil")
local merchantCards = {}
for _, section in ipairs(merchantPage.sections) do
	merchantCards[#merchantCards + 1] = section.title .. ": " .. SettingIDs(section)
end
Equal("one titled card headed by its switch", table.concat(merchantCards, " | "), "Item Grid: merchantWindowEnabled "
	.. "merchantWindowRows merchantWindowColumns merchantWindowOrder")
local grid = merchantPage.sections.merchantWindowGrid.settings
Equal("the switch, off", grid.merchantWindowEnabled.kind .. " " .. grid.merchantWindowEnabled.label .. " "
	.. tostring(grid.merchantWindowEnabled.default), "Toggle Extend Merchant Window false")
Equal("the rest shown while it is on", grid.merchantWindowRows.depends .. " " .. grid.merchantWindowColumns.depends
	.. " " .. grid.merchantWindowOrder.depends, "merchantWindowEnabled merchantWindowEnabled merchantWindowEnabled")
Equal("Blizzard's grid labels", grid.merchantWindowRows.label .. ", " .. grid.merchantWindowColumns.label,
	"# of Rows, # of Columns")
Equal("rows and columns, 5 by 5 by default", grid.merchantWindowRows.min .. "-" .. grid.merchantWindowRows.max .. " "
	.. grid.merchantWindowRows.default .. " " .. grid.merchantWindowColumns.min .. "-"
	.. grid.merchantWindowColumns.max .. " " .. grid.merchantWindowColumns.default, "1-10 5 2-8 5")
Equal("the fill orders", Texts(grid.merchantWindowOrder) .. " " .. grid.merchantWindowOrder.default,
	"Rows First,Columns First ROWS")
local merchantLines = {}
for _, setting in ipairs(merchantPage.sections.merchantWindowGrid.settings) do
	Equal(setting.id .. " names a setting", AUI.Schema:Field(setting.path) ~= nil, true)
	if setting.description then
		merchantLines[#merchantLines + 1] = setting.id
	end
end
Equal("no second lines", #merchantLines, 0)
Equal("nothing blocks the switch", grid.merchantWindowEnabled.blocked(), nil)
local isLoaded = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(name) return name == "Krowi_ExtendedVendorUI" end
Equal("Krowi's Extended Vendor UI blocks it, by name", grid.merchantWindowEnabled.blocked(),
	"Krowi_ExtendedVendorUI resizes the merchant window.")
C_AddOns.IsAddOnLoaded = isLoaded
FILTER = "Filter"
AUI.can.merchantFilter = true
window = Load(nil)
merchantPage = window.pages.merchantWindow
merchantCards = {}
for _, section in ipairs(merchantPage.sections) do
	merchantCards[#merchantCards + 1] = section.title .. ": " .. SettingIDs(section)
end
Equal("with the filter functions, a Filter card", table.concat(merchantCards, " | "), "Item Grid: "
	.. "merchantWindowEnabled merchantWindowRows merchantWindowColumns merchantWindowOrder | Filter: merchantWindowShowAll")
local showAll = merchantPage.sections.merchantWindowFilter.settings.merchantWindowShowAll
Equal("Show All Items, on by default, no second line, apart from the grid's switch", showAll.label .. " "
	.. tostring(showAll.default) .. " " .. tostring(showAll.description) .. " " .. tostring(showAll.depends),
	"Show All Items true nil nil")
AUI.can.merchantFilter = nil
AUI.can.merchantWindow = nil
window = Load(nil)
Equal("no page without the merchant window's functions", window.pages.merchantWindow, nil)

-- Hidden Settings page ------------------------------------------------------------------------------------

AUI.can.merchantWindow, AUI.can.lootSparkle = true, true
window = Load(nil)
Equal("hidden settings after automation", table.concat(window.order, " "), "general #unitFramesHeader unitFramesAll unitFramePlayer unitFrameResources unitFrameTarget unitFrameTargetTarget #mapsHeader minimap "
	.. "#tooltipHeader tooltipGeneral tooltipUnits tooltipItems #windowsHeader merchantWindow #qualityOfLifeHeader automation "
	.. "hiddenSettings alerts notifications - profiles")
local hiddenPage = window.pages.hiddenSettings
Equal("titled, under Quality of Life, with its icon, tinted", hiddenPage.info.title .. " " .. hiddenPage.info.under
	.. " " .. tostring(hiddenPage.info.icon == AUI.Media.sidebar.hiddenSettings) .. " "
	.. tostring(hiddenPage.info.iconTint), "Hidden Settings qualityOfLifeHeader true true")
local hiddenCards = {}
for _, section in ipairs(hiddenPage.sections) do
	hiddenCards[#hiddenCards + 1] = section.title .. ": " .. SettingIDs(section)
end
Equal("loot sparkles card", table.concat(hiddenCards, " | "), "Loot Sparkles: hiddenSettingsQuestItems")
local questItems = hiddenPage.sections.hiddenSettingsLootSparkles.settings.hiddenSettingsQuestItems
Equal("Quest Items, off, with the restart line", questItems.kind .. " " .. questItems.label .. " "
	.. tostring(questItems.default) .. " " .. tostring(questItems.description),
	"Checkbox Quest Items false The sparkle stays until the game restarts. /reload is not enough.")
local hiddenSettings, questItemsOn = AUI.HiddenSettings, false
local isQuestItems, setQuestItems = hiddenSettings.IsQuestItems, hiddenSettings.SetQuestItems
hiddenSettings.IsQuestItems = function() return questItemsOn end
hiddenSettings.SetQuestItems = function(_, on) questItemsOn = on end
questItems.set(true)
Equal("quest items row follows the module", tostring(questItemsOn) .. " " .. tostring(questItems.get()), "true true")
hiddenSettings.IsQuestItems, hiddenSettings.SetQuestItems = isQuestItems, setQuestItems
AUI.can.approachSparkles = true
window = Load(nil)
hiddenPage = window.pages.hiddenSettings
hiddenCards = {}
for _, section in ipairs(hiddenPage.sections) do
	hiddenCards[#hiddenCards + 1] = section.title .. ": " .. SettingIDs(section)
end
Equal("approach rows on Forever", table.concat(hiddenCards, " | "), "Loot Sparkles: hiddenSettingsQuestItems "
	.. "hiddenSettingsOre hiddenSettingsHerbs hiddenSettingsQuestObjects hiddenSettingsCorpses hiddenSettingsChests "
	.. "hiddenSettingsBobber")
local lootSparkles = hiddenPage.sections.hiddenSettingsLootSparkles
local rowLabels = {}
for _, id in ipairs({ "hiddenSettingsOre", "hiddenSettingsHerbs", "hiddenSettingsQuestObjects",
	"hiddenSettingsCorpses", "hiddenSettingsChests", "hiddenSettingsBobber" }) do
	local row = lootSparkles.settings[id]
	rowLabels[#rowLabels + 1] = row.kind .. " " .. row.label .. " " .. tostring(row.default) .. " "
		.. tostring(row.description)
end
Equal("their labels, off, no second lines", table.concat(rowLabels, ", "), "Checkbox Ore false nil, Checkbox Herbs "
	.. "false nil, Checkbox Quest Objects false nil, Checkbox Corpses with Loot false nil, Checkbox Chests false nil, "
	.. "Checkbox Fishing Bobber false nil")
Equal("the soft targeting note", lootSparkles.notes and lootSparkles.notes[1] and lootSparkles.notes[1].text,
	"Approached objects use the game's soft targeting: while one of them is on, the Interact Key reaches all around "
	.. "you.")
local sparkles, setSparkle = {}, hiddenSettings.SetSparkle
local isSparkle = hiddenSettings.IsSparkle
hiddenSettings.IsSparkle = function(_, kind) return sparkles[kind] == true end
hiddenSettings.SetSparkle = function(_, kind, on) sparkles[kind] = on end
lootSparkles.settings.hiddenSettingsHerbs.set(true)
Equal("each row follows its type", tostring(sparkles.herbs) .. " "
	.. tostring(lootSparkles.settings.hiddenSettingsHerbs.get()) .. " "
	.. tostring(lootSparkles.settings.hiddenSettingsOre.get()), "true true false")
hiddenSettings.IsSparkle, hiddenSettings.SetSparkle = isSparkle, setSparkle
AUI.can.lootSparkle = nil
window = Load(nil)
hiddenCards = {}
for _, section in ipairs(window.pages.hiddenSettings.sections) do
	hiddenCards[#hiddenCards + 1] = section.title .. ": " .. SettingIDs(section)
end
Equal("Quest Items absent without the CVar, page kept for the rows", table.concat(hiddenCards, " | "),
	"Loot Sparkles: hiddenSettingsOre hiddenSettingsHerbs hiddenSettingsQuestObjects hiddenSettingsCorpses "
	.. "hiddenSettingsChests hiddenSettingsBobber")
AUI.can.approachSparkles = nil
window = Load(nil)
Equal("page left out without the CVar", window.pages.hiddenSettings, nil)
AUI.can.merchantWindow = nil

-- Macros page ---------------------------------------------------------------------------------------------

-- In a function of its own: the main chunk is at Lua 5.1's limit of 200 locals.
local function CheckMacrosPage()
	AUI.can.macros = true
	window = Load(nil)
	Equal("macros after automation", table.concat(window.order, " "), "general #unitFramesHeader unitFramesAll unitFramePlayer unitFrameResources unitFrameTarget unitFrameTargetTarget #mapsHeader minimap "
		.. "#tooltipHeader tooltipGeneral tooltipUnits tooltipItems #qualityOfLifeHeader automation macros alerts "
		.. "notifications - profiles")
	local macrosPage = window.pages.macros
	Equal("titled Macros, under Quality of Life, with its icon, tinted", macrosPage.info.title .. " "
		.. macrosPage.info.under .. " " .. tostring(macrosPage.info.icon == AUI.Media.sidebar.macros) .. " "
		.. tostring(macrosPage.info.iconTint), "Macros qualityOfLifeHeader true true")
	local macroCards = {}
	for _, section in ipairs(macrosPage.sections) do
		macroCards[#macroCards + 1] = section.title .. ": " .. SettingIDs(section)
	end
	Equal("a Food and a Drink card, no mana potions on Retail", table.concat(macroCards, " | "), "Food: "
		.. "macrosFoodEnabled macrosFoodOnly macrosFoodPickUp | Drink: macrosDrinkEnabled macrosDrinkPickUp | Health: "
		.. "macrosHealthEnabled macrosHealthPickUp")
	local foodCard = macrosPage.sections.macrosFood.settings
	Equal("headed by its switch, off, naming the macro", foodCard.macrosFoodEnabled.kind .. " "
		.. foodCard.macrosFoodEnabled.label .. " " .. tostring(foodCard.macrosFoodEnabled.default) .. " "
		.. foodCard.macrosFoodEnabled.description, "Toggle Food Macro false Your best food and drink, kept current as "
		.. "AeonUI Food.")
	Equal("Food Only and Pick Up wait for the switch", foodCard.macrosFoodOnly.depends .. " "
		.. foodCard.macrosFoodPickUp.depends .. " " .. foodCard.macrosFoodPickUp.verb, "macrosFoodEnabled "
		.. "macrosFoodEnabled Pick Up")
	local macros, stored = AUI.Macros, {}
	local isOn, set, pickup = macros.IsOn, macros.Set, macros.Pickup
	local picked
	macros.IsOn = function(_, key) return stored[key] == true end
	macros.Set = function(_, key, on) stored[key] = on end
	macros.Pickup = function(_, key) picked = key end
	foodCard.macrosFoodOnly.set(true)
	macrosPage.sections.macrosDrink.settings.macrosDrinkPickUp.run()
	Equal("rows follow the module", tostring(stored.foodOnly) .. " " .. tostring(foodCard.macrosFoodOnly.get()) .. " "
		.. tostring(foodCard.macrosFoodEnabled.get()) .. " " .. tostring(picked), "true true false drink")
	macros.IsOn, macros.Set, macros.Pickup = isOn, set, pickup
	AUI.can.manaPotions = true
	window = Load(nil)
	macroCards = {}
	for _, section in ipairs(window.pages.macros.sections) do
		macroCards[#macroCards + 1] = section.title .. ": " .. SettingIDs(section)
	end
	Equal("mana potions on each card on Forever", table.concat(macroCards, " | "), "Food: macrosFoodEnabled "
		.. "macrosFoodOnly macrosFoodMana macrosFoodPickUp | Drink: macrosDrinkEnabled macrosDrinkMana macrosDrinkPickUp "
		.. "| Health: macrosHealthEnabled macrosHealthPickUp")
	AUI.can.bandages = true
	window = Load(nil)
	local bandageCard = window.pages.macros.sections.macrosBandage
	Equal("a Bandage card where bandages need First Aid", bandageCard.title .. ": " .. SettingIDs(bandageCard) .. " "
		.. bandageCard.settings.macrosBandageEnabled.description, "Bandage: macrosBandageEnabled macrosBandagePickUp "
		.. "Your best bandage, on yourself, kept current as AeonUI Bandage.")
	AUI.can.bandages = nil
	AUI.can.macros, AUI.can.manaPotions = nil, nil
	window = Load(nil)
	Equal("no page without the macro functions", window.pages.macros, nil)
end

CheckMacrosPage()

-- In its own function: this chunk is at Lua 5.1's limit of local variables.
;(function()
	local unitPages = Load(nil).pages

	for _, pageID in ipairs({ "unitFramePlayer", "unitFrameResources", "unitFrameTarget", "unitFrameTargetTarget" }) do
		local switch = unitPages[pageID].info.switch

		Equal(pageID .. " has its switch above the preview", switch ~= nil, true)

		for _, section in ipairs(unitPages[pageID].sections) do
			for _, setting in ipairs(section.settings) do
				Equal(pageID .. "/" .. tostring(setting.id) .. " is not the page's switch again",
					setting.path ~= switch.path, true)
			end
		end
	end

	for _, pageID in ipairs({ "unitFramesAll", "unitFramePlayer", "unitFrameResources", "unitFrameTarget", "unitFrameTargetTarget" }) do
		for _, section in ipairs(unitPages[pageID].sections) do
			for _, setting in ipairs(section.settings) do
				if setting.details and setting.depends then
					Equal(pageID .. "/" .. setting.id .. " stays inside its closed row",
						section.settings[setting.depends] and section.settings[setting.depends].details, setting.details)
				end
			end
		end
	end
end)()

-- Swing Timer ---------------------------------------------------------------------------------------------

;(function()
	Equal("no Swing Timer page where the client reports no swings", Load(nil).pages.swingTimer, nil)
	AUI.can.swingTimer = true

	local realClass, realSpell = UnitClass, C_Spell
	local class = "PALADIN"

	function UnitClass()
		return "Class", class
	end

	C_Spell = { GetSpellName = function(id)
		return id == 20154 and "Client Seal" or nil
	end }

	local paladin = Load(nil).pages.swingTimer

	Equal("a paladin's preview has no Queued pill", #paladin.preview.states, 2)
	Equal("a seal row takes the client's name", paladin.sections.swingTimerSeals.settings.sealRighteousColor.label,
		"Client Seal")
	Equal("or its own without one", paladin.sections.swingTimerSeals.settings.sealFuryColor.label, "Seal of Fury")
	Equal("the Seal Colors card shows", paladin.sections.swingTimerSeals.info.show(), true)
	Equal("not Queued Attacks", paladin.sections.swingTimerQueued.info.show(), false)
	class = "WARRIOR"
	Equal("for a warrior the other way round", paladin.sections.swingTimerQueued.info.show(), true)
	Equal("no seals", paladin.sections.swingTimerSeals.info.show(), false)
	Equal("nor Auto Shot", paladin.sections.swingTimerAutoShot.info.show(), false)
	class = "HUNTER"
	Equal("the Auto Shot card shows for a hunter", paladin.sections.swingTimerAutoShot.info.show(), true)
	class = "WARRIOR"

	local page = Load(nil).pages.swingTimer
	local cards = {}

	AUI.can.swingTimer = nil
	UnitClass, C_Spell = realClass, realSpell
	Equal("its title, under the Unit Frames header", page.info.title .. " " .. page.info.under,
		"Swing Timer unitFramesHeader")
	Equal("headed by the module's switch, off", page.info.switch.path .. "=" .. tostring(page.info.switch.default),
		"swingTimer.enabled=false")
	Equal("with a preview in and out of range, and queued", #page.preview.states, 3)

	for _, section in ipairs(page.sections) do
		local ids = {}

		for _, setting in ipairs(section.settings) do
			ids[#ids + 1] = setting.id
		end

		cards[#cards + 1] = section.title .. ": " .. table.concat(ids, " ")
	end

	Equal("its cards", table.concat(cards, " | "), "Blizzard's Swing Timer:  | Bars: showMH showOH showR alwaysShowRows "
		.. "shieldRow combineHands visibility hideWhenIdle texture depleteFill spark time label | Size: width height spacing | Range: rangeCheck outOfRangeAlpha | "
		.. "Colors: classColor mhColor ohColor rColor background | Queued Attacks: queueHighlight queueColor cleaveColor | "
		.. "Seal Colors: sealColors sealRighteousColor sealCrusaderColor sealCommandColor sealJusticeColor sealLightColor "
		.. "sealWisdomColor sealFuryColor sealMartyrdomColor | Swing End Window: swingWindow swingWindowTime swingWindowColor "
		.. "windowLatency | Auto Shot Window: autoShotWindow autoShotStandColor autoShotMovingColor | Border: borderStyle borderColor showShadow shadowSize shadowColor | "
		.. "Text: font outline textSize")

	local note = page.sections.swingTimerBlizzard
	local real = C_CVar

	C_CVar = { GetCVarBool = function()
		return true
	end }
	Equal("the note shows while Blizzard's timer is on", note.info.show(), true)
	C_CVar = { GetCVarBool = function()
		return false
	end }
	Equal("and not while it is off", note.info.show(), false)
	C_CVar = real
	Load(nil)
end)()

-- Copy From -----------------------------------------------------------------------------------------------

;(function()
	local Options = AUI.UnitFrameOptions
	local FrameCopy = AUI.SettingsFrameCopy
	local Schema = AUI.Schema
	local window = Load(nil)
	local unitPages = window.pages
	local closed, recorded, flashed = 0, nil, nil

	function lib.CloseMenus()
		closed = closed + 1
	end

	function window:RecordChange(info)
		recorded = info
	end

	function window:FlashSettings(settings)
		flashed = settings

		return #settings
	end

	local function Own(key, rest)
		return Options:Path(key, rest)
	end

	local function Pick(card)
		local rows = {}
		local menu = {}

		function menu.Action(_, text, onClick, options)
			rows[#rows + 1] = { text = text, onClick = onClick, options = options }
		end

		function menu.Hint(_, text)
			rows[#rows + 1] = { text = text }
		end

		card.linkMenu.build(menu)

		return rows
	end

	local page = { id = "copyCheck", settings = {
		width = { id = "width", path = Own("target", "width") },
		height = { id = "height", path = Own("target", "height") },
	} }
	local size = { title = "Size" }

	function size:LinkMenu(info)
		self.linkMenu = info
	end

	-- Plans
	local changes, shared = FrameCopy:Plan(Own("player", ""), Own("target", ""), { "tooltip." })
	Equal("Interaction: both settings shared, none differ", #changes .. " " .. shared, "0 2")

	Profile:Set(Own("player", "tooltip.enabled"), false)
	changes = FrameCopy:Plan(Own("player", ""), Own("target", ""), { "tooltip." })
	Equal("a difference is counted", #changes, 1)
	Equal("and names the target's path", changes[1].path, Own("target", "tooltip.enabled"))
	Equal("with the source's value", changes[1].value, false)
	Profile:Set(Own("player", "tooltip.enabled"), true)

	_, shared = FrameCopy:Plan(Own("player", ""), Own("target", ""), { "power." })
	Equal("Player has no power card to give", shared, 0)
	_, shared = FrameCopy:Plan(Own("target", ""), Own("player", ""), { "fade." })
	Equal("idle and range fades share nothing", shared, 0)

	-- A setting following a shared one stays following.
	local texture = Own("target", "bars.texture")

	Profile:Set(texture, "Flat")
	changes = FrameCopy:Plan(Own("player", ""), Own("target", ""), { "bars." })
	Equal("following on the source clears the target", #changes, 1)
	Equal("to nil", changes[1].value, nil)
	Profile:Set(texture, nil)
	Profile:Set(Own("player", "bars.texture"), "Flat")
	changes = FrameCopy:Plan(Own("player", ""), Own("target", ""), { "bars." })
	Equal("an own value copies", changes[1].value, "Flat")
	Profile:Set(Own("player", "bars.texture"), nil)
	changes = FrameCopy:Plan(Own("player", ""), Own("target", ""), { "bars." })
	Equal("both following, nothing to do", #changes, 0)

	-- Positions and switches are outside every scope.
	for name, scope in pairs(FrameCopy.SCOPES) do
		for _, entry in ipairs(scope) do
			Equal(name .. " holds no switch or place", entry ~= "enabled" and entry ~= "position" and entry ~= "position.",
				true)
		end
	end

	-- Indicators only cover what both frames have.
	changes = FrameCopy:Plan(Own("player", ""), Own("target", ""), FrameCopy.SCOPES.indicators)

	for _, change in ipairs(changes) do
		Equal(change.path .. " is the target's", Schema:Field(change.path) ~= nil, true)
		Equal(change.path .. " is no resting indicator", change.path:find("resting", 1, true), nil)
	end

	-- The menu, one Undo step and the flash.
	local width, height = Profile:Get(Own("target", "width")), Profile:Get(Own("target", "height"))

	FrameCopy:Link(size, page, Own("target", ""), FrameCopy.SCOPES.size, {
		{ title = "Player", base = Own("player", "") },
	})
	Equal("the link shows while a source shares settings", size.linkMenu.show(), true)
	Profile:Set(Own("player", "width"), width + 10)
	Profile:Set(Own("player", "height"), height + 4)

	local rows = Pick(size)

	Equal("the row counts what differs", rows[1].text, "Player (" .. (Profile:Get(Own("player", "reverse"))
		== Profile:Get(Own("target", "reverse")) and 2 or 3) .. " different)")

	-- Hovering a row previews it without saving anything.
	local drawn = function()
		return Profile:Get(Own("target", "width")), Profile:Get(Own("target", "height"))
	end
	local saved = Profile.config
	local refreshed = window.refreshed
	local fired = 0
	local hook = function()
		fired = fired + 1
	end

	AUI.Callbacks:Register("Profile", page, hook)
	Equal("nothing is on trial before a hover", (FrameCopy:Draw(page, drawn)), width)
	rows[1].options.onEnter()
	Equal("a page with no preview takes no trial", FrameCopy.trial, nil)
	page.preview = {}
	rows[1].options.onEnter()
	Equal("a hover redraws", window.refreshed, refreshed + 1)

	local trialWidth, trialHeight = FrameCopy:Draw(page, drawn)

	Equal("the preview draws the source's width", trialWidth, width + 10)
	Equal("and height", trialHeight, height + 4)
	Equal("the profile is back after the draw", Profile.config, saved)
	Equal("the setting keeps its own value", Profile:Get(Own("target", "width")), width)
	Equal("another page draws its own values", (FrameCopy:Draw({}, drawn)), width)
	Equal("a failing draw is reported", pcall(FrameCopy.Draw, FrameCopy, page, function()
		error("broken")
	end), false)
	Equal("and still puts the profile back", Profile.config, saved)
	rows[1].options.onLeave()
	Equal("leaving ends the trial", FrameCopy.trial, nil)
	Equal("and redraws", window.refreshed, refreshed + 2)
	rows[1].options.onLeave()
	Equal("a second leave does nothing", window.refreshed, refreshed + 2)
	Equal("nothing announced a change", fired, 0)
	AUI.Callbacks:Unregister("Profile", page)
	rows[1].options.onEnter()
	rows[1].onClick()
	Equal("a pick ends the trial", FrameCopy.trial, nil)
	Equal("a pick closes the menu", closed, 1)
	Equal("and applies at once", Profile:Get(Own("target", "width")), width + 10)
	Equal("every value", Profile:Get(Own("target", "height")), height + 4)
	Equal("as one Undo step", recorded.paths[1].before ~= nil and recorded.page, "copyCheck")
	Equal("that holds what was there", recorded.paths[1].before, width)
	Equal("the changed rows flash", #flashed, 2)
	Equal("the menu then shows no differences", Pick(size)[1].text, "Player (no differences)")
	Equal("the menu row has no action", Pick(size)[1].onClick, nil)

	for _, change in ipairs(recorded.paths) do
		Profile:Set(change.path, change.before)
	end

	Equal("put back", Profile:Get(Own("target", "width")), width)
	Profile:Set(Own("player", "width"), width)
	Profile:Set(Own("player", "height"), height)

	-- All Frames' Cast Bars copies from the standalone bar.
	changes, shared = FrameCopy:Plan("castBar.", Options.ALL .. "castBars.")
	Equal("the standalone bar shares its look with All Frames", shared > 0, true)
	Equal("its size stays out", Schema:Field(Options.ALL .. "castBars.width"), nil)

	-- Which cards carry the link.
	local targetCards = unitPages.unitFrameTarget.sections

	for _, id in ipairs({ "targetSize", "targetBars", "targetHealth", "targetPortrait", "targetText", "targetbuffs",
		"targetdebuffs", "targetIndicators", "targetInteraction" }) do
		Equal(id .. " offers the Player", targetCards[id].linkMenu.show(), true)
	end

	Equal("the target of target has a power card", targetCards.targetPower.linkMenu.show(), true)

	local totCards = unitPages.unitFrameTargetTarget.sections

	for _, id in ipairs({ "targettargetSize", "targettargetBars", "targettargetHealth", "targettargetPower",
		"targettargetText", "targettargetIndicators", "targettargetInteraction" }) do
		Equal(id .. " offers another frame", totCards[id].linkMenu.show(), true)
	end

	for _, id in ipairs({ "targettargetPortrait", "targettargetbuffs", "targettargetdebuffs", "targettargetCastBar",
		"targettargetFading" }) do
		Equal("the target of target has no " .. id, totCards[id], nil)
	end

	Equal("the target of target's text offers the Status Line", totCards.targettargetText.settings.statusLine ~= nil, true)
	Equal("the target's does not", targetCards.targetText.settings.statusLine, nil)

	if targetCards.targetCastBar then
		Equal("nor a cast bar card", targetCards.targetCastBar.linkMenu.show(), false)
	end

	Equal("nor shared fades", targetCards.targetFading.linkMenu.show(), false)
	Equal("All Frames' Cast Bars offers the standalone bar",
		unitPages.unitFramesAll.sections.allFramesCastBars.linkMenu.show(), true)
	Equal("no link on Player Resources' cards", unitPages.unitFrameResources.sections.playerPowerBars.linkMenu, nil)
end)()

io.stdout:write(("check_settings: %d checks passed\n"):format(client.checks))
