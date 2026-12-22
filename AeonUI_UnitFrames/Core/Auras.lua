---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local Pixel = AUI.Pixel

-- What lies between two icons, the black line around an icon and the dispel border inside that line, in layout pixels.
local SPACING = 2
local LINE = 1
local EDGE = 3

-- The share of an icon's art cut off at each side, where the client's icons have a frame of their own.
local CROP = 0.07

-- The texts' font size, and how far the count stays from the icon's edges, in units.
local TEXT_SIZE = 20
local TEXT_INSET = 2

-- A sample icon in test mode: the time and count it reads, and the dispel types its border runs through. Its art is the
-- client's question mark.
local SAMPLE_TIME = "10m"
local SAMPLE_COUNT = "3"
local SAMPLE_TYPES = { "None", "Magic", "Curse", "Disease", "Poison" }

-- The dispel border shows on every harmful aura, in the client's color for its type, and on no other.
local EDGE_OPTIONS = {
	style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
	showWithoutDispelType = true,
}

-- The time left, in one unit and with no space before its letter, as `10m`. A unit is kept up to one and a half times
-- its length, as the client's own aura frames have it, so 90 seconds read `90s`.
local timeFormatter = C_StringUtil.CreateSecondsFormatter()
local timeUnits = C_CurveUtil.CreateCurve()

timeUnits:SetType(Enum.LuaCurveType.Step)
timeUnits:AddPoint(0, Enum.SecondsFormatterInterval.Seconds)
timeUnits:AddPoint(1 + 1.5 * SECONDS_PER_MIN, Enum.SecondsFormatterInterval.Minutes)
timeUnits:AddPoint(1 + 1.5 * SECONDS_PER_HOUR, Enum.SecondsFormatterInterval.Hours)
timeUnits:AddPoint(1 + 1.5 * SECONDS_PER_DAY, Enum.SecondsFormatterInterval.Days)
timeFormatter:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
timeFormatter:SetStripIntervalWhitespace(Enum.SecondsFormatterIntervalWhitespace.Strip)
timeFormatter:SetRounding(Enum.SecondsFormatterRounding.Truncate)
timeFormatter:SetCanRoundUpLastUnit(true)
timeFormatter:SetMinInterval(Enum.SecondsFormatterInterval.Seconds)
timeFormatter:SetMaxIntervalCurve(timeUnits)
timeFormatter:SetDesiredUnitCount(1)

---The client's aura container, with the methods of it that AeonUI calls. It registers its own events, and only while it
---is visible and enabled.
---@class UFAuraContainer : Frame
---@field SetUnit fun(self: UFAuraContainer, unit: string)
---@field SetEnabled fun(self: UFAuraContainer, enabled: boolean) a container that is not enabled shows no aura
---@field SetFlowLayoutAnchorPoint fun(self: UFAuraContainer, point: string)
---@field SetFlowLayoutGrowthDirection fun(self: UFAuraContainer, horizontal: number, vertical: number)
---@field SetFlowLayoutMaximumLineSize fun(self: UFAuraContainer, size: number)
---@field AddAuraGroup fun(self: UFAuraContainer, key: string, filter: string, options: table)
---@field GetAuraGroupFrame fun(self: UFAuraContainer, key: string, index: integer): UFAuraButton?
---@field GetAuraGroupFrameCount fun(self: UFAuraContainer, key: string): integer

---One of the client's aura buttons, with the methods of it that AeonUI calls. The client denies addon code access to
---it while auras are secret, so everything is set when the button is made.
---@class UFAuraButton : Button
---@field SetIcon fun(self: UFAuraButton, texture: Texture)
---@field AddDispelTypeTexture fun(self: UFAuraButton, texture: Texture, options: table?)
---@field SetDurationText fun(self: UFAuraButton, text: FontString, options: table?)
---@field SetApplicationCount fun(self: UFAuraButton, text: FontString, options: table?)

