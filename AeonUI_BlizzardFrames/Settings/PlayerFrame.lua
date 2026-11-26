local AUI = select(2, ...)

local L = AUI.L
local lib = LibStub("LibAeonSettings-1.0")

-- The Text Position choices' labels.
local POSITION_NAMES = { TOP = "Top", MIDDLE = "Middle", BOTTOM = "Bottom" }

---Blizzard's player frame page, under the Unit Frames header after Player: the Name, Health and Power Text cards.
---@class AUISettingsBlizzardPlayer
local SettingsBlizzardPlayer = {}
AUI.SettingsBlizzardPlayer = SettingsBlizzardPlayer

---@param card table
---@param text string a `TEXTS` key of the player frame's options
function SettingsBlizzardPlayer:DeclareFont(card, text)
	local Settings, Options = AUI.Settings, AUI.BlizzardPlayerOptions
	local custom = text .. "CustomFont"

	local function Path(field)
		return Options:TextPath(text, field)
	end

	card:Checkbox({ id = custom, label = L["Custom Font"], path = Path("custom"), default = Settings:Default(Path("custom")) })
	card:Dropdown({
		id = text .. "Font",
		label = L["Font"],
		path = Path("font"),
		default = Settings:Default(Path("font")),
		depends = custom,
		picker = "font",
	})
	card:Slider({
		id = text .. "Size",
		label = L["Size"],
		path = Path("size"),
		default = Settings:Default(Path("size")),
		depends = custom,
		min = Options.MIN_SIZE,
		max = Options.MAX_SIZE,
		step = 1,
	})
	card:Dropdown({
		id = text .. "Outline",
		label = L["Outline"],
		path = Path("outline"),
		default = Settings:Default(Path("outline")),
		depends = custom,
		options = lib.OUTLINES,
	})
end

---@param window table
function SettingsBlizzardPlayer:Declare(window)
	local Settings, Options = AUI.Settings, AUI.BlizzardPlayerOptions

	-- With AeonUI's own frames loaded, the Unit Frames pages hold a Player page of each kind.
	local page = window:Page("blizzardPlayerFrame", {
		title = C_AddOns.IsAddOnLoaded("AeonUI_UnitFrames") and L["Blizzard Player Frame"] or PLAYER,
		under = "unitFramesHeader",
		icon = AUI.Media.sidebar.unitPlayer,
		iconTint = true,
	})

	if not page then
		return
	end

	local name = page:Section("blizzardPlayerName", NAME)

	name:Checkbox({
		id = "centerName",
		label = L["Center Name"],
		path = Options.CENTER_NAME_PATH,
		default = Settings:Default(Options.CENTER_NAME_PATH),
	})
	self:DeclareFont(name, "name")
	local health = page:Section("blizzardPlayerHealth", HEALTH)
	local positions = {}

	for index, value in ipairs(Options.HEALTH_TEXT_POSITIONS) do
		positions[index] = { value = value, text = L[POSITION_NAMES[value]] }
	end

	health:Checkbox({
		id = "classColor",
		label = L["Class-Colored Health"],
		path = Options.CLASS_COLOR_PATH,
		default = Settings:Default(Options.CLASS_COLOR_PATH),
	})
	health:Checkbox({
		id = "hideResource",
		label = L["Hide Resource"],
		description = L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."],
		path = Options.HIDE_RESOURCE_PATH,
		default = Settings:Default(Options.HIDE_RESOURCE_PATH),
	})
	health:Dropdown({
		id = "healthTextPosition",
		label = L["Text Position"],
		path = Options.HEALTH_TEXT_PATH,
		default = Settings:Default(Options.HEALTH_TEXT_PATH),
		options = positions,
	})
	self:DeclareFont(health, "health")
	self:DeclareFont(page:Section("blizzardPlayerPower", L["Power Text"]), "power")
end

AUI.Modules:Register({
	group = "unitFrames",
	order = 25,
	page = SettingsBlizzardPlayer,
	start = function()
		AUI.BlizzardPlayerFrame:Start()
	end,
})
