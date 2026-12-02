local AUI = select(2, ...)

local Options = AUI.BlizzardPlayerOptions

-- Events that change what the tray shows, and those that change only its cooldowns.
local CONTENT_EVENTS = { "BAG_UPDATE_DELAYED", "GROUP_ROSTER_UPDATE", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED",
	"SPELLS_CHANGED", "ITEM_DATA_LOAD_RESULT" }
local COOLDOWN_EVENTS = { "SPELL_UPDATE_COOLDOWN", "BAG_UPDATE_COOLDOWN" }

---One of the tray's display-only icons.
---@class AUIBlizzardTraySlot : Frame
---@field icon Texture
---@field cooldown Cooldown
---@field count FontString
---@field entry AUIBlizzardTrayEntry?

---The spell tray under Blizzard's player frame (Forever): five display-only icons in the frame's own art showing the
---racial and the best consumables, with cooldowns, counts and tooltips. Nothing is created or registered while off.
---@class AUIBlizzardTray
---@field frame Frame?
---@field slots AUIBlizzardTraySlot[]
---@field shown boolean the tray is on and showing
---@field requested boolean the item data was requested
local Tray = {
	slots = {},
	shown = false,
	requested = false,
}
AUI.BlizzardTray = Tray

---@param self AUIBlizzardTraySlot
local function ShowTooltip(self)
	local entry = self.entry

	if not entry then
		return
	end

	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")

	if entry.spell then
		GameTooltip:SetSpellByID(entry.spell)
	else
		GameTooltip:SetItemByID(entry.item)
	end

	GameTooltip:Show()
end

local function HideTooltip()
	GameTooltip:Hide()
end

---@return Frame frame
function Tray:Create()
	local geometry = Options.TRAY
	local frame = CreateFrame("Frame", "AeonUIPlayerTray", PlayerFrame)

	frame:SetSize(geometry.width, geometry.height)
	frame:SetFrameLevel(PlayerFrame.PlayerFrameContainer:GetFrameLevel() + 1)

	local art = frame:CreateTexture(nil, "BACKGROUND")

	art:SetAllPoints()
	art:SetTexture(Options.TRAY_TEXTURE)

	for index, left in ipairs(geometry.sockets) do
		local slot = CreateFrame("Frame", nil, frame) --[[@as AUIBlizzardTraySlot]]

		slot:SetSize(geometry.socketSize, geometry.socketSize)
		slot:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -geometry.socketTop)
		slot.icon = slot:CreateTexture(nil, "ARTWORK")
		slot.icon:SetAllPoints()
		slot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		slot.cooldown = CreateFrame("Cooldown", nil, slot, "CooldownFrameTemplate")
		slot.cooldown:SetAllPoints()
		slot.count = slot:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		slot.count:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 1, 0)
		-- Hover for the tooltip; clicks fall through to Blizzard's frame.
		slot:SetMouseMotionEnabled(true)
		slot:SetMouseClickEnabled(false)
		slot:SetScript("OnEnter", ShowTooltip)
		slot:SetScript("OnLeave", HideTooltip)
		self.slots[index] = slot
	end

	self.frame = frame

	return frame
end

---@return boolean on the tray's switch is on and Blizzard's frame shows the player
function Tray:IsOn()
	return AUI.BlizzardPlayerFrame:Owns() and AUI.Profile:Get(Options.TRAY_PATH) == true
end

---Anchors the tray under the frame art's last row: the third row while the alternate power bar shows.
---@param frame Frame
local function Place(frame)
	local geometry = Options.TRAY
	local top = PlayerFrame_GetAlternatePowerBar() and geometry.top.resource or geometry.top.plain

	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", PlayerFrame.PlayerFrameContent.PlayerFrameContentMain, "TOPLEFT", geometry.left, top)
end

---@return number? racial the race's racial the player knows
local function KnownRacial()
	local _, race = UnitRace("player")

	for _, id in ipairs(Options.RACIALS[AUI:Readable(race) or ""] or {}) do
		if C_SpellBook.IsSpellKnown(id) then
			return id
		end
	end

	return nil
end

---@return boolean warlock a group member other than the player is a warlock
local function WarlockInGroup()
	local raid = IsInRaid()
	local prefix = raid and "raid" or "party"
	local members = raid and GetNumGroupMembers() or GetNumGroupMembers() - 1

	for index = 1, members do
		local _, class = UnitClass(prefix .. index)

		if AUI:Readable(class) == "WARLOCK" then
			return true
		end
	end

	return false
