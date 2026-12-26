local AUI = select(2, ...)

local Pixel = AUI.Pixel
local Placement = AUI.Placement

-- What a dragged frame snaps to, in layout pixels: how near it must come, the margin at the left, right and top edges of
-- the screen, the higher one at the bottom, which clears the info bar, and the gaps beside another mover.
local SNAP_RANGE = 6
local MARGIN = 16
local MARGIN_BOTTOM = 50
local GAPS = { 0, 2, 16 }

-- How far the cursor goes with Shift held before one axis is kept, in layout pixels.
local AXIS_START = 3

-- How far the popup lies beside its mover, and how far its top edge over the mover's, in layout pixels.
local POPUP_SPACING = 14
local POPUP_RISE = 20

---The arithmetic of moving a frame. Everything is in layout pixels from the screen's bottom left corner. It is plain
---Lua, so the offline check loads this file as it is.
---@class AUIGeometry
local Geometry = {}
AUI.Geometry = Geometry

---Returns the offset of a point from another one along one axis, as a whole number.
---@param edge number the frame's left or bottom edge, whole
---@param size number the frame's size along the axis
---@param screenSize number the screen's
---@param fraction number where the frame's point lies along the axis
---@param relativeFraction number where the screen's point does
---@return number
local function Offset(edge, size, screenSize, fraction, relativeFraction)
	-- Placement rounds the edge a half up, so the way back rounds a half down. Adding zero turns -0 into 0.
	return math.ceil(edge + fraction * size - relativeFraction * screenSize - 0.5) + 0
end

---Returns the offsets that put a frame's bottom left corner at a place. The reverse of `Placement:Rect`: the offsets a
---rectangle came from are found again, on every screen.
---@param point string the frame's own point
---@param relativePoint string the point on the screen
---@param left number whole
---@param bottom number whole
---@param width number
---@param height number
---@param screenWidth number
---@return number x
---@return number y
function Geometry:Offsets(point, relativePoint, left, bottom, width, height, screenWidth)
	local own, relative = Placement.points[point], Placement.points[relativePoint]

	return Offset(left, width, screenWidth, own[1], relative[1]),
		Offset(bottom, height, Pixel.layoutHeight, own[2], relative[2])
end

---Returns the offsets that leave a frame where a position has it when it is anchored by other points. A frame that
---lies partly off the screen is brought onto it.
---@param position table `{ point, relativePoint, x, y }`
---@param point string the frame's own new point
---@param relativePoint string the new point on the screen
---@param width number
---@param height number
---@param screenWidth number
---@return number x
---@return number y
function Geometry:Reanchor(position, point, relativePoint, width, height, screenWidth)
	-- On a screen of the layout's height a pixel is a layout pixel.
	local left, bottom = Placement:Rect(position, width, height, screenWidth, Pixel.layoutHeight)

	left, bottom = self:Clamp(left, bottom, width, height, screenWidth)

	return self:Offsets(point, relativePoint, left, bottom, width, height, screenWidth)
end

---Moves a rectangle the least that brings it on the screen. One that is larger than the screen keeps its left or bottom
---edge on it.
---@param left number
---@param bottom number
---@param width number
---@param height number
---@param screenWidth number
---@return number left
---@return number bottom
function Geometry:Clamp(left, bottom, width, height, screenWidth)
	return math.max(0, math.min(left, math.floor(screenWidth - width))),
		math.max(0, math.min(bottom, math.floor(Pixel.layoutHeight - height)))
end

---Returns where one of the nine points of a rectangle lies.
---@param point string
---@param left number
---@param bottom number
---@param width number
---@param height number
---@return number x
---@return number y
function Geometry:PointAt(point, left, bottom, width, height)
	local fractions = Placement.points[point]

	return left + fractions[1] * width, bottom + fractions[2] * height
end

---Returns the bottom left corner of the popup beside a mover: right of it, or left where the screen ends, and between
---the screen's top and bottom margins.
---@param left number the mover's rectangle
---@param bottom number
---@param width number
---@param height number
---@param screenWidth number
---@param popupWidth number
---@param popupHeight number
---@return number x
---@return number y
function Geometry:Beside(left, bottom, width, height, screenWidth, popupWidth, popupHeight)
	local x = left + width + POPUP_SPACING
	local top = math.min(bottom + height + POPUP_RISE, Pixel.layoutHeight - MARGIN)

	if x + popupWidth > screenWidth then
		x = math.max(0, left - POPUP_SPACING - popupWidth)
	end

	return x, math.max(top - popupHeight, MARGIN_BOTTOM)
end

