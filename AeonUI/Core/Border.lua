local AUI = select(2, ...)

local Pixel = AUI.Pixel

---@alias AUIBorderStyle "LINE_1" | "LINE_2" | "NONE"

-- Each style's line thickness, in layout pixels.
---@type table<AUIBorderStyle, number>
local PIXELS = { LINE_1 = 1, LINE_2 = 2, NONE = 0 }

-- The shadow's glow: a square image whose corners are `GLOW_MARGIN` texels wide, cut into nine parts by the client.
local GLOW_MARGIN = 16

-- How far the shadow reaches outside the owner, in the owner's units, and how opaque its black is.
local SHADOW_SIZE = 4
local SHADOW_ALPHA = 0.618

---A frame's border. It lies inside the owner's bounds, so the owner's size is the outer size, and the content keeps
---clear of it by `Insets`. The lines are sharp when the owner's edges are on whole physical pixels, as placement
---leaves them. Its shadow is a glow outside the owner's bounds.
---@class AUIBorder
---@field owner Frame the bordered frame, one of AeonUI's own
---@field style AUIBorderStyle the style last applied
---@field lines Texture[]? top, bottom, left and right, created by the first style that draws lines
---@field inset number how far the border reaches in from each edge, in the owner's units, as last laid out
---@field shadow Frame? the frame that holds the shadow, created by the first `SetShadowShown` that shows it
local BorderMethods = {}
local BorderMeta = { __index = BorderMethods }

---Creates borders and lays every one of them out again when the pixel grid moves.
---@class AUIBorderFactory
---@field list AUIBorder[] every border, in creation order
local Border = { list = {} }
AUI.Border = Border

---Creates the four lines on the owner, above its own textures. The top and bottom lines span its width and are
---anchored here; `Layout` anchors the left and right lines between them.
---@param owner Frame
---@return Texture[] lines top, bottom, left and right
local function CreateLines(owner)
	local lines = {}

	for index = 1, 4 do
		local line = Pixel:Texture(owner, "OVERLAY")

		line:SetColorTexture(1, 1, 1)
		lines[index] = line
	end

	lines[1]:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, 0)
	lines[1]:SetPoint("TOPRIGHT", owner, "TOPRIGHT", 0, 0)
	lines[2]:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", 0, 0)
	lines[2]:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, 0)

	return lines
end

---Creates the shadow: a glow that starts at the owner's edges and reaches `SHADOW_SIZE` units outside them, on a frame
---of its own one level under the owner, so it is drawn under frames at the owner's level. The frame is the owner's
---child and is not protected. The glow follows the owner's size by its anchors and its scale by its units, so it is
---never laid out again.
---@param owner Frame
---@return Frame host
local function CreateShadow(owner)
	local host = CreateFrame("Frame", nil, owner)
	local glow = Pixel:Texture(host, "BACKGROUND")

	host:SetAllPoints(owner)
	host:SetFrameLevel(math.max(owner:GetFrameLevel() - 1, 0))
	-- The media paths load after this file, so the path is read here.
	glow:SetTexture(AUI.Media.glow)
	glow:SetTextureSliceMargins(GLOW_MARGIN, GLOW_MARGIN, GLOW_MARGIN, GLOW_MARGIN)
	-- The client draws a margin one unit per texel. The scale makes it `SHADOW_SIZE` of the owner's units, and the
	-- glow's offsets are in its own scaled units.
	glow:SetScale(SHADOW_SIZE / GLOW_MARGIN)
	glow:SetPoint("TOPLEFT", host, "TOPLEFT", -GLOW_MARGIN, GLOW_MARGIN)
	glow:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", GLOW_MARGIN, -GLOW_MARGIN)
	glow:SetVertexColor(0, 0, 0, SHADOW_ALPHA)

	return host
end

---Creates a border for `owner`. It draws nothing and creates no textures until a style is applied.
---@param owner Frame one of AeonUI's own
---@return AUIBorder
function Border:Create(owner)
	local border = setmetatable({ owner = owner, style = "NONE", inset = 0 }, BorderMeta)

	self.list[#self.list + 1] = border

	return border
end

---Lays every border out again. Called after the screen or the scale has changed.
function Border:Refresh()
	local list = self.list

	for index = 1, #list do
		list[index]:Layout()
	end
end

---Draws a style in a color. Only the owner's textures change, so it may be called in combat lockdown, also for a
---protected owner.
---@param style AUIBorderStyle? a line 1 layout pixel thick when nil
---@param color number[]? `{ r, g, b }` or `{ r, g, b, a }`, each from 0 to 1; black when nil
function BorderMethods:Apply(style, color)
	style = style or "LINE_1"

	local pixels = PIXELS[style]

	if not pixels then
		error(("AeonUI: %s is not a border style."):format(tostring(style)), 2)
	end

	local lines = self.lines

	if pixels > 0 and not lines then
		lines = CreateLines(self.owner)
		self.lines = lines
	end

	self.style = style

	if lines then
		for index = 1, 4 do
			lines[index]:SetShown(pixels > 0)
		end
	end

	if color then
		self:SetColor(color[1], color[2], color[3], color[4] or 1)
	else
		self:SetColor(0, 0, 0, 1)
	end

	self:Layout()
end

---Tints the lines until the next `Apply`, with no layout. The values go straight to the textures.
---@param r number
---@param g number
---@param b number
---@param a number?
function BorderMethods:SetColor(r, g, b, a)
	local lines = self.lines

	if lines then
		for index = 1, 4 do
			lines[index]:SetVertexColor(r, g, b, a)
		end
	end
end

---Returns what the content must leave free at the owner's left, right, top and bottom, in the owner's units: the
---thickness last laid out, and zero while the style draws nothing.
---@return number left
---@return number right
---@return number top
---@return number bottom
function BorderMethods:Insets()
	local inset = self.inset

	return inset, inset, inset, inset
end

---Sizes the lines to whole physical pixels. Needed after the owner's scale changes; the lines follow its size by
---their anchors. Only the owner's effective scale is read.
function BorderMethods:Layout()
	local lines = self.lines
	local pixels = PIXELS[self.style]

	if not lines or pixels == 0 then
		self.inset = 0

		return
	end

	local owner = self.owner
	local size = Pixel:Count(pixels, owner)
	local left, right = lines[3], lines[4]

	lines[1]:SetHeight(size)
	lines[2]:SetHeight(size)
	left:SetWidth(size)
	right:SetWidth(size)
	left:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, -size)
	left:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", 0, size)
	right:SetPoint("TOPRIGHT", owner, "TOPRIGHT", 0, -size)
	right:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, size)
	self.inset = size
end

---Shows or hides the shadow. Nothing is created until it is first shown, and no style or color changes it. It hides
---and fades with the owner.
---@param shown boolean
function BorderMethods:SetShadowShown(shown)
	local shadow = self.shadow

	if not shadow then
		if not shown then
			return
		end

		shadow = CreateShadow(self.owner)
		self.shadow = shadow
	end

	shadow:SetShown(shown)
end
