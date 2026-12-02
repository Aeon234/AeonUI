local AUI = select(2, ...)

local Options = AUI.BlizzardPlayerOptions
local L = AUI.L

-- Events that change the ranged weapon, the ammo carried or a thrown weapon's durability.
local EVENTS = { "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "UPDATE_INVENTORY_DURABILITY" }

---@type table<AUIBlizzardAmmoLevel, ColorMixin>
local COLORS = { NORMAL = HIGHLIGHT_FONT_COLOR, LOW = NORMAL_FONT_COLOR, CRITICAL = RED_FONT_COLOR }

---The gauge's circle.
---@class AUIBlizzardAmmoGauge : Frame
---@field icon Texture
---@field count FontString
---@field emptyIcon number? the empty ammo slot's icon

---The ammo gauge on Blizzard's player frame (Forever): a second level circle on the portrait's top left with the
---equipped ammo's icon and the shots left, or a thrown weapon's throws. Nothing is created or registered while off.
---@class AUIBlizzardAmmo
---@field frame AUIBlizzardAmmoGauge?
---@field state AUIBlizzardAmmoState? what the gauge shows; nil while it is hidden
---@field shown boolean the gauge is on and following its events
local Ammo = {
	shown = false,
}
AUI.BlizzardAmmo = Ammo

---@param item number
---@return number? classID
---@return number? subclassID
local function ItemClass(item)
	local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(item)

	return classID, subclassID
end

---@param fires number the projectile subclass the weapon fires
---@param equipped number? the equipped ammo, left out
---@return {name: string, quality: number?, count: number}[] ammo the other ammo the weapon fires, carried in the bags
local function OtherAmmo(fires, equipped)
	local byItem, list = {}, {}

	for bag = BACKPACK_CONTAINER, NUM_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)

			if info and info.itemID ~= equipped then
				local classID, subclassID = ItemClass(info.itemID)

				if classID == Options.PROJECTILE_CLASS and subclassID == fires then
					local entry = byItem[info.itemID]

					if not entry then
						entry = { name = info.itemName, quality = info.quality, count = 0 }
						byItem[info.itemID] = entry
						list[#list + 1] = entry
					end

					entry.count = entry.count + info.stackCount
				end
			end
		end
	end

	return list
end

---@param quality number?
---@return ColorMixin color
local function QualityColor(quality)
	return quality and ITEM_QUALITY_COLORS[quality] or HIGHLIGHT_FONT_COLOR
end

---@param self Frame
local function ShowTooltip(self)
	local state = Ammo.state

	if not state then
		return
	end

	local item = not state.empty and GetInventoryItemID("player", state.thrown and INVSLOT_RANGED or INVSLOT_AMMO) or nil
	local title = item and C_Item.GetItemNameByID(item) or AMMOSLOT
	local titleColor = QualityColor(item and C_Item.GetItemQualityByID(item) or nil)
	local color = COLORS[state.level]

	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(title, titleColor.r, titleColor.g, titleColor.b)

	if state.empty then
		GameTooltip:AddLine(SPELL_FAILED_NO_AMMO, color.r, color.g, color.b)
	elseif state.mismatch then
		GameTooltip:AddLine(L["This ammo doesn't fit your weapon."], color.r, color.g, color.b)
	elseif state.count then
		local left = state.thrown and L["%s throws left"] or L["%s left"]

		GameTooltip:AddLine(left:format(BreakUpLargeNumbers(state.count)), color.r, color.g, color.b)
	end

	if state.fires then
		for _, entry in ipairs(OtherAmmo(state.fires, item)) do
			local quality = QualityColor(entry.quality)

			GameTooltip:AddDoubleLine(entry.name, BreakUpLargeNumbers(entry.count), quality.r, quality.g, quality.b,
				HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
		end
	end

	GameTooltip:Show()
end

local function HideTooltip()
	GameTooltip:Hide()
end

---@return AUIBlizzardAmmoGauge frame
function Ammo:Create()
	local frame = CreateFrame("Frame", "AeonUIPlayerAmmo", PlayerFrame) --[[@as AUIBlizzardAmmoGauge]]
	local circle = frame:CreateTexture(nil, "BACKGROUND")
	local inset, interior, place = Options.AMMO_ICON_INSET, Options.AMMO_INTERIOR, Options.AMMO_PLACE

	circle:SetAtlas(Options.AMMO_CIRCLE, TextureKitConstants.UseAtlasSize)
	circle:SetPoint("CENTER")
	frame:SetSize(circle:GetSize())
	frame:SetFrameLevel(PlayerFrame.PlayerFrameContainer:GetFrameLevel() + 1)
	frame:SetPoint("TOPLEFT", PlayerFrame.PlayerFrameContent.PlayerFrameContentMain, "TOPLEFT", place.left, place.top)

	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
	frame.icon:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)

	-- The mask covers only the interior, so the edges of the larger icon, its baked frame, are cut away.
	local mask = frame:CreateMaskTexture()

	mask:SetTexture(Options.AMMO_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetPoint("TOPLEFT", frame, "TOPLEFT", interior, -interior)
	mask:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -interior, interior)
	frame.icon:AddMaskTexture(mask)
	frame.count = frame:CreateFontString(nil, "OVERLAY", "WhiteLargeNumberFont")
	frame.count:SetPoint("CENTER")
	-- Hover for the tooltip; clicks fall through to Blizzard's frame.
	frame:SetMouseMotionEnabled(true)
	frame:SetMouseClickEnabled(false)
	frame:SetScript("OnEnter", ShowTooltip)
	frame:SetScript("OnLeave", HideTooltip)

	local _, emptyIcon = C_PaperDollInfo.GetInventorySlotInfo("AMMOSLOT")

	frame.emptyIcon = emptyIcon
	self.frame = frame

	return frame
end

---@return boolean on the gauge's switch is on and Blizzard's frame shows the player
function Ammo:IsOn()
	return AUI.BlizzardPlayerFrame:Owns() and AUI.Profile:Get(Options.AMMO_PATH) == true
end

---@return AUIBlizzardAmmoGame game
function Ammo:Game()
	local game = {}
	local weapon = GetInventoryItemID("player", INVSLOT_RANGED)
	local ammo = GetInventoryItemID("player", INVSLOT_AMMO)

	if weapon then
		local durability, maxDurability = GetInventoryItemDurability(INVSLOT_RANGED)

		game.weaponClass, game.weaponSubclass = ItemClass(weapon)
		game.durability, game.maxDurability = AUI:Readable(durability), AUI:Readable(maxDurability)
	end

	-- The character sheet shows the slot empty while it has no texture, whatever its item ID.
	if ammo and GetInventoryItemTexture("player", INVSLOT_AMMO) then
		local classID, subclassID = ItemClass(ammo)

		if classID == Options.PROJECTILE_CLASS then
			game.ammoSubclass = subclassID
			game.count = AUI:Readable(GetInventoryItemCount("player", INVSLOT_AMMO))
		end
	end

	return game
end

---@param frame AUIBlizzardAmmoGauge
function Ammo:Refresh(frame)
	local state = Options:AmmoState(self:Game())

	self.state = state
	frame:SetShown(state ~= nil)

	if not state then
		return
	end

	local color = COLORS[state.level]

	frame.icon:SetTexture(state.empty and frame.emptyIcon
		or GetInventoryItemTexture("player", state.thrown and INVSLOT_RANGED or INVSLOT_AMMO))
	frame.count:SetText(state.count and AbbreviateNumbers(state.count) or "")
	frame.count:SetTextColor(color.r, color.g, color.b)
end

---The count's font.
---@param frame AUIBlizzardAmmoGauge
function Ammo:ApplyFont(frame)
	local Profile, Media = AUI.Profile, AUI.Media

	local function Get(field)
		return Profile:Get(Options:TextPath(Options.AMMO_TEXT, field))
	end

	frame.count:SetFont(Media:Font(Get("font")), Get("size"), Media:FontFlags(Get("outline")))
end

function Ammo:OnChanged()
	AUI.Events:Coalesce("blizzardAmmoRefresh", function()
		-- Registered only once the gauge exists.
		Ammo:Refresh(Ammo.frame --[[@as AUIBlizzardAmmoGauge]])
	end)
end

---Shows the gauge to match the settings and the frame's art; registers its events only while it is on.
function Ammo:Apply()
	local on = self:IsOn()

	if on then
		local frame = self.frame or self:Create()

		if not self.shown then
			for _, event in ipairs(EVENTS) do
				AUI.Events:Register(event, self, self.OnChanged)
			end
		end

		self:ApplyFont(frame)
		self:Refresh(frame)
	elseif self.shown and self.frame then
		AUI.Events:UnregisterAll(self)
		self.frame:Hide()
		self.state = nil
	end

	self.shown = on
end
