local AUI = select(2, ...)

local L = AUI.L
local AnchorMark = AUI.AnchorMark
local Geometry = AUI.Geometry
local Grid = AUI.Grid
local Pixel = AUI.Pixel
local Placement = AUI.Placement
local Popup = AUI.Popup
local Store = AUI.Store

-- The line's colors: the brand blue, and white for a mover that is selected or under the cursor.
local BLUE = AUI.blue
local WHITE = { 1, 1, 1 }

-- The fill: the blue over black, mostly opaque, and brighter under the cursor and when selected.
local FILL = { 0, 61 / 255, 85 / 255, 0.8 }
local FILL_HOVERED = { 0, 87 / 255, 121 / 255, 0.85 }
local FILL_SELECTED = { 0, 110 / 255, 153 / 255, 0.89 }

-- With Outline on there is no fill but a faint one, in the brand blue, under the cursor and when selected.
local FILL_OUTLINE_ALPHA = 0.14

-- The font sizes of the label and the readout, and where their middles lie against the mover's, in units. A label alone
-- is in the middle.
local LABEL_SIZE = 17
local LABEL_OFFSET = 9
local READOUT_SIZE = 15
local READOUT_OFFSET = -10

-- With Outline on the label is black on a tag in the mover's top left corner: its font size, and how far the tag reaches
-- past the text's ends, in units. The readout lies under it.
local TAG_SIZE = 15
local TAG_SPACING = 6

-- The readout's color, #FFD100, how opaque the black behind it is and how far that reaches past its ends, in units.
local GOLD = { 1, 209 / 255, 0 }
local READOUT_ALPHA = 0.8
local READOUT_SPACING = 6

-- How many levels a selected mover lies above the others, so its texts are whole where they run over its edge.
local SELECTED_LEVELS = 10

-- How far the cursor goes with the button held before the mover follows, in layout pixels, so a click moves nothing.
local DRAG_START = 3

---What a feature registers for each frame that edit mode can move.
---@class AUIMoverSpec
---@field GetFrame fun(): Frame? the frame `Placement:Apply` places, or the first of a column's; nil while there is none
---to move
---@field label string
---@field position AUISetting
---@field width AUISetting|number a number for a frame of fixed size
---@field height AUISetting|number
---@field count integer? for a column of frames of one size, one above the other: how many it has. `width` and `height`
---are then one frame's, and the mover covers the column
---@field gap number? what lies between two of a column's frames, in layout pixels
---@field Place fun(position: table)? places a column's frames at a position that is not stored, as the mover is dragged;
---a spec with `count` names it
---@field page string? the id of the settings page the popup's Settings button opens; the page last shown when nil
---@field tab string? the id of that page's tab

---The rectangle that stands for a feature's frame in edit mode. Its place and size come from the settings, never from
---the frame.
---@class AUIMover : Frame
---@field spec AUIMoverSpec
---@field frame Frame the frame it stands for
---@field fill Texture
---@field border AUIBorder
---@field label FontString
---@field tag Texture behind the label, with Outline on
---@field readout FontString the position as it is stored, on a selected mover
---@field backing Texture behind the readout
---@field level number its frame level while it is not selected
---@field selected boolean
---@field hovered boolean the cursor is over it
local MoverMixin = {}
AUI.MoverMixin = MoverMixin

---The drag that runs. There is one cursor, so there is one table, filled when the button goes down on a mover.
---@class AUIDrag
---@field mover AUIMover? the mover held; nil while there is none
---@field moved boolean! the cursor has gone far enough for the mover to follow
---@field startX number! the cursor as the button went down
---@field startY number!
---@field x number! the cursor at the last frame
---@field y number!
---@field shift boolean? whether Shift was down at the last frame
---@field alt boolean? whether Alt was
---@field axis "x"|"y"|nil the axis the mover follows while Shift is held
---@field startLeft number! the rectangle as the button went down
---@field startBottom number!
---@field left number! the rectangle now
---@field bottom number!
---@field width number!
---@field height number!
---@field screenWidth number!
---@field position table the position of the rectangle now, under the anchor the setting had
---@field xs number[] the places to snap to along the horizontal axis, as `AUI.Geometry` lists them; none with Snap off
---@field ys number[] along the vertical one
---@field guideX number? where the guides lie now
---@field guideY number?
local drag = { position = {}, xs = {}, ys = {} }

