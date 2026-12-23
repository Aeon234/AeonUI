local AUI = select(2, ...)

local Pixel = AUI.Pixel

---@alias AUIBorderStyle "LINE_1" | "LINE_2" | "FOREVER" | "THIN" | "NONE"

-- Each line style's thickness, in layout pixels. `NONE` draws no line.
---@type table<string, number>
local PIXELS = { LINE_1 = 1, LINE_2 = 2, NONE = 0 }

---An art style: one image with a band along its sides and cut corners, which the client cuts into nine parts. It is
---drawn `TEXEL` of the owner's units a texel, with the band's outer edge on the owner's edge, so what the image has
---outside its band lies outside the owner. The client shrinks an image it cuts into nine parts when the image is
---larger than the region it is drawn in, so every such image is its corners alone.
---@class AUIBorderArt
---@field media string the image's key in `AUI.Media`
---@field margin number how wide the image's corners are, in texels; between them its sides do not change
---@field outset number how far the band's outer edge lies inside the image, in texels
---@field inset number the band's width, in the owner's units
---@field least number the shortest side of an owner that takes the style, in the owner's units: none of the style's
---images is larger than its region from it, and a shorter owner takes a line
---@field mask string the key in `AUI.Media` of the image that cuts what lies under the border: the owner's rectangle
---with each corner cut under the middle of the band's cut corner
---@field innerMask string the same for what keeps clear of the border, cut along the band's inner edge
---@field shadow AUIBorderShadow? the glow along its own outline; the square one without

---The image a shadow is drawn with, which the client cuts into nine parts.
---@class AUIBorderShadow
---@field media string the image's key in `AUI.Media`
---@field margin number how wide the image's corners are, in texels
---@field reach number how far the image reaches outside the owner, in texels
---@field scale number the owner's units a texel

-- How far the square shadow reaches outside the owner, in the owner's units, and how opaque a shadow's black is.
local SHADOW_SIZE = 4
local SHADOW_ALPHA = 0.618

---@type AUIBorderShadow
local SQUARE_SHADOW = { media = "glow", margin = 16, reach = 16, scale = SHADOW_SIZE / 16 }

---@type table<string, AUIBorderArt>
local ART = {
	FOREVER = {
		media = "borderForever",
		margin = 24,
		outset = 6,
		inset = 3,
		least = 22,
		mask = "maskForever",
		innerMask = "maskForeverInner",
		shadow = { media = "shadowForever", margin = 16, reach = 9, scale = 1 },
	},
	THIN = {
		media = "borderThin",
		margin = 28,
		outset = 14,
		inset = 3,
		least = 24,
		mask = "maskThin",
		innerMask = "maskThinInner",
		shadow = { media = "shadowThin", margin = 35, reach = 16, scale = SHADOW_SIZE / 16 },
	},
}

-- How many of the owner's units a texel of an art style's image is drawn at.
local TEXEL = 0.5

-- How wide a mask image's corners are, in texels. The client draws a mask's image by the owner's units, a unit a
-- texel, whatever scale the mask is given, so each cut has an image of its own.
local MASK_MARGIN = 10

---A frame's border. It lies inside the owner's bounds, so the owner's size is the outer size, and the content keeps
---clear of it by `Insets`. The lines are sharp when the owner's edges are on whole physical pixels, as placement
---leaves them. Its shadow is a glow outside the owner's bounds, and so is what an art style's image has outside its
---band.
---@class AUIBorder
---@field owner Frame the bordered frame, one of AeonUI's own
---@field style AUIBorderStyle the style drawn: a line 1 layout pixel thick on an owner too small for the art style
---applied
---@field lines Texture[]? top, bottom, left and right, created by the first style that draws lines
---@field rim Texture? an art style's image, created by the first art style drawn
---@field masked table<Texture, integer>? the textures an art style cuts the corners of, with the mask of each: 1 under
---the band, 2 inside it
---@field masks MaskTexture[]? the two masks, created by the first art style drawn while a texture is masked
---@field cutBy AUIBorderArt? the art style whose masks are on the textures
---@field inset number how far the border reaches in from each edge, in the owner's units, as last laid out
---@field shadow Frame? the frame that holds the shadow, created by the first `SetShadowShown` that shows it
---@field glow Texture? the shadow's one texture
---@field shadowArt AUIBorderShadow? the image the shadow is drawn with
---@field follows string? what `Follow` was last given, while the border follows the default: a style, or `DEFAULT`
local BorderMethods = {}
local BorderMeta = { __index = BorderMethods }

