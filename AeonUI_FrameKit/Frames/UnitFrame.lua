local AUI = select(2, ...)

-- The bar's own background shows behind the empty part, so the border draws no fill of its own.
local NO_FILL = { r = 0, g = 0, b = 0, a = 0 }

---The bar every AeonUI frame and player bar is drawn with: its parts, their look and the background's anchors.
---@class AUIUnitFrameBars
---@field BORDER_LEVEL integer the border's level above its bar, over the health overlays
---@field TEXT_LEVEL integer the text's level above its bar, over the border
local UnitFrame = {
	BORDER_LEVEL = 6,
	TEXT_LEVEL = 8,
}
AUI.UnitFrame = UnitFrame

---Creates the parts every AeonUI bar has: a background, one bar filling the frame, and a border above the bar and
---below its text. `StyleBar` gives them their look.
---@param frame Frame
---@return StatusBar bar
---@return Texture background
---@return AUIBorder border
function UnitFrame:CreateBar(frame)
	local background = frame:CreateTexture(nil, "BACKGROUND")

	background:SetColorTexture(1, 1, 1, 1)

	local bar = CreateFrame("StatusBar", nil, frame)

	bar:SetAllPoints()

	local border = AUI.Border:Create(frame, true)

	border:SetFrameLevel(bar:GetFrameLevel() + self.BORDER_LEVEL)

	return bar, background, border
end

---Applies a bar look to the parts `CreateBar` made.
---@param bar StatusBar
---@param background Texture
---@param border AUIBorder
---@param look AUIBarLook
function UnitFrame:StyleBar(bar, background, border, look)
	local fill = look.background

	AUI.Media:SetBarTexture(bar, look.texture)
	background:SetVertexColor(fill.r, fill.g, fill.b, fill.a or 1)
	border:Apply({
		style = look.borderStyle,
		color = look.borderColor,
		thickness = look.borderThickness,
		edgeFile = look.edgeFile,
		background = NO_FILL,
		shadow = look.shadow,
	})
end

---Places a bar's background over the part its fill leaves empty, so a translucent fill shows its own color.
---@param bar StatusBar
---@param background Texture
---@param reverse boolean the bar fills from right to left
function UnitFrame:AnchorBackground(bar, background, reverse)
	local fill = bar:GetStatusBarTexture()

	background:ClearAllPoints()

	if reverse then
		background:SetPoint("TOPLEFT", bar, "TOPLEFT")
		background:SetPoint("BOTTOMRIGHT", fill, "BOTTOMLEFT")
	else
		background:SetPoint("TOPLEFT", fill, "TOPRIGHT")
		background:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
	end
end
