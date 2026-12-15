local AUI, UF = AeonUI, select(2, ...)

local Dev = AUI.Dev

-- A packaged base has no harness to add commands to.
if not Dev then
	return
end

-- Every feature of this addon that has a unit frame.
local FEATURES = { UF.Player }

-- The event names seen as handlers on a unit frame. They are kept, so an event that lost its handler and is still
-- registered is found.
---@type table<string, boolean>
local seen = {}

---Adds the events a frame has a handler for to `seen`.
---@param frame UFUnitFrame
local function Collect(frame)
	for key, value in pairs(frame) do
		if type(key) == "string" and key:find("^%u[%u%d_]+$") and type(value) ~= "boolean" then
			seen[key] = true
		end
	end
end

---@param frame UFUnitFrame
---@return string events the events registered on the frame, each with its units, in order, or `none`
local function FrameEvents(frame)
	local events = {}

	Collect(frame)

	for event in pairs(seen) do
		local registered, unit1, unit2 = frame:IsEventRegistered(event)

		if registered then
			events[#events + 1] = event .. (unit1 and (" (%s)"):format(unit2 and unit1 .. ", " .. unit2 or unit1) or "")
		end
	end

	table.sort(events)

	return #events > 0 and table.concat(events, ", ") or "none"
end

---Adds regions, and everything inside those that are frames, to a count.
---@param counts table<string, integer>
---@param ... Region
local function CountRegions(counts, ...)
	for index = 1, select("#", ...) do
		local region = select(index, ...)
		local kind = region:IsObjectType("Frame") and "frames"
			or region:IsObjectType("FontString") and "strings"
			or "textures"

		counts[kind] = counts[kind] + 1

		if kind == "frames" then
			CountRegions(counts, region:GetRegions())
			CountRegions(counts, region:GetChildren())
		end
	end
end

---Prints a feature's line of `zero`, then its frame: whether it is shown and watched, its unit, its enabled elements
---and events, how many regions it holds, and its rectangle in physical pixels from the screen's top left corner, as
---computed from the settings and as the client reports it.
---@param feature UFPlayer
local function PrintFrame(feature)
	local id, frame, db = feature.id, feature.frame, feature.db

	AUI:Print("%s", Dev:FeatureLine(feature))

	if not frame then
		AUI:Print("%s: no frame", id)

		return
	end

	local elements = {}

	for _, name in ipairs(UF.Frames.elements) do
		if frame:IsElementEnabled(name) then
			elements[#elements + 1] = name
		end
	end

	AUI:Print(
		"%s: shown %s, unit watch %s, unit %s, elements %s",
		id,
		tostring(frame:IsShown()),
		tostring(frame:IsEnabled()),
		frame.__unit,
		#elements > 0 and table.concat(elements, ", ") or "none"
	)
	AUI:Print("%s: events %s", id, FrameEvents(frame))

	local counts = { frames = 0, textures = 0, strings = 0 }

	CountRegions(counts, frame)
	AUI:Print("%s: frames %d, textures %d, font strings %d", id, counts.frames, counts.textures, counts.strings)

	local screenWidth, screenHeight = AUI.Pixel:Screen()
	local left, bottom, width, height =
		AUI.Placement:Rect(db.position, db.width, db.height, screenWidth, screenHeight)

	AUI:Print("%s: computed %d, %d, %d x %d pixels", id, left, screenHeight - bottom - height, width, height)

	left, bottom, width, height = Dev:PixelRect(frame)

	if not left then
		AUI:Print("%s: the frame has no rectangle", id)

		return
	end

	AUI:Print(
		"%s: frame %.3f, %.3f, %.3f x %.3f pixels, %s",
		id,
		left,
		screenHeight - bottom - height,
		width,
		height,
		Dev:Wholeness(left, bottom, width, height)
	)
end

---`frames` prints every unit frame of this addon, how many oUF has spawned and whether Blizzard's player frame is on
---screen. `frames <path> <value>` first writes a setting, in or out of combat: `frames player.enabled false`,
---`frames player.position BOTTOMRIGHT,BOTTOM,-200,600`.
---@param rest string
Dev.commands.frames = function(rest)
	if rest ~= "" then
		-- Read first, since the write may take the handlers off.
		for _, feature in ipairs(FEATURES) do
			if feature.frame then
				Collect(feature.frame)
			end
		end

		local ok, reason = Dev:Set(AUI.Store.trees, rest)

		if not ok then
			AUI:Print("frames refused: %s", reason)

			return
		end
	end

	for _, feature in ipairs(FEATURES) do
		PrintFrame(feature)
	end

	AUI:Print(
		"frames: spawned %d, lockdown %s, Blizzard's player frame shown %s, visible %s",
		#UF.oUF.objects,
		tostring(InCombatLockdown()),
		tostring(PlayerFrame:IsShown()),
		tostring(PlayerFrame:IsVisible())
	)
end

-- The size of every text `font` measures and draws.
local FONT_SIZE = 24

-- What the widths are measured on.
local FONT_TEXT = "Hamburg 0123"

-- "Health" in Latin, Russian and Korean letters.
local LATIN = "Health"
local RUSSIAN = "\208\151\208\180\208\190\209\128\208\190\208\178\209\140\208\181"
local KOREAN = "\236\178\180\235\160\165"

-- The alphabets a font family has a member for, and whether the member is the addon's font or the client's.
local ALPHABETS = {
	roman = true,
	russian = true,
	korean = false,
	simplifiedchinese = false,
	traditionalchinese = false,
}

-- Holds every font string that is only measured.
local hidden = CreateFrame("Frame")
hidden:Hide()

local families = 0

---Makes a font family from a file, with the client's own font for the alphabets the file lacks.
---@param file string
---@return Font
local function CreateFamily(file)
	local members = {}

	for alphabet, ours in pairs(ALPHABETS) do
		members[#members + 1] = {
			alphabet = alphabet,
			file = ours and file or (GameFontNormal:GetFontObjectForAlphabet(alphabet):GetFont()),
			height = FONT_SIZE,
			flags = "",
		}
	end

	families = families + 1

	return CreateFontFamily("AeonUIDevFamily" .. families, members)
end

---Sets a font string's text and measures it.
---@param text FontString
---@return string width in units, or the error the client raised
local function Width(text)
	local ok, result = pcall(text.SetText, text, FONT_TEXT)

	return ok and ("%.2f"):format(text:GetStringWidth()) or tostring(result)
end

---Sets a font on a font string that never had one.
---@param file string
---@return string result what `SetFont` returned and how wide the text then is, or the error the client raised
local function FreshFont(file)
	local text = hidden:CreateFontString()
	local ok, result = pcall(text.SetFont, text, file, FONT_SIZE, "")

	if not ok then
		return tostring(result)
	end

	return ("%s, width %s"):format(tostring(result), result and Width(text) or "not measured")
end

---The font family and the two font strings its width is judged by.
---@class UFFontProbe
---@field family Font
---@field familyText FontString takes the family
---@field clientText FontString takes the client's font

---Measures the font family against the same text in the addon's font, set directly, and in the client's font. The
---family is drawn in the addon's font when its width is that of the first.
---@param probe UFFontProbe
---@return string
local function FontLine(probe)
	return ("SetFont on a fresh string %s; family width %s; client font width %s"):format(
		FreshFont(AUI.Media.font),
		Width(probe.familyText),
		Width(probe.clientText)
	)
end

-- AeonUI's text gets its font at login, by a family, so the probe is made there and its family is the first use of the
-- file in the session. After a game start the client may not have read the file yet.
---@type UFFontProbe?
local loginProbe
---@type string
local loginLine

AUI.Events:Owner(Dev):On("PLAYER_LOGIN", function()
	local ok, reason = pcall(function()
		local family = CreateFamily(AUI.Media.font)
		local familyText, clientText = hidden:CreateFontString(), hidden:CreateFontString()

		familyText:SetFontObject(family)
		clientText:SetFont((GameFontNormal:GetFont()), FONT_SIZE, "")

		local probe = { family = family, familyText = familyText, clientText = clientText }

		loginLine = FontLine(probe)
		loginProbe = probe
	end)

	if not ok then
		loginLine = tostring(reason)
	end
end)

---@type Frame?
local sample

---Shows the sample: a line with a word in each alphabet, then each word on a line of its own, all in the family.
---@param family Font
local function ShowSample(family)
	if not sample then
		sample = CreateFrame("Frame", "AeonUIDevFont", UIParent)
		sample:SetSize(400, 160)
		sample:SetPoint("CENTER")

		local backing = AUI.Pixel:Texture(sample)

		backing:SetAllPoints(sample)
		backing:SetColorTexture(0, 0, 0)

		for index, words in ipairs({ ("%s %s %s"):format(LATIN, RUSSIAN, KOREAN), LATIN, RUSSIAN, KOREAN }) do
			local text = sample:CreateFontString()

			text:SetFontObject(family)
			text:SetPoint("TOPLEFT", 12, 24 - 36 * index)
			text:SetText(words)
		end
	end

	sample:Show()
end

---`font` prints the font probes, as read at login, now and one second from now, then sets the font on the family's
---Latin member again and prints once more. It shows a sample with Latin, Russian and Korean words until `font off`.
---`font missing` prints what the client does with a font file that does not exist.
---@param rest string
Dev.commands.font = function(rest)
	local word = rest:lower()

	if word == "off" then
		if sample then
			sample:Hide()
		end

		return
	elseif word == "missing" then
		local file = AUI.Media.font:gsub("Expressway", "Missing")

		AUI:Print("font: %s", file)
		AUI:Print("font: SetFont on a fresh string %s", FreshFont(file))

		local ok, result = pcall(CreateFamily, file)

		if ok then
			local text = hidden:CreateFontString()

			text:SetFontObject(result)
			AUI:Print("font: family made, width %s", Width(text))
		else
			AUI:Print("font: family %s", tostring(result))
		end

		return
	elseif word ~= "" then
		AUI:Print("font: usage is font, font off or font missing")

		return
	end

	AUI:Print("font: at login: %s", loginLine)

	local probe = loginProbe

	if not probe then
		return
	end

	AUI:Print("font: now: %s", FontLine(probe))
	C_Timer.After(1, function()
		AUI:Print("font: one second later: %s", FontLine(probe))

		local member = probe.family:GetFontObjectForAlphabet("roman")
		local ok, reason = pcall(member.SetFont, member, AUI.Media.font, FONT_SIZE, "")

		AUI:Print(
			"font: SetFont on the Latin member %s; family width %s",
			ok and "done" or tostring(reason),
			Width(probe.familyText)
		)
	end)
	-- Last, since the client raises an error for text in a font it could not load.
	ShowSample(probe.family)
end
