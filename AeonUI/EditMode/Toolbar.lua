local AUI = select(2, ...)

local L = AUI.L
local Controls = AUI.Controls

-- The toolbar's size, how far it lies under the screen's top edge, and how tall the strip is that drags it, in units.
local WIDTH = 640
local HEIGHT = 96
local TOP_OFFSET = 16
local TITLE_HEIGHT = 40

-- What the row of controls keeps free at the sides and at the bottom, and between two controls, in units.
local SIDE = 26
local BOTTOM = 26
local SPACING = 10

-- How wide the grid's slider is, with its two buttons, in units.
local SLIDER_WIDTH = 158

-- The toolbar's frame level. The movers share its strata and lie under it, a selected one too.
local LEVEL = 100

-- The unsaved count's color, #9A9A9A.
local GRAY = 154 / 255

---Edit mode's toolbar: the grid's size, the count of unsaved moves, Revert and Save. It shows and hides with edit mode.
---@class AUIToolbar
---@field frame Frame! set by `Create`, as are the rest
---@field grid MinimalSliderWithSteppersTemplate! the slider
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

---Creates the toolbar. Runs once, when edit mode first opens.
---@param root Frame
function Toolbar:Create(root)
	local EditMode = AUI.EditMode
	local grid = EditMode.settings.grid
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

	self.grid = slider
	self.frame, self.count, self.revert, self.save = frame, count, revert, save
end

---Shows the grid's size.
---@param spacing number in layout pixels
function Toolbar:SetGrid(spacing)
	self.grid:SetValue(spacing)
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
