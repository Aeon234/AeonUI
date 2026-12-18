---@class AUIOptions
---@field RowMixin AUIOptionsRow
---@field PageMixin AUIOptionsPage
---@field Sidebar AUIOptionsSidebar
---@field Window AUIOptionsWindow

---@type AUI, AUIOptions
local AUI, Options = AeonUI, select(2, ...)

local L = AUI.L
local Controls = AUI.Controls
local Geometry = AUI.Geometry
local Pixel = AUI.Pixel
local Schema = AUI.Schema
local Store = AUI.Store

-- A row's height, in units.
local HEIGHT = 26

-- Where a row's label starts, from its left edge; and where its reset icon and its control start, from its middle. In
-- units.
local LABEL_LEFT = 37
local RESET_LEFT = -104
local CONTROL_LEFT = -80

local RESET_SIZE = 16

-- How wide a number's slider is, with its two buttons, and a position's dropdowns and boxes are, in units.
local SLIDER_WIDTH = 200
local POINT_WIDTH = 116
local OFFSET_WIDTH = 48

-- What lies between two parts of one control, and what a box's art takes at its left beyond its own width, in units.
local GAP = 5
local BOX_ART = 5

-- A grayed row's alpha.
local OFF_ALPHA = 0.45

---One row of a settings page: a setting's label, its control and a reset icon, which shows while the value differs from
---the default.
---@class AUIOptionsRow : Frame
---@field setting AUISetting
---@field write fun(setting: AUISetting, value: any) writes a value the row's control gave
---@field display fun(value: any) shows a value in the control
---@field controls table[] the parts of the control that take input; each has `SetEnabled`
---@field reset Button
local RowMixin = {}
Options.RowMixin = RowMixin

---Has the page write a value the row's control gave.
---@param row AUIOptionsRow
---@param value any
local function Write(row, value)
	row.write(row.setting, value)
end

---@param row AUIOptionsRow
---@param text string
---@param after Region the part the text follows
---@return FontString
local function CreatePartLabel(row, text, after)
	local label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")

	label:SetPoint("LEFT", after, "RIGHT", GAP, 0)
	label:SetText(text)

	return label
end

---One function per kind. Each creates the row's control and returns the function that shows a value in it.
---@type table<string, fun(row: AUIOptionsRow): fun(value: any)>
local BUILDERS = {}

BUILDERS.boolean = function(row)
	local checkbox = Controls:Checkbox(row, function(checked)
		Write(row, checked)
	end)

	checkbox:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT, 0)
	row.controls = { checkbox }

	return function(value)
		checkbox:SetChecked(value)
	end
end

BUILDERS.number = function(row)
	local setting = row.setting

	-- The slider also reports a value it was given.
	local function Take(value)
		if value ~= Store:Get(setting) then
			Write(row, value)
		end
	end

	local slider = Controls:Slider(row, setting, Take, true)
	local box = Controls:NumberBox(row, function()
		return Store:Get(setting)
	end, function(value)
		Take(math.max(setting.min or value, math.min(setting.max or value, value)))
	end)

	slider:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT, 0)
	slider:SetWidth(SLIDER_WIDTH)
	box:SetPoint("LEFT", slider, "RIGHT", GAP + BOX_ART, 0)
	row.controls = { slider, box }

	return function(value)
		slider:SetValue(value)
		box:SetText(value)
	end
end

---Returns the size of the frame a position setting places, in layout pixels, from the mover its feature has registered.
---@param position AUISetting
---@return number? width nil when no running feature has a mover for the setting
---@return number? height
local function FindSize(position)
	for _, feature in ipairs(AUI.Features.list) do
		for _, spec in ipairs(feature.owner.movers) do
			if spec.position == position then
				local width, height = spec.width, spec.height

				-- A frame of fixed size names numbers.
				return type(width) == "number" and width or Store:Get(width --[[@as AUISetting]]),
					type(height) == "number" and height or Store:Get(height --[[@as AUISetting]])
			end
		end
	end
