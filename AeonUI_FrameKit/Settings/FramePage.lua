local AUI = select(2, ...)

local L = AUI.L
local lib = LibStub("LibAeonSettings-1.0")
local Options = AUI.UnitFrameOptions

local TITLES = {
	player = PLAYER,
	target = TARGET,
	targettarget = SHOW_TARGET_OF_TARGET_TEXT,
}

local CONTENT_LABELS = {
	none = NONE,
	name = L["Name"],
	level = L["Level"],
	levelName = L["Name + Level"],
	health = L["Health"],
	healthPercent = L["Health %"],
	healthAndPercent = L["Health + %"],
	missingHealth = L["Missing Health"],
	absorb = L["Absorb"],
	healAbsorb = L["Heal Absorb"],
	power = L["Power"],
	powerPercent = L["Power %"],
}

local SEPARATOR_LABELS = {
	bar = "|",
	dash = "-",
	slash = "/",
	space = L["Space"],
	parentheses = "( )",
	brackets = "[ ]",
	bullet = "•",
}

local ANCHOR_LABELS = {
	TOPLEFT = L["Top Left"],
	TOP = L["Top"],
	TOPRIGHT = L["Top Right"],
	LEFT = L["Left"],
	CENTER = L["Center"],
	RIGHT = L["Right"],
	BOTTOMLEFT = L["Bottom Left"],
	BOTTOM = L["Bottom"],
	BOTTOMRIGHT = L["Bottom Right"],
}

local PLACEMENT_LABELS = {
	inside = L["Inside"],
	edge = L["On Edge"],
	outside = L["Outside"],
}

local COLOR_MODE_LABELS = {
	custom = L["Custom"],
	class = L["Class / Reaction"],
	power = L["Power"],
	difficulty = L["Level Difficulty"],
}

local NAME_FORMAT_LABELS = {
	first = L["First Name"],
	full = L["Full Name"],
}

-- Contents that join two values, and so use the separator.
local COMBINED = { levelName = true, healthAndPercent = true }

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

---The rows a frame page and a player bar page share: settings that follow All Frames, Bars and Text. AeonUI_UnitFrames'
---frame pages read through to this.
---@class AUISettingsFrameRows
---@field spec AUIFrameSpec
local FramePage = {}
FramePage.__index = FramePage
AUI.SettingsFramePage = FramePage
FramePage.ChoiceOptions = ChoiceOptions
FramePage.TITLES = TITLES

---@param spec AUIFrameSpec
---@param prefix string? starts its Bars settings' ids, where a page holds two such cards
---@return AUISettingsFramePage page
function FramePage:New(spec, prefix)
	return setmetatable({ spec = spec, prefix = prefix or "" }, self)
end

---@param id string
---@param label string
---@param path string
---@param extra table? more of the setting's fields
---@return table setting
local function Field(id, label, path, extra)
	local setting = extra or {}

	setting.id, setting.label, setting.path, setting.default = id, label, path, AUI.Settings:Default(path)

	return setting
end

FramePage.Field = Field

---A setting that follows a shared one until changed.
---@param id string
---@param label string
---@param path string
---@param shared string the setting it follows
---@param from string what the setting says it follows
---@param extra table? more of the setting's fields
---@return table setting
local function Inherited(id, label, path, shared, from, extra)
	local setting = Field(id, label, path, extra)

	setting.default = AUI.Settings:Default(shared)
	setting.inherits = {
		from = from,
		get = function()
			return AUI.Profile:Get(shared)
		end,
	}

	return setting
end

---@param paths string[]
---@return string summary "All Frames", or how many of the settings hold their own value
local function InheritSummary(paths)
	local changed = 0

	for _, path in ipairs(paths) do
		if AUI.Profile:IsCustom(path) then
			changed = changed + 1
		end
	end

	return changed > 0 and L["%d changed"]:format(changed) or L["All Frames"]
end