end

---@return AUIBlizzardTrayGame game
function Tray:Game()
	local Profile = AUI.Profile
	local _, class = UnitClass("player")
	local firstAid

	if AUI.can.bandages then
		local info = C_SkillInfo.GetSkillLineInfoByID(AUI.Consumables.FIRST_AID)

		firstAid = AUI:Readable(info and info.rank)
	end

	return {
		on = function(slot)
			return Profile:Get(Options:TrayPath(slot)) == true
		end,
		racial = KnownRacial(),
		class = AUI:Readable(class),
		warlockInGroup = WarlockInGroup(),
		count = function(id)
			return C_Item.GetItemCount(id)
		end,
		level = function(id)
			local _, _, _, _, minLevel = C_Item.GetItemInfo(id)

			return AUI:Readable(minLevel)
		end,
		playerLevel = AUI:Readable(UnitLevel("player")),
		firstAid = type(firstAid) == "number" and firstAid or nil,
	}
end

---Asks once for every consumable's item data, so required levels are known; `ITEM_DATA_LOAD_RESULT` refreshes.
function Tray:RequestItems()
	if self.requested then
		return
	end

	self.requested = true

	local Consumables = AUI.Consumables

	for _, list in ipairs({ Consumables.HEALTHSTONES, Consumables.HEALING_POTIONS, Consumables.MANA_POTIONS }) do
		for _, id in ipairs(list) do
			C_Item.RequestLoadItemDataByID(id)
		end
	end

	for _, bandage in ipairs(Consumables.BANDAGES) do
		C_Item.RequestLoadItemDataByID(bandage.id)
	end
end

function Tray:UpdateCooldowns()
	for _, slot in ipairs(self.slots) do
		local entry = slot.entry

		if not entry then
			slot.cooldown:Clear()
		elseif entry.spell then
			local duration = C_Spell.GetSpellCooldownDuration(entry.spell, true)

			if issecretvalue(duration) or duration then
				slot.cooldown:SetCooldownFromDurationObject(duration)
			end
		elseif entry.item then
			local start, duration, enabled = C_Item.GetItemCooldown(entry.item)

			CooldownFrame_Set(slot.cooldown, start, duration, enabled)
		end
	end
end

---Fills the sockets from the rules, packed left; an empty socket shows the tray's art.
function Tray:Refresh()
	local entries = Options:TrayEntries(self:Game())

	for index, slot in ipairs(self.slots) do
		local entry = entries[index]

		slot.entry = entry
		slot:SetShown(entry ~= nil)

		if entry and entry.spell then
			slot.icon:SetTexture(C_Spell.GetSpellTexture(entry.spell))
			slot.count:SetText("")
		elseif entry and entry.item then
			local count = C_Item.GetItemCount(entry.item)

			slot.icon:SetTexture(C_Item.GetItemIconByID(entry.item))
			slot.count:SetText(count > 0 and tostring(count) or "")
		end

		if entry then
			slot.icon:SetDesaturated(not entry.have)
		end
	end

	self:UpdateCooldowns()
end

function Tray:OnContentChanged()
	AUI.Events:Coalesce("blizzardTrayRefresh", function()
		Tray:Refresh()
	end)
end

function Tray:OnCooldownChanged()
	AUI.Events:Coalesce("blizzardTrayCooldowns", function()
		Tray:UpdateCooldowns()
	end)
end

---Shows or hides the tray to match the settings and the frame's art; registers its events only while it shows.
function Tray:Apply()
	local on = self:IsOn()

	if on then
		local frame = self.frame or self:Create()

		Place(frame)

		if not self.shown then
			for _, event in ipairs(CONTENT_EVENTS) do
				AUI.Events:Register(event, self, self.OnContentChanged)
			end

			for _, event in ipairs(COOLDOWN_EVENTS) do
				AUI.Events:Register(event, self, self.OnCooldownChanged)
			end

			self:RequestItems()
		end

		frame:Show()
		self:Refresh()
	elseif self.shown and self.frame then
		AUI.Events:UnregisterAll(self)
		self.frame:Hide()
	end

	self.shown = on
end
