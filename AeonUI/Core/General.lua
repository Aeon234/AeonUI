local AUI = select(2, ...)

local L = AUI.L
local Border = AUI.Border

-- The styles a border may have, in the order a list shows them, and what a list calls each choice.
local STYLES = { "LINE_1", "LINE_2", "FOREVER", "THIN", "NONE" }
local NAMES = {
	DEFAULT = DEFAULT,
	LINE_1 = L["1 Pixel"],
	LINE_2 = L["2 Pixels"],
	FOREVER = L["Forever"],
	THIN = HUD_EDIT_MODE_SETTING_DAMAGE_METER_STYLE_THIN,
	NONE = NONE,
}

---The `general` settings group, which no feature owns: the border every frame has that names none of its own.
---@class AUIGeneral
---@field settings table the group's declared tree
---@field rows (AUISetting|AUIPageHeader)[] the rows of the General page's first tab; an addon adds its sections after
---the base's
---@field tabs AUIPageTab[] the General page's tabs; an addon adds its own after the base's
---@field test string[] the ids of the features the page puts in test mode; an addon adds its own
local General = {}
AUI.General = General

---Has the border kit follow the group: after a write, and when all settings were resolved again.
---@param setting AUISetting? the setting written; nil when all were resolved
local function Follow(setting)
	local db = AUI.db.general

	Border:SetDefault(db.border, db.color, db.artColor, db.shadow)

	-- Another style has other insets, which each feature keeps its content clear of. When all settings were resolved the
	-- store has the features follow.
	if setting == General.settings.border then
		AUI.Features:Refresh()
	end
end

General.settings = AUI.Store:Declare("general", {
	border = { kind = "choice", default = "LINE_1", values = STYLES, names = NAMES, label = EMBLEM_BORDER },
	color = {
		kind = "color",
		default = { 0, 0, 0 },
		label = EMBLEM_BORDER_COLOR,
		tip = L["Tints the 1 Pixel and 2 Pixels borders."],
	},
	artColor = {
		kind = "color",
		default = Border.artColor,
		label = L["Forever and Thin Color"],
		tip = L["Tints the Forever and Thin borders."],
	},
	shadow = { kind = "boolean", default = false, label = L["Shadow"] },
}, Follow)

---Returns the declaration of a frame's own border: the default's style, or one of the frame's own.
---@param apply string the feature method that applies it
---@return AUISetting
function General:FrameBorder(apply)
	local values = { "DEFAULT" }

	for index, style in ipairs(STYLES) do
		values[index + 1] = style
	end

	return {
		kind = "choice",
		default = "DEFAULT",
		values = values,
		names = NAMES,
		label = EMBLEM_BORDER,
		tip = L["Default follows the border chosen for every frame."],
		apply = apply,
	} --[[@as AUISetting]]
end

General.rows = {
	{ header = L["Borders"] },
	General.settings.border,
	General.settings.color,
	General.settings.artColor,
	General.settings.shadow,
}
General.tabs = { { id = "look", label = L["Look"], rows = General.rows } }
General.test = {}

AUI.Pages:Add({
	id = "general",
	group = GENERAL,
	label = GENERAL,
	glyph = "questlog-icon-setting",
	test = General.test,
	tabs = General.tabs,
})
