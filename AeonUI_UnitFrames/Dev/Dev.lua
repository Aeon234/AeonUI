local AUI, UF = AeonUI, select(2, ...)

local Dev = AUI.Dev

-- A packaged base has no harness to add commands to.
if not Dev then
	return
end

-- Every feature of this addon that has a unit frame.
local FEATURES = { UF.Player, UF.Target, UF.TargetTarget, UF.Focus, UF.Pet }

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

---Formats a frame's fade from the engine's own numbers: the value last asked of the client, where it is moving to, and
---what follows a hold. The alpha itself may be secret and is not read.
---@param frame UFUnitFrame
---@return string
local function FadeLine(frame)
	local entry = AUI.Fade.entries[frame]

	if not entry then
		return "none"
	end

	return ("%.2f%s%s"):format(
		entry.value,
		entry.moving and (", moving to %.2f"):format(entry.goal) or "",
		entry.holdEnd and (", to %.2f in %.1f s"):format(entry.heldGoal, entry.holdEnd - GetTime()) or ""
	)
end

---Formats whether a unit's maximum power can be read, as of now.
---@param unit string
---@return string
local function MaximumPower(unit)
	if not UnitExists(unit) then
		return "no unit"
	end

	local max = UnitPowerMax(unit)

	return issecretvalue(max) and "secret" or ("%d"):format(max)
end

---Prints how many regions a frame holds, itself included, and its rectangle in physical pixels from the screen's top
---left corner, as computed from the settings and as the client reports it.
---@param id string
---@param frame Frame
---@param db table the settings that place it
local function PrintRegion(id, frame, db)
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

---Prints a feature's cast bar: whether it is on and shown, its regions and its rectangle.
---@param feature UFFeature
local function PrintCastBar(feature)
	local id, frame, bar = feature.id .. ".castbar", feature.frame, feature.castBar

	if not frame or not bar then
		AUI:Print("%s: no bar", id)

		return
	end

	AUI:Print(
		"%s: %s, shown %s",
		id,
		frame:IsElementEnabled("Castbar") and "on" or "off",
		tostring(bar.root:IsShown())
	)
	PrintRegion(id, bar.root, feature.db.castbar)
end

---Prints a feature's line of `zero`, then its frame: whether it is shown and watched, its unit, its enabled elements
---and events, its fade, its power strip when it has one, for Target of Target whether its ticker runs, its regions and
---rectangle, and its cast bar when it has one.
---@param feature UFFeature
local function PrintFrame(feature)
	local id, frame = feature.id, feature.frame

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
	AUI:Print("%s: fade %s", id, FadeLine(frame))

	local power = frame.Power

	if power then
		AUI:Print(
			"%s: power strip shown %s, maximum power %s",
			id,
			tostring(power:IsVisible() and power:GetAlpha() > 0),
			MaximumPower(frame.__unit)
		)
	end

	if feature == UF.TargetTarget then
		AUI:Print("%s: ticker %s", id, UF.TargetTarget.ticker and "running" or "stopped")
	end

	PrintRegion(id, frame, feature.db)

	if feature.db.castbar then
		PrintCastBar(feature)
	end
end

---`frames` prints every unit frame of this addon, how many oUF has spawned and whether Blizzard's own are on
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

		for _, frame in ipairs(UF.Boss.frames) do
			Collect(frame)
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

	AUI:Print("%s", Dev:FeatureLine(UF.Boss))

	for index, frame in ipairs(UF.Boss.frames) do
		AUI:Print(
			"boss %d: shown %s, unit watch %s, unit %s, events %s",
			index,
			tostring(frame:IsShown()),
			tostring(frame:IsEnabled()),
			frame.__unit,
			FrameEvents(frame)
		)
	end

	AUI:Print(
		"frames: spawned %d, lockdown %s, Blizzard's player frame shown %s, visible %s, target frame shown %s, visible %s",
		#UF.oUF.objects,
		tostring(InCombatLockdown()),
		tostring(PlayerFrame:IsShown()),
		tostring(PlayerFrame:IsVisible()),
		tostring(TargetFrame:IsShown()),
		tostring(TargetFrame:IsVisible())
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

-- Holds every font string that is only measured.
local hidden = CreateFrame("Frame")
hidden:Hide()

-- How many font families `font missing` has made. Each needs a global name of its own.
local families = 0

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
---@field family Font the one AeonUI's text of this size takes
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

-- AeonUI's text gets its font at login, by a family, so the probe is read there too.
---@type UFFontProbe?
local loginProbe
---@type string
local loginLine

AUI.Events:Owner(Dev):On("PLAYER_LOGIN", function()
	local ok, reason = pcall(function()
		local family = AUI.Fonts:Get(FONT_SIZE)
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

---`font` prints the font probes, as read at login, now and one second from now, and shows a sample with Latin, Russian
---and Korean words until `font off`. `font missing` prints what the client does with a font file that does not exist.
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

		families = families + 1

		local ok, result = pcall(AUI.Fonts.Create, AUI.Fonts, "AeonUIDevFamily" .. families, file, FONT_SIZE)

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
	end)
	-- Last, since the client raises an error for text in a font it could not load.
	ShowSample(probe.family)
end

-- How many of the Debuff Bar's buttons `auras hook` has tried.
local hooked = 0

---Prints an aura bar's line of `zero`, whether its holder and Blizzard's frame for the same auras show, how many buttons
---the client has made for the bar's group, and combat lockdown.
---@param feature UFAuraBar
---@param blizzard Frame
---@return UFAuraContainer? container the bar's, when it has been on
---@return integer count the buttons of its group
local function PrintBar(feature, blizzard)
	local id, set = feature.id, feature.auras

	AUI:Print("%s", Dev:FeatureLine(feature))

	if not set then
		AUI:Print("%s: no holder", id)

		return nil, 0
	end

	local count = set.container:GetAuraGroupFrameCount(id)

	AUI:Print(
		"%s: holder shown %s, Blizzard's frame shown %s, buttons %d, lockdown %s",
		id,
		tostring(feature.holder:IsShown()),
		tostring(blizzard:IsShown()),
		count,
		tostring(InCombatLockdown())
	)

	return set.container, count
end

---`auras` prints both aura bars. `auras hook` then hooks `OnEnter` on the next of the Debuff Bar's buttons and prints
---whether the client took the hook. A hook that holds prints a line when the cursor enters its button.
---@param rest string
Dev.commands.auras = function(rest)
	PrintBar(UF.Buffs, BuffFrame)

	local container, count = PrintBar(UF.Debuffs, DebuffFrame)

	if not container or rest:lower() ~= "hook" then
		return
	elseif hooked >= count then
		AUI:Print("auras: every button has been tried")

		return
	end

	hooked = hooked + 1

	local index = hooked
	local ok, reason = pcall(function()
		local button = container:GetAuraGroupFrame("debuffs", index) --[[@as UFAuraButton]]

		button:HookScript("OnEnter", function()
			AUI:Print("auras: the cursor entered button %d", index)
		end)
	end)

	AUI:Print("auras: hook on button %d %s", index, ok and "taken" or ("refused: " .. tostring(reason)))
end
