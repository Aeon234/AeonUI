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

---The two parts of a bar, each a frame that clips what it holds.
---@class UFInkClips
---@field fill Frame
---@field empty Frame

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
---@param y number
---@return FontString
local function CreateCopy(bar, clip, size, point, x, y)
	local copy = clip:CreateFontString()

	-- A font string needs its font before its first text.
	copy:SetFontObject(AUI.Fonts:Get(size))
	copy:SetPoint(point, bar, point, x, y)

	return copy
end

---Creates the frames that clip to a bar's fill and to the empty part beside it. The bar keeps the fill texture it has now
---and fills from the left.
---@param bar StatusBar
---@return UFInkClips
function TwoInk:CreateClips(bar)
	local texture = bar:GetStatusBarTexture()
	local fill, empty = CreateFrame("Frame", nil, bar), CreateFrame("Frame", nil, bar)

	fill:SetAllPoints(texture)
	fill:SetClipsChildren(true)
	empty:SetPoint("TOPLEFT", texture, "TOPRIGHT", 0, 0)
	empty:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
	empty:SetClipsChildren(true)

	return { fill = fill, empty = empty }
end

---Creates a two-ink text.
---@param bar StatusBar
---@param size number the font size, in units
---@param point FramePoint the point of the bar the text's own same point is held at
---@param x number how far right of it, in units
---@param clips UFInkClips? the bar's, when it holds more than this text; the text gets its own when nil
---@param y number? how far above it, in units; on its height without one
---@return UFTwoInkText
function TwoInk:Create(bar, size, point, x, clips, y)
	clips = clips or self:CreateClips(bar)
	y = y or 0

	local text = setmetatable({
		onFill = CreateCopy(bar, clips.fill, size, point, x, y),
		onEmpty = CreateCopy(bar, clips.empty, size, point, x, y),
	}, TextMeta)

	text.onEmpty:SetTextColor(1, 1, 1)
	-- A fill is white until it is colored.
	text:SetFillColor(1, 1, 1)

	return text
end

---Ends one copy at the bar's right side.
---@param copy FontString
---@param bar StatusBar
---@param x number
---@param justify JustifyHorizontal
---@param y number
local function EndCopy(copy, bar, x, justify, y)
	copy:SetPoint("RIGHT", bar, "RIGHT", x, y)
	copy:SetJustifyH(justify)
	copy:SetWordWrap(false)
end

---Gives a text that starts at the bar's left side an end at its right side. Both copies then have the same width, where
---the client cuts a longer text, so they are cut at the same letter.
---@param bar StatusBar
---@param x number how far right of the bar's right side the text ends, in units
---@param justify JustifyHorizontal
---@param y number? how far above the bar's middle the text was created, in units
function TextMethods:EndAt(bar, x, justify, y)
	y = y or 0
	EndCopy(self.onFill, bar, x, justify, y)
	EndCopy(self.onEmpty, bar, x, justify, y)
end

---Sets both copies. The text goes straight to the client, so it may be secret.
---@param text string?
function TextMethods:SetText(text)
	self.onFill:SetText(text)
	self.onEmpty:SetText(text)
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
