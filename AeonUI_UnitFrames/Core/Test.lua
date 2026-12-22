---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local FadeRule = UF.FadeRule
local Frames = UF.Frames

---How a unit frame enters and leaves test mode. While a feature's `testing` is set, its frame is off for the game: oUF
---sends it no event, the client's unit watch does not show or hide it, and the feature's own handlers leave it alone.
---@class UFTest
local Test = {}
UF.Test = Test

---Shows a bar at a value out of 100.
---@param bar StatusBar
---@param value number
function Test:FillBar(bar, value)
	bar:SetMinMaxValues(0, 100)
	bar:SetValue(value)
	bar:Show()
end

---Shows a feature's frame, or each of its frames, with sample content, or gives it back to the game. Both are refused
---in combat lockdown, so test mode starts out of combat and ends as combat starts.
---@param feature UFFeature
---@param on boolean
function Test:Set(feature, on)
	local frames = feature.frames or { feature.frame }

	-- A feature turned on in a fight has no frame until the fight ends.
	if not frames[1] then
		return
	end

	if on then
		for _, frame in ipairs(frames) do
			Frames:SetOn(frame, false)
		end

		feature.testing = true
		FadeRule:Drop(feature)

		for _, frame in ipairs(frames) do
			frame:Show()
		end

		feature:FillTest()

		return
	end

	feature.testing = nil

	-- Hidden first, since oUF updates a frame as it shows. Its cast bar hides with it.
	for _, frame in ipairs(frames) do
		frame:Hide()
	end

	feature:SetOn(true)
end
