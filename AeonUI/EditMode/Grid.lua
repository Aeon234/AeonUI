local AUI = select(2, ...)

local Geometry = AUI.Geometry
local Pixel = AUI.Pixel
local Store = AUI.Store

-- How opaque the lines are: the white ones, and the two in the brand blue that cross at the screen's center.
local LINE_ALPHA = 0.16
local CENTER_ALPHA = 0.7

-- The guides' color, #FFD100, and their frame level: over a selected mover, under the toolbar.
local GOLD = { 1, 209 / 255, 0 }
local GUIDE_LEVEL = 50

---The lines edit mode draws across the screen. The grid lies behind the movers and is a picture only: nothing snaps to
---it. The two guides lie over them and show what a dragged mover has snapped to.
---@class AUIGrid
---@field root Frame! the frame the grid is drawn on, set by `Create`
---@field guides Frame! the frame the guides are drawn on, set by `Create`
---@field guideX Texture! the guide that crosses the horizontal axis
---@field guideY Texture! the one that crosses the vertical axis
---@field lines Texture[] every line of the grid made; those the last drawing had no use for are hidden
local Grid = { lines = {} }
AUI.Grid = Grid

---@param frame Frame
---@return Texture
local function CreateGuide(frame)
	local guide = Pixel:Texture(frame, "OVERLAY")

	guide:SetColorTexture(GOLD[1], GOLD[2], GOLD[3])
	guide:Hide()

	return guide
end

---@param root Frame
function Grid:Create(root)
	local guides = CreateFrame("Frame", nil, root)

	guides:SetAllPoints(root)
	guides:SetFrameStrata("DIALOG")
	guides:SetFrameLevel(GUIDE_LEVEL)
	self.root, self.guides = root, guides
	self.guideX, self.guideY = CreateGuide(guides), CreateGuide(guides)
end

---Puts a line one physical pixel wide across the whole frame.
---@param line Texture
---@param frame Frame one that covers the screen
---@param vertical boolean
---@param place number the line's low edge, in physical pixels
---@param size number one physical pixel in the frame's units
local function PlaceLine(line, frame, vertical, place, size)
	line:ClearAllPoints()

	if vertical then
		line:SetPoint("TOPLEFT", frame, "TOPLEFT", place * size, 0)
		line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", place * size, 0)
		line:SetWidth(size)
	else
		line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, place * size)
		line:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, place * size)
		line:SetHeight(size)
	end

	line:Show()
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

		PlaceLine(line, root, vertical, place, size)

		if index == 1 then
			line:SetColorTexture(blue[1], blue[2], blue[3], CENTER_ALPHA)
			line:SetDrawLayer("BACKGROUND", 1)
		else
			line:SetColorTexture(1, 1, 1, LINE_ALPHA)
			line:SetDrawLayer("BACKGROUND", 0)
		end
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

---Shows one guide, or hides it.
---@param self AUIGrid
---@param guide Texture
---@param vertical boolean
---@param place number? in layout pixels
---@param length number the screen's size along the axis, in physical pixels
---@param screenHeight number in physical pixels
local function ShowGuide(self, guide, vertical, place, length, screenHeight)
	if not place then
		guide:Hide()

		return
	end

	-- The screen's far edge has no pixel past it, so a guide there lies on the last one.
	local pixel = math.min(Pixel:Round(place * screenHeight / Pixel.layoutHeight), length - 1)

	PlaceLine(guide, self.guides, vertical, pixel, Pixel:SizeAt(screenHeight, self.guides:GetEffectiveScale()))
end

---Shows where a dragged mover has snapped to.
---@param x number? where the vertical guide lies, in layout pixels; nil for none
---@param y number? where the horizontal one does
function Grid:ShowGuides(x, y)
	local width, height = Pixel:Screen()

	ShowGuide(self, self.guideX, true, x, width, height)
	ShowGuide(self, self.guideY, false, y, height, height)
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