---What a border that follows the default draws.
---@class AUIBorderDefault
---@field style AUIBorderStyle
---@field color number[]? a line style's color; black when nil
---@field artColor number[]? an art style's color; the factory's `artColor` when nil
---@field shadow boolean whether it has a shadow

---Creates borders, lays every one of them out again when the pixel grid moves and keeps the default.
---@class AUIBorderFactory
---@field list AUIBorder[] every border, in creation order
---@field default AUIBorderDefault
---@field artColor number[] the color an art style is drawn in while none is asked for
local Border = {
	list = {},
	default = { style = "LINE_1", shadow = false },
	artColor = { 132 / 255, 105 / 255, 82 / 255 },
}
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

---Creates the shadow's frame and its one texture: a glow outside the owner's edges, on a frame of its own one level
---under the owner, so it is drawn under frames at the owner's level. The frame is the owner's child and is not
---protected. `DrawShadow` gives the glow its image.
---@param border AUIBorder
---@return Frame host
local function CreateShadow(border)
	local owner = border.owner
	local host = CreateFrame("Frame", nil, owner)
	local glow = Pixel:Texture(host, "BACKGROUND")

	host:SetAllPoints(owner)
	host:SetFrameLevel(math.max(owner:GetFrameLevel() - 1, 0))
	glow:SetVertexColor(0, 0, 0, SHADOW_ALPHA)
	border.glow = glow

	return host
end

---Draws the shadow with the image of the border's style: the square glow, which reaches `SHADOW_SIZE` units outside the
---owner, or an art style's own, which follows its cut corners. The glow follows the owner's size by its anchors and
---its scale by its units, so it is not laid out again.
---@param border AUIBorder one with a shadow
local function DrawShadow(border)
	local art = ART[border.style]
	local shadow = art and art.shadow or SQUARE_SHADOW

	if border.shadowArt == shadow then
		return
	end

	local host, glow = border.shadow, border.glow --[[@as Texture]]
	local margin, reach = shadow.margin, shadow.reach

	border.shadowArt = shadow
	-- The media paths load after this file, so the path is read here.
	glow:SetTexture(AUI.Media[shadow.media])
	glow:SetTextureSliceMargins(margin, margin, margin, margin)
	-- The client draws a margin one unit per texel. The scale makes a texel that many of the owner's units, and the
	-- glow's offsets are in its own scaled units.
	glow:SetScale(shadow.scale)
	glow:SetPoint("TOPLEFT", host, "TOPLEFT", -reach, reach)
	glow:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", reach, -reach)
end

---Gives an art style's image to the border's rim, which it creates on the owner above its own textures. The rim follows
---the owner's size by its anchors and its scale by its units, so it is not laid out again.
---@param border AUIBorder
---@param art AUIBorderArt
local function DrawRim(border, art)
	local owner, rim = border.owner, border.rim
	local margin, outset = art.margin, art.outset

	if not rim then
		rim = Pixel:Texture(owner, "OVERLAY")
		border.rim = rim
	end

	rim:SetTexture(AUI.Media[art.media])
	rim:SetTextureSliceMargins(margin, margin, margin, margin)
	-- The client draws a margin one unit per texel. The scale makes one of the rim's own units a texel, and its offsets
	-- are in those units.
	rim:SetScale(TEXEL)
	rim:SetPoint("TOPLEFT", owner, "TOPLEFT", -outset, outset)
	rim:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", outset, -outset)
