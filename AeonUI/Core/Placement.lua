local AUI = select(2, ...)

local Pixel = AUI.Pixel

---Places a frame from a stored position, with every edge on a whole physical pixel. The arithmetic takes the screen
---size as numbers and is plain Lua, so the offline check loads this file as it is.
---@class AUIPlacement
---@field points table<string, number[]> where each point lies on a rectangle, as fractions of its width from the left
---and of its height from the bottom
local Placement = {}
AUI.Placement = Placement

local POINTS = {
	TOPLEFT = { 0, 1 },
	TOP = { 0.5, 1 },
	TOPRIGHT = { 1, 1 },
	LEFT = { 0, 0.5 },
	CENTER = { 0.5, 0.5 },
	RIGHT = { 1, 0.5 },
	BOTTOMLEFT = { 0, 0 },
	BOTTOM = { 0.5, 0 },
	BOTTOMRIGHT = { 1, 0 },
}
Placement.points = POINTS

---Returns where the bottom left corner of a position and a size lies, unrounded, in physical pixels from the screen's
---bottom left corner.
---@param position table
---@param width number
---@param height number
---@param screenWidth number
---@param screenHeight number
---@return number left
---@return number bottom
local function Corner(position, width, height, screenWidth, screenHeight)
	-- A position names two of the nine points.
	local point, relative = POINTS[position[1]], POINTS[position[2]]
	---@cast point -nil
	---@cast relative -nil
	local layout = Pixel.layoutHeight

	return relative[1] * screenWidth + (position[3] - point[1] * width) * screenHeight / layout,
		relative[2] * screenHeight + (position[4] - point[2] * height) * screenHeight / layout
end

---Returns the rectangle a position and a size describe, in whole physical pixels from the screen's bottom left
---corner. The four edges are rounded one by one, a half up, and the size is what lies between them, at least one
---pixel. Frames that share an edge in the layout share it on screen.
---@param position table `{ point, relativePoint, x, y }` against the screen, the offsets in layout pixels
---@param width number in layout pixels
---@param height number in layout pixels
---@param screenWidth number in physical pixels
---@param screenHeight number in physical pixels
---@return number left
---@return number bottom
---@return number width
---@return number height
function Placement:Rect(position, width, height, screenWidth, screenHeight)
	local layout = Pixel.layoutHeight
	local left, bottom = Corner(position, width, height, screenWidth, screenHeight)
	local snappedLeft, snappedBottom = Pixel:Round(left), Pixel:Round(bottom)

	return snappedLeft,
		snappedBottom,
		math.max(1, Pixel:Round(left + width * screenHeight / layout) - snappedLeft),
		math.max(1, Pixel:Round(bottom + height * screenHeight / layout) - snappedBottom)
end

---Returns the rectangle of one member of a column: frames of one size above each other, the first at the bottom, with a
---gap between two. The position is the whole column's. The edges are rounded as `Rect` rounds them, from the column's
---own corner, so the first member's bottom edge and the last one's top edge are the column's.
---@param position table the column's
---@param width number a member's, in layout pixels
---@param height number
---@param gap number in layout pixels
---@param count integer how many members the column has
---@param index integer the member, from 1 at the bottom
---@param screenWidth number in physical pixels
---@param screenHeight number
---@return number left
---@return number bottom
---@return number width
---@return number height
function Placement:MemberRect(position, width, height, gap, count, index, screenWidth, screenHeight)
	local layout = Pixel.layoutHeight
	local left, bottom = Corner(position, width, count * height + (count - 1) * gap, screenWidth, screenHeight)
	local rise = (index - 1) * (height + gap)
	local snappedLeft, snappedBottom = Pixel:Round(left), Pixel:Round(bottom + rise * screenHeight / layout)

	return snappedLeft,
		snappedBottom,
		math.max(1, Pixel:Round(left + width * screenHeight / layout) - snappedLeft),
		math.max(1, Pixel:Round(bottom + (rise + height) * screenHeight / layout) - snappedBottom)
end

---Gives a frame one `BOTTOMLEFT` point against `UIParent` and a size, from a rectangle in whole physical pixels.
---@param frame Frame
---@param left number
---@param bottom number
---@param width number
---@param height number
---@param screenHeight number
local function Put(frame, left, bottom, width, height, screenHeight)
	local size = Pixel:SizeAt(screenHeight, frame:GetEffectiveScale())

	frame:ClearAllPoints()
	frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * size, bottom * size)
	frame:SetSize(width * size, height * size)
end

---Places and sizes a frame: one `BOTTOMLEFT` point against `UIParent` and a size, both in whole physical pixels.
---Nothing is read from the frame but its scale. For a protected frame the caller goes through the combat queue.
---@param frame Frame one of AeonUI's own
---@param position table `{ point, relativePoint, x, y }` against `UIParent`, the offsets in layout pixels
---@param width number in layout pixels
---@param height number in layout pixels
function Placement:Apply(frame, position, width, height)
	local screenWidth, screenHeight = Pixel:Screen()
	local left, bottom, pixelWidth, pixelHeight = self:Rect(position, width, height, screenWidth, screenHeight)

	Put(frame, left, bottom, pixelWidth, pixelHeight, screenHeight)
end

---Places and sizes the members of a column, each as `Apply` does a frame. For protected frames the caller goes through
---the combat queue.
---@param frames Frame[] the members there are, the first at the bottom
---@param position table the column's
---@param width number a member's, in layout pixels
---@param height number
---@param gap number
---@param count integer how many members the column has, which may be more than there are
function Placement:ApplyColumn(frames, position, width, height, gap, count)
	local screenWidth, screenHeight = Pixel:Screen()

	for index, frame in ipairs(frames) do
		local left, bottom, pixelWidth, pixelHeight =
			self:MemberRect(position, width, height, gap, count, index, screenWidth, screenHeight)

		Put(frame, left, bottom, pixelWidth, pixelHeight, screenHeight)
	end
end
