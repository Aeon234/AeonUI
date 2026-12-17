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
	-- A position names two of the nine points.
	local point, relative = POINTS[position[1]], POINTS[position[2]]
	---@cast point -nil
	---@cast relative -nil
	local layout = Pixel.layoutHeight
	local left = relative[1] * screenWidth + (position[3] - point[1] * width) * screenHeight / layout
	local bottom = relative[2] * screenHeight + (position[4] - point[2] * height) * screenHeight / layout
	local snappedLeft, snappedBottom = Pixel:Round(left), Pixel:Round(bottom)

	return snappedLeft,
		snappedBottom,
		math.max(1, Pixel:Round(left + width * screenHeight / layout) - snappedLeft),
		math.max(1, Pixel:Round(bottom + height * screenHeight / layout) - snappedBottom)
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
	local size = Pixel:SizeAt(screenHeight, frame:GetEffectiveScale())

	frame:ClearAllPoints()
	frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * size, bottom * size)
	frame:SetSize(pixelWidth * size, pixelHeight * size)
end
