local AUI = select(2, ...)

local Geometry = AUI.Geometry
local Pixel = AUI.Pixel
local Store = AUI.Store

-- How opaque the lines are: the white ones, and the two in the brand blue that cross at the screen's center.
local LINE_ALPHA = 0.16
local CENTER_ALPHA = 0.7

---The grid behind the movers. It is a picture only: nothing snaps to it.
---@class AUIGrid
---@field root Frame! the frame the lines are drawn on, set by `Create`
---@field lines Texture[] every line made; those the last drawing had no use for are hidden
local Grid = { lines = {} }
AUI.Grid = Grid

---@param root Frame
function Grid:Create(root)
	self.root = root
end

---Draws the lines that cross one axis.
---@param self AUIGrid
---@param used integer how many lines are in use already
---@param vertical boolean
---@param length number the screen's size along the axis, in physical pixels
---@param spacing number in physical pixels
---@param size number one physical pixel in the root's units
---@return integer used
local function DrawAxis(self, used, vertical, length, spacing, size)
	local root, lines = self.root, self.lines
	local blue = AUI.blue
	local places = Geometry:GridLines(length, spacing)

	for index, place in ipairs(places) do
		local line = lines[used + index]

		if not line then
			line = Pixel:Texture(root, "BACKGROUND")
			lines[used + index] = line
		end

		line:ClearAllPoints()

		if vertical then
			line:SetPoint("TOPLEFT", root, "TOPLEFT", place * size, 0)
			line:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", place * size, 0)
			line:SetWidth(size)
		else
			line:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", 0, place * size)
			line:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", 0, place * size)
			line:SetHeight(size)
		end

		if index == 1 then
			line:SetColorTexture(blue[1], blue[2], blue[3], CENTER_ALPHA)
			line:SetDrawLayer("BACKGROUND", 1)
		else
			line:SetColorTexture(1, 1, 1, LINE_ALPHA)
			line:SetDrawLayer("BACKGROUND", 0)
		end

		line:Show()
	end

	return used + #places
end

---Draws the grid at the size the settings have, on the screen as it is now.
function Grid:Draw()
	local width, height = Pixel:Screen()
	local size = Pixel:SizeAt(height, self.root:GetEffectiveScale())
	local spacing = Store:Get(AUI.EditMode.settings.grid) * height / Pixel.layoutHeight
	local used = DrawAxis(self, 0, true, width, spacing, size)

	used = DrawAxis(self, used, false, height, spacing, size)

	for index = used + 1, #self.lines do
		self.lines[index]:Hide()
	end
end

---Writes a new size to the profile and draws the grid at it.
---@param spacing number in layout pixels
function Grid:SetSpacing(spacing)
	local setting = AUI.EditMode.settings.grid

	-- The slider reports its value also when it is set to what the profile holds.
	if spacing ~= Store:Get(setting) then
		Store:Set(setting, spacing)
		self:Draw()
	end
end
