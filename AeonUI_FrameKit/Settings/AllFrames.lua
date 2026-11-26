local AUI = select(2, ...)

local L = AUI.L
local Options = AUI.UnitFrameOptions

---What All Frames and the frame and player bar pages share: choice labels, the border styles' choices and traits, and
---the power color rows. AeonUI_UnitFrames' All Frames page reads through to this.
---@class AUISettingsFrameShared
---@field PRECISION_LABELS table<string, string>
---@field HEALTH_MODE_LABELS table<string, string>
---@field HEALTH_BACKGROUND_LABELS table<string, string>
---@field ORIENTATION_LABELS table<string, string>
---@field CORNER_LABELS table<string, string>
---@field POWER_MODE_LABELS table<string, string>
---@field POWER_BACKGROUND_LABELS table<string, string>
local SettingsAllFrames = {
	PRECISION_LABELS = {
		default = L["Short"],
		decimal = L["Short With One Decimal"],
	},
	HEALTH_MODE_LABELS = {
		classReaction = L["Class / Reaction"],
		custom = L["Custom"],
		classic = L["Classic"],
		stops = L["Custom Stops"],
		classFade = L["Class Fade"],
	},
	HEALTH_BACKGROUND_LABELS = {
		custom = L["Bar Background"],
		classReaction = L["Class / Reaction"],
	},
	ORIENTATION_LABELS = {
		HORIZONTAL = L["Horizontal"],
		VERTICAL = L["Vertical"],
	},
	CAST_SIDE_LABELS = {
		LEFT = L["Left"],
		RIGHT = L["Right"],
	},
	CAST_STRATA_LABELS = {
		BACKGROUND = L["Background"],
		LOW = L["Low"],
		MEDIUM = L["Medium"],
		HIGH = L["High"],
		DIALOG = L["Dialog"],
	},
	CAST_TIME_LABELS = {
		REMAINING = L["Remaining"],
		ELAPSED = L["Elapsed"],
		REMAINING_TOTAL = L["Remaining / Total"],
		ELAPSED_TOTAL = L["Elapsed / Total"],
	},
	POWER_MODE_LABELS = {
		type = L["Power Type"],
		class = CLASS,
		custom = L["Custom"],
	},
	POWER_BACKGROUND_LABELS = {
		custom = L["Bar Background"],
		power = L["Power Color"],
	},
	CORNER_LABELS = {
		BOTTOMRIGHT = L["Bottom Right"],
		BOTTOMLEFT = L["Bottom Left"],
		TOPRIGHT = L["Top Right"],
		TOPLEFT = L["Top Left"],
		CENTER = L["Center"],
	},
}
AUI.SettingsAllFrames = SettingsAllFrames

---@param values string[]
---@param labels table<string, string>
---@return table[] options
local function ChoiceOptions(values, labels)
	local options = {}

	for index, value in ipairs(values) do
		options[index] = { value = value, text = labels[value] }
	end

	return options
end

---@return table[] options AeonUI's border styles, then LibSharedMedia's borders under a heading
function SettingsAllFrames.BorderOptions()
	local options = {
		{ value = "FOREVER_MINIMAL", text = L["Forever Minimal"] },
		{ value = "FOREVER", text = L["Forever"] },
		{ value = "SLATE", text = L["Slate"] },
		{ value = "THIN_LINE", text = L["Thin Line"] },
		{ value = "NONE", text = NONE },
	}
	local names = AUI.Media:BorderNames()

	if #names > 0 then
		options[#options + 1] = { title = true, text = L["Shared Media"] }

		for _, name in ipairs(names) do
			options[#options + 1] = { value = name, text = name }
		end
	end

	return options
end

---Declares the power color rows All Frames and a power bar's card share.
---@param card table
---@param make fun(id: string, label: string, field: string, extra: table?): table builds a setting for a field under `powerColors.`
---@param read fun(field: string): any the current value of a field under `powerColors.`
---@param group fun(name: string, label: string?, summary: (fun(): string)?): string? the detail row a named group goes in, nil for the card itself
function SettingsAllFrames:DeclarePowerColors(card, make, read, group)
	card:Dropdown(make("powerMode", L["Power Color"], "mode", {
		options = ChoiceOptions(Options.POWER_MODES, self.POWER_MODE_LABELS),
	}))

	local colors = group("colors")

	card:Color(make("powerCustom", L["Custom Color"], "color", {
		details = colors,
		show = function()
			return read("mode") == "custom"
		end,
	}))

	local background = group("background", L["Background"], function()
		return self.POWER_BACKGROUND_LABELS[read("background")]
	end)

	card:Dropdown(make("powerBackground", L["Background Color"], "background", {
		details = background,
		options = ChoiceOptions(Options.POWER_BACKGROUNDS, self.POWER_BACKGROUND_LABELS),
	}))
	card:Slider(make("powerFillAlpha", L["Fill Opacity"], "fillAlpha", {
		details = background,
		min = 0,
		max = 100,
		step = 5,
		format = "percent",
	}))

	local gradient = group("gradient", L["Gradient"], function()
		return read("gradient") and L["On"] or OFF
	end)

	card:Checkbox(make("powerGradient", L["Gradient"], "gradient", { details = gradient }))
	card:Dropdown(make("powerGradientDirection", L["Gradient Direction"], "gradientDirection", {
		details = gradient,
		depends = "powerGradient",
		options = ChoiceOptions(Options.ORIENTATIONS, self.ORIENTATION_LABELS),
	}))
	card:Color(make("powerGradientColor", L["Gradient End Color"], "gradientColor", {
		details = gradient,
		depends = "powerGradient",
		hasOpacity = true,
	}))
end

---@param style string a border style
---@return boolean thick the style has a thickness
function SettingsAllFrames:HasThickness(style)
	return style ~= "THIN_LINE" and style ~= "NONE"
end

---@param style string a border style
---@return boolean tinted the style is drawn in the Border Color
function SettingsAllFrames:HasTint(style)
	return style ~= "THIN_LINE" and style ~= "NONE" and style ~= "FOREVER"
end

---@param style string a border style
---@return boolean colored hovering draws the style in the Hover Color, rather than lightening it
function SettingsAllFrames:HasHoverColor(style)
	return style ~= "NONE" and not Options.LIGHTENED[style]
end
