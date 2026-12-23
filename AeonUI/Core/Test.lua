local AUI = select(2, ...)

local L = AUI.L

-- The tag: its font size, its height, what it keeps free beside its text and how far over the screen's bottom edge it
-- lies, in layout pixels.
local TAG_FONT = 17
local TAG_HEIGHT = 24
local TAG_PADDING = 12
local TAG_BOTTOM = 44

---@alias AUITestMethod fun(target: any, on: boolean)

---Test mode: features show their frames with sample content while a settings page or edit mode asks for it. A feature
---takes part while its owner holds a method for it. Nothing brings test mode back after combat but its caller.
---@class AUITest
---@field owner AUIEventOwner! listens for the start of combat while a feature is in test mode
---@field active table<AUIEventOwner, AUITestMethod> the owners whose feature is in test mode, each with the method that
---ends it
---@field tag Frame? names what is in test mode; created by the first `Show`, with its text
---@field text FontString!
local Test = { active = {} }
AUI.Test = Test

Test.owner = AUI.Events:Owner(Test)

---Has one feature enter or leave test mode, under a protected call.
---@param self AUITest
---@param owner AUIEventOwner
---@param on boolean
local function Set(self, owner, on)
	local method = on and owner.test or self.active[owner]

	self.active[owner] = on and method or nil
	xpcall(method, CallErrorHandler, owner.target, on)
end

---@param ids string[]
---@param id string
---@return boolean
local function Has(ids, id)
	for _, item in ipairs(ids) do
		if item == id then
			return true
		end
	end

	return false
end

---Shows the tag with a text, as wide as the text needs.
---@param self AUITest
---@param label string
local function ShowTag(self, label)
	local tag = self.tag

	if not tag then
		tag = CreateFrame("Frame", "AeonUITestTag", UIParent)

		local back = AUI.Pixel:Texture(tag, "BACKGROUND")

		back:SetAllPoints(tag)
		back:SetColorTexture(AUI.blue[1], AUI.blue[2], AUI.blue[3])
		AUI.Border:Create(tag):Apply()
		self.text = tag:CreateFontString(nil, "OVERLAY")
		self.text:SetFontObject(AUI.Fonts:Get(TAG_FONT, nil, true))
		self.text:SetTextColor(0, 0, 0)
		self.text:SetPoint("CENTER")
		self.tag = tag
	end

	self.text:SetFormattedText(L["Test Mode: %s"], label)
	AUI.Placement:Apply(
		tag,
		{ "BOTTOM", "BOTTOM", 0, TAG_BOTTOM },
		math.ceil(self.text:GetStringWidth()) + 2 * TAG_PADDING,
		TAG_HEIGHT
	)
	tag:Show()
end

---Puts the named features in test mode and ends it for every other one. A feature that is off takes no part. Refused in
---combat lockdown.
---@param ids string[]? feature ids; every feature when nil
---@param label string what the tag names as being tested
function Test:Show(ids, label)
	if InCombatLockdown() then
		return
	end

	local active = self.active

	for _, feature in ipairs(AUI.Features.list) do
		local owner = feature.owner
		local wanted = owner.test ~= nil and (not ids or Has(ids, feature.id))

		if wanted ~= (active[owner] ~= nil) then
			Set(self, owner, wanted)
		end
	end

	if not next(active) then
		self:Hide()

		return
	end

	if not self.owner.handlers.PLAYER_REGEN_DISABLED then
		self.owner:On("PLAYER_REGEN_DISABLED", self.Hide)
	end

	ShowTag(self, label)
end

---Ends test mode for every feature. Also runs as combat starts, before the client locks protected frames.
function Test:Hide()
	for owner in pairs(self.active) do
		Set(self, owner, false)
	end

	self.owner:Release()

	if self.tag then
		self.tag:Hide()
	end
end

---Ends test mode for the feature of an owner that is being released.
---@param owner AUIEventOwner
function Test:Drop(owner)
	if self.active[owner] then
		Set(self, owner, false)

		if not next(self.active) then
			self:Hide()
		end
	end
end