---Returns the rectangle of a position and a size, in layout pixels from the screen's bottom left corner.
---@param position table
---@param width number
---@param height number
---@return number left
---@return number bottom
---@return number screenWidth
local function ToRect(position, width, height)
	local screenWidth = Pixel:LayoutWidth()
	-- On a screen of the layout's height a pixel is a layout pixel.
	local left, bottom = Placement:Rect(position, width, height, screenWidth, Pixel.layoutHeight)

	return left, bottom, screenWidth
end

---Returns where the settings have a frame, as a rectangle in layout pixels from the screen's bottom left corner.
---@param spec AUIMoverSpec
---@return table position the stored one, for reading only
---@return number left
---@return number bottom
---@return number width
---@return number height
---@return number screenWidth
local function GetRect(spec)
	local position = Store:Get(spec.position)
	local width, height = AUI.EditMode:Size(spec)
	local left, bottom, screenWidth = ToRect(position, width, height)

	return position, left, bottom, width, height, screenWidth
end

---@return number x in layout pixels from the screen's bottom left corner
---@return number y
local function GetCursor()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()

	return x / scale, y / scale
end

---Lists what a mover can snap to: the screen and every other mover on it.
---@param mover AUIMover
---@param width number
---@param height number
---@param screenWidth number
local function ListCandidates(mover, width, height, screenWidth)
	local EditMode = AUI.EditMode
	local xs, ys = wipe(drag.xs), wipe(drag.ys)

	if not Store:Get(EditMode.settings.snap) then
		return
	end

	Geometry:ScreenCandidates(xs, ys, width, height, screenWidth)

	for _, other in pairs(EditMode.movers) do
		if other ~= mover and other:IsShown() then
			local _, left, bottom, otherWidth, otherHeight = GetRect(other.spec)

			Geometry:MoverCandidates(xs, ys, width, height, screenWidth, left, bottom, otherWidth, otherHeight)
		end
	end
end

---Keeps the mover and its frame under the cursor. Runs each frame while the button is held on a mover, and does nothing
---more than compare while the cursor and the keys rest.
---@param mover AUIMover
local function Follow(mover)
	-- The client may not report a button released outside the mover.
	if not IsMouseButtonDown("LeftButton") then
		mover:StopDrag()

		return
	end

	local x, y = GetCursor()
	local shift, alt = IsShiftKeyDown(), IsAltKeyDown()

	if x == drag.x and y == drag.y and shift == drag.shift and alt == drag.alt then
		return
	end

	drag.x, drag.y, drag.shift, drag.alt = x, y, shift, alt

	local distanceX, distanceY = x - drag.startX, y - drag.startY

	if not drag.moved then
		if math.abs(distanceX) < DRAG_START and math.abs(distanceY) < DRAG_START then
			return
		end

		drag.moved = true
	end

	local axis = shift and (drag.axis or Geometry:Axis(distanceX, distanceY)) or nil

	drag.axis = axis

	if axis == "x" then
		distanceY = 0
	elseif axis == "y" then
		distanceX = 0
	end

	local width, height, position = drag.width, drag.height, drag.position
	local left, bottom = Geometry:Clamp(
		drag.startLeft + Pixel:Round(distanceX),
		drag.startBottom + Pixel:Round(distanceY),
		width,
		height,
		drag.screenWidth
	)
	local guideX, guideY

	-- The axis that Shift keeps does not snap either.
	if not alt and axis ~= "y" then
		left, guideX = Geometry:Snap(left, drag.xs)
	end

	if not alt and axis ~= "x" then
		bottom, guideY = Geometry:Snap(bottom, drag.ys)
	end

	if guideX ~= drag.guideX or guideY ~= drag.guideY then
		drag.guideX, drag.guideY = guideX, guideY
		Grid:ShowGuides(guideX, guideY)
	end

	if left == drag.left and bottom == drag.bottom then
		return
	end

	drag.left, drag.bottom = left, bottom
	position[3], position[4] =
		Geometry:Offsets(position[1], position[2], left, bottom, width, height, drag.screenWidth)
	mover:PlaceAt(position, width, height)

	local place = mover.spec.Place

	if place then
		place(position)
	else
		Placement:Apply(mover.frame, position, width, height)
	end
end

---@param mover AUIMover
---@param button string
local function OnMouseDown(mover, button)
	if button == "LeftButton" then
		AUI.EditMode:Select(mover)
		mover:StartDrag()
	end
end

---@param mover AUIMover
---@param button string
local function OnMouseUp(mover, button)
	if button == "LeftButton" then
		mover:StopDrag()
	end
end

---@param mover AUIMover
local function OnEnter(mover)
	mover.hovered = true
	mover:Paint()
end

---@param mover AUIMover
local function OnLeave(mover)
	mover.hovered = false
	mover:Paint()
