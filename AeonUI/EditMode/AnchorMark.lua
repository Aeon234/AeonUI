local AUI = select(2, ...)

local Geometry = AUI.Geometry
local Pixel = AUI.Pixel

-- The sizes of the square on the screen's point and of the one on the frame's, in layout pixels.
local SCREEN_SIZE = 10
local FRAME_SIZE = 8

-- The frame level: over a selected mover, under the guides.
local LEVEL = 40

---Shows how the selected mover's frame is anchored: a square on the screen's point, one on the frame's own and a line
---between them. Nothing is created until it is first placed.
---@class AUIAnchorMark
---@field frame Frame? covers the screen; the rest is set with it
---@field screen Texture! the square on the screen's point
---@field screenEdge Texture!
---@field own Texture! the square on the frame's point
---@field ownEdge Texture!
---@field line Line!
---@field size number! one physical pixel in the frame's units, as the parts were last sized
local AnchorMark = {}
AUI.AnchorMark = AnchorMark

---Creates a square with a black edge.
---@param frame Frame
---@param color number[]
---@param level integer the sublevel of the edge; the square is one above it
---@return Texture square
---@return Texture edge
local function CreateSquare(frame, color, level)
	local square, edge = Pixel:Texture(frame, "ARTWORK"), Pixel:Texture(frame, "ARTWORK")

	square:SetDrawLayer("ARTWORK", level + 1)
	square:SetColorTexture(color[1], color[2], color[3])
	edge:SetDrawLayer("ARTWORK", level)
	edge:SetColorTexture(0, 0, 0)

	return square, edge
end

---Sizes a square to whole physical pixels, with an edge one pixel wide.
---@param square Texture
---@param edge Texture
---@param length number the square's, in the frame's units
---@param size number one physical pixel in the same units
local function Resize(square, edge, length, size)
	square:SetSize(length, length)
	edge:SetPoint("TOPLEFT", square, "TOPLEFT", -size, size)
	edge:SetPoint("BOTTOMRIGHT", square, "BOTTOMRIGHT", size, -size)
end

---Puts a square's middle on a place, as near to it as whole physical pixels allow.
---@param square Texture
---@param frame Frame
---@param x number in layout pixels
---@param y number
---@param length number the square's, in the frame's units
---@param size number one physical pixel in the same units
local function Move(square, frame, x, y, length, size)
	square:SetPoint(
		"BOTTOMLEFT",
		frame,
		"BOTTOMLEFT",
		Pixel:SnapTo(x - length / 2, size),
		Pixel:SnapTo(y - length / 2, size)
	)
end

---@param self AUIAnchorMark
---@return Frame
local function Create(self)
	local root = AUI.EditMode.root
	---@cast root -nil
	local frame = CreateFrame("Frame", nil, root)
	local blue = AUI.blue
	local line = frame:CreateLine(nil, "BACKGROUND")

	frame:SetAllPoints(root)
	frame:SetFrameStrata("DIALOG")
	frame:SetFrameLevel(LEVEL)
	self.screen, self.screenEdge = CreateSquare(frame, blue, 0)
	self.own, self.ownEdge = CreateSquare(frame, { 1, 1, 1 }, 2)
	line:SetColorTexture(blue[1], blue[2], blue[3])
	line:SetStartPoint("CENTER", self.screen)
	line:SetEndPoint("CENTER", self.own)
	self.line = line

	return frame
end

---Shows the mark for a frame's position. Runs each frame the rectangle moves in while a mover is dragged.
---@param position table
---@param left number the frame's rectangle, in layout pixels
---@param bottom number
---@param width number
---@param height number
---@param screenWidth number
function AnchorMark:Place(position, left, bottom, width, height, screenWidth)
	local frame = self.frame or Create(self)
	local size = Pixel:Size(frame)
	local screenX, screenY = Geometry:PointAt(position[2], 0, 0, screenWidth, Pixel.layoutHeight)
	local ownX, ownY = Geometry:PointAt(position[1], left, bottom, width, height)
	local screenLength, ownLength = Pixel:Count(SCREEN_SIZE, frame), Pixel:Count(FRAME_SIZE, frame)

	self.frame = frame

	if size ~= self.size then
		self.size = size
		Resize(self.screen, self.screenEdge, screenLength, size)
		Resize(self.own, self.ownEdge, ownLength, size)
		self.line:SetThickness(size)
	end

	Move(self.screen, frame, screenX, screenY, screenLength, size)
	Move(self.own, frame, ownX, ownY, ownLength, size)
	frame:Show()
end

---Hides the mark. It has been placed before: only a mover that was selected is deselected.
function AnchorMark:Hide()
	local frame = self.frame
	---@cast frame -nil

	frame:Hide()
end
