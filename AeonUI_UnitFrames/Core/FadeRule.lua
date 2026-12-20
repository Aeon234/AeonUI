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

-- A frame's alpha by the share of health left. `WriteAlpha` sets its points.
local FADE_CURVE = C_CurveUtil.CreateCurve()
FADE_CURVE:SetType(Enum.LuaCurveType.Step)

---Writes the engine's value as the frame's alpha: below full health the frame is whole whatever the value, and at
---full health it has the value. A step curve gives a point's own value at the point and keeps it up to the next. A
---frame whose unit is gone takes the value as it is.
---@param frame UFUnitFrame
---@param value number
local function WriteAlpha(frame, value)
	if value == 1 or not UnitExists(frame.__unit) then
		frame:SetAlpha(value)

		return
	end

	FADE_CURVE:ClearPoints()
	FADE_CURVE:AddPoint(0, 1)
	FADE_CURVE:AddPoint(1, value)
	frame:SetAlpha(UnitHealthPercent(frame.__unit, true, FADE_CURVE) --[[@as number]])
end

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

---Has a feature's frame follow its unit's health beside its rule. Whether health is full cannot be read, so each health
---update shows the frame and starts the hold again, and the curve keeps the frame whole while health is below full.
---@param feature UFFeature
---@param frame UFUnitFrame the feature's, as its `Build` is given it
---@return fun() onHealth the `PreUpdate` of the frame's health bar
function FadeRule:HealthSink(feature, frame)
	Fade:Sink(frame, WriteAlpha)

	return function()
		-- The rule holds the frame whole. A frame turned off in combat still has its health updated until combat ends.
		if feature.held or not feature.running then
			return
		end

		Fade:Set(frame, 1)
		self:FadeOut(frame)
	end
end

---Forgets the rule's answer and leaves the frame whole.
---@param feature UFFeature
function FadeRule:Drop(feature)
	feature.held = nil

	if feature.frame then
		Fade:Drop(feature.frame)
	end
end
