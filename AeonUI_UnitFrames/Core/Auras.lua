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
---@field SetEditModePreviewEnabled fun(self: UFAuraContainer, enabled: boolean) whether Blizzard's Edit Mode fills it
---with sample auras, which it does unless told otherwise
---@field SetFlowLayoutAnchorPoint fun(self: UFAuraContainer, point: string)
---@field SetFlowLayoutGrowthDirection fun(self: UFAuraContainer, horizontal: number, vertical: number)
---@field SetFlowLayoutMaximumLineSize fun(self: UFAuraContainer, size: number)
---@field AddAuraGroup fun(self: UFAuraContainer, key: string, filter: string, options: table)
---@field AddAuraSlot fun(self: UFAuraContainer, key: string, filter: string, options: table): UFAuraButton
---@field UpdateAllAuras fun(self: UFAuraContainer)
---@field GetAuraGroupFrame fun(self: UFAuraContainer, key: string, index: integer): UFAuraButton?
---@field GetAuraGroupFrameCount fun(self: UFAuraContainer, key: string): integer
---@field AddItemEnchantment fun(self: UFAuraContainer, slot: integer, options: table): UFAuraButton
---@field SetItemEnchantmentLayout fun(self: UFAuraContainer, layout: table)

---One of the client's aura buttons, with the methods of it that AeonUI calls. The client denies addon code access to
---it while auras are secret, so everything is set when the button is made.
---@class UFAuraButton : Button
---@field SetIcon fun(self: UFAuraButton, texture: Texture)
---@field AddDispelTypeTexture fun(self: UFAuraButton, texture: Texture, options: table?)
---@field SetDurationText fun(self: UFAuraButton, text: FontString, options: table?)
---@field SetDurationBar fun(self: UFAuraButton, bar: StatusBar, options: table?) has the client run a bar of the button's
---own down or up with the aura's time
---@field SetApplicationCount fun(self: UFAuraButton, text: FontString, options: table?)
---@field SetCancelAuraButtons fun(self: UFAuraButton, clicks: string?)

---What a set of aura icons is made from.
---@class UFAuraSpec
---@field size number an icon's width and height, in layout pixels
---@field perRow integer how many icons a row holds
---@field anchor "TOPLEFT"|"TOPRIGHT"|"BOTTOMLEFT"|"BOTTOMRIGHT" the corner of the holder the first icon lies in; the
---icons grow away from it, along the row first
---@field dispel boolean? whether an icon has the dispel border, which the client shows on harmful auras alone
---@field cancel string? the click that cancels an icon's aura, as `RightButtonUp`; none without it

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
---@field edge number? the dispel border's thickness, in units; nil for a set whose icons have none
---@field layout table an icon's size and what lies between two, as the client's layout options
---@field initialize fun(button: UFAuraButton) styles a button the client has made
---@field slot boolean? whether the first icon is a slot, which shows a helpful aura
---@field samples Frame[]? test mode's icons, created the first time it shows them
local SetMethods = {}
local SetMeta = { __index = SetMethods }

---Creates aura sets and declares aura bars.
---@class UFAuras
local Auras = {}
UF.Auras = Auras

---Creates the four sides of an icon's dispel border, over its art.
---@param frame Frame
---@param icon Texture
---@param edge number the border's thickness, in units
---@return Texture[] edges top, bottom, left and right
local function CreateEdges(frame, icon, edge)
	local edges = {}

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

	return edges
end

---Creates an icon's parts on a frame and gives it the icon's size: a black backing that shows as a line around the art,
---the art, the four sides of the dispel border over it where the set has one, the time left in the middle and the stack
---count at the bottom right, over the time where the two meet.
---@param frame Frame
---@param set UFAuraSet
---@return Texture icon
---@return Texture[]? edges top, bottom, left and right
---@return FontString timeLeft
---@return FontString count
local function CreateParts(frame, set)
	local line = set.line
	local backing, icon = Pixel:Texture(frame, "BACKGROUND"), Pixel:Texture(frame, "ARTWORK")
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

	-- A font string needs its font before its first text.
	timeLeft:SetFontObject(font)
	timeLeft:SetPoint("CENTER", frame, "CENTER", 0, 0)
	count:SetFontObject(font)
	count:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -TEXT_INSET, TEXT_INSET)

	return icon, set.edge and CreateEdges(frame, icon, set.edge) or nil, timeLeft, count
end