---What a set of aura icons is made from.
---@class UFAuraSpec
---@field size number an icon's width and height, in layout pixels
---@field perRow integer how many icons a row holds
---@field anchor "TOPLEFT"|"TOPRIGHT"|"BOTTOMLEFT"|"BOTTOMRIGHT" the corner of the holder the first icon lies in; the
---icons grow away from it, along the row first

---The aura icons of one holder: the client's container, which the client fills, and the sample icons test mode shows in
---its place. Addon code reads no aura. The sizes are taken as whole pixels when the set is made; after a change of
---screen or scale they are whole pixels again after a reload.
---@class UFAuraSet
---@field holder Frame the frame the icons lie in, one of AeonUI's own
---@field container UFAuraContainer
---@field anchor string the spec's
---@field perRow integer the spec's
---@field size number an icon's width and height, in units
---@field spacing number what lies between two icons, in units
---@field line number the black line's thickness, in units
---@field edge number the dispel border's thickness, in units
---@field initialize fun(button: UFAuraButton) styles a button the client has made
---@field samples Frame[]? test mode's icons, created the first time it shows them
local SetMethods = {}
local SetMeta = { __index = SetMethods }

---Creates aura sets.
---@class UFAuras
local Auras = {}
UF.Auras = Auras

---Creates an icon's parts on a frame and gives it the icon's size: a black backing that shows as a line around the art,
---the art, the four sides of the dispel border over it, the time left in the middle and the stack count at the bottom
---right, over the time where the two meet.
---@param frame Frame
---@param set UFAuraSet
---@return Texture icon
---@return Texture[] edges top, bottom, left and right
---@return FontString timeLeft
---@return FontString count
local function CreateParts(frame, set)
	local line, edge = set.line, set.edge
	local backing, icon = Pixel:Texture(frame, "BACKGROUND"), Pixel:Texture(frame, "ARTWORK")
	local edges = {}
	local font = AUI.Fonts:Get(TEXT_SIZE, "OUTLINE")
	-- A text is drawn over the textures of its own layer, so the time lies over the art and its border, and the count,
	-- a layer higher, over the time.
	local timeLeft, count = frame:CreateFontString(nil, "ARTWORK"), frame:CreateFontString(nil, "OVERLAY")

	frame:SetSize(set.size, set.size)
	backing:SetAllPoints(frame)
	backing:SetColorTexture(0, 0, 0)
	icon:SetPoint("TOPLEFT", frame, "TOPLEFT", line, -line)
	icon:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -line, line)
	icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)

	for index = 1, 4 do
		local side = Pixel:Texture(frame, "ARTWORK")

		-- Over the art, which is in the same layer.
		side:SetDrawLayer("ARTWORK", 1)
		side:SetColorTexture(1, 1, 1)
		edges[index] = side
	end

	edges[1]:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, 0)
	edges[1]:SetPoint("TOPRIGHT", icon, "TOPRIGHT", 0, 0)
	edges[1]:SetHeight(edge)
	edges[2]:SetPoint("BOTTOMLEFT", icon, "BOTTOMLEFT", 0, 0)
	edges[2]:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 0, 0)
	edges[2]:SetHeight(edge)
	edges[3]:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, -edge)
	edges[3]:SetPoint("BOTTOMLEFT", icon, "BOTTOMLEFT", 0, edge)
	edges[3]:SetWidth(edge)
	edges[4]:SetPoint("TOPRIGHT", icon, "TOPRIGHT", 0, -edge)
	edges[4]:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 0, edge)
	edges[4]:SetWidth(edge)

	-- A font string needs its font before its first text.
	timeLeft:SetFontObject(font)
	timeLeft:SetPoint("CENTER", frame, "CENTER", 0, 0)
	count:SetFontObject(font)
	count:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -TEXT_INSET, TEXT_INSET)

	return icon, edges, timeLeft, count
end

