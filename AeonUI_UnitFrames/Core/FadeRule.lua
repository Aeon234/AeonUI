local AUI, UF = AeonUI, select(2, ...)

local Fade = AUI.Fade

---What the unit frames' fade rules share: a frame is whole while its rule holds it, and otherwise faded. The feature
---decides and says when its answer may have changed.
---@class UFFadeRule
local FadeRule = {}
UF.FadeRule = FadeRule

-- The faded alpha, and the times in seconds.
local FADED = 0.4
local FADE_IN = 0.2
local FADE_OUT = 0.5
local FADE_HOLD = 2

---Returns whether the player is in combat. It is read from the unit, since lockdown is not engaged yet at a login in
---combat and when combat starts. A secret answer counts as combat, which leaves a frame whole.
---@return boolean
function FadeRule:InCombat()
	return AUI:Readable(UnitAffectingCombat("player"), true) --[[@as boolean]]
end

---Brings a feature's frame in line with the rule's answer, unless it is the one last given. A frame in test mode is left
---as it is.
---@param feature UFFeature
---@param held boolean
function FadeRule:Follow(feature, held)
	local frame = feature.frame

	if not frame or not feature.running or feature.testing or held == feature.held then
		return
	end

	feature.held = held

	if held then
		Fade:To(frame, 1, FADE_IN)
	else
		self:FadeOut(frame)
	end
end

---Fades a frame out after the hold, which starts again with every call.
---@param frame UFUnitFrame
function FadeRule:FadeOut(frame)
	Fade:To(frame, FADED, FADE_OUT, FADE_HOLD)
end

---Forgets the rule's answer and leaves the frame whole.
---@param feature UFFeature
function FadeRule:Drop(feature)
	feature.held = nil

	if feature.frame then
		Fade:Drop(feature.frame)
	end
end