---@return fun(id: string, label: string, field: string, extra: table?): table make a power color setting that follows All Frames
function FramePage:PowerMaker()
	local key = self.spec.key

	return function(id, label, field, extra)
		return Inherited(id, label, Options:Path(key, "powerColors." .. field), Options.ALL .. "powerColors." .. field,
			L["All Frames"], extra)
	end
end

---@param card table
---@param depends string? the switch the row depends on
---@return fun(): string group the one Colors row every group of power colors goes in, declared when first asked for
function FramePage:PowerGroup(card, depends)
	local key = self.spec.key
	local details = key .. "PowerColors"
	local declared = false

	return function()
		if not declared then
			declared = true
			card:Details({
				id = details,
				label = L["Colors"],
				depends = depends,
				summary = function()
					local paths = {}

					for _, field in ipairs(Options.POWER_LOOK) do
						if field ~= "mode" then
							paths[#paths + 1] = Options:Path(key, "powerColors." .. field)
						end
					end

					return InheritSummary(paths)
				end,
			})
		end

		return details
	end
end

---The frame's border and bars, which follow All Frames until changed.
---@param page table
---@param title string? the card's title, when not Bars
---@return table card
function FramePage:DeclareBars(page, title)
	local key = self.spec.key
	local AllFrames = AUI.SettingsAllFrames
	local card = page:Section(key .. "Bars", title or L["Bars"])

	AUI.SettingsFrameCopy:LinkFrame(card, page, key, "bars")
	local details = key .. "BarsLook"
	local from = L["All Frames"]
	local look = { "texture", "background", "borderColor", "lineColor", "borderThickness", "showShadow", "shadowSize",
		"shadowColor" }
	local hover = not self.spec.passive

	local function Own(field)
		return Options:Path(key, "bars." .. field)
	end

	local function Shared(field)
		return Options.ALL .. "bars." .. field
	end

	local function Style()
		return AUI.Profile:Get(Own("borderStyle"))
	end

	local prefix = self.prefix or ""

	card:Dropdown(Inherited(prefix .. "borderStyle", L["Border Style"], Own("borderStyle"), Shared("borderStyle"), from, {
		options = AllFrames.BorderOptions,
		titleCase = false,
	}))
	card:Details({
		id = details,
		label = L["Look"],
		summary = function()
			local paths = {}

			for index, field in ipairs(look) do
				paths[index] = Own(field)
			end

			if hover then
				paths[#paths + 1] = Own("hover")
				paths[#paths + 1] = Own("hoverColor")
			end

			return InheritSummary(paths)
		end,
	})
	card:Dropdown(Inherited(prefix .. "barTexture", L["Bar Texture"], Own("texture"), Shared("texture"), from, {
		details = details,
		picker = "texture",
	}))
	card:Color(Inherited(prefix .. "barBackground", L["Background"], Own("background"), Shared("background"), from, {
		details = details,
		hasOpacity = true,
	}))
	card:Color(Inherited(prefix .. "borderColor", L["Border Color"], Own("borderColor"), Shared("borderColor"), from, {
		details = details,
		show = function()
			return AllFrames:HasTint(Style())
		end,
	}))
	card:Color(Inherited(prefix .. "lineColor", L["Border Color"], Own("lineColor"), Shared("lineColor"), from, {
		details = details,
		hasOpacity = true,
		show = function()
			return Style() == "THIN_LINE"
		end,
	}))
	card:Slider(Inherited(prefix .. "borderThickness", L["Border Thickness"], Own("borderThickness"), Shared("borderThickness"),
		from, {
			details = details,
			min = Options.MIN_BORDER_THICKNESS,
			max = Options.MAX_BORDER_THICKNESS,
			step = 10,
			format = "percent",
			show = function()
				return AllFrames:HasThickness(Style())
			end,
		}))
	card:Checkbox(Inherited(prefix .. "showShadow", L["Show Shadow"], Own("showShadow"), Shared("showShadow"), from, {
		details = details,
	}))
	card:Slider(Inherited(prefix .. "shadowSize", L["Shadow Size"], Own("shadowSize"), Shared("shadowSize"), from, {
		details = details,
		depends = prefix .. "showShadow",
		min = 1,
		max = 10,
		step = 1,
	}))
	card:Color(Inherited(prefix .. "shadowColor", L["Shadow Color"], Own("shadowColor"), Shared("shadowColor"), from, {
		details = details,
		depends = prefix .. "showShadow",
		hasOpacity = true,
	}))

	if not hover then
		return card
	end

	card:Checkbox(Inherited("hover", L["Highlight on Hover"], Own("hover"), Shared("hover"), from, {
		details = details,
		show = function()
			return Style() ~= "NONE"
		end,
	}))
	card:Color(Inherited("hoverColor", L["Hover Color"], Own("hoverColor"), Shared("hoverColor"), from, {
		details = details,
		depends = "hover",
		show = function()
			return AllFrames:HasHoverColor(Style())
		end,
	}))

	return card
end

---A slot's row, opening to what the slot shows and where.
---@param card table
---@param index integer
function FramePage:DeclareSlot(card, index)
	local key = self.spec.key
	local prefix = "slot" .. index
	local details = prefix .. "Details"

	local function SlotField(field)
		return Options:SlotPath(key, index, field)
	end

	local function Extra(extra)
		extra.details = details

		return extra
	end

	card:Details({
		id = details,
		label = L["Text %d"]:format(index),
		summary = function()
			local content = AUI.Profile:Get(SlotField("content"))

			if content == "none" then
				return NONE
			end

			return ("%s, %s"):format(CONTENT_LABELS[content], ANCHOR_LABELS[AUI.Profile:Get(SlotField("anchor"))])
		end,
	})
	card:Dropdown(Field(prefix .. "Content", L["Content"], SlotField("content"), Extra({
		options = ChoiceOptions(Options.CONTENTS, CONTENT_LABELS),
	})))
	card:Dropdown(Field(prefix .. "Separator", L["Separator"], SlotField("separator"), Extra({
		options = ChoiceOptions(Options.SEPARATORS, SEPARATOR_LABELS),
		show = function()
			return COMBINED[AUI.Profile:Get(SlotField("content"))] == true
		end,
	})))
	card:Dropdown(Field(prefix .. "Anchor", L["Anchor"], SlotField("anchor"), Extra({
		options = ChoiceOptions(Options.ANCHORS, ANCHOR_LABELS),
	})))
	card:Dropdown(Field(prefix .. "Placement", L["Placement"], SlotField("placement"), Extra({
		options = ChoiceOptions(Options.PLACEMENTS, PLACEMENT_LABELS),
	})))
	card:Slider(Field(prefix .. "X", L["X Offset"], SlotField("x"), Extra({
		min = -Options.MAX_OFFSET,
		max = Options.MAX_OFFSET,
		step = 1,
	})))
	card:Slider(Field(prefix .. "Y", L["Y Offset"], SlotField("y"), Extra({
		min = -Options.MAX_OFFSET,
		max = Options.MAX_OFFSET,
		step = 1,
	})))
	card:Slider(Field(prefix .. "Width", L["Width %"], SlotField("width"), Extra({
		min = Options.MIN_SLOT_WIDTH,
		max = Options.MAX_SLOT_WIDTH,
		step = 1,
	})))
	card:Dropdown(Field(prefix .. "ColorMode", L["Text Color"], SlotField("colorMode"), Extra({
		options = ChoiceOptions(Options.COLOR_MODES, COLOR_MODE_LABELS),
	})))

	local from = L["Frame Text"]

	local function Text(field)
		return Options:Path(key, "text." .. field)
	end

	card:Dropdown(Inherited(prefix .. "Font", L["Font"], SlotField("font"), Text("font"), from, Extra({
		picker = "font",
	})))
	card:Slider(Inherited(prefix .. "TextSize", L["Size"], SlotField("size"), Text("size"), from, Extra({
		min = Options.MIN_TEXT,
		max = Options.MAX_TEXT,
		step = 1,
	})))
	card:Dropdown(Inherited(prefix .. "Outline", L["Outline"], SlotField("outline"), Text("outline"), from, Extra({
		options = lib.OUTLINES,
	})))
	card:Color(Inherited(prefix .. "Color", COLOR, SlotField("color"), Text("color"), from, Extra({
		show = function()
			return AUI.Profile:Get(SlotField("colorMode")) == "custom"
		end,
	})))
end

---The frame's text style and numbers, which follow All Frames until changed.
---@param card table
function FramePage:DeclareStyle(card)
	local key = self.spec.key
	local details = key .. "TextStyle"
	local from = L["All Frames"]

	local function Own(field)
		return Options:Path(key, field)
	end

	local function Shared(field)
		return Options.ALL .. field
	end

	card:Details({
		id = details,
		label = L["Style"],
		summary = function()
			return InheritSummary({
				Own("text.font"), Own("text.size"), Own("text.outline"), Own("text.color"), Own("numbers.precision"),
				Own("numbers.percentDecimals"),
			})
		end,
	})
	card:Dropdown(Inherited("textFont", L["Font"], Own("text.font"), Shared("text.font"), from, {
		details = details,
		picker = "font",
	}))
	card:Slider(Inherited("textSize", L["Size"], Own("text.size"), Shared("text.size"), from, {
		details = details,
		min = Options.MIN_TEXT,
		max = Options.MAX_TEXT,
		step = 1,
	}))
	card:Dropdown(Inherited("textOutline", L["Outline"], Own("text.outline"), Shared("text.outline"), from, {
		details = details,
		options = lib.OUTLINES,
	}))
	card:Color(Inherited("textColor", COLOR, Own("text.color"), Shared("text.color"), from, { details = details }))
	card:Dropdown(Inherited("precision", L["Number Format"], Own("numbers.precision"), Shared("numbers.precision"),
		from, {
			details = details,
			options = ChoiceOptions(Options.PRECISIONS, AUI.SettingsAllFrames.PRECISION_LABELS),
		}))
	card:Slider(Inherited("percentDecimals", L["Percent Decimals"], Own("numbers.percentDecimals"),
		Shared("numbers.percentDecimals"), from, {
			details = details,
			min = 0,
			max = 1,
			step = 1,
		}))
end

---@param page table
function FramePage:DeclareText(page)
	local key = self.spec.key
	local card = page:Section(key .. "Text", L["Text"])

	AUI.SettingsFrameCopy:LinkFrame(card, page, key, "text")

	for index = 1, self.spec.slots do
		self:DeclareSlot(card, index)
	end

	local statusOptions = { { value = 0, text = NONE } }

	for index = 1, self.spec.slots do
		statusOptions[index + 1] = { value = index, text = L["Text %d"]:format(index) }
	end

	card:Dropdown(Field("status", L["Status Text In"], Options:Path(key, "text.status"), { options = statusOptions }))

	if self.spec.statusLine then
		card:Checkbox(Field("statusLine", L["Status Line"], Options:Path(key, "text.statusLine")))
	end

	if AUI.can.surnames then
		card:Dropdown(Field("nameFormat", L["Name Format"], Options:Path(key, "text.nameFormat"), {
			options = ChoiceOptions(Options.NAME_FORMATS, NAME_FORMAT_LABELS),
		}))
	end

	self:DeclareStyle(card)
end

FramePage.Inherited = Inherited
FramePage.InheritSummary = InheritSummary
FramePage.ANCHOR_LABELS = ANCHOR_LABELS
FramePage.PLACEMENT_LABELS = PLACEMENT_LABELS