---Creates the icons of a holder for a unit's auras, with no aura group yet. The holder is placed and sized by its
---feature, and the icons show and hide with it.
---@param holder Frame one of AeonUI's own
---@param unit string
---@param spec UFAuraSpec
---@return UFAuraSet
function Auras:Create(holder, unit, spec)
	local anchor = spec.anchor
	local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate") --[[@as UFAuraContainer]]
	local set = setmetatable({
		holder = holder,
		container = container,
		anchor = anchor,
		perRow = spec.perRow,
		size = Pixel:Count(spec.size, holder),
		spacing = Pixel:Count(SPACING, holder),
		line = Pixel:Count(LINE, holder),
		edge = Pixel:Count(EDGE, holder),
	}, SetMeta)

	set.initialize = function(button)
		local icon, edges, timeLeft, count = CreateParts(button, set)

		button:SetIcon(icon)

		for index = 1, 4 do
			button:AddDispelTypeTexture(edges[index], EDGE_OPTIONS)
		end

		button:SetDurationText(timeLeft, { textFormatter = timeFormatter })
		button:SetApplicationCount(count)
	end

	-- The client sizes the container to the icons it shows, from this corner. It lays the icons out from a script that
	-- runs only for a frame with a rectangle, so the container has a size from the start.
	container:SetPoint(anchor, holder, anchor, 0, 0)
	container:SetSize(1, 1)
	container:SetUnit(unit)
	container:SetFlowLayoutAnchorPoint(anchor)
	container:SetFlowLayoutGrowthDirection(
		anchor:find("RIGHT") and AnchorUtil.FlowDirection.Left or AnchorUtil.FlowDirection.Right,
		anchor:find("BOTTOM") and AnchorUtil.FlowDirection.Up or AnchorUtil.FlowDirection.Down
	)
	-- A row ends before the icon that would pass this length. The length has room for one spacing more than a row needs,
	-- so it does not rest on a sum of fractions being exact.
	container:SetFlowLayoutMaximumLineSize(spec.perRow * (set.size + set.spacing))

	return set
end

---Has the client show the unit's auras that pass a filter, in its own order, from the set's corner on.
---@param key string the group's name in its container
---@param filter string an aura filter, as `HARMFUL`
---@param maximum integer how many icons the group shows at most
function SetMethods:AddGroup(key, filter, maximum)
	local size, spacing = self.size, self.spacing

	self.container:AddAuraGroup(key, filter, {
		maxFrameCount = maximum,
		initializeFrame = self.initialize,
		layout = { elementSpacing = spacing, lineSpacing = spacing, elementWidth = size, elementHeight = size },
	})
end

---Creates test mode's icons in the set's grid, hidden: each with the time, a count and a dispel border in the next of
---the client's colors.
---@param set UFAuraSet
---@param count integer
---@return Frame[]
local function CreateSamples(set, count)
	local holder, anchor, step = set.holder, set.anchor, set.size + set.spacing
	local stepX, stepY = anchor:find("RIGHT") and -step or step, anchor:find("BOTTOM") and step or -step
	local samples = {}

	for index = 1, count do
		local sample = CreateFrame("Frame", nil, holder)
		local icon, edges, timeLeft, stacks = CreateParts(sample, set)
		local r, g, b = AuraUtil.GetAuraBorderColor(SAMPLE_TYPES[(index - 1) % #SAMPLE_TYPES + 1]):GetRGB()
		local place = index - 1

		sample:Hide()
		sample:SetPoint(anchor, holder, anchor, place % set.perRow * stepX, math.floor(place / set.perRow) * stepY)
		icon:SetTexture(QUESTION_MARK_ICON)
		timeLeft:SetText(SAMPLE_TIME)
		stacks:SetText(SAMPLE_COUNT)

		for side = 1, 4 do
			edges[side]:SetVertexColor(r, g, b)
		end

		samples[index] = sample
	end

	return samples
end

---Shows sample icons in place of the unit's auras, or gives the icons back to the client.
---@param on boolean
---@param count integer how many sample icons there are; read the first time they are shown
function SetMethods:SetTest(on, count)
	-- A container that is not enabled shows no aura and has none of its events registered.
	self.container:SetEnabled(not on)

	if on and not self.samples then
		self.samples = CreateSamples(self, count)
	end

	if self.samples then
		for _, sample in ipairs(self.samples) do
			sample:SetShown(on)
		end
	end
end