end

---Creates one of a border's two masks: the owner's rectangle, which `SetCut` gives an image with cut corners.
---@param owner Frame
---@return MaskTexture
local function CreateMask(owner)
	local mask = owner:CreateMaskTexture()

	mask:SetSnapToPixelGrid(false)
	mask:SetTexelSnappingBias(0)
	-- A masked texture draws nothing while its mask's image is still loading.
	mask:SetBlockingLoadsRequested(true)
	mask:SetAllPoints(owner)

	return mask
end

---Gives one of a border's masks an image, which the client cuts into nine parts.
---@param mask MaskTexture
---@param file string
local function DrawMask(mask, file)
	mask:SetTexture(file)
	mask:SetTextureSliceMargins(MASK_MARGIN, MASK_MARGIN, MASK_MARGIN, MASK_MARGIN)
end

---Has an art style's two masks on the border's masked textures, or none. The masks are created when they are first
---needed, and are off the textures while they are given another image.
---@param border AUIBorder
---@param art AUIBorderArt? the art style drawn; nil for any other
local function SetCut(border, art)
	local masked, cutBy = border.masked, border.cutBy

	if not masked or art == cutBy then
		return
	end

	local masks = border.masks

	if not masks then
		masks = { CreateMask(border.owner), CreateMask(border.owner) }
		border.masks = masks
	end

	border.cutBy = art

	if cutBy then
		for texture, index in pairs(masked) do
			texture:RemoveMaskTexture(masks[index])
		end
	end

	if art then
		DrawMask(masks[1], AUI.Media[art.mask])
		DrawMask(masks[2], AUI.Media[art.innerMask])

		for texture, index in pairs(masked) do
			texture:AddMaskTexture(masks[index])
		end
	end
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

---Keeps the default style, colors and shadow, and draws every border that follows the default again. A border's insets
---may change with it, so whoever keeps content clear of such a border lays that content out again.
---@param style AUIBorderStyle
---@param color number[]? a line style's: `{ r, g, b }` or `{ r, g, b, a }`, each from 0 to 1; black when nil
---@param artColor number[]? an art style's, as `color`; the factory's `artColor` when nil
---@param shadow boolean
function Border:SetDefault(style, color, artColor, shadow)
	local default, list = self.default, self.list

	default.style, default.color, default.artColor, default.shadow = style, color, artColor, shadow

	for index = 1, #list do
		local border = list[index]

		if border.follows then
			border:Follow(border.follows)
		end
	end
end

---Draws a style: a line style in one color, an art style in another. It ends what `Follow` began. An owner whose shorter
---side is under an art style's least, as the owner is sized now, gets a line 1 layout pixel thick in its place; a caller
---that sizes the owner applies the style again. Only textures and masks change, no frame, so it is written to be called
---in combat lockdown, also for a protected owner.
---@param style AUIBorderStyle? a line 1 layout pixel thick when nil
---@param color number[]? a line's, also one drawn in an art style's place: `{ r, g, b }` or `{ r, g, b, a }`, each from 0
---to 1; black when nil
---@param artColor number[]? an art style's, as `color`; the factory's `artColor` when nil
function BorderMethods:Apply(style, color, artColor)
	style = style or "LINE_1"
	self.follows = nil

	local owner = self.owner
	local art, pixels = ART[style], PIXELS[style] or 0

	if not art and not PIXELS[style] then
		error(("AeonUI: %s is not a border style."):format(tostring(style)), 2)
	end

	if art then
		-- A size that is read back may be a hair under the one that was set.
		if math.min(owner:GetWidth(), owner:GetHeight()) < art.least - 0.01 then
			style, art, pixels = "LINE_1", nil, PIXELS.LINE_1
		end
	end

	local lines = self.lines

	if pixels > 0 and not lines then
		lines = CreateLines(owner)
		self.lines = lines
	end

	if art and self.style ~= style then
		DrawRim(self, art)
	end

	self.style = style

	if lines then
		for index = 1, 4 do
			lines[index]:SetShown(pixels > 0)
		end
	end

	if self.rim then
		self.rim:SetShown(art ~= nil)
	end

	SetCut(self, art)

	if art then
		color = artColor or Border.artColor
	end

	if color then
		self:SetColor(color[1], color[2], color[3], color[4] or 1)
	else
		self:SetColor(0, 0, 0, 1)
	end

	if self.shadow then
		DrawShadow(self)
	end

	self:Layout()
