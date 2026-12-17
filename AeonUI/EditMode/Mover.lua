local AUI = select(2, ...)

local Pixel = AUI.Pixel
local Store = AUI.Store

-- The brand blue, #00A3E3, and the fill's color: the blue over black, mostly opaque.
local BLUE = { 0, 163 / 255, 227 / 255 }
local FILL = { 0, 61 / 255, 85 / 255, 0.8 }

-- The label's font size, in units.
local LABEL_SIZE = 17

---What a feature registers for each frame that edit mode can move.
---@class AUIMoverSpec
---@field GetFrame fun(): Frame? the frame `Placement:Apply` places; nil while there is none to move
---@field label string
---@field position AUISetting
---@field width AUISetting|number a number for a frame of fixed size
---@field height AUISetting|number

---The rectangle that stands for a feature's frame in edit mode. Its place and size come from the settings, never from
---the frame.
---@class AUIMover : Frame
---@field spec AUIMoverSpec
---@field frame Frame the frame it stands for
---@field label FontString
local MoverMixin = {}
AUI.MoverMixin = MoverMixin

---@param length AUISetting|number
---@return number
local function Length(length)
	if type(length) == "number" then
		return length
	end

	return Store:Get(length)
end

---Creates the mover's parts. Runs once, after the mixin is applied.
function MoverMixin:Init()
	self:SetFrameStrata("DIALOG")

	local fill = Pixel:Texture(self, "BACKGROUND")

	fill:SetAllPoints(self)
	fill:SetColorTexture(FILL[1], FILL[2], FILL[3], FILL[4])
	AUI.Border:Create(self):Apply("LINE_1", BLUE)

	local label = self:CreateFontString(nil, "OVERLAY")

	label:SetFontObject(AUI.Fonts:Get(LABEL_SIZE, "OUTLINE"))
	label:SetPoint("CENTER")
	label:SetTextColor(1, 1, 1)
	self.label = label
end

---Makes the mover stand for a frame, and shows it there.
---@param spec AUIMoverSpec
---@param frame Frame
function MoverMixin:Attach(spec, frame)
	self.spec, self.frame = spec, frame
	self.label:SetText(spec.label)
	self:Place()
	self:Show()
end

---Places the mover over its frame, by the arithmetic that places the frame.
function MoverMixin:Place()
	local spec = self.spec

	AUI.Placement:Apply(self, Store:Get(spec.position), Length(spec.width), Length(spec.height))
end
