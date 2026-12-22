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
	{ "Target of Target", 1481, 973, 132, 35, "BOTTOMLEFT", "BOTTOM", 201, 432 },
	{ "Pet Frame", 948, 973, 132, 35, "BOTTOMRIGHT", "BOTTOM", -200, 432 },
	{ "Target Auras", 1615, 973, 146, 35, "BOTTOMRIGHT", "BOTTOM", 481, 432 },
	{ "Debuff Bar", 800, 841, 280, 92, "BOTTOMRIGHT", "BOTTOM", -200, 507 },
	{ "Buff Bar", 1789, 16, 454, 112, "TOPRIGHT", "TOPRIGHT", -317, -16 },
	{ "Player Cast Bar", 1096, 1010, 369, 17, "BOTTOM", "BOTTOM", 0, 413 },
	{ "Target Cast Bar", 1096, 869, 369, 26, "BOTTOM", "BOTTOM", 0, 545 },
	{ "Focus Frame", 1481, 879, 280, 26, "BOTTOMLEFT", "BOTTOM", 201, 535 },
	{ "Focus Cast Bar", 1096, 841, 369, 26, "BOTTOM", "BOTTOM", 0, 573 },
	{ "Boss Frames", 1777, 640, 248, 368, "BOTTOMLEFT", "BOTTOM", 497, 432 },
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

-- So does a position anchored anew: every pair of points to every other, at offsets that leave the frame on the screen.
local moved = 0

for point in pairs(Placement.points) do
	for relativePoint in pairs(Placement.points) do
		local position = { "BOTTOMRIGHT", "BOTTOM", -200, 469 }
		local x, y = Geometry:Reanchor(position, point, relativePoint, 280, 36, 2560)
		local left, bottom = Placement:Rect({ point, relativePoint, x, y }, 280, 36, 2560, 1440)

		if left ~= 800 or bottom ~= 469 then
			moved = moved + 1
		end
	end
end

Check("frames moved by a new anchor", moved, 0)

local newX, newY = Geometry:Reanchor({ "BOTTOMRIGHT", "BOTTOM", -170, 469 }, "TOPLEFT", "BOTTOM", 280, 36, 2560)

Check("the offsets under a new anchor: x", newX, -450)
Check("the offsets under a new anchor: y", newY, 505)
newX, newY = Geometry:Reanchor({ "BOTTOMLEFT", "BOTTOMLEFT", -50, 1430 }, "BOTTOMLEFT", "BOTTOMLEFT", 280, 36, 2560)
Check("a frame off the screen is brought onto it: x", newX, 0)
Check("a frame off the screen is brought onto it: y", newY, 1404)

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

-- Snapping. The candidates of a frame against the screen, then against the other frames of the design given by name.
local function Candidates(width, height, screenWidth, names)
	local xs, ys = {}, {}

	Geometry:ScreenCandidates(xs, ys, width, height, screenWidth)

	for _, row in ipairs(ROWS) do
		if names[row[1]] then
			local _, x, y, otherWidth, otherHeight = unpack(row)

			Geometry:MoverCandidates(
				xs,
				ys,
				width,
				height,
				screenWidth,
				x,
				1440 - y - otherHeight,
				otherWidth,
				otherHeight
			)
		end
	end

	return xs, ys
end

local function Snap(name, edge, list, wantEdge, wantGuide)
	local gotEdge, gotGuide = Geometry:Snap(edge, list)

	Check(name .. ": edge", gotEdge, wantEdge)
	Check(name .. ": guide", gotGuide, wantGuide)
end

local xs, ys = Candidates(280, 36, 2560, {})

