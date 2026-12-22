-- Offline check of the arithmetic in AeonUI/Core/Pixel.lua and AeonUI/Core/Placement.lua under plain Lua 5.1. Run from
-- the repository root:
--   lua.exe Tools/check_place.lua

local FILES = { "AeonUI/Core/Pixel.lua", "AeonUI/Core/Placement.lua" }

-- What the client reports as the screen size; `Pixel:Screen` reads it.
local screen = { 2560, 1440 }

function GetPhysicalScreenSize()
	return screen[1], screen[2]
end

---Loads the files into a new addon table, as the client does after a reload.
local function Fresh()
	local AUI = {}

	for _, file in ipairs(FILES) do
		assert(loadfile(file))("AeonUI", AUI)
	end

	return AUI
end

local checks = 0

local function Check(name, got, want)
	if got ~= want then
		error(("%s: got %s, want %s"):format(name, tostring(got), tostring(want)), 2)
	end

	checks = checks + 1
end

local function Near(name, got, want)
	if math.abs(got - want) > 1e-6 then
		error(("%s: got %.10f, want %.10f"):format(name, got, want), 2)
	end

	checks = checks + 1
end

---Checks the rectangle `Placement:Rect` returns against `want`, a list of left, bottom, width, height.
local function Rect(name, Placement, position, width, height, screenWidth, screenHeight, want)
	local got = { Placement:Rect(position, width, height, screenWidth, screenHeight) }

	for index, key in ipairs({ "left", "bottom", "width", "height" }) do
		Check(("%s: %s"):format(name, key), got[index], want[index])
	end
end

local AUI = Fresh()
local Pixel, Placement = AUI.Pixel, AUI.Placement

-- The screen before the first read, a read, and reads with no height.
screen = { 0, 0 }
Check("no read yet: width", (Pixel:Screen()), 2560)
Check("no read yet: height", select(2, Pixel:Screen()), 1440)
screen = { 1920, 1080 }
Check("a read: width", (Pixel:Screen()), 1920)
Check("a read: height", select(2, Pixel:Screen()), 1080)
screen = { 0, 0 }
Check("height 0 keeps the last width", (Pixel:Screen()), 1920)
Check("height 0 keeps the last height", select(2, Pixel:Screen()), 1080)
screen = {}
Check("no height keeps the last height", select(2, Pixel:Screen()), 1080)
Check("the layout height", Pixel.layoutHeight, 1440)

-- Rounding: a half goes up, on both sides of zero.
for _, case in ipairs({
	{ 0, 0 }, { 0.49, 0 }, { 0.5, 1 }, { 0.75, 1 }, { 1.5, 2 }, { 2.5, 3 }, { 15.999, 16 }, { 1095.5, 1096 },
	{ -0.49, 0 }, { -0.5, 0 }, { -0.51, -1 }, { -1.5, -1 }, { -2.5, -2 }, { -15.999, -16 },
}) do
	Check(("round %s"):format(case[1]), Pixel:Round(case[1]), case[2])
end

-- The size of one pixel in UIParent's units, with the scale as set and as the client reads it back.
local SCALE, READ_BACK = 768 / 1440, 0.53333336114883
local HEIGHTS = { 1080, 1440, 2160 }

Check("pixel size at 1440, exact", Pixel:SizeAt(1440, SCALE), 1)

for index, want in ipairs({ 4 / 3, 1, 2 / 3 }) do
	Near(("pixel size at %d"):format(HEIGHTS[index]), Pixel:SizeAt(HEIGHTS[index], SCALE), want)
	Near(("pixel size at %d, scale read back"):format(HEIGHTS[index]), Pixel:SizeAt(HEIGHTS[index], READ_BACK), want)
end

Near("pixel size in a frame at scale 2", Pixel:SizeAt(1440, SCALE * 2), 0.5)

-- A count of layout pixels in whole physical pixels: a row per count, a column per height.
for _, case in ipairs({
	{ 0, 0, 0, 0 }, { 0.1, 1, 1, 1 }, { 1, 1, 1, 2 }, { 2, 2, 2, 3 }, { 3, 2, 3, 5 }, { 4, 3, 4, 6 }, { 16, 12, 16, 24 },
}) do
	for index, height in ipairs(HEIGHTS) do
		Check(("%s layout pixels at %d"):format(case[1], height), Pixel:Whole(case[1], height), case[index + 1])
	end
end

