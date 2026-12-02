local AUI = select(2, ...)

local L = AUI.L
local lib = LibStub("LibAeonSettings-1.0")

-- The tray slots' labels.
local TRAY_NAMES = { racial = "Racial", healthstone = "Healthstone", healing = "Healing Potion", mana = "Mana Potion",
	bandage = "Bandage" }
-- The Text Position choices' labels.
local POSITION_NAMES = { TOP = "Top", MIDDLE = "Middle", BOTTOM = "Bottom" }
-- Each bar's Blizzard fill, by its name in the Texture list.
local BLIZZARD_TEXTURE_NAMES = { health = "Blizzard Health", power = "Blizzard Power" }

---Blizzard's player frame page, under the Unit Frames header after Player: the Name, Health, Power, Spell Tray and Ammo
---Gauge cards.
---@class AUISettingsBlizzardPlayer
local SettingsBlizzardPlayer = {}
AUI.SettingsBlizzardPlayer = SettingsBlizzardPlayer

---The text's font rows, inside its Text details row: Font, Size and Outline.
---@param card table
---@param text string a `TEXTS` key or `AMMO_TEXT` of the player frame's options
---@param details string the details row's ID
function SettingsBlizzardPlayer:DeclareFont(card, text, details)
	local Settings, Options = AUI.Settings, AUI.BlizzardPlayerOptions

	local function Path(field)
		return Options:TextPath(text, field)
	end

	card:Dropdown({
		id = text .. "Font",
		label = L["Font"],
		path = Path("font"),
		default = Settings:Default(Path("font")),
		details = details,
		picker = "font",
	})
	card:Slider({
		id = text .. "Size",
		label = L["Size"],
		path = Path("size"),
		default = Settings:Default(Path("size")),
		details = details,
		min = Options.MIN_SIZE,
		max = Options.MAX_SIZE,
		step = 1,
	})
	card:Dropdown({
		id = text .. "Outline",
		label = L["Outline"],
		path = Path("outline"),
		default = Settings:Default(Path("outline")),
		details = details,
		options = lib.OUTLINES,
	})
end

---A Text details row whose summary names the text's font and size.
---@param card table
---@param text string a `TEXTS` key or `AMMO_TEXT` of the player frame's options
---@param depends string? the switch the row is shown under
---@return string details the row's ID
function SettingsBlizzardPlayer:DeclareTextDetails(card, text, depends)
	local Options = AUI.BlizzardPlayerOptions
	local id = text .. "Text"

	card:Details({
		id = id,
		label = L["Text"],
		depends = depends,
		summary = function()
			local Profile = AUI.Profile

			return ("%s, %d"):format(tostring(Profile:Get(Options:TextPath(text, "font"))),
				Profile:Get(Options:TextPath(text, "size")) or 0)
		end,
	})

	return id
end

---A Texture dropdown: Blizzard's own fill among the bar textures and Blizzard's bar atlases from Shared Media.
---@param card table
---@param bar string a `BARS` key of the player frame's options
function SettingsBlizzardPlayer:DeclareTexture(card, bar)
	local Settings, Options = AUI.Settings, AUI.BlizzardPlayerOptions
	local path = Options:TextPath(bar, "texture")

	card:Dropdown({
		id = bar .. "Texture",
		label = L["Texture"],
		path = path,
		default = Settings:Default(path),
		picker = "texture",
		options = { { value = Options.BLIZZARD_TEXTURE, text = L[BLIZZARD_TEXTURE_NAMES[bar]],
			atlas = Options:SampleAtlas(bar, C_Texture.GetAtlasInfo) } },
	})
end

---@param card table
---@param bar string a `BARS` key of the player frame's options
---@param details string the Text details row's ID
function SettingsBlizzardPlayer:DeclareInset(card, bar, details)
	local Settings, Options = AUI.Settings, AUI.BlizzardPlayerOptions
	local path = Options:TextPath(bar, "inset")

	card:Slider({
		id = bar .. "TextInset",
		label = L["Text Inset"],
		description = L["Moves the left and right texts in from the bar's ends."],
		path = path,
		default = Settings:Default(path),
		details = details,
		min = 0,
		max = Options.MAX_INSET,
		step = 1,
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
	self:DeclareFont(name, "name", self:DeclareTextDetails(name, "name"))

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
	self:DeclareTexture(health, "health")

	local healthText = self:DeclareTextDetails(health, "health")

	health:Dropdown({
		id = "healthTextPosition",
		label = L["Position"],
		path = Options.HEALTH_TEXT_PATH,
		default = Settings:Default(Options.HEALTH_TEXT_PATH),
		details = healthText,
		options = positions,
	})
	self:DeclareInset(health, "health", healthText)
	self:DeclareFont(health, "health", healthText)

	local power = page:Section("blizzardPlayerPower", POWER_TYPE_POWER)

	self:DeclareTexture(power, "power")

	local powerText = self:DeclareTextDetails(power, "power")

	self:DeclareInset(power, "power", powerText)
	self:DeclareFont(power, "power", powerText)

	local tray = page:Section("blizzardPlayerTray", L["Spell Tray"])

	tray:Checkbox({
		id = "tray",
		label = L["Show Spell Tray"],
		description = L["Your racial and best consumables under the frame, with their cooldowns."],
		path = Options.TRAY_PATH,
		default = Settings:Default(Options.TRAY_PATH),
	})
	tray:Details({
		id = "traySlots",
		label = L["Slots"],
		depends = "tray",
		summary = function()
			local shown = 0

			for _, slot in ipairs(Options.TRAY_SLOTS) do
				if AUI.Profile:Get(Options:TrayPath(slot)) == true then
					shown = shown + 1
				end
			end

			return ("%d/%d"):format(shown, #Options.TRAY_SLOTS)
		end,
	})

	for _, slot in ipairs(Options.TRAY_SLOTS) do
		local path = Options:TrayPath(slot)

		tray:Checkbox({ id = "tray" .. slot, label = L[TRAY_NAMES[slot]], path = path, default = Settings:Default(path),
			details = "traySlots" })
	end

	local ammo = page:Section("blizzardPlayerAmmo", L["Ammo Gauge"])

	ammo:Checkbox({
		id = "ammo",
		label = L["Show Ammo Gauge"],
		description = L["Shows your equipped ammo and how much is left on the player portrait."],
		path = Options.AMMO_PATH,
		default = Settings:Default(Options.AMMO_PATH),
	})
	self:DeclareFont(ammo, Options.AMMO_TEXT, self:DeclareTextDetails(ammo, Options.AMMO_TEXT, "ammo"))
end

AUI.Modules:Register({
	group = "unitFrames",
	order = 25,
	page = SettingsBlizzardPlayer,
	start = function()
		AUI.BlizzardPlayerFrame:Start()
	end,
})
