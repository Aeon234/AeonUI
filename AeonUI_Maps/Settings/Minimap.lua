local AUI = select(2, ...)

local L = AUI.L

---The Minimap page, under the Maps header: the module's switch, then the map's size and border. Blizzard's Edit Mode
---places the minimap.
---@class AUISettingsMinimap
local SettingsMinimap = {}
AUI.SettingsMinimap = SettingsMinimap

---@return table[] options the border styles this client can draw
function SettingsMinimap:BorderOptions()
	local options = { { value = "FOREVER_MINIMAL_SHADED", text = L["Forever Minimal Shaded"] } }

	if AUI.can.bronzeBorder then
		options[#options + 1] = { value = "BRONZE", text = L["Bronze"] }
	end

	return options
end

---@param window table
function SettingsMinimap:Declare(window)
	local Settings = AUI.Settings
	local page = window:Page("minimap", {
		title = MINIMAP_LABEL,
		description = L["Restyles Blizzard's minimap, which Edit Mode moves. Turning it on or off needs a reload."],
		under = "mapsHeader",
		icon = AUI.Media.sidebar.minimap,
		iconTint = true,
		switch = { path = "minimap.enabled", default = Settings:Default("minimap.enabled") },
	})

	if not page then
		return
	end

	local map = page:Section("map", L["Map"])

	map:Slider({
		id = "size",
		resettable = true,
		label = L["Map Size"],
		path = "minimap.size",
		default = Settings:Default("minimap.size"),
		min = 100,
		max = 150,
		step = 10,
		format = "percent",
	})
	map:Dropdown({
		id = "borderStyle",
		label = L["Border Style"],
		path = "minimap.border.style",
		default = Settings:Default("minimap.border.style"),
		options = self:BorderOptions(),
	})

	if AUI.can.minimapDiel then
		map:Dropdown({
			id = "dielCorner",
			label = L["Day and Night"],
			path = "minimap.diel.corner",
			default = Settings:Default("minimap.diel.corner"),
			options = {
				{ value = "BOTTOMLEFT", text = L["Bottom Left"] },
				{ value = "BOTTOMRIGHT", text = L["Bottom Right"] },
				{ value = "TOPLEFT", text = L["Top Left"] },
				{ value = "TOPRIGHT", text = L["Top Right"] },
			},
		})
	end

	self:DeclareHeader(page)
	self:DeclareCoordinates(page)
end

---The Header card: where the row of tracking, zone text, calendar and addon compartment sits, and which buttons it
---shows.
---@param page table
function SettingsMinimap:DeclareHeader(page)
	if not AUI.can.minimapHeader then
		return
	end

	local Settings = AUI.Settings
	local header = page:Section("header", L["Header"])

	header:Dropdown({
		id = "headerPosition",
		label = L["Position"],
		path = "minimap.header.position",
		default = Settings:Default("minimap.header.position"),
		options = {
			{ value = "TOP", text = L["Top"] },
			{ value = "BOTTOM", text = L["Bottom"] },
		},
	})
	header:Slider({
		id = "headerOffset",
		resettable = true,
		label = L["Y Offset"],
		path = "minimap.header.offset",
		default = Settings:Default("minimap.header.offset"),
		min = 0,
		max = 10,
		step = 1,
	})
	header:Checkbox({
		id = "calendar",
		label = L["Calendar"],
		path = "minimap.calendar.enabled",
		default = Settings:Default("minimap.calendar.enabled"),
	})
	header:Checkbox({
		id = "compartment",
		label = L["Addon Compartment"],
		path = "minimap.compartment.enabled",
		default = Settings:Default("minimap.compartment.enabled"),
	})
end

---The Coordinates card: Blizzard's own switch for them, then their place, text size and background.
---@param page table
function SettingsMinimap:DeclareCoordinates(page)
	local Settings, Coordinates = AUI.Settings, AUI.MinimapCoordinates
	local coordinates = page:Section("coordinates", L["Coordinates"])

	coordinates:Checkbox({
		id = "coordinates",
		label = HUD_EDIT_MODE_SETTING_MINIMAP_PLAYER_COORDS,
		get = function()
			return Coordinates:IsShown()
		end,
		set = function(value)
			Coordinates:SetShown(value)
		end,
	})
	coordinates:Dropdown({
		id = "coordinatesPosition",
		label = L["Position"],
		path = "minimap.coordinates.position",
		default = Settings:Default("minimap.coordinates.position"),
		depends = "coordinates",
		options = {
			{ value = "BELOW", text = L["Below Map"] },
			{ value = "ABOVE", text = L["Above Map"] },
			{ value = "INSIDE_BOTTOM", text = L["Inside Bottom"] },
			{ value = "INSIDE_TOP", text = L["Inside Top"] },
		},
	})

	for _, axis in ipairs({ "x", "y" }) do
		local path = "minimap.coordinates." .. axis

		coordinates:Slider({
			id = "coordinates" .. axis:upper(),
			resettable = true,
			label = L[axis == "x" and "X Offset" or "Y Offset"],
			path = path,
			default = Settings:Default(path),
			depends = "coordinates",
			min = -50,
			max = 50,
			step = 1,
		})
	end

	coordinates:Slider({
		id = "coordinatesSize",
		resettable = true,
		label = FONT_SIZE,
		path = "minimap.coordinates.size",
		default = Settings:Default("minimap.coordinates.size"),
		depends = "coordinates",
		min = 8,
		max = 20,
		step = 1,
	})
	coordinates:Checkbox({
		id = "coordinatesBackground",
		label = BACKGROUND,
		path = "minimap.coordinates.background",
		default = Settings:Default("minimap.coordinates.background"),
		depends = "coordinates",
	})
end

AUI.Modules:Register({
	group = "maps",
	page = SettingsMinimap,
	start = function()
		AUI.Minimap:Start()
	end,
	reloadNeeded = function()
		return AUI.Minimap:ReloadNeeded()
	end,
})