-- Snapping a length in units to whole pixels.
Check("snap 16.3 at pixel 1", Pixel:SnapTo(16.3, 1), 16)
Check("snap 1095.5 at pixel 1", Pixel:SnapTo(1095.5, 1), 1096)
Check("snap -0.5 at pixel 1", Pixel:SnapTo(-0.5, 1), 0)
Check("snap 0.3 at pixel 0.5", Pixel:SnapTo(0.3, 0.5), 0.5)
Near("snap 10 at pixel 4/3", Pixel:SnapTo(10, 4 / 3), 32 / 3)

-- Whole pixels turned into units and read back as pixels, with the scale the client reads back.
for _, height in ipairs(HEIGHTS) do
	local size = Pixel:SizeAt(height, READ_BACK)

	for _, pixels in ipairs({ 1, 12, 369, 1096, 2559, 3839 }) do
		Check(("%d pixels and back at %d"):format(pixels, height), Pixel:Round(pixels * size / size), pixels)
		Near(("%d pixels on screen at %d"):format(pixels, height), pixels * size * READ_BACK * height / 768, pixels)
	end
end

-- The layout's own rows at 2560 x 1440: name, position, width, height, then the design's X and Y from the top left.
for _, row in ipairs({
	{ "Minimap", { "TOPRIGHT", "TOPRIGHT", -16, -16 }, 285, 285, 2259, 16 },
	{ "Damage Meter", { "TOPLEFT", "TOPLEFT", 16, -16 }, 285, 285, 16, 16 },
	{ "Buff Bar", { "TOPRIGHT", "TOPRIGHT", -317, -16 }, 454, 112, 1789, 16 },
	{ "Chat", { "BOTTOMLEFT", "BOTTOMLEFT", 16, 50 }, 585, 328, 16, 1062 },
	{ "Player", { "BOTTOMRIGHT", "BOTTOM", -200, 469 }, 280, 36, 800, 935 },
	{ "Target", { "BOTTOMLEFT", "BOTTOM", 201, 469 }, 280, 36, 1481, 935 },
	{ "Target Cast Bar", { "BOTTOM", "BOTTOM", 0, 545 }, 369, 26, 1096, 869 },
	{ "Party", { "TOP", "TOP", 0, -1043 }, 725, 70, 918, 1043 },
}) do
	local name, position, width, height, x, y = unpack(row)

	Rect(name, Placement, position, width, height, 2560, 1440, { x, 1440 - y - height, width, height })
end

-- An odd width on the center line starts on a whole pixel, half a pixel to the right, and keeps its width.
for _, case in ipairs({ { 369, 1096 }, { 725, 918 }, { 405, 1078 } }) do
	Rect(("width %d centered"):format(case[1]), Placement, { "BOTTOM", "BOTTOM", 0, 0 }, case[1], 26, 2560, 1440,
		{ case[2], 0, case[1], 26 })
end

-- The same frame at 4K and at 1080p.
local player = { "BOTTOMRIGHT", "BOTTOM", -200, 469 }

Rect("Player at 4K", Placement, player, 280, 36, 3840, 2160, { 1200, 704, 420, 54 })
Rect("Player at 1080p", Placement, player, 280, 36, 1920, 1080, { 600, 352, 210, 27 })

-- Five cells 145 wide, side by side: every cell starts where the one before ends, and the widths differ by a pixel.
for _, case in ipairs({
	{ 3840, 2160, { 218, 217, 218, 217, 218 }, 1376 },
	{ 1920, 1080, { 109, 109, 108, 109, 109 }, 688 },
	{ 2560, 1440, { 145, 145, 145, 145, 145 }, 918 },
}) do
	local screenWidth, screenHeight, widths, edge = unpack(case)

	for index, want in ipairs(widths) do
		local position = { "TOPLEFT", "TOP", -362.5 + (index - 1) * 145, -1043 }
		local left, _, width = Placement:Rect(position, 145, 70, screenWidth, screenHeight)

		Check(("cell %d at %d: left"):format(index, screenHeight), left, edge)
		Check(("cell %d at %d: width"):format(index, screenHeight), width, want)
		edge = left + width
	end
end

-- Every point against itself with no offset puts the frame flush at that point of the screen.
local FRACTIONS = {
	TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 },
	LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 },
	BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 },
}
local points = 0

for point, fraction in pairs(FRACTIONS) do
	Rect(point .. " flush", Placement, { point, point, 0, 0 }, 400, 100, 2560, 1440,
		{ fraction[1] * 2160, fraction[2] * 1340, 400, 100 })
	-- Offsets follow the client's signs: right and up are positive, whatever the point.
	Rect(point .. " moved", Placement, { point, point, 10, -20 }, 400, 100, 2560, 1440,
		{ fraction[1] * 2160 + 10, fraction[2] * 1340 - 20, 400, 100 })
	points = points + 1
