local AUI = select(2, ...)

local L = AUI.L
local Controls = AUI.Controls
local Store = AUI.Store

-- The toolbar's size, how far it lies under the screen's top edge, and how tall the strip is that drags it, in units.
local WIDTH = 816
local HEIGHT = 96
local TOP_OFFSET = 16
local TITLE_HEIGHT = 40

-- What the row of controls keeps free at the sides and at the bottom, and between two controls, in units.
local SIDE = 26
local BOTTOM = 26
local SPACING = 10

-- How wide the grid's slider is, with its two buttons, in units.
local SLIDER_WIDTH = 158

-- How far the slider's value reaches past its right end, and how far a checkbox's text lies from its box, in units.
local SLIDER_VALUE = 27
local CHECKBOX_SPACING = 4

-- The toolbar's frame level. The movers share its strata and lie under it, a selected one too.
local LEVEL = 100

-- The unsaved count's color, #9A9A9A.
local GRAY = 154 / 255

---Edit mode's toolbar: the grid's size, Snap, Outline, the count of unsaved moves, Revert and Save. It shows and
---hides with edit mode.
---@class AUIToolbar
---@field frame Frame! set by `Create`, as are the rest
---@field grid MinimalSliderWithSteppersTemplate! the slider
---@field snap CheckButton!
---@field count FontString!
---@field revert Button!
---@field save Button!
local Toolbar = {}
AUI.Toolbar = Toolbar

---Creates the strip over the title that moves the toolbar while it is dragged.
---@param frame Frame
local function CreateHandle(frame)
	local handle = CreateFrame("Frame", nil, frame)

	local function Stop()
		frame:StopMovingOrSizing()
	end

	handle:SetPoint("TOPLEFT")
	handle:SetPoint("TOPRIGHT")
	handle:SetHeight(TITLE_HEIGHT)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function()
		frame:StartMoving()
		-- The client would otherwise save the place and restore it at the next login.
		frame:SetUserPlaced(false)
	end)
	handle:SetScript("OnDragStop", Stop)
	-- Combat hides a toolbar that is being dragged.
	handle:SetScript("OnHide", Stop)
end

---Creates a checkbox with a text at its right. A click on the text counts as one on the box. The caller places the box.
---@param frame Frame
---@param text string
---@param onChange fun(checked: boolean)
---@return CheckButton checkbox
---@return FontString label
local function CreateOption(frame, text, onChange)
	local checkbox = Controls:Checkbox(frame, onChange)
	local label = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")

	label:SetPoint("LEFT", checkbox, "RIGHT", CHECKBOX_SPACING, 0)
	label:SetText(text)
	checkbox:SetHitRectInsets(0, -CHECKBOX_SPACING - label:GetStringWidth(), 0, 0)

	return checkbox, label
end

---Creates the toolbar. Runs once, when edit mode first opens.
---@param root Frame
function Toolbar:Create(root)
	local EditMode = AUI.EditMode
	local grid, snap = EditMode.settings.grid, EditMode.settings.snap
	local frame = Controls:Dialog("AeonUIEditModeToolbar", root, HUD_EDIT_MODE_MENU, function()
		EditMode:Close()
	end)
	local save = Controls:Button(frame, SAVE, function()
		EditMode:Save()
	end)
	local revert = Controls:Button(frame, REVERT, function()
		EditMode:Revert()
	end)
	local count = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
	local label = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")
	local slider = Controls:Slider(frame, grid, function(value)
		AUI.Grid:SetSpacing(value)
	end)
	local snapBox, snapText = CreateOption(frame, snap.label --[[@as string]], function(checked)
		Store:Set(snap, checked)
	end)
	local outlineBox = CreateOption(frame, L["Outline"], function(checked)
		EditMode:SetOutline(checked)
	end)

	frame:SetFrameStrata("DIALOG")
	frame:SetFrameLevel(LEVEL)
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetPoint("TOP", 0, -TOP_OFFSET)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	CreateHandle(frame)

	save:SetPoint("BOTTOMRIGHT", -SIDE, BOTTOM)
	revert:SetPoint("RIGHT", save, "LEFT", -SPACING, 0)
	count:SetPoint("RIGHT", revert, "LEFT", -SPACING, 0)
	count:SetTextColor(GRAY, GRAY, GRAY)

	slider:SetPoint("LEFT", label, "RIGHT", SPACING, 0)
	slider:SetWidth(SLIDER_WIDTH)
	label:SetPoint("LEFT", frame, "BOTTOMLEFT", SIDE, BOTTOM + save:GetHeight() / 2)
	label:SetText(grid.label)

	snapBox:SetPoint("LEFT", slider, "RIGHT", SLIDER_VALUE + SPACING, 0)
	outlineBox:SetPoint("LEFT", snapText, "RIGHT", SPACING, 0)

	self.grid, self.snap = slider, snapBox
	self.frame, self.count, self.revert, self.save = frame, count, revert, save
end

---Shows the grid's size.
---@param spacing number in layout pixels
function Toolbar:SetGrid(spacing)
	self.grid:SetValue(spacing)
end

---Shows whether dragged movers snap.
---@param snap boolean
function Toolbar:SetSnap(snap)
	self.snap:SetChecked(snap)
end

---Shows how many frames have an unsaved move. Revert and Save are off while there is none.
---@param unsaved integer
function Toolbar:SetUnsaved(unsaved)
	if unsaved > 0 then
		self.count:SetFormattedText(L["%d unsaved"], unsaved)
	else
		self.count:SetText(L["Saved"])
	end

	self.revert:SetEnabled(unsaved > 0)
	self.save:SetEnabled(unsaved > 0)
end
