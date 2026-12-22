local AUI = select(2, ...)

local Pixel = AUI.Pixel

---@alias AUIBorderStyle "LINE_1" | "LINE_2" | "FOREVER" | "THIN" | "NONE"

-- Each line style's thickness, in layout pixels. `NONE` draws no line.
---@type table<string, number>
local PIXELS = { LINE_1 = 1, LINE_2 = 2, NONE = 0 }

---An art style: one image with a band along its sides and cut corners, which the client cuts into nine parts. It is
---drawn with the band's outer edge on the owner's edge, so what the image has outside its band lies outside the owner.
---@class AUIBorderArt
---@field media string the image's key in `AUI.Media`
---@field margin number how wide the image's corners are, in texels; between them its sides do not change
---@field outset number how far the band's outer edge lies inside the image, in texels
---@field band number the band's width, in texels
---@field pixels number the band's width, in layout pixels
---@field least number the shortest side of an owner the image's corners fit on, in texels
---@field cut number how far from the owner's corner, along each side, the diagonal under the middle of the band's cut
---corner meets the side, in texels
---@field innerCut number the same for the diagonal along the band's inner edge
---@field shadow AUIBorderShadow? the glow along its own outline; the square one without

---The image a shadow is drawn with, which the client cuts into nine parts.
---@class AUIBorderShadow
---@field media string the image's key in `AUI.Media`
---@field margin number how wide the image's corners are, in texels
---@field reach number how far the image reaches outside the owner, in texels
---@field scale number? the owner's units a texel, for an image that is not scaled with a rim
---@field texels number? how many of the rim's texels one of its own covers, for an art style's

-- How far the square shadow reaches outside the owner, in the owner's units, and how opaque a shadow's black is.
local SHADOW_SIZE = 4
local SHADOW_ALPHA = 0.618

---@type AUIBorderShadow
local SQUARE_SHADOW = { media = "glow", margin = 16, reach = 16, scale = SHADOW_SIZE / 16 }

---@type table<string, AUIBorderArt>
local ART = {
	FOREVER = {
		media = "borderForever",
		margin = 26,
		outset = 6,
		band = 4,
		pixels = 2,
		least = 40,
		cut = 14,
		innerCut = 17,
		shadow = { media = "shadowForever", margin = 16, reach = 9, texels = 2 },
	},
	THIN = { media = "borderThin", margin = 28, outset = 14, band = 6, pixels = 3, least = 48, cut = 12, innerCut = 16 },
}

-- The color an art style is drawn in, whatever color is asked for.
local ART_COLOR = { 132 / 255, 105 / 255, 82 / 255 }

-- The mask's image: a square whose corners are `MASK_MARGIN` texels wide and cut `MASK_CUT` texels along each side.
local MASK_MARGIN = 28
local MASK_CUT = 24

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
---@field cut boolean? whether the masks are on the textures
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
---@field shadow boolean whether it has a shadow

---Creates borders, lays every one of them out again when the pixel grid moves and keeps the default.
---@class AUIBorderFactory
---@field list AUIBorder[] every border, in creation order
---@field default AUIBorderDefault
local Border = { list = {}, default = { style = "LINE_1", shadow = false } }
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

---Returns how many of the owner's units one texel of an art style's image is drawn at, so that its band is a whole
---number of physical pixels wide.
---@param border AUIBorder
---@param art AUIBorderArt
---@return number
local function Texel(border, art)
	return Pixel:Count(art.pixels, border.owner) / art.band
end

---Draws the shadow with the image of the border's style: the square glow, which reaches `SHADOW_SIZE` units outside the
---owner, or an art style's own, which follows its cut corners. The glow follows the owner's size by its anchors. The
---square glow follows the owner's scale by its units; an art style's is scaled with the rim, here and in `Layout`.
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
	-- An image without a scale of its own is an art style's.
	glow:SetScale(shadow.scale or shadow.texels --[[@as number]] * Texel(border, art --[[@as AUIBorderArt]]))
	glow:SetPoint("TOPLEFT", host, "TOPLEFT", -reach, reach)
	glow:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", reach, -reach)
end

---Gives an art style's image to the border's rim, which it creates on the owner above its own textures. The rim follows
---the owner's size by its anchors; `Layout` scales it.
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
	-- The offsets are in the rim's own scaled units, which are texels.
	rim:SetPoint("TOPLEFT", owner, "TOPLEFT", -outset, outset)
	rim:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", outset, -outset)
end

---Creates one of a border's two masks: the owner's rectangle with its corners cut. `Layout` scales it to the cut.
---@param owner Frame
---@return MaskTexture
local function CreateMask(owner)
	local mask = owner:CreateMaskTexture()

	mask:SetSnapToPixelGrid(false)
	mask:SetTexelSnappingBias(0)
	-- A masked texture draws nothing while its mask's image is still loading.
	mask:SetBlockingLoadsRequested(true)
	mask:SetTexture(AUI.Media.borderMask)
	mask:SetTextureSliceMargins(MASK_MARGIN, MASK_MARGIN, MASK_MARGIN, MASK_MARGIN)
	mask:SetAllPoints(owner)

	return mask