end

Check("nine points", points, 9)

-- A point against another one.
Rect("TOPLEFT on CENTER", Placement, { "TOPLEFT", "CENTER", 0, 0 }, 400, 100, 2560, 1440, { 1280, 620, 400, 100 })
Rect("BOTTOMRIGHT on TOPLEFT", Placement, { "BOTTOMRIGHT", "TOPLEFT", 500, -300 }, 400, 100, 2560, 1440,
	{ 100, 1140, 400, 100 })

-- Other screen shapes.
Rect("3440 x 1440, centered", Placement, { "CENTER", "CENTER", 0, 0 }, 400, 100, 3440, 1440, { 1520, 670, 400, 100 })
Rect("3440 x 1440, right edge", Placement, { "TOPRIGHT", "TOPRIGHT", -16, -16 }, 285, 285, 3440, 1440,
	{ 3139, 1139, 285, 285 })
Rect("2560 x 1600, corner", Placement, { "BOTTOMLEFT", "BOTTOMLEFT", 16, 16 }, 369, 26, 2560, 1600, { 18, 18, 410, 29 })
Rect("2560 x 1600, flush right and top", Placement, { "TOPRIGHT", "TOPRIGHT", 0, 0 }, 369, 27, 2560, 1600,
	{ 2150, 1570, 410, 30 })
Rect("1601 x 900, centered", Placement, { "CENTER", "CENTER", 0, 0 }, 100, 40, 1601, 900, { 769, 438, 63, 25 })

-- A frame thinner than a pixel keeps one pixel on each axis.
Rect("half a layout pixel at 1080p", Placement, { "BOTTOMLEFT", "BOTTOMLEFT", 0, 0 }, 0.5, 0.5, 1920, 1080,
	{ 0, 0, 1, 1 })

-- A fractional offset is rounded with the edge it moves.
Rect("offset -12.5", Placement, { "CENTER", "CENTER", -12.5, 0.25 }, 400, 100, 2560, 1440, { 1068, 670, 400, 100 })

-- A column: five frames of 248 x 72 with 2 between them, Boss 1 at the bottom. At 1440 the first member has the
-- column's corner and each next one lies 74 higher.
local COLUMN = { "BOTTOMLEFT", "BOTTOM", 497, 432 }

for index = 1, 5 do
	local got = { Placement:MemberRect(COLUMN, 248, 72, 2, 5, index, 2560, 1440) }
	local want = { 1777, 432 + (index - 1) * 74, 248, 72 }

	for key = 1, 4 do
		Check(("member %d at 1440: %d"):format(index, key), got[key], want[key])
	end
end

-- Whatever point holds the column and wherever it lies, its members have its left edge and width, the first its bottom
-- edge and the last its top edge. Two neighbors are 2 layout pixels apart, which in whole pixels is that length
-- rounded down or up. 1050 and 1200 are heights where an edge falls on half a pixel.
local SCREENS = { { 2560, 1440 }, { 1920, 1080 }, { 2560, 1600 }, { 1601, 900 }, { 1680, 1050 }, { 1920, 1200 } }

for _, case in ipairs(SCREENS) do
	local screenWidth, screenHeight = unpack(case)
	local low = math.floor(2 * screenHeight / 1440)

	for point in pairs(FRACTIONS) do
		for offset = -344, 344, 43 do
			local position = { point, "CENTER", 37, offset }
			local left, bottom, width, height = Placement:Rect(position, 248, 368, screenWidth, screenHeight)
			local name = ("column by %s at %d, %d"):format(point, offset, screenHeight)
			local edge

			for index = 1, 5 do
				local memberLeft, memberBottom, memberWidth, memberHeight =
					Placement:MemberRect(position, 248, 72, 2, 5, index, screenWidth, screenHeight)
				local gap = edge and memberBottom - edge

				Check(("%s, member %d: left"):format(name, index), memberLeft, left)
				Check(("%s, member %d: width"):format(name, index), memberWidth, width)

				if gap then
					Check(("%s, member %d: gap"):format(name, index), gap == low or gap == low + 1, true)
				else
					Check(name .. ": first bottom", memberBottom, bottom)
				end

				edge = memberBottom + memberHeight
			end

			Check(name .. ": last top", edge, bottom + height)
		end
	end
end

print(("check_place: %d checks passed"):format(checks))