end

---Creates the mover's parts. Runs once, after the mixin is applied.
function MoverMixin:Init()
	local fill = Pixel:Texture(self, "BACKGROUND")
	local tag, backing = Pixel:Texture(self, "OVERLAY"), Pixel:Texture(self, "OVERLAY")
	local label, readout = self:CreateFontString(nil, "OVERLAY"), self:CreateFontString(nil, "OVERLAY")

	fill:SetAllPoints(self)

	-- The texts may run over the mover's edge, so they lie above the border's lines.
	label:SetDrawLayer("OVERLAY", 2)

	tag:SetDrawLayer("OVERLAY", 1)
	tag:SetPoint("TOPLEFT", label, "TOPLEFT", -TAG_SPACING, 0)
	tag:SetPoint("BOTTOMRIGHT", label, "BOTTOMRIGHT", TAG_SPACING, 0)

	readout:SetDrawLayer("OVERLAY", 2)
	readout:SetFontObject(AUI.Fonts:Get(READOUT_SIZE))
	readout:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

	backing:SetDrawLayer("OVERLAY", 1)
	backing:SetColorTexture(0, 0, 0, READOUT_ALPHA)
	backing:SetPoint("TOPLEFT", readout, "TOPLEFT", -READOUT_SPACING, 0)
	backing:SetPoint("BOTTOMRIGHT", readout, "BOTTOMRIGHT", READOUT_SPACING, 0)

	self.fill, self.label, self.tag, self.readout, self.backing = fill, label, tag, readout, backing
	self.border = AUI.Border:Create(self)
	self.level = self:GetFrameLevel()
	self.selected, self.hovered = false, false
	self:SetFrameStrata("DIALOG")
	self:EnableMouse(true)
	self:SetScript("OnMouseDown", OnMouseDown)
	self:SetScript("OnMouseUp", OnMouseUp)
	self:SetScript("OnEnter", OnEnter)
	self:SetScript("OnLeave", OnLeave)
end

---Draws the mover as selected, under the cursor or neither: filled, or with Outline on as a line with a tag.
function MoverMixin:Paint()
	local outline, selected, hovered = AUI.EditMode.outline, self.selected, self.hovered
	local fill, border, label, tag, readout = self.fill, self.border, self.label, self.tag, self.readout

	border:Apply(selected and "LINE_2" or "LINE_1", (selected or hovered) and WHITE or BLUE)
	label:ClearAllPoints()
	readout:ClearAllPoints()

	if outline then
		local color = selected and WHITE or BLUE
		local left, _, top = border:Insets()

		fill:SetColorTexture(BLUE[1], BLUE[2], BLUE[3], FILL_OUTLINE_ALPHA)
		label:SetFontObject(AUI.Fonts:Get(TAG_SIZE, nil, true))
		label:SetTextColor(0, 0, 0)
		label:SetPoint("TOPLEFT", self, "TOPLEFT", left + TAG_SPACING, -top)
		tag:SetColorTexture(color[1], color[2], color[3])
		readout:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, 0)
	else
		local color = selected and FILL_SELECTED or hovered and FILL_HOVERED or FILL

		fill:SetColorTexture(color[1], color[2], color[3], color[4])
		label:SetFontObject(AUI.Fonts:Get(LABEL_SIZE, "OUTLINE"))
		label:SetTextColor(1, 1, 1)
		label:SetPoint("CENTER", self, "CENTER", 0, selected and LABEL_OFFSET or 0)
		readout:SetPoint("CENTER", self, "CENTER", 0, READOUT_OFFSET)
	end

	fill:SetShown(not outline or selected or hovered)
	tag:SetShown(outline)
	readout:SetShown(selected)
	self.backing:SetShown(selected)
end

---Draws the mover as selected or not, and shows or hides the popup and the anchor mark.
---@param selected boolean
function MoverMixin:SetSelected(selected)
	self.selected = selected
	self:SetFrameLevel(self.level + (selected and SELECTED_LEVELS or 0))
	self:Paint()

	if selected then
		Popup:Show(self)
		self:Place()
	else
		Popup:Hide()
		AnchorMark:Hide()
	end
end

---Makes the mover stand for a frame, and shows it there.
---@param spec AUIMoverSpec
---@param frame Frame
function MoverMixin:Attach(spec, frame)
	self.spec, self.frame = spec, frame
	-- A mover hidden under the cursor may not have been told that the cursor left.
	self.hovered = false
	-- The label has no font before the first `Paint`.
	self:Paint()
	self.label:SetText(spec.label)
	self:Place()
	self:Show()
