local AUI = select(2, ...)

local Options = AUI.EncounterJournalOptions

local ROW_TEMPLATE = "AeonUIEncounterItemTemplate"
local BOSS_ROW_HEIGHT, INSTANCE_ROW_HEIGHT = 45, 64
local UNKNOWN_ICON = "Interface/Icons/INV_Misc_QuestionMark"
-- The positions in a `notYet` entry: facts for items the client cannot describe.
local FACT_CLASS, FACT_SUBCLASS, FACT_QUALITY, FACT_ICON, FACT_NAME = 1, 2, 5, 6, 7
local ARMOR_CLASSES = { [Enum.ItemClass.Armor] = true, [Enum.ItemClass.Weapon] = true }

---@class AUIEncounterItemRow : Button
---@field icon Texture
---@field name FontString
---@field slot FontString
---@field armorType FontString
---@field boss FontString
---@field bossFrame Texture the instance page's frame
---@field bosslessFrame Texture the boss page's frame
---@field IconBorder Texture
---@field IconOverlay Texture
---@field IconOverlay2 Texture
---@field row table? the loot row it shows
---@field link string? the item's link, once the client has the item
---@field ready boolean? its scripts are set

---@class AUIEncounterLootContainer : Frame
---@field ScrollBox WowScrollBoxList
---@field ScrollBar EventFrame

---The Loot tab: a boss's items, or on the instance page every boss's items with who drops them, in Retail's item rows.
---Items the client has not sent yet read `RETRIEVING_ITEM_INFO` until `GET_ITEM_INFO_RECEIVED`, followed only while
---the list is shown; items the client cannot describe take their facts from the data.
---@class AUIEncounterLoot
---@field container AUIEncounterLootContainer? the list, set up on first use
---@field onBoss boolean the list shows one boss's items
---@field following boolean `GET_ITEM_INFO_RECEIVED` is followed
---@field openBoss fun(boss: table)? opens a boss's page, for a click on an instance page item
local Loot = {
	onBoss = false,
	following = false,
}
AUI.EncounterJournalLoot = Loot

---@param bosses table[]
---@return string? line who drops the item, as Retail writes it
local function BossLine(bosses)
	local data = AUI.JournalData
	local first = bosses[1] and Options.BossName(data, bosses[1])

	if #bosses == 1 then
		return BOSS_INFO_STRING:format(first)
	elseif #bosses == 2 then
		return BOSS_INFO_STRING_TWO:format(first, Options.BossName(data, bosses[2]))
	elseif #bosses > 2 then
		return BOSS_INFO_STRING_MANY:format(first)
	end
end

---@param button AUIEncounterItemRow
---@param row table
local function InitializeRow(button, row)
	local itemID = row.itemID
	local name, link, quality, _, _, _, subType, _, equipLoc, icon, _, classID = C_Item.GetItemInfo(itemID)
	local facts = AUI.JournalData.notYet[itemID]

	button:SetHeight(Loot.onBoss and BOSS_ROW_HEIGHT or INSTANCE_ROW_HEIGHT)
	button.bosslessFrame:SetShown(Loot.onBoss)
	button.bossFrame:SetShown(not Loot.onBoss)
	button.boss:SetShown(not Loot.onBoss)
	button.boss:SetText(not Loot.onBoss and row.bosses and BossLine(row.bosses) or "")
	button.row, button.link = row, link

	if not name and facts then
		name, quality, icon, classID = facts[FACT_NAME], facts[FACT_QUALITY], facts[FACT_ICON], facts[FACT_CLASS]
		subType = C_Item.GetItemSubClassInfo(classID, facts[FACT_SUBCLASS])
	end

	if not name then
		C_Item.RequestLoadItemDataByID(itemID)
		button.name:SetText(RETRIEVING_ITEM_INFO)
		button.name:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
		button.icon:SetTexture(UNKNOWN_ICON)
		button.slot:SetText("")
		button.armorType:SetText("")
		SetItemButtonQuality(button, nil)

		return
	end

	local red, green, blue = C_Item.GetItemQualityColor(quality or Enum.ItemQuality.Common)

	button.name:SetText(name)
	button.name:SetTextColor(red, green, blue)
	button.icon:SetTexture(icon or UNKNOWN_ICON)
	button.slot:SetText(equipLoc and equipLoc ~= "" and _G[equipLoc] or "")
	button.armorType:SetText(ARMOR_CLASSES[classID] and subType or "")
	SetItemButtonQuality(button, quality, link)
end

---@param button AUIEncounterItemRow
local function OnEnter(button)
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")

	if button.link then
		local info = CreateBaseTooltipInfo("GetHyperlink", button.link)

		info.compareItem = true
		GameTooltip:ProcessInfo(info)
	elseif button.row then
		GameTooltip:SetText(button.name:GetText(), button.name:GetTextColor())
		GameTooltip:Show()
	end

	if button.link and IsModifiedClick("DRESSUP") then
		ShowInspectCursor()
	end
end

---@param button AUIEncounterItemRow
local function OnLeave(button)
	GameTooltip:Hide()
	ResetCursor()
end

---@param button AUIEncounterItemRow
local function OnClick(button)
	if HandleModifiedItemClick(button.link) then
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)

		return
	end

	local bosses = button.row and button.row.bosses

	if not Loot.onBoss and bosses and bosses[1] and Loot.openBoss then
		Loot.openBoss(bosses[1])
	end
end

---@param container AUIEncounterLootContainer
function Loot:Setup(container)
	local view = CreateScrollBoxListLinearView()

	view:SetElementExtentCalculator(function()
		return self.onBoss and BOSS_ROW_HEIGHT or INSTANCE_ROW_HEIGHT
	end)
	view:SetElementInitializer(ROW_TEMPLATE, function(button, row)
		if not button.ready then
			button.ready = true
			button:SetScript("OnEnter", OnEnter)
			button:SetScript("OnLeave", OnLeave)
			button:SetScript("OnClick", OnClick)
		end

		InitializeRow(button, row)
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(container.ScrollBox, container.ScrollBar, view)
	container:SetScript("OnShow", function()
		self:Follow(true)
	end)
	container:SetScript("OnHide", function()
		self:Follow(false)
	end)
	self.container = container
end

---@param rows table[] from `Options.BossLoot` or `Options.InstanceLoot`
---@param onBoss boolean
function Loot:Show(rows, onBoss)
	self.onBoss = onBoss;
	(self.container --[[@as AUIEncounterLootContainer]]).ScrollBox:SetDataProvider(CreateDataProvider(rows))
end

function Loot:Refresh()
	local container = self.container

	if container then
		container.ScrollBox:ForEachFrame(InitializeRow)
	end
end

---@param shown boolean
function Loot:Follow(shown)
	if shown == self.following then
		return
	end

	self.following = shown

	if shown then
		AUI.Events:Register("GET_ITEM_INFO_RECEIVED", self, function()
			AUI.Events:Coalesce("encounterJournalLoot", function()
				self:Refresh()
			end)
		end)
	else
		AUI.Events:Unregister("GET_ITEM_INFO_RECEIVED", self)
	end
end
