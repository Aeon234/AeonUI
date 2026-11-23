local AUI = select(2, ...)

local L = AUI.L
local lib = LibStub("LibAeonSettings-1.0")

---The Player Frame page, under the Blizzard Frames header: the Name, Health Text and Power Text cards.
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

	local page = window:Page("blizzardPlayerFrame", {
		title = L["Player Frame"],
		under = "blizzardFramesHeader",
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
	self:DeclareFont(page:Section("blizzardPlayerHealth", L["Health Text"]), "health")
	self:DeclareFont(page:Section("blizzardPlayerPower", L["Power Text"]), "power")
end

AUI.Modules:Register({
	group = "blizzardFrames",
	page = SettingsBlizzardPlayer,
	start = function()
		AUI.BlizzardPlayerFrame:Start()
	end,
})
