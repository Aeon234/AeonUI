-- Offline check of the designer's anchor pick in AeonUI/EditMode/Geometry.lua, under plain Lua 5.1. Run from the
-- repository root:
--   lua.exe Tools/check_designer.lua

local AUI = {}

for _, file in ipairs({ "AeonUI/Core/Pixel.lua", "AeonUI/Core/Placement.lua", "AeonUI/EditMode/Geometry.lua" }) do
	assert(loadfile(file))("AeonUI", AUI)
end

local Geometry = AUI.Geometry
local checks = 0

-- An element's left, bottom, width and height against a frame of 280 by 36, then the position it is held by.
local CASES = {
	{ "inside, at the right", 174, 6, 100, 24, "RIGHT", "RIGHT", -6, 0 },
	{ "inside, at the left", 6, 6, 100, 24, "LEFT", "LEFT", 6, 0 },
	{ "in the middle", 80, 8, 120, 20, "CENTER", "CENTER", 0, 0 },
	{ "in the top left corner", 4, 22, 60, 12, "TOPLEFT", "TOPLEFT", 4, -2 },
	{ "in the bottom right corner", 216, 2, 60, 12, "BOTTOMRIGHT", "BOTTOMRIGHT", -4, 2 },
	{ "wholly above", 6, 40, 100, 20, "BOTTOMLEFT", "TOPLEFT", 6, 4 },
	{ "resting on the top edge", 90, 36, 100, 20, "BOTTOM", "TOP", 0, 0 },
	{ "wholly below and right", 300, -30, 50, 20, "TOPLEFT", "BOTTOMRIGHT", 20, -10 },
	{ "wholly left", -70, 8, 50, 20, "RIGHT", "LEFT", -20, 0 },
	{ "across the right edge", 260, 8, 50, 20, "RIGHT", "RIGHT", 30, 0 },
	{ "across the top edge", 6, 30, 268, 20, "TOP", "TOP", 0, 14 },
	{ "offsets are whole", 6.4, 6.4, 100, 24, "LEFT", "LEFT", 6, 0 },
}

for _, case in ipairs(CASES) do
	local got = { Geometry:Pick(case[2], case[3], case[4], case[5], 280, 36) }

	for index = 1, 4 do
		if got[index] ~= case[5 + index] then
			error(("%s: value %d is %s, want %s"):format(case[1], index, tostring(got[index]), tostring(case[5 + index])))
		end

		checks = checks + 1
	end
end

print(("check_designer: %d checks passed"):format(checks))