end

BUILDERS.position = function(row)
	local setting = row.setting

	local function GetPosition()
		return Store:Get(setting)
	end

	local point, relativePoint, x, y = Controls:Position(row, GetPosition, function(newPoint, newRelativePoint)
		local position = GetPosition()
		local newX, newY = position[3], position[4]
		local width, height = FindSize(setting)

		-- The frame stays where it is and its offsets change, as in edit mode. Without a mover its size is not known,
		-- and the offsets are kept.
		if width and height then
			newX, newY = Geometry:Reanchor(position, newPoint, newRelativePoint, width, height, Pixel:LayoutWidth())
		end

		Write(row, { newPoint, newRelativePoint, newX, newY })
	end, function(newX, newY)
		local position = GetPosition()

		Write(row, { position[1], position[2], newX, newY })
	end)

	point:SetPoint("LEFT", row, "CENTER", CONTROL_LEFT, 0)
	point:SetWidth(POINT_WIDTH)
	relativePoint:SetPoint("LEFT", CreatePartLabel(row, L["To"], point), "RIGHT", GAP, 0)
	relativePoint:SetWidth(POINT_WIDTH)
	x:SetPoint("LEFT", CreatePartLabel(row, L["X"], relativePoint), "RIGHT", GAP + BOX_ART, 0)
	x:SetWidth(OFFSET_WIDTH)
	y:SetPoint("LEFT", CreatePartLabel(row, L["Y"], x), "RIGHT", GAP + BOX_ART, 0)
	y:SetWidth(OFFSET_WIDTH)
	row.controls = { point, relativePoint, x, y }

	return function(value)
		point:Update()
		relativePoint:Update()
		x:SetText(value[3])
		y:SetText(value[4])
	end
end

---@param reset Button
local function ShowResetTip(reset)
	GameTooltip:SetOwner(reset, "ANCHOR_RIGHT")
	GameTooltip:SetText(RESET_TO_DEFAULT)
	GameTooltip:Show()
end

---Creates the row's parts for a setting. The caller places the row and gives it a width.
---@param setting AUISetting one of a declared tree, of a kind that has a row
---@param write fun(setting: AUISetting, value: any) writes a value and has the row shown again
function RowMixin:Init(setting, write)
	local build = BUILDERS[setting.kind]

	if not build then
		error(("AeonUI: there is no settings row for the kind %s."):format(setting.kind))
	end

	local label = self:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	local reset = CreateFrame("Button", nil, self)

	self.setting, self.write, self.reset = setting, write, reset
	self:SetHeight(HEIGHT)

	label:SetPoint("LEFT", LABEL_LEFT, 0)
	label:SetPoint("RIGHT", self, "CENTER", RESET_LEFT - GAP, 0)
	label:SetJustifyH("LEFT")
	label:SetWordWrap(false)
	label:SetText(setting.label)

	reset:SetSize(RESET_SIZE, RESET_SIZE)
	reset:SetPoint("LEFT", self, "CENTER", RESET_LEFT, 0)
	reset:SetNormalAtlas("common-icon-undo")
	reset:SetHighlightAtlas("common-icon-undo", "ADD")
	reset:SetScript("OnEnter", ShowResetTip)
	reset:SetScript("OnLeave", GameTooltip_Hide)
	reset:SetScript("OnClick", function()
		Write(self, setting.default)
	end)

	self.display = build(self)
end

---Shows the setting's value, and the reset icon while that is not the default. A row that is not enabled is grayed and
---takes no input.
---@param enabled boolean
function RowMixin:Refresh(enabled)
	local setting = self.setting
	local value = Store:Get(setting)

	self.display(value)
	self.reset:SetShown(not Schema:Equal(value, setting.default))
	self.reset:SetEnabled(enabled)
	self:SetAlpha(enabled and 1 or OFF_ALPHA)

	for _, control in ipairs(self.controls) do
		control:SetEnabled(enabled)
	end
end