---Adds a place to snap to, unless the frame would leave the screen there.
---@param list number[]
---@param edge number the frame's left or bottom edge at that place
---@param guide number where the guide line lies
---@param last number the highest edge that keeps the frame on the screen
local function AddCandidate(list, edge, guide, last)
	edge = Pixel:Round(edge)

	if edge >= 0 and edge <= last then
		list[#list + 1] = edge
		list[#list + 1] = guide
	end
end

---Adds the screen's margins and center line along one axis.
---@param list number[]
---@param size number the frame's size along the axis
---@param screenSize number
---@param low number where the low margin ends
---@param high number where the high one starts
local function AddScreen(list, size, screenSize, low, high)
	local last, middle = screenSize - size, screenSize / 2

	AddCandidate(list, low, low, last)
	AddCandidate(list, high - size, high, last)
	AddCandidate(list, middle - size / 2, middle, last)
	AddCandidate(list, middle, middle, last)
	AddCandidate(list, middle - size, middle, last)
end

---Adds another mover's edges, its center and the gaps on either side of it along one axis.
---@param list number[]
---@param size number the frame's size along the axis
---@param screenSize number
---@param low number the other mover's left or bottom edge
---@param otherSize number
local function AddMover(list, size, screenSize, low, otherSize)
	local last, high = screenSize - size, low + otherSize
	-- Placement rounds the edge of a centered frame with an odd size up, so its middle is the whole number below.
	local middle = low + math.floor(otherSize / 2)

	AddCandidate(list, low, low, last)
	AddCandidate(list, high - size, high, last)
	AddCandidate(list, middle - size / 2, middle, last)

	for _, gap in ipairs(GAPS) do
		AddCandidate(list, high + gap, high, last)
		AddCandidate(list, low - gap - size, low, last)
	end
end

---Adds the places where a frame lines up with the screen. Each is two numbers in its list: the frame's left or bottom
---edge there, whole, and where the guide line lies.
---@param xs number[] the places along the horizontal axis
---@param ys number[] along the vertical one
---@param width number
---@param height number
---@param screenWidth number
function Geometry:ScreenCandidates(xs, ys, width, height, screenWidth)
	local screenHeight = Pixel.layoutHeight

	AddScreen(xs, width, screenWidth, MARGIN, screenWidth - MARGIN)
	AddScreen(ys, height, screenHeight, MARGIN_BOTTOM, screenHeight - MARGIN)
end

---Adds the places where a frame lines up with another mover, in the same form.
---@param xs number[]
---@param ys number[]
---@param width number
---@param height number
---@param screenWidth number
---@param left number the other mover's rectangle
---@param bottom number
---@param otherWidth number
---@param otherHeight number
function Geometry:MoverCandidates(xs, ys, width, height, screenWidth, left, bottom, otherWidth, otherHeight)
	AddMover(xs, width, screenWidth, left, otherWidth)
	AddMover(ys, height, Pixel.layoutHeight, bottom, otherHeight)
end

---Returns how a span is held against another along one axis: which of its ends, or its middle, at which of the other's,
---and how far from there. A span wholly outside the other is held by its near end to the other's end. Otherwise both
---are the third of the other its middle lies in.
---@param low number the span's lower end, from the other's
---@param size number the span's length
---@param length number the other's length
---@return number own where along the span it is held: 0, 0.5 or 1
---@return number other where along the other
---@return number offset whole
local function Hold(low, size, length)
	local high, middle = low + size, low + size / 2
	local own, other = 0.5, 0.5

	if high <= 0 then
		own, other = 1, 0
	elseif low >= length then
		own, other = 0, 1
	elseif middle < length / 3 then
		own, other = 0, 0
	elseif middle > length * 2 / 3 then
		own, other = 1, 1
	end

	return own, other, math.floor(low + own * size - other * length + 0.5)
end

-- The names of the nine points, by where they lie across and up.
local ACROSS = { [0] = "LEFT", [0.5] = "", [1] = "RIGHT" }
local UP = { [0] = "BOTTOM", [0.5] = "", [1] = "TOP" }

---@param across number
---@param up number
---@return string
local function PointName(across, up)
	local name = UP[up] .. ACROSS[across]

	return name ~= "" and name or "CENTER"
end

---Returns the position that holds an element where it lies against a frame, both given from the frame's bottom left
---corner: the anchor pair picked from where the element lies, and whole offsets.
---@param left number
---@param bottom number
---@param width number
---@param height number
---@param frameWidth number
---@param frameHeight number
---@return string point
---@return string relativePoint
---@return number x
---@return number y
function Geometry:Pick(left, bottom, width, height, frameWidth, frameHeight)
	local ownX, otherX, x = Hold(left, width, frameWidth)
	local ownY, otherY, y = Hold(bottom, height, frameHeight)

	return PointName(ownX, ownY), PointName(otherX, otherY), x, y
end

---Returns the nearest place to snap to along one axis, the first one added when two are as near.
---@param edge number the frame's left or bottom edge
---@param list number[]
---@return number edge the one passed in when no place is near enough
---@return number? guide where the guide line lies; nil when no place is near enough
function Geometry:Snap(edge, list)
	local snapped, guide, nearest = edge, nil, nil

	for index = 1, #list, 2 do
		local distance = math.abs(list[index] - edge)

		if distance <= SNAP_RANGE and (not nearest or distance < nearest) then
			snapped, guide, nearest = list[index], list[index + 1], distance
		end
	end

	return snapped, guide
end

---Returns the axis a drag with Shift held follows: the one it has gone further along.
---@param distanceX number how far the cursor has gone
---@param distanceY number
---@return "x"|"y"|nil axis nil while the cursor is still near where it started
function Geometry:Axis(distanceX, distanceY)
	distanceX, distanceY = math.abs(distanceX), math.abs(distanceY)

	if math.max(distanceX, distanceY) <= AXIS_START then
		return nil
	end

	return distanceX >= distanceY and "x" or "y"
end

---Returns where the grid's lines lie along one axis, each as the low edge of a line one physical pixel wide. They go
---outward from the middle of the screen, which is the first one, and none lies past the screen's end.
---@param length number the screen's size along the axis, in physical pixels
---@param spacing number from one line to the next, in physical pixels
---@return number[] lines whole
function Geometry:GridLines(length, spacing)
	local middle = length / 2
	local lines = { Pixel:Round(middle) }

	for index = 1, math.floor(middle / spacing) do
		local high = Pixel:Round(middle + index * spacing)

		lines[#lines + 1] = Pixel:Round(middle - index * spacing)

		if high < length then
			lines[#lines + 1] = high
		end
	end

	return lines
end