---Creates the icons of a holder for a unit's auras, with no aura group yet. The holder is placed and sized by its
---feature, and the icons show and hide with it.
---@param holder Frame one of AeonUI's own
---@param unit string
---@param spec UFAuraSpec
---@return UFAuraSet
function Auras:Create(holder, unit, spec)
	local anchor, cancel = spec.anchor, spec.cancel
	local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate") --[[@as UFAuraContainer]]
	local set = setmetatable({
		holder = holder,
		container = container,
		anchor = anchor,
		perRow = spec.perRow,
		size = Pixel:Count(spec.size, holder),
		spacing = Pixel:Count(SPACING, holder),
		line = Pixel:Count(LINE, holder),
		edge = spec.dispel and Pixel:Count(EDGE, holder) or nil,
	}, SetMeta)
	local size, spacing = set.size, set.spacing

	set.layout = { elementSpacing = spacing, lineSpacing = spacing, elementWidth = size, elementHeight = size }
	set.initialize = function(button)
		local icon, edges, timeLeft, count = CreateParts(button, set)

		button:SetIcon(icon)

		if edges then
			for index = 1, 4 do
				button:AddDispelTypeTexture(edges[index], EDGE_OPTIONS)
			end
		end

		button:SetDurationText(timeLeft, { textFormatter = timeFormatter })
		button:SetApplicationCount(count)

		if cancel then
			button:SetCancelAuraButtons(cancel)
		end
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
	self.container:AddAuraGroup(key, filter, {
		maxFrameCount = maximum,
		initializeFrame = self.initialize,
		layout = self.layout,
	})
end

---Has the client show the first of the unit's auras that pass a filter in an icon of its own. That icon keeps the set's
---corner, with such an aura or without, and the groups' icons begin one place further along the row, which holds one
---icon fewer. For a set of one row. A set has one slot at most, for a helpful aura, added before test mode first shows
---the set.
---@param key string the slot's name in its container
---@param filter string an aura filter, as `HELPFUL`
---@param candidates table the client's candidate filters, as `{ isStealable = true }`
function SetMethods:AddSlot(key, filter, candidates)
	local holder, container, anchor = self.holder, self.container, self.anchor
	local step = self.size + self.spacing

	self.slot = true
	container:ClearAllPoints()
	container:SetPoint(anchor, holder, anchor, anchor:find("RIGHT") and -step or step, 0)
	container:SetFlowLayoutMaximumLineSize((self.perRow - 1) * step)
	container:AddAuraSlot(key, filter, {
		candidateFilters = candidates,
		initializeFrame = function(button)
			self.initialize(button)
			-- The client places no slot, and denies addon code its frame once auras are secret.
			button:SetPoint(anchor, holder, anchor, 0, 0)
		end,
	})
end

---Has the client read the unit's auras again. A set on a token whose unit changes, as `target`, needs it at each change:
---the container hears of auras that change on a unit, not of another unit behind the token.
function SetMethods:Refresh()
	self.container:UpdateAllAuras()
end

---Has the client show the player's temporary weapon enchantments as icons of the same grid, before those of the groups:
---main hand, off hand, ranged. They are the player's whatever the set's unit.
function SetMethods:AddEnchantments()
	local container, options = self.container, { initializeFrame = self.initialize }

	container:SetItemEnchantmentLayout(self.layout)
	container:AddItemEnchantment(AuraContainerItemEnchantmentSlot.MainHand, options)
	container:AddItemEnchantment(AuraContainerItemEnchantmentSlot.OffHand, options)
	container:AddItemEnchantment(AuraContainerItemEnchantmentSlot.Ranged, options)
end