end

---Puts the masks on the border's masked textures or takes them off, and creates them when they are first needed.
---@param border AUIBorder
---@param cut boolean whether the style drawn is an art style
local function SetCut(border, cut)
	local masked = border.masked

	if not masked or cut == (border.cut or false) then
		return
	end

	local masks = border.masks

	if not masks then
		masks = { CreateMask(border.owner), CreateMask(border.owner) }
		border.masks = masks
	end

	border.cut = cut

	for texture, index in pairs(masked) do
		if cut then
			texture:AddMaskTexture(masks[index])
		else
			texture:RemoveMaskTexture(masks[index])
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

---Returns whether a style is drawn from an image, in the image's own color.
---@param style AUIBorderStyle
---@return boolean
function Border:IsArt(style)
	return ART[style] ~= nil
end

---Keeps the default style, color and shadow, and draws every border that follows the default again. A border's insets
---may change with it, so whoever keeps content clear of such a border lays that content out again.
---@param style AUIBorderStyle
---@param color number[]? `{ r, g, b }` or `{ r, g, b, a }`, each from 0 to 1; black when nil
---@param shadow boolean
function Border:SetDefault(style, color, shadow)
	local default, list = self.default, self.list

	default.style, default.color, default.shadow = style, color, shadow

	for index = 1, #list do
		local border = list[index]

		if border.follows then
			border:Follow(border.follows)
		end
	end
end

---Draws a style: a line style in a color, an art style in its own. It ends what `Follow` began. An owner whose shorter
---side is under an art style's least, as the owner is sized now, gets a line 1 layout pixel thick in its place; a caller
---that sizes the owner applies the style again. Only textures and masks change, no frame, so it is written to be called
---in combat lockdown, also for a protected owner.
---@param style AUIBorderStyle? a line 1 layout pixel thick when nil
---@param color number[]? `{ r, g, b }` or `{ r, g, b, a }`, each from 0 to 1; black when nil
function BorderMethods:Apply(style, color)
	style = style or "LINE_1"
	self.follows = nil

	local owner = self.owner
	local art, pixels = ART[style], PIXELS[style] or 0

	if not art and not PIXELS[style] then
		error(("AeonUI: %s is not a border style."):format(tostring(style)), 2)
	end

	if art then
		-- A size that is read back may be a hair under the one that was set.
		if math.min(owner:GetWidth(), owner:GetHeight()) < art.least * Texel(self, art) - 0.01 then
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

	SetCut(self, art ~= nil)

	if art then
		self:SetColor(ART_COLOR[1], ART_COLOR[2], ART_COLOR[3], 1)
	elseif color then
		self:SetColor(color[1], color[2], color[3], color[4] or 1)
	else
		self:SetColor(0, 0, 0, 1)
	end

	if self.shadow then
		DrawShadow(self)
	end

	self:Layout()
end

---Draws the default's color and shadow, in the default's style or in a style of the owner's own, and again each time
---the default changes. As `Apply`, it draws a line on an owner too small for an art style, as the owner is sized now.
---@param style string? a style, or `DEFAULT` or nil for the default's
function BorderMethods:Follow(style)
	local default = Border.default

	style = style or "DEFAULT"
	self:Apply(style == "DEFAULT" and default.style or style --[[@as AUIBorderStyle]], default.color)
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

	if self.cut then
		-- An art style that cut the textures made the masks.
		texture:AddMaskTexture((self.masks --[[@as MaskTexture[] ]])[masked[texture]])
	elseif ART[self.style] then
		SetCut(self, true)
		self:Layout()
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

---Sizes the lines, or an art style's band, to whole physical pixels. Needed after the owner's scale changes; the lines
---and the image follow its size by their anchors. Only the owner's effective scale is read.
function BorderMethods:Layout()
	local owner = self.owner
	local art = ART[self.style]

	if art then
		local band = Pixel:Count(art.pixels, owner)
		local texel = band / art.band
		local rim, masks = self.rim --[[@as Texture]], self.masks
		local shadow = art.shadow

		-- The client draws the image one unit per texel. The scale makes its band `band` of the owner's units.
		rim:SetScale(texel)

		if shadow and self.shadowArt == shadow then
			(self.glow --[[@as Texture]]):SetScale(shadow.texels --[[@as number]] * texel)
		end

		if masks then
			masks[1]:SetScale(art.cut * texel / MASK_CUT)
			masks[2]:SetScale(art.innerCut * texel / MASK_CUT)
		end

		self.inset = band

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