end

---Draws the default's colors and shadow, in the default's style or in a style of the owner's own, and again each time
---the default changes. As `Apply`, it draws a line on an owner too small for an art style, as the owner is sized now.
---@param style string? a style, or `DEFAULT` or nil for the default's
function BorderMethods:Follow(style)
	local default = Border.default

	style = style or "DEFAULT"
	self:Apply(style == "DEFAULT" and default.style or style --[[@as AUIBorderStyle]], default.color, default.artColor)
	self.follows = style
	self:SetShadowShown(default.shadow)
end

---Tints the lines and an art style's image until the next `Apply` or `Follow`, with no layout. The values go straight to
---the textures.
---@param r number
---@param g number
---@param b number
---@param a number?
function BorderMethods:SetColor(r, g, b, a)
	local lines, rim = self.lines, self.rim

	if lines then
		for index = 1, 4 do
			lines[index]:SetVertexColor(r, g, b, a)
		end
	end

	if rim then
		rim:SetVertexColor(r, g, b, a)
	end
end

---Has an art style cut the corners of a texture that would show outside the style's own: the owner's backing, or a
---fill inside the insets. The texture is the owner's or a child frame's and lies inside the owner's rectangle. A line
---style leaves it whole.
---@param texture Texture
---@param inside boolean? whether the texture keeps clear of the border by `Insets`, so it is cut along the band's inner
---edge; one that lies under the border is cut under the middle of the band
function BorderMethods:Mask(texture, inside)
	local masked = self.masked

	if not masked then
		masked = {}
		self.masked = masked
	end

	masked[texture] = inside and 2 or 1

	if self.cutBy then
		-- An art style that cut the textures made the masks.
		texture:AddMaskTexture((self.masks --[[@as MaskTexture[] ]])[masked[texture]])
	else
		SetCut(self, ART[self.style])
	end
end

---Returns what the content must leave free at the owner's left, right, top and bottom, in the owner's units: the
---thickness of the lines or of an art style's band as last laid out, and zero while the style draws nothing.
---@return number left
---@return number right
---@return number top
---@return number bottom
function BorderMethods:Insets()
	local inset = self.inset

	return inset, inset, inset, inset
end

---Sizes the lines to whole physical pixels. Needed after the owner's scale changes; the lines follow its size by their
---anchors. Only the owner's effective scale is read. An art style's image is drawn at a fixed `TEXEL` units a texel
---and its masks a unit a texel, so neither is laid out, and its band is a whole number of pixels only where `inset`
---units are.
function BorderMethods:Layout()
	local owner = self.owner
	local art = ART[self.style]

	if art then
		self.inset = art.inset

		return
	end

	local lines = self.lines
	local pixels = PIXELS[self.style]

	if not lines or pixels == 0 then
		self.inset = 0

		return
	end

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

---Shows or hides the shadow. Nothing is created until it is first shown. A style gives it its image and no color
---changes it. It hides and fades with the owner.
---@param shown boolean
function BorderMethods:SetShadowShown(shown)
	local shadow = self.shadow

	if not shadow then
		if not shown then
			return
		end

		shadow = CreateShadow(self)
		self.shadow = shadow
		DrawShadow(self)
	end

	shadow:SetShown(shown)
end
