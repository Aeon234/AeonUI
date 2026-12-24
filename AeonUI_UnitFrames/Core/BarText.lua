local AUI, UF = AeonUI, select(2, ...)

---Creates the texts on a status bar: white, on one frame that clips them to the bar.
---@class UFBarText
---@field level integer how many frame levels over a health bar its holder lies, with what else lies over the bar's parts
local BarText = { level = 5 }
UF.BarText = BarText

-- The frame that holds each bar's texts.
---@type table<StatusBar, Frame>
local holders = {}

---Returns the frame that holds a bar's texts, made on the first request a level above the bar. A health bar raises it
---to `level`.
---@param bar StatusBar
---@return Frame
function BarText:Holder(bar)
	local holder = holders[bar]

	if not holder then
		holder = CreateFrame("Frame", nil, bar)
		holder:SetAllPoints(bar)
		holder:SetClipsChildren(true)
		holders[bar] = holder
	end

	return holder
end

---Creates a text on a bar.
---@param bar StatusBar
---@param size number the font size, in units
---@param point FramePoint the point of the bar the text's own same point is held at
---@param x number how far right of it, in units
---@param y number? how far above it, in units; on its height without one
---@return FontString
function BarText:Create(bar, size, point, x, y)
	local text = self:Holder(bar):CreateFontString()

	-- A font string needs its font before its first text.
	text:SetFontObject(AUI.Fonts:Get(size))
	text:SetPoint(point, bar, point, x, y or 0)
	text:SetTextColor(1, 1, 1)

	return text
end

---Gives a text that starts at the bar's left side an end at its right side, where the client cuts a longer text.
---@param text FontString
---@param bar StatusBar
---@param x number how far right of the bar's right side the text ends, in units
---@param justify JustifyHorizontal
---@param y number? how far above the bar's middle the text was created, in units
function BarText:EndAt(text, bar, x, justify, y)
	text:SetPoint("RIGHT", bar, "RIGHT", x, y or 0)
	text:SetJustifyH(justify)
	text:SetWordWrap(false)
end