end

---Places the mover over its frame, as the settings have it.
function MoverMixin:Place()
	local spec = self.spec

	if self.selected then
		Popup:Refresh()
	end

	self:PlaceAt(Store:Get(spec.position), AUI.EditMode:Size(spec))
end

---Places the mover by the arithmetic that places the frame, and writes the position on it. The popup and the anchor mark
---follow a selected one.
---@param position table
---@param width number
---@param height number
function MoverMixin:PlaceAt(position, width, height)
	Placement:Apply(self, position, width, height)
	self.readout:SetFormattedText(L["%s to %s  %s, %s"], position[1], position[2], position[3], position[4])

	if self.selected then
		local left, bottom, screenWidth = ToRect(position, width, height)

		Popup:Follow(position, left, bottom, width, height, screenWidth)
		AnchorMark:Place(position, left, bottom, width, height, screenWidth)
	end
end

---Starts the drag, as the button goes down.
function MoverMixin:StartDrag()
	local position = drag.position
	local stored, left, bottom, width, height, screenWidth = GetRect(self.spec)
	local x, y = GetCursor()

	for index = 1, 4 do
		position[index] = stored[index]
	end

	Popup:ClearFocus()
	ListCandidates(self, width, height, screenWidth)
	drag.mover, drag.moved, drag.axis = self, false, nil
	drag.startX, drag.startY, drag.x, drag.y = x, y, x, y
	drag.startLeft, drag.startBottom, drag.left, drag.bottom = left, bottom, left, bottom
	drag.width, drag.height, drag.screenWidth = width, height, screenWidth
	self:SetScript("OnUpdate", Follow)
end

---Ends the drag where the mover is, when it is this one that is held.
function MoverMixin:StopDrag()
	if self:CancelDrag() and drag.moved then
		AUI.EditMode:Change(self.spec.position, drag.position)
	end
end

---Ends the drag and leaves the position as it was before. The caller places the mover and its frame again.
---@return boolean held whether this mover was held
function MoverMixin:CancelDrag()
	if drag.mover ~= self then
		return false
	end

	drag.mover, drag.guideX, drag.guideY = nil, nil, nil
	self:SetScript("OnUpdate", nil)
	Grid:ShowGuides(nil, nil)

	return true
end

---Previews the position that puts a mover and its frame at a place, as near to it as the screen's edges allow.
---@param mover AUIMover
---@param point string the anchor the position is stored under
---@param relativePoint string
---@param left number
---@param bottom number
---@param width number
---@param height number
---@param screenWidth number
local function MoveTo(mover, point, relativePoint, left, bottom, width, height, screenWidth)
	left, bottom = Geometry:Clamp(left, bottom, width, height, screenWidth)

	local x, y = Geometry:Offsets(point, relativePoint, left, bottom, width, height, screenWidth)

	AUI.EditMode:Change(mover.spec.position, { point, relativePoint, x, y })
	mover:Place()
end

---Moves the mover and its frame by whole layout pixels, as far as the screen's edge. Does nothing while a mover is held.
---@param x number
---@param y number
function MoverMixin:Nudge(x, y)
	if drag.mover then
		return
	end

	local stored, left, bottom, width, height, screenWidth = GetRect(self.spec)

	MoveTo(self, stored[1], stored[2], left + x, bottom + y, width, height, screenWidth)
end

---Anchors the frame by other points and leaves it where it is.
---@param point string the frame's own point
---@param relativePoint string the point on the screen
function MoverMixin:SetAnchor(point, relativePoint)
	local position, _, _, width, height, screenWidth = GetRect(self.spec)
	local x, y = Geometry:Reanchor(position, point, relativePoint, width, height, screenWidth)

	AUI.EditMode:Change(self.spec.position, { point, relativePoint, x, y })
	self:Place()
end

---Moves the mover and its frame to a position, as near to it as the screen's edges allow.
---@param position table
function MoverMixin:SetPosition(position)
	local width, height = AUI.EditMode:Size(self.spec)
	local left, bottom, screenWidth = ToRect(position, width, height)

	MoveTo(self, position[1], position[2], left, bottom, width, height, screenWidth)
end

---Resizes the frame from its anchor, within the setting's bounds. A frame that would leave the screen is moved back.
---@param setting AUISetting the width's or the height's
---@param value number
function MoverMixin:SetLength(setting, value)
	AUI.EditMode:Change(setting, math.max(setting.min or value, math.min(setting.max or value, value)))
	self:SetPosition(Store:Get(self.spec.position))
end
