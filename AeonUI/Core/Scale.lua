local AUI = select(2, ...)

---Keeps the interface at one scale, at which `UIParent` is 1440 units tall at every screen height. The game's own
---scale setting does not reach that low, so the scale is set on `UIParent`, and set again whenever the client changes
---the scale or the display. When the screen or the scale has moved, the borders are laid out again and every running
---feature applies its settings, which places its frames.
---@class AUIScale
---@field value number the scale `UIParent` is kept at
---@field owner AUIEventOwner!
local Scale = { value = 768 / AUI.Pixel.layoutHeight }
AUI.Scale = Scale

Scale.owner = AUI.Events:Owner(Scale)

-- A scale read back from a frame need not equal the number that was set, to the last digit.
local TOLERANCE = 0.0001

-- The screen size and the scale everything was last laid out at.
local lastWidth, lastHeight, lastScale

---Sets the scale when `UIParent` has another one. Then, when the screen size or the scale differs from the last
---run, lays the borders out again and has the registry pass over the features.
---@param self AUIScale
local function Set(self)
	if math.abs(UIParent:GetScale() - self.value) > TOLERANCE then
		UIParent:SetScale(self.value)
	end

	local width, height = AUI.Pixel:Screen()
	local scale = UIParent:GetEffectiveScale()

	if width ~= lastWidth or height ~= lastHeight or scale ~= lastScale then
		lastWidth, lastHeight, lastScale = width, height, scale
		AUI.Border:Refresh()
		AUI.Features:Refresh()
	end
end

---Sets the scale now, or when combat ends if the client is in combat lockdown.
function Scale:Apply()
	self.owner:AfterCombat(Set)
end

---Applies the scale and follows the client's scale and display changes. Runs once, at login.
function Scale:Start()
	self.owner:On("UI_SCALE_CHANGED", self.Apply)
	self.owner:On("DISPLAY_SIZE_CHANGED", self.Apply)
	self:Apply()
end
