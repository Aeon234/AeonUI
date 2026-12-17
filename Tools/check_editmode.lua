-- Offline check of the arithmetic in AeonUI/EditMode/Geometry.lua, with the placement it reverses, under plain Lua 5.1.
-- Run from the repository root:
--   lua.exe Tools/check_editmode.lua

local AUI = {}

for _, file in ipairs({ "AeonUI/Core/Pixel.lua", "AeonUI/Core/Placement.lua", "AeonUI/EditMode/Geometry.lua" }) do
	assert(loadfile(file))("AeonUI", AUI)
end

local Geometry, Placement = AUI.Geometry, AUI.Placement
local checks = 0

local function Check(name, got, want)
	if got ~= want then
		error(("%s: got %s, want %s"):format(name, tostring(got), tostring(want)), 2)
	end

	checks = checks + 1
end

local function Offsets(name, point, relativePoint, left, bottom, width, height, screenWidth, wantX, wantY)
	local x, y = Geometry:Offsets(point, relativePoint, left, bottom, width, height, screenWidth)

	Check(name .. ": x", x, wantX)
	Check(name .. ": y", y, wantY)
end

local function Clamp(name, left, bottom, width, height, screenWidth, wantLeft, wantBottom)
	local gotLeft, gotBottom = Geometry:Clamp(left, bottom, width, height, screenWidth)

	Check(name .. ": left", gotLeft, wantLeft)
	Check(name .. ": bottom", gotBottom, wantBottom)
end

-- The design's frames at 2560 x 1440: name, its X, Y, W and H from the top left, then the position it is stored as.
local ROWS = {
	{ "Player Frame", 800, 935, 280, 36, "BOTTOMRIGHT", "BOTTOM", -200, 469 },
	{ "Target Frame", 1481, 935, 280, 36, "BOTTOMLEFT", "BOTTOM", 201, 469 },
	{ "Target of Target", 1481, 973, 120, 35, "BOTTOMLEFT", "BOTTOM", 201, 432 },
	{ "Player Cast Bar", 1096, 1010, 369, 17, "BOTTOM", "BOTTOM", 0, 413 },
	{ "Target Cast Bar", 1096, 869, 369, 26, "BOTTOM", "BOTTOM", 0, 545 },
	{ "Party Frames", 918, 1043, 725, 70, "TOP", "TOP", 0, -1043 },
	{ "Minimap", 2259, 16, 285, 285, "TOPRIGHT", "TOPRIGHT", -16, -16 },
}

for _, row in ipairs(ROWS) do
	local name, x, y, width, height, point, relativePoint, wantX, wantY = unpack(row)

	Offsets(name, point, relativePoint, x, 1440 - y - height, width, height, 2560, wantX, wantY)
end

-- Every pair of points, with even and odd sizes, gives back the offsets its rectangle came from. The widths are those of
-- 2560 x 1440, 3440 x 1440, 2560 x 1080, 1366 x 768 and 1601 x 900, the last three of them not whole.
for _, screenWidth in ipairs({ 2560, 3440, 2560 * 1440 / 1080, 1366 * 1440 / 768, 1601 * 1440 / 900 }) do
	local lost = 0

	for point in pairs(Placement.points) do
		for relativePoint in pairs(Placement.points) do
			for _, size in ipairs({ { 280, 36 }, { 369, 17 }, { 120, 35 }, { 725, 70 } }) do
				for offset = -700, 700, 7 do
					local position = { point, relativePoint, offset, -offset }
					local left, bottom = Placement:Rect(position, size[1], size[2], screenWidth, 1440)
					local x, y = Geometry:Offsets(point, relativePoint, left, bottom, size[1], size[2], screenWidth)

					if x ~= offset or y ~= -offset then
						lost = lost + 1
					end
				end
			end
		end
	end

	Check(("round trips lost at %.2f"):format(screenWidth), lost, 0)
end

-- An anchor change keeps the rectangle.
Offsets("a new anchor", "TOPLEFT", "BOTTOM", 830, 469, 280, 36, 2560, -450, 505)

-- No offset is a negative zero, which would be written as -0.
local zero = Geometry:Offsets("BOTTOM", "BOTTOM", 1096, 0, 369, 26, 2560)

Check("a zero offset", tostring(zero), "0")

-- Clamping, at each edge and inside, on a screen of whole width and on one that is not.
Clamp("inside", 800, 469, 280, 36, 2560, 800, 469)
Clamp("past the left and the bottom", -5, -1, 280, 36, 2560, 0, 0)
Clamp("past the right and the top", 2300, 1420, 280, 36, 2560, 2280, 1404)
Clamp("flush right and top", 2280, 1404, 280, 36, 2560, 2280, 1404)
Clamp("a screen 3413.33 wide", 5000, 0, 280, 36, 2560 * 1440 / 1080, 3133, 0)
Clamp("wider and taller than the screen", 10, 10, 3000, 1500, 2560, 0, 0)

-- The grid's lines: from the middle outward, whole, none past the screen's end, and at 1440 tall `spacing` apart.
for _, case in ipairs({
	{ 2560, 32, 80, 1280 },
	{ 1440, 32, 45, 720 },
	{ 2560, 16, 160, 1280 },
	{ 1440, 16, 90, 720 },
	{ 2560, 128, 20, 1280 },
	{ 1920, 16 * 1080 / 1440, 160, 960 },
	{ 1080, 40 * 1080 / 1440, 36, 540 },
	{ 1366, 24 * 768 / 1440, 107, 683 },
}) do
	local length, spacing, count, middle = unpack(case)
	local lines = Geometry:GridLines(length, spacing)
	local seen = {}

	Check(("%d by %.2f: lines"):format(length, spacing), #lines, count)
	Check(("%d by %.2f: the middle first"):format(length, spacing), lines[1], middle)

	for _, place in ipairs(lines) do
		assert(place == math.floor(place) and place >= 0 and place < length and not seen[place], "a line is out of place")
		seen[place] = true
	end

	table.sort(lines)

	for index = 2, #lines do
		assert(math.abs(lines[index] - lines[index - 1] - spacing) <= 1, "two lines are too near or too far")
	end
end

print(("check_editmode: %d checks passed"):format(checks))
