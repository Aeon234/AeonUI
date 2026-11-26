local AUI = select(2, ...)

local L = AUI.L
local Options = AUI.UnitFrameOptions

local FULL = L["Full"]
local PARTIAL, EMPTY, CHARGED = L["Partial"], L["Empty"], L["Charged"]
-- The power bar's share of its maximum in each resource state.
local POWER_SHARES = { [FULL] = 1, [PARTIAL] = 0.55, [EMPTY] = 0, [CHARGED] = 1 }
local RESOURCE_MAX_POWER = 12400
-- The sample's segments, and the class resource each class shows where the client has its own resources; a class
-- missing here shows none.
local SAMPLE_SEGMENTS = 5
local SAMPLE_RUNES = 6
local CLASS_RESOURCES = {
	DEATHKNIGHT = "RUNES",
	DRUID = "COMBO_POINTS",
	EVOKER = "ESSENCE",
	MAGE = "ARCANE_CHARGES",
	MONK = "CHI",
	PALADIN = "HOLY_POWER",
	ROGUE = "COMBO_POINTS",
	SHAMAN = "MAELSTROM",
	WARLOCK = "SOUL_SHARDS",
}
-- The classes with a resource where the client has only combo points.
local COMBO_CLASSES = {
	DRUID = "COMBO_POINTS",
	ROGUE = "COMBO_POINTS",
}
-- Space between the sample's bars.
local RESOURCE_GAP = 2
-- The sample has no health overlays.
local NO_OVERLAYS = { health = 0, absorb = 0, healAbsorb = 0, healing = 0 }

---@return table? color the player's class color, unless it cannot be read
local function SampleClassColor()
	local _, class = UnitClass("player")

	class = AUI:Readable(class)

	return class and AUI.oUF.colors.class[class] or nil
end

---A still sample of the player's resources, stacked as they stand on screen.
---@class AUIResourcePreview
---@field holder Frame
---@field powerHolder Frame
---@field bar StatusBar
---@field background Texture
---@field border AUIBorder
---@field TextSlots FontString[]
---@field resource AUIClassPowerHolder
---@field segments AUIClassPowerSegment[]
---@field extraHolder AUIClassPowerHolder
---@field extra AUIClassPowerSegment
local ResourcePreview = {}
ResourcePreview.__index = ResourcePreview
ResourcePreview.STATES = { FULL, PARTIAL, EMPTY, CHARGED }
AUI.ResourcePreview = ResourcePreview

---@return AUIResourcePreview preview
function ResourcePreview:New()
	return setmetatable({ segments = {} }, self)
end

---@param canvas Frame
function ResourcePreview:Create(canvas)
	local holder = CreateFrame("Frame", nil, canvas)

	holder:SetPoint("CENTER")
	self.holder = holder
	self.powerHolder = CreateFrame("Frame", nil, holder)
	self.bar, self.background, self.border = AUI.UnitFrame:CreateBar(self.powerHolder)
	AUI.Text:Create(self, self.bar, (Options:Spec("playerPower") --[[@as AUIFrameSpec]]).slots)
	self.bar:SetMinMaxValues(0, 1)

	local ClassPower = AUI.ClassPower
	local level = self.powerHolder:GetFrameLevel() + ClassPower.OVER_POWER

	self.resource = ClassPower:CreateHolder(holder, level)

	for index = 1, SAMPLE_RUNES do
		self.segments[index] = ClassPower:CreateSegment(self.resource)
	end

	self.extraHolder = ClassPower:CreateHolder(holder, level)
	self.extra = ClassPower:CreateSegment(self.extraHolder)
	self.extra:Show()
end

---@return string? token the player's class resource on this client, or nil for a class without one
local function SampleResource()
	local _, class = UnitClass("player")

	class = AUI:Readable(class)

	return class and (AUI.can.classResources and CLASS_RESOURCES or COMBO_CLASSES)[class] or nil
end

