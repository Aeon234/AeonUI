local AUI = select(2, ...)

local Pixel = AUI.Pixel
local Placement = AUI.Placement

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
