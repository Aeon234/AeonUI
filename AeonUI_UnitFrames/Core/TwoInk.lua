local AUI, UF = AeonUI, select(2, ...)

---A text on a status bar that changes ink where the bar's fill ends: white over the empty part, and over the fill
---white or near black, whichever contrasts more with it. It is drawn twice in the same place, and each copy is clipped
---to one part of the bar by the client. The geometry of the fill and of both clip frames is secret while the bar's
---value is, so it is never read.
---@class UFTwoInkText
---@field onFill FontString
---@field onEmpty FontString
local TextMethods = {}
local TextMeta = { __index = TextMethods }

---Creates two-ink texts.
---@class UFTwoInk
local TwoInk = {}
UF.TwoInk = TwoInk

-- The dark ink's gray, #111111. The light ink is white.
local DARK = 17 / 255

---@param channel number from 0 to 1
---@return number
local function Linear(channel)
	return channel <= 0.03928 and channel / 12.92 or ((channel + 0.055) / 1.055) ^ 2.4
end

---Returns a color's relative luminance as the contrast ratio of WCAG 2 takes it, with the ratio's 0.05 added.
---@param r number
---@param g number
---@param b number
---@return number
local function Luminance(r, g, b)
	return 0.2126 * Linear(r) + 0.7152 * Linear(g) + 0.0722 * Linear(b) + 0.05
end

local DARK_LUMINANCE, WHITE_LUMINANCE = Luminance(DARK, DARK, DARK), Luminance(1, 1, 1)

---Creates one copy of the text on a frame that clips it.
---@param bar StatusBar
---@param clip Frame
---@param size number
---@param point FramePoint
---@param x number
---@return FontString
local function CreateCopy(bar, clip, size, point, x)
	clip:SetClipsChildren(true)

	local copy = clip:CreateFontString()

	-- A font string needs its font before its first text.
	copy:SetFontObject(AUI.Fonts:Get(size))
	copy:SetPoint(point, bar, point, x, 0)

	return copy
end

---Creates a two-ink text. The bar keeps the fill texture it has now and fills from the left.
---@param bar StatusBar
---@param size number the font size, in units
---@param point FramePoint the point of the bar the text's own same point is held at
---@param x number how far right of it, in units
---@return UFTwoInkText
function TwoInk:Create(bar, size, point, x)
	local fill = bar:GetStatusBarTexture()
	local fillClip, emptyClip = CreateFrame("Frame", nil, bar), CreateFrame("Frame", nil, bar)

	fillClip:SetAllPoints(fill)
	emptyClip:SetPoint("TOPLEFT", fill, "TOPRIGHT", 0, 0)
	emptyClip:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)

	local text = setmetatable({
		onFill = CreateCopy(bar, fillClip, size, point, x),
		onEmpty = CreateCopy(bar, emptyClip, size, point, x),
	}, TextMeta)

	text.onEmpty:SetTextColor(1, 1, 1)
	-- A fill is white until it is colored.
	text:SetFillColor(1, 1, 1)

	return text
end

---Sets both copies. The values go straight to the client, so they may be secret.
---@param format string
---@param ... any
function TextMethods:SetFormattedText(format, ...)
	self.onFill:SetFormattedText(format, ...)
	self.onEmpty:SetFormattedText(format, ...)
end

---Chooses the ink over the fill. Called whenever the fill is colored.
---@param r number
---@param g number
---@param b number
function TextMethods:SetFillColor(r, g, b)
	local ink = 1

	-- The contrast with a secret color cannot be computed, and the ink stays white.
	if not issecretvalue(r) then
		local fill = Luminance(r, g, b)

		if fill / DARK_LUMINANCE > WHITE_LUMINANCE / fill then
			ink = DARK
		end
	end

	self.onFill:SetTextColor(ink, ink, ink)
end