---Draws the class resource in a state.
---@param settings table
---@param token string the resource's palette token
---@param state string
---@param x number from the holder's left
---@param y number from the holder's top
---@param preview table the library's preview
function ResourcePreview:DrawSegments(settings, token, state, x, y, preview)
	local ClassPower = AUI.ClassPower
	local count = token == "RUNES" and SAMPLE_RUNES or SAMPLE_SEGMENTS
	local base = ClassPower:BaseColor(settings, token, AUI.oUF.colors.power.MANA)
	local filled = state == EMPTY and 0 or state == PARTIAL and count - 2 or count
	local holder = self.resource

	holder:ClearAllPoints()
	holder:SetPoint("TOPLEFT", self.holder, "TOPLEFT", x, -y)
	ClassPower:StyleHolder(holder, settings.look, settings.width, settings.height, self.segments)
	ClassPower:PlaceSegments(holder, self.segments, count, settings)

	for index, segment in ipairs(self.segments) do
		local partial = state == PARTIAL and index == filled + 1
		local charged = state == CHARGED and (index == 2 or index == 3)

		segment:SetShown(index <= count)
		segment:SetValue(index <= filled and 1 or partial and 0.5 or 0)
		segment:SetStatusBarColor(ClassPower:SegmentColor(settings, base, charged, partial))
		segment.Text:SetText("")
	end

	preview:Part(holder, "classWidth")
end

---Draws the power bar in a state.
---@param state string
---@param width number
---@param height number
---@param y number from the holder's top
---@param preview table the library's preview
function ResourcePreview:DrawPower(state, width, height, y, preview)
	local UnitFrame, PowerColor = AUI.UnitFrame, AUI.PowerColor
	local key = "playerPower"
	local share = POWER_SHARES[state]
	local bar = self.bar
	local reverse = AUI.Profile:Get(Options:Path(key, "reverse")) == true

	self.powerHolder:ClearAllPoints()
	self.powerHolder:SetPoint("TOPLEFT", self.holder, "TOPLEFT", (self.holder:GetWidth() - width) / 2, -y)
	self.powerHolder:SetSize(width, height)
	UnitFrame:StyleBar(bar, self.background, self.border, Options:BarLook(key))
	bar:SetReverseFill(reverse)
	bar:SetValue(share)
	UnitFrame:AnchorBackground(bar, self.background, reverse)
	PowerColor:ApplyPalette()

	local settings = PowerColor:Resolve(key)
	local fill = PowerColor:Fill(settings, AUI.oUF.colors.power.MANA, SampleClassColor())

	AUI.HealthColor:Paint(bar, self.background, settings, fill, PowerColor:Background(settings, fill))
	preview:Part(bar, "powerWidth")

	local slots, widths, contexts = AUI.Text:Layout(key, #self.TextSlots)
	local sample = AUI.Tags:PlayerSample(1, false, NO_OVERLAYS)

	sample.power = RESOURCE_MAX_POWER * share
	sample.powerPercent = share * 100

	for index, slot in ipairs(slots) do
		local text = self.TextSlots[index]
		local shown = AUI.Tags:Sample(slot, contexts[index], sample)

		if shown then
			AUI.Text:Place(text, bar, slot, widths[index])
			text:SetText(shown)
			text:Show()
		else
			text:Hide()
		end
	end
end

---@param state string? a state's label
---@param preview table the library's preview
---@return number width
---@return number height
function ResourcePreview:Refresh(state, preview)
	local Profile = AUI.Profile
	local ClassPower = AUI.ClassPower
	local label = state or FULL
	local settings = ClassPower:Resolve()
	local powerWidth = Profile:Get(Options:Path("playerPower", "width"))
	local powerHeight = Profile:Get(Options:Path("playerPower", "height"))
	local width = math.max(powerWidth, settings.width)
	local attached = ClassPower:IsAttached()
	local x = (width - settings.width) / 2 + (attached and settings.attachX or 0)
	local token = SampleResource()
	local y = 0

	self.holder:SetWidth(width)
	self.resource:SetShown(token ~= nil)

	if token then
		self:DrawSegments(settings, token, label, x, y, preview)
		y = y + settings.height
	end

	self.extraHolder:SetShown(settings.extraMana)

	if settings.extraMana then
		local extra = self.extraHolder

		if token then
			y = y + ClassPower.GAP
		end

		extra:ClearAllPoints()
		extra:SetPoint("TOPLEFT", self.holder, "TOPLEFT", x, -y)
		ClassPower:StyleHolder(extra, settings.look, settings.width, settings.extraManaHeight, { self.extra })
		ClassPower:PlaceSegment(self.extra, extra, 0, settings.width, settings.extraManaHeight, settings)
		self.extra:SetValue(POWER_SHARES[label])
		self.extra:SetStatusBarColor(ClassPower:Shade(AUI.oUF.colors.power.MANA))
		self.extra.Text:SetText("")
		preview:Part(self.extra, "extraMana")
		y = y + settings.extraManaHeight
	end

	if y > 0 then
		y = y + (attached and settings.attachY or RESOURCE_GAP)
	end

	self:DrawPower(label, powerWidth, powerHeight, y, preview)

	local height = y + powerHeight

	self.holder:SetHeight(height)

	return width, height
end
