local AUI = select(2, ...)

---Physical pixels. The layout is drawn in layout pixels on a screen `layoutHeight` tall, and `UIParent` is kept that
---many units tall, so one of its units is one layout pixel. The arithmetic takes the screen height and the pixel size
---as numbers and is plain Lua, so the offline check loads this file as it is.
---@class AUIPixel
---@field layoutHeight number the height of the layout, in layout pixels
local Pixel = { layoutHeight = 1440 }
AUI.Pixel = Pixel

-- The last screen size the client reported with a height. Until the first one, the layout's own screen.
local lastWidth, lastHeight = 2560, Pixel.layoutHeight

---Rounds to the nearest whole number, a half up.
---@param value number
---@return number
function Pixel:Round(value)
	return math.floor(value + 0.5)
end

---Returns the size of one physical pixel in the units of a region.
---@param screenHeight number the screen's height in physical pixels
---@param scale number the region's effective scale
---@return number
function Pixel:SizeAt(screenHeight, scale)
	return 768 / screenHeight / scale
end

---Rounds a length to a whole number of pixels, a half up.
---@param value number a length in units
---@param size number one pixel in the same units
---@return number
function Pixel:SnapTo(value, size)
	return self:Round(value / size) * size
end

---Converts a count of layout pixels to whole physical pixels, a half up. A count above zero is at least one pixel.
---@param pixels number a count of layout pixels, zero or more
---@param screenHeight number the screen's height in physical pixels
---@return number
function Pixel:Whole(pixels, screenHeight)
	if pixels <= 0 then
		return 0
	end

	return math.max(1, self:Round(pixels * screenHeight / self.layoutHeight))
end

---Returns the screen's width in layout pixels. Its height in them is `layoutHeight`.
---@return number
function Pixel:LayoutWidth()
	local width, height = self:Screen()

	return width * self.layoutHeight / height
end

---Returns the screen's size in physical pixels. While the client reports no height, as it may during a change of
---display mode, the last size with one is returned.
---@return number width
---@return number height
function Pixel:Screen()
	local width, height = GetPhysicalScreenSize()

	if (height or 0) > 0 then
		lastWidth, lastHeight = width, height
	end

	return lastWidth, lastHeight
end

---Returns the size of one physical pixel in the region's units. The region is one of AeonUI's own.
---@param region Region
---@return number
function Pixel:Size(region)
	local _, height = self:Screen()

	return self:SizeAt(height, region:GetEffectiveScale())
end

---Rounds a length in the region's units to a whole number of physical pixels, a half up.
---@param value number
---@param region Region
---@return number
function Pixel:Snap(value, region)
	return self:SnapTo(value, self:Size(region))
end

---Converts a count of layout pixels to the region's units, as a whole number of physical pixels: a half up, and at
---least one pixel for a count above zero.
---@param pixels number a count of layout pixels, zero or more
---@param region Region
---@return number
function Pixel:Count(pixels, region)
	local _, height = self:Screen()

	return self:Whole(pixels, height) * self:SizeAt(height, region:GetEffectiveScale())
end

---Creates a texture the client does not move onto the pixel grid, so it is drawn where its anchors put it.
---@param frame Frame
---@param layer DrawLayer?
---@return Texture
function Pixel:Texture(frame, layer)
	local texture = frame:CreateTexture(nil, layer)

	texture:SetSnapToPixelGrid(false)
	texture:SetTexelSnappingBias(0)

	return texture
end