---Creates test mode's icons in the set's grid, hidden: each with the time, a count and, where the set has a dispel
---border, that border in the next of the client's colors. A slot's icon stands for a helpful aura and has none.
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
		local place = index - 1

		sample:Hide()
		sample:SetPoint(anchor, holder, anchor, place % set.perRow * stepX, math.floor(place / set.perRow) * stepY)
		icon:SetTexture(QUESTION_MARK_ICON)
		timeLeft:SetText(SAMPLE_TIME)
		stacks:SetText(SAMPLE_COUNT)

		if edges then
			local r, g, b = AuraUtil.GetAuraBorderColor(SAMPLE_TYPES[place % #SAMPLE_TYPES + 1]):GetRGB()
			local helpful = set.slot and index == 1

			for side = 1, 4 do
				edges[side]:SetVertexColor(r, g, b)
				edges[side]:SetShown(not helpful)
			end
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

-- Blizzard's aura frames that have the hook below, each with whether it is to stay hidden. A hook cannot be taken off
-- again.
---@type table<Frame, boolean>
local hidden = {}

---Runs after Blizzard's code has shown one of its aura frames.
---@param frame Frame
local function HideAgain(frame)
	if hidden[frame] then
		frame:Hide()
	end
end

---Hides one of Blizzard's two aura frames and keeps it hidden, or gives it back as its own rule has it. The frame keeps
---its events while hidden, and but for one hook, installed the first time it is hidden, nothing is written to it. It is
---not protected.
---@param frame Frame `BuffFrame` or `DebuffFrame`
---@param hide boolean
function Auras:SetBlizzardHidden(frame, hide)
	if hidden[frame] == nil then
		if not hide then
			return
		end

		-- Blizzard's code shows the frame by `Show` alone: as an Edit Mode system it has a `SetShown` that calls it.
		hooksecurefunc(frame, "Show", HideAgain)
	end

	hidden[frame] = hide

	if hide then
		frame:Hide()
	else
		-- The frame may be set to show in combat only. That answer is the player's own state; a secret counts as shown.
		frame:SetShown(AUI:Readable(frame--[[@as table]]:ShouldBeShown(), true) --[[@as boolean]])
	end
end

---What a bar of the player's auras is made from: an aura set's fields, and these.
---@class UFAuraBarSpec : UFAuraSpec
---@field id string the feature's id, which is also the key of its aura group
---@field name string the holder's global name
---@field label string the bar's name, on its mover and over its section of the settings page
---@field page string the id of the settings page that has the bar's section
---@field tab string the id of that page's tab
---@field rows table the rows of that tab, which the bar's section is added to
---@field blizzard string the global name of Blizzard's frame for the same auras
---@field position table the holder's default place
---@field width number the holder's size, in layout pixels
---@field height number
---@field filter string the auras the bar shows
---@field maximum integer how many of them at most
---@field samples integer how many sample icons test mode shows
---@field enchantments boolean? whether the player's temporary weapon enchantments come before the auras

---A bar of the player's auras: a holder of its own, which the client's aura container fills in the client's order.
---While the bar is on, Blizzard's frame for the same auras is hidden.
---@class UFAuraBar : AUIFeature
---@field bar UFAuraBarSpec
---@field position AUISetting the declaration of the holder's place
---@field holder Frame! created the first time the feature is on
---@field auras UFAuraSet! created with the holder
local BarMethods = {}

function BarMethods:Enable()
	local bar, owner = self.bar, self.owner

	owner:Mover({
		GetFrame = function()
			return self.holder
		end,
		label = bar.label,
		position = self.position,
		width = bar.width,
		height = bar.height,
		page = bar.page,
		tab = bar.tab,
	})
	owner:Test(self.SetTest)

	if not self.holder then
		self.holder = CreateFrame("Frame", bar.name, UIParent)
		self.auras = Auras:Create(self.holder, "player", bar)

		if bar.enchantments then
			self.auras:AddEnchantments()
		end

		self.auras:AddGroup(bar.id, bar.filter, bar.maximum)
	end

	self.holder:Show()
	Auras:SetBlizzardHidden(_G[bar.blizzard], true)
end

function BarMethods:Disable()
	self.holder:Hide()
	Auras:SetBlizzardHidden(_G[self.bar.blizzard], false)
end

function BarMethods:Apply()
	self:Place()
end

---Places the holder at once, also in combat: neither it nor the client's container is protected.
function BarMethods:Place()
	local bar = self.bar

	AUI.Placement:Apply(self.holder, self.db.position, bar.width, bar.height)
end

---Shows sample icons in place of the player's auras, or gives the bar back to the game.
---@param on boolean
function BarMethods:SetTest(on)
	self.auras:SetTest(on, self.bar.samples)
end

---Declares a bar of the player's auras as a feature: its two settings, Enable and Position, its section of a settings
---page's tab, and its methods.
---@param spec UFAuraBarSpec
---@return UFAuraBar
function Auras:Bar(spec)
	---@type table
	local settings = {
		enabled = { kind = "boolean", default = true, label = ENABLE, layout = true },
		position = {
			kind = "position",
			default = spec.position,
			label = AUI.L["Position"],
			layout = true,
			apply = "Place",
		},
	}
	local feature = AUI.Features:New(spec.id, settings) --[[@as UFAuraBar]]
	local rows = spec.rows

	rows[#rows + 1] = { header = spec.label, gate = settings.enabled }
	rows[#rows + 1] = settings.enabled
	rows[#rows + 1] = settings.position

	feature.bar, feature.position = spec, settings.position

	for name, method in pairs(BarMethods) do
		feature[name] = method
	end

	return feature
end