Check("candidates of the screen", #xs + #ys, 2 * 5 * 2)
Snap("the left margin", 20, xs, 16, 16)
Snap("the right margin", 2270, xs, 2264, 2544)
Snap("the bottom margin, Y 1390", 45, ys, 50, 50)
Snap("the top margin", 1390, ys, 1388, 1424)
Snap("centered", 1143, xs, 1140, 1280)
Snap("the left edge on the center line", 1277, xs, 1280, 1280)
Snap("the right edge on the center line", 1001, xs, 1000, 1280)
Snap("centered from bottom to top", 700, ys, 702, 720)
Snap("6 pixels away", 22, xs, 16, 16)
Snap("7 pixels away", 23, xs, 23, nil)
Snap("no candidates", 16, {}, 16, nil)
Snap("the nearest of two", 12, { 10, 1, 13, 2 }, 13, 2)
Snap("a tie goes to the first", 12, { 10, 1, 14, 2 }, 10, 1)

-- An odd width centered by snapping is where a centered anchor has it.
xs = Candidates(369, 17, 2560, {})
Snap("an odd width, centered", 1094, xs, 1096, 1280)
Offsets("an odd width, centered", "BOTTOM", "BOTTOM", 1096, 413, 369, 17, 2560, 0, 413)

-- A frame of the design a pixel or more off its place returns to it.
xs, ys = Candidates(280, 36, 2560, { ["Target of Target"] = true })
Check("candidates of the screen and one mover", #xs + #ys, 2 * (5 + 9) * 2)
Snap("Target Frame, the edge of Target of Target", 1482, xs, 1481, 1481)
Snap("Target Frame, 2 pixels over Target of Target", 470, ys, 469, 467)
xs, ys = Candidates(280, 36, 2560, { ["Player Cast Bar"] = true, ["Target Frame"] = true })
Snap("Player Frame, 16 pixels beside the Player Cast Bar", 803, xs, 800, 1096)
Snap("Player Frame, level with the Target Frame", 466, ys, 469, 469)

-- Two frames centered on each other are both centered on the screen when one is, whichever of them has an odd size.
for _, sizes in ipairs({ { 369, 280 }, { 280, 369 }, { 369, 369 }, { 280, 120 }, { 369, 725 } }) do
	local other, size = unpack(sizes)
	local left = Placement:Rect({ "BOTTOM", "BOTTOM", 0, 0 }, other, 17, 2560, 1440)
	local centered = Placement:Rect({ "BOTTOM", "BOTTOM", 0, 0 }, size, 17, 2560, 1440)

	xs = {}
	Geometry:MoverCandidates(xs, {}, size, 17, 2560, left, 0, other, 17)
	-- The third place added is the one with the middles on each other.
	Check(("%d centered on %d: edge"):format(size, other), xs[5], centered)
	Check(("%d centered on %d: guide"):format(size, other), xs[6], 1280)
end

-- No candidate leaves the screen, also where the screen's width is not whole or the frame is larger than it.
for _, case in ipairs({ { 280, 36, 2560 }, { 725, 70, 2560 * 1440 / 1080 }, { 3000, 1500, 2560 } }) do
	local width, height, screenWidth = unpack(case)

	xs, ys = Candidates(width, height, screenWidth, { ["Minimap"] = true, ["Party Frames"] = true })

	for index = 1, #xs, 2 do
		Check("a candidate on the screen", (Geometry:Clamp(xs[index], 0, width, height, screenWidth)), xs[index])
	end

	for index = 1, #ys, 2 do
		Check("a candidate on the screen", select(2, Geometry:Clamp(0, ys[index], width, height, screenWidth)), ys[index])
	end
end

-- Shift: the axis the cursor has gone further along, once it is more than 3 pixels away.
Check("no axis yet", Geometry:Axis(3, -3), nil)
Check("along x", Geometry:Axis(-4, 3), "x")
Check("along y", Geometry:Axis(5, -6), "y")
Check("as far along both", Geometry:Axis(4, -4), "x")

-- The nine points of a rectangle, and the popup beside a mover: right of it, left where the screen ends, and between the
-- margins.
local function Pair(name, gotX, gotY, wantX, wantY)
	Check(name .. ": x", gotX, wantX)
	Check(name .. ": y", gotY, wantY)
end

local function Beside(left, bottom, width, height, screenWidth)
	return Geometry:Beside(left, bottom, width, height, screenWidth, 254, 286)
end

local x, y = Geometry:PointAt("BOTTOMRIGHT", 800, 469, 280, 36)
Pair("the Player Frame's point", x, y, 1080, 469)
x, y = Geometry:PointAt("CENTER", 1096, 413, 369, 17)
Pair("the middle of odd sizes", x, y, 1280.5, 421.5)
x, y = Geometry:PointAt("TOP", 0, 0, 2560, 1440)
Pair("the screen's top", x, y, 1280, 1440)
x, y = Beside(800, 469, 280, 36, 2560)
Pair("beside the Player Frame", x, y, 1094, 239)
x, y = Beside(2259, 1139, 285, 285, 2560)
Pair("left of the Minimap, under the top margin", x, y, 1991, 1138)
x, y = Beside(100, 60, 280, 36, 2560)
Pair("over the bottom margin", x, y, 394, 50)
x, y = Beside(100, 600, 1700, 36, 1920)
Pair("no room on either side", x, y, 0, 370)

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
