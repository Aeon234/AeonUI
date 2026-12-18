local AUI = select(2, ...)

local L = AUI.L
local Controls = AUI.Controls
local Geometry = AUI.Geometry
local Store = AUI.Store

-- The popup's width, how far its first row lies under its top edge, how tall a row is and what is free at the sides and
-- at the bottom, in units.
local WIDTH = 254
local TOP = 42
local ROW_HEIGHT = 32
local SIDE = 26
local BOTTOM = 20

local DROPDOWN_WIDTH = 140

-- The popup's frame level, over the toolbar's.
local LEVEL = 120

---The window beside the selected mover: its anchor, offsets and size, the way back to the default position and the way
---to the frame's settings page. Nothing is created until a mover is first selected.
---@class AUIPopup
---@field mover AUIMover! the selected one, or the last that was
---@field frame Frame? the rest is set with it
---@field title FontString!
---@field point DropdownButton!
---@field relativePoint DropdownButton!
---@field x EditBox!
---@field y EditBox!
---@field width EditBox!
---@field height EditBox!
---@field sizeRows Region[]! the rows of width and height, which a frame of fixed size does not have
---@field reset Button!
---@field settings Button! opens the settings window on the page of the mover's frame
---@field frameHeight number! as last laid out
local Popup = {}
AUI.Popup = Popup

---@param row integer counted from the top
---@return number offset where the row's middle lies against the popup's top edge
local function RowOffset(row)
	return -TOP - (row - 0.5) * ROW_HEIGHT
end

---Puts a control in a row, with its name at the left.
---@param frame Frame
---@param row integer
---@param text string
---@param control Region
---@return FontString label
local function CreateRow(frame, row, text, control)
	local label = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightMedium")

	label:SetPoint("LEFT", frame, "TOPLEFT", SIDE, RowOffset(row))
	label:SetText(text)
	control:SetPoint("RIGHT", frame, "TOPRIGHT", -SIDE, RowOffset(row))

	return label
end

---Creates a box for the mover's width or height.
---@param self AUIPopup
---@param frame Frame
---@param key "width"|"height"
---@return EditBox
local function CreateSizeBox(self, frame, key)
	---@return AUISetting
	local function GetSetting()
		-- The box shows for a mover that has settings for both, and not numbers.
		return self.mover.spec[key] --[[@as AUISetting]]
	end

	return Controls:NumberBox(frame, function()
		return Store:Get(GetSetting())
	end, function(value)
		self.mover:SetLength(GetSetting(), value)
	end)
end

---@param self AUIPopup
---@return Frame
local function Create(self)
	local root = AUI.EditMode.root
	---@cast root -nil
	local frame, title = Controls:Dialog("AeonUIEditModePopup", root, "", function()
		AUI.EditMode:Select(nil)
	end)
	local point, relativePoint, x, y = Controls:Position(frame, function()
		return Store:Get(self.mover.spec.position)
	end, function(newPoint, newRelativePoint)
		self.mover:SetAnchor(newPoint, newRelativePoint)
	end, function(newX, newY)
		local position = Store:Get(self.mover.spec.position)

		self.mover:SetPosition({ position[1], position[2], newX, newY })
	end)
	local width, height = CreateSizeBox(self, frame, "width"), CreateSizeBox(self, frame, "height")

	frame:SetFrameStrata("DIALOG")
	frame:SetFrameLevel(LEVEL)
	point:SetWidth(DROPDOWN_WIDTH)
	relativePoint:SetWidth(DROPDOWN_WIDTH)
	CreateRow(frame, 1, L["Point"], point)
	CreateRow(frame, 2, L["To"], relativePoint)
	CreateRow(frame, 3, L["X"], x)
	CreateRow(frame, 4, L["Y"], y)

	self.sizeRows = {
		CreateRow(frame, 5, L["Width"], width),
		width,
		CreateRow(frame, 6, L["Height"], height),
		height,
	}
	self.reset = Controls:Button(frame, HUD_EDIT_MODE_RESET_POSITION, function()
		self.mover:SetPosition(self.mover.spec.position.default)
	end)
	self.settings = Controls:Button(frame, SETTINGS, function()
		local spec = self.mover.spec

		AUI.Launcher:Toggle(spec.page, spec.tab)
	end)
	self.title, self.point, self.relativePoint = title, point, relativePoint
	self.x, self.y, self.width, self.height = x, y, width, height

	return frame
end

---Shows the popup for a mover. The mover fills and places it as it is placed itself.
---@param mover AUIMover
function Popup:Show(mover)
	-- The dropdowns ask for the mover's anchor as they are created.
	self.mover = mover
	self.frame = self.frame or Create(self)
	self.title:SetText(mover.spec.label)
	self.frame:Show()
end

---Hides the popup. It has been shown before: only a mover that was selected is deselected.
function Popup:Hide()
	local frame = self.frame
	---@cast frame -nil

	frame:Hide()
end

---Takes the keyboard back from a box, so the arrow keys move the mover again.
function Popup:ClearFocus()
	self.x:ClearFocus()
	self.y:ClearFocus()
	self.width:ClearFocus()
	self.height:ClearFocus()
end

---Shows what the settings have, but for the offsets, which `Follow` shows.
function Popup:Refresh()
	local frame, spec = self.frame, self.mover.spec
	---@cast frame -nil
	local width, height = spec.width, spec.height
	local rows = 4

	self.point:Update()
	self.relativePoint:Update()

	if type(width) == "table" and type(height) == "table" then
		rows = 6
		self.width:SetText(Store:Get(width))
		self.height:SetText(Store:Get(height))
	end

	for _, region in ipairs(self.sizeRows) do
		region:SetShown(rows == 6)
	end

	self.frameHeight = TOP + (rows + 2) * ROW_HEIGHT + BOTTOM
	self.reset:SetPoint("CENTER", frame, "TOP", 0, RowOffset(rows + 1))
	self.settings:SetPoint("CENTER", frame, "TOP", 0, RowOffset(rows + 2))
	frame:SetSize(WIDTH, self.frameHeight)
end

---Shows the offsets and keeps the popup beside the mover. Runs each frame the rectangle moves in while the mover is
---dragged.
---@param position table
---@param left number the mover's rectangle, in layout pixels
---@param bottom number
---@param width number
---@param height number
---@param screenWidth number
function Popup:Follow(position, left, bottom, width, height, screenWidth)
	local frame = self.frame
	---@cast frame -nil

	self.x:SetText(position[3])
	self.y:SetText(position[4])
	frame:ClearAllPoints()
	frame:SetPoint(
		"BOTTOMLEFT",
		UIParent,
		"BOTTOMLEFT",
		Geometry:Beside(left, bottom, width, height, screenWidth, WIDTH, self.frameHeight)
	)
end
