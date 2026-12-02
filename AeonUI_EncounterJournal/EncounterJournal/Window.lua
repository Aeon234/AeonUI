local AUI = select(2, ...)

local L = AUI.L
local Options = AUI.EncounterJournalOptions
local Abilities = AUI.EncounterJournalAbilities
local Loot = AUI.EncounterJournalLoot
local Model = AUI.EncounterJournalModel
local Search = AUI.EncounterJournalSearch
local Quests = AUI.EncounterJournalQuests

local FRAME_NAME = "AeonUIEncounterJournal"
local PORTRAIT = [[Interface\EncounterJournal\UI-EJ-PortraitIcon]]
-- The entry Retail's journal has in the panel manager: opened on the left, pushing the other panels aside.
local PANEL = { area = "left", pushable = 0, whileDead = 1, width = 830 }
local GRID_COLUMNS, GRID_TOP, GRID_PAD, GRID_SPACING = 4, 5, 0, 15
local TITLES = { DUNGEONS = DUNGEONS, RAIDS = RAIDS }
local DEFAULT_BUTTON = "Interface/EncounterJournal/UI-EJ-DUNGEONBUTTON-Default"
-- A button picture's art in its 256 × 128 file.
local BUTTON_COORDS = { 0, 0.68359375, 0, 0.7421875 }
-- A 2992 × 1684 loading screen whole across the 174 × 96 button, trimmed top and bottom to its shape.
local LOADING_SCREEN_COORDS = { 0, 1, 0.0099, 0.9901 }
local DEFAULT_LORE = "Interface/EncounterJournal/UI-EJ-LOREBG-Default"
local DEFAULT_BOSS = "Interface/EncounterJournal/UI-EJ-BOSS-Default"
local PORTRAIT_MASK = "Interface/CharacterFrame/TempPortraitAlphaMask"
local LORE_COLOR = { 0.13, 0.07, 0.01 }
-- The boss list's padding (top, bottom, left, right) and the space between rows.
local BOSS_PADDING, BOSS_RIGHT, BOSS_SPACING = 10, 20, 15
-- A boss row's name: Retail's place and height, or raised and shorter above a level line.
local NAME_X, NAME_Y, NAME_HEIGHT = 105, -3, 40
local NAME_Y_WITH_LEVEL, NAME_HEIGHT_WITH_LEVEL = 3, 30
-- The side tabs by ID: their key and tooltip. Without overview data the first tab shows the abilities, as
-- Retail's does for an instance with no overview.
local SIDE_TABS = {
	{ key = "abilitiesTab", tooltip = ABILITIES },
	{ key = "lootTab", tooltip = LOOT_NOUN },
	{ key = "modelTab", tooltip = MODEL },
	{ key = "questsTab", tooltip = QUESTS_LABEL },
}
local ABILITIES_TAB, LOOT_TAB, MODEL_TAB, QUESTS_TAB = 1, 2, 3, 4

---@class AUIEncounterInstanceButton : Button
---@field name FontString
---@field bgImage Texture
---@field range FontString the level range
---@field quests FontString the quests handed in
---@field instance table? the instance it opens

---@class AUIEncounterInstanceSelect : Frame
---@field bg Texture
---@field Title FontString
---@field ScrollBox WowScrollBoxList
---@field ScrollBar EventFrame

---@class AUIEncounterBossButton : Button
---@field creature Texture Blizzard's cut-out picture
---@field portrait Texture the round portrait drawn from the display ID
---@field portraitRing Texture
---@field level FontString the boss's level, under its name
---@field boss table? the boss it shows

---@class AUIEncounterLorePage : Frame
---@field loreBG Texture
---@field titleBG Texture
---@field title FontString
---@field LoreScrollingFont ScrollingFontTemplate
---@field LoreScrollBar EventFrame
---@field quests FontString the quests handed in

---@class AUIEncounterInstanceIcon : Button
---@field icon Texture

---@class AUIEncounterSideTab : Button
---@field unselected Texture
---@field selected Texture
---@field tooltip string

---@class AUIEncounterDetails : ScrollFrame
---@field child Frame

---@class AUIEncounterInfo : Frame
---@field encounterTitle FontString
---@field rightShadow Texture
---@field abilitiesTab AUIEncounterSideTab
---@field lootTab AUIEncounterSideTab
---@field modelTab AUIEncounterSideTab
---@field questsTab AUIEncounterSideTab
---@field detailsScroll AUIEncounterDetails
---@field LootContainer AUIEncounterLootContainer
---@field QuestContainer AUIEncounterQuestContainer
---@field model AUIEncounterModelScene
---@field creatureButton AUIEncounterCreatureButton
---@field instanceTitle FontString
---@field instanceButton AUIEncounterInstanceIcon
---@field BossesScrollBox WowScrollBoxList
---@field BossesScrollBar EventFrame

---@class AUIEncounterFrame : Frame
---@field instance AUIEncounterLorePage
---@field info AUIEncounterInfo

---@class AUIEncounterJournalFrame : Frame, PortraitFrameTemplate
---@field navBar NavBarTemplate
---@field instanceSelect AUIEncounterInstanceSelect
---@field encounter AUIEncounterFrame
---@field searchBox AUIEncounterSearchBox
---@field searchResults AUIEncounterSearchResults
---@field Tabs Button[]

---The journal's window (`AeonUIEncounterJournal`), built on first open from `AeonUIEncounterJournalTemplate`: the nav
---bar, the Dungeons and Raids tabs, the instance grid and each instance's page.
---@class AUIEncounterJournalWindow
---@field frame AUIEncounterJournalFrame? the window, once built
---@field lists table<string, table[]> each tab's instances, by `Options.TABS` kind
---@field selectedTab integer? the shown tab's ID
---@field instance table? the instance the page shows
---@field boss table? the boss the page shows
---@field sideTab integer the side tab's ID
local Window = {
	lists = {},
	sideTab = ABILITIES_TAB,
}
AUI.EncounterJournalWindow = Window

---An instance's picture: Blizzard's button art, else its loading screen whole, else Blizzard's default.
---@param instance table
---@return string|number picture
---@return number[] coords the picture's area on a button
local function Picture(instance)
	if not instance.button and instance.art then
		return instance.art, LOADING_SCREEN_COORDS
	end

	return instance.button or DEFAULT_BUTTON, BUTTON_COORDS
end

---@param texture Texture
---@param instance table
local function SetPicture(texture, instance)
	local picture, coords = Picture(instance)

	texture:SetTexture(picture)
	texture:SetTexCoord(unpack(coords))
end

---@param button AUIEncounterInstanceButton
local function OnInstanceClick(button)
	Window:OpenInstance(button.instance --[[@as table]])
	PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN)
end

---Shows how many of an instance's quests for the player's faction are handed in, in green with a check mark once all
---are, or hides the count without any.
---@param text FontString
---@param instance table
local function SetQuestCount(text, instance)
	local done, total = Quests:Progress(instance)
	local count, complete = Quests.CountText(done, total)

	text:SetText(count)
	text:SetTextColor((complete and GREEN_FONT_COLOR or NORMAL_FONT_COLOR):GetRGB())
	text:SetShown(total > 0)
end

---@param button AUIEncounterInstanceButton
---@param instance table
local function InitializeButton(button, instance)
	button.name:SetText(Options.InstanceName(AUI.JournalData, instance))
	button.range:SetText(Options.LevelText(instance.levels))
	button.range:SetShown(instance.levels ~= nil)
	SetQuestCount(button.quests, instance)
	SetPicture(button.bgImage, instance)
	button.instance = instance
	button:SetScript("OnClick", OnInstanceClick)
end

---@param button AUIEncounterBossButton
local function OnBossClick(button)
	Window:OpenBoss(button.boss --[[@as table]])
	PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
end

---@param button AUIEncounterBossButton
---@param boss table
local function InitializeBossButton(button, boss)
	-- Blizzard's cut-out picture, else a round portrait from the creature's display ID, else Blizzard's default.
	local round = boss.portrait == nil and boss.model ~= nil

	local name = button:GetFontString()

	button:SetText(Options.BossName(AUI.JournalData, boss))
	-- With a level line the name rises into the row's upper part, leaving room beneath it.
	name:ClearAllPoints()
	name:SetPoint("LEFT", NAME_X, boss.level and NAME_Y_WITH_LEVEL or NAME_Y)
	name:SetHeight(boss.level and NAME_HEIGHT_WITH_LEVEL or NAME_HEIGHT)
	button.level:SetText((TOOLTIP_UNIT_LEVEL or "%s"):format(Options.LevelText(boss.level)))
	button.level:SetShown(boss.level ~= nil)
	button.creature:SetTexture(boss.portrait or DEFAULT_BOSS)
	button.creature:SetShown(not round)
	button.portrait:SetShown(round)
	button.portraitRing:SetShown(round)

	if round then
		SetPortraitTextureFromCreatureDisplayID(button.portrait, boss.model)
	end

	button.boss = boss
	button:SetScript("OnClick", OnBossClick)

	if Window.boss == boss then
		button:LockHighlight()
	else
		button:UnlockHighlight()
	end
end

---@param tab AUIEncounterSideTab
local function OnSideTabClick(tab)
	Window:SetSideTab(tab:GetID())
	PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN)
end

---@param tab AUIEncounterSideTab
local function OnSideTabEnter(tab)
	GameTooltip:SetOwner(tab, "ANCHOR_CURSOR_RIGHT")
	GameTooltip:SetText(tab.tooltip, nil, nil, nil, nil, true)
end

---@param tab AUIEncounterSideTab
---@param enabled boolean
local function SetSideTabEnabled(tab, enabled)
	tab:SetEnabled(enabled)
	tab:GetDisabledTexture():SetDesaturated(not enabled)
	tab.unselected:SetDesaturated(not enabled)
end

---@return table[] entries the instance's bosses, for the nav bar's dropdown
local function BossEntries()
	local entries = {}

	for index, boss in ipairs(Options.Bosses(Window.instance --[[@as table]])) do
		entries[index] = {
			text = Options.BossName(AUI.JournalData, boss),
			id = index,
			func = function(_, id)
				Window:OpenBoss(Options.Bosses(Window.instance --[[@as table]])[id])
			end,
		}
	end

	return entries
end

---@return table[] entries the shown tab's instances, for the nav bar's dropdown
local function InstanceEntries()
	local entries = {}

	for index, instance in ipairs(Window.lists[Options.TABS[Window.selectedTab or 1]]) do
		entries[index] = {
			text = Options.InstanceName(AUI.JournalData, instance),
			id = index,
			func = function(_, id, navBar)
				NavBar_Reset(navBar)
				Window:OpenInstance(Window.lists[Options.TABS[Window.selectedTab or 1]][id])
			end,
		}
	end

	return entries
end

---@param tab Button
local function OnTabClick(tab)
	Window:SelectTab(tab:GetID())
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
end

function Window:Create()
	local frame = CreateFrame("Frame", FRAME_NAME, UIParent, "AeonUIEncounterJournalTemplate") --[[@as AUIEncounterJournalFrame]]
	local instanceSelect = frame.instanceSelect

	frame:SetTitle(L["Encounter Journal"])
	frame:SetPortraitToAsset(PORTRAIT)
	frame:SetScript("OnShow", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
	end)
	frame:SetScript("OnHide", function()
		Search:Clear()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
	end)

	NavBar_Initialize(frame.navBar, "NavButtonTemplate", {
		name = HOME,
		OnClick = function()
			self:SelectTab(self.selectedTab or 1)
		end,
	}, frame.navBar.home, frame.navBar.overflow)

	instanceSelect.bg:SetAtlas(Options.TIER_ATLAS, true)

	local view = CreateScrollBoxListGridView(GRID_COLUMNS, GRID_TOP, GRID_PAD, GRID_PAD, GRID_PAD, GRID_SPACING,
		GRID_SPACING)

	view:SetElementInitializer("AeonUIEncounterInstanceButtonTemplate", InitializeButton)
	ScrollUtil.InitScrollBoxListWithScrollBar(instanceSelect.ScrollBox, instanceSelect.ScrollBar, view)

	local info = frame.encounter.info
	local bossView = CreateScrollBoxListLinearView()

	bossView:SetElementInitializer("AeonUIEncounterBossButtonTemplate", InitializeBossButton)
	bossView:SetPadding(BOSS_PADDING, 0, 0, BOSS_RIGHT, BOSS_SPACING)
	ScrollUtil.InitScrollBoxListWithScrollBar(info.BossesScrollBox, info.BossesScrollBar, bossView)

	info.instanceButton.icon:SetMask(PORTRAIT_MASK)
	info.instanceButton:SetScript("OnClick", function()
		NavBar_Reset(frame.navBar)
		self:OpenInstance(self.instance --[[@as table]])
	end)
	frame.encounter.instance.LoreScrollingFont:SetTextColor(CreateColor(unpack(LORE_COLOR)))

	for id, data in ipairs(SIDE_TABS) do
		local tab = info[data.key]

		tab.tooltip = data.tooltip
		tab:SetScript("OnClick", OnSideTabClick)
		tab:SetScript("OnEnter", OnSideTabEnter)
		tab:SetScript("OnLeave", GameTooltip_Hide)
		SetSideTabEnabled(tab, id == ABILITIES_TAB)
	end

	Loot:Setup(info.LootContainer)
	Model:Setup(info.model, info.creatureButton)
	Quests:Setup(info.QuestContainer)
	Search:Setup(frame.searchBox, frame.searchResults)
	Search.select = function(result)
		self:OpenResult(result)
	end
	Loot.openBoss = function(boss)
		self:OpenBoss(boss)
	end
	info.detailsScroll:SetScript("OnShow", function()
		Abilities:Follow(true)
	end)
	info.detailsScroll:SetScript("OnHide", function()
		Abilities:Follow(false)
	end)

	PanelTemplates_SetNumTabs(frame, #frame.Tabs)

	for id, tab in ipairs(frame.Tabs) do
		local list = Options.Instances(AUI.JournalData, Options.TABS[id])

		self.lists[Options.TABS[id]] = list
		tab:SetScript("OnClick", OnTabClick)
		PanelTemplates_SetTabEnabled(frame, id, #list > 0)
	end

	UIPanelWindows[FRAME_NAME] = PANEL
	self.frame = frame
	self:SelectTab(self.lists.DUNGEONS[1] and 1 or 2)
end

---Shows a tab's instance list and resets the nav bar to Home.
---@param id integer the tab's ID
function Window:SelectTab(id)
	local frame = self.frame --[[@as AUIEncounterJournalFrame]]
	local kind = Options.TABS[id]

	self.selectedTab = id
	self.instance = nil
	self.boss = nil
	PanelTemplates_SetTab(frame, id)
	NavBar_Reset(frame.navBar)
	frame.encounter:Hide()
	frame.instanceSelect:Show()
	frame.instanceSelect.Title:SetText(TITLES[kind])
	frame.instanceSelect.ScrollBox:SetDataProvider(CreateDataProvider(self.lists[kind]))
end

---Shows an instance's page: its lore on the right and its bosses on the left, with a nav bar button for it.
---@param instance table
---@param noButton boolean? true when the nav bar already holds the instance
function Window:OpenInstance(instance, noButton)
	local frame = self.frame --[[@as AUIEncounterJournalFrame]]
	local encounter = frame.encounter
	local lore, info = encounter.instance, encounter.info
	local name = Options.InstanceName(AUI.JournalData, instance)

	if self.instance ~= instance then
		Abilities:Reset()
	end

	local loot = Options.InstanceLoot(instance)

	self.instance = instance
	self.boss = nil
	frame.instanceSelect:Hide()
	encounter:Show()
	SetSideTabEnabled(info.abilitiesTab, true)
	SetSideTabEnabled(info.lootTab, #loot > 0)
	SetSideTabEnabled(info.modelTab, false)
	SetSideTabEnabled(info.questsTab, instance.quests ~= nil and #instance.quests > 0)
	Loot:Show(loot, false)
	Quests:Show(instance)
	Model:SetBackground(instance)
	self:SetSideTab(self.sideTab)

	lore.title:SetText(name)
	lore.titleBG:SetWidth(lore.title:GetStringWidth() + 80)
	lore.loreBG:SetTexture(instance.loreImage or DEFAULT_LORE)
	lore.LoreScrollingFont:SetText(Options.Lore(AUI.JournalData, instance) or "")
	lore.LoreScrollBar:SetShown(lore.LoreScrollingFont:HasScrollableExtent())
	SetQuestCount(lore.quests, instance)

	info.instanceTitle:SetText(name)
	-- A masked texture refuses texture coordinates, so the round icon shows the whole picture, as Retail's does.
	info.instanceButton.icon:SetTexture((Picture(instance)))
	info.BossesScrollBox:SetDataProvider(CreateDataProvider(Options.Bosses(instance)))

	if not noButton then
		NavBar_AddButton(frame.navBar, {
			id = instance.key,
			name = name,
			OnClick = function()
				self:OpenInstance(self.instance --[[@as table]], true)
			end,
			listFunc = InstanceEntries,
		})
	end
end

---Shows a boss on the instance's page: its name over the right page and the selected side tab's content, with a nav
---bar button for it after the instance's.
---@param boss table one of the shown instance's bosses
function Window:OpenBoss(boss)
	local frame = self.frame --[[@as AUIEncounterJournalFrame]]
	local info = frame.encounter.info

	if self.boss == boss then
		return
	end

	local loot = Options.BossLoot(boss)
	local hasAbilities = boss.abilities ~= nil and #boss.abilities > 0
	local hasModel = boss.model ~= nil

	NavBar_OpenTo(frame.navBar, (self.instance --[[@as table]]).key)
	self.boss = boss
	info.encounterTitle:SetText(Options.BossName(AUI.JournalData, boss))
	SetSideTabEnabled(info.abilitiesTab, hasAbilities)
	SetSideTabEnabled(info.lootTab, #loot > 0)
	SetSideTabEnabled(info.modelTab, hasModel)
	Abilities:Show(info.detailsScroll.child, boss)
	Loot:Show(loot, true)

	if hasModel then
		Model:Show(boss)
	end

	info.BossesScrollBox:ForEachFrame(InitializeBossButton)
	self:SetSideTab(hasAbilities and self.sideTab or LOOT_TAB)

	NavBar_AddButton(frame.navBar, {
		id = boss,
		name = Options.BossName(AUI.JournalData, boss),
		OnClick = function()
			self:SetSideTab(self.sideTab)
		end,
		listFunc = BossEntries,
	})
end

---Selects a side tab, or the first enabled one when it is disabled, and shows its content: on a boss the abilities or
---its loot or its model, on the instance page the lore or every boss's loot.
---@param id integer a `SIDE_TABS` index
function Window:SetSideTab(id)
	local encounter = (self.frame --[[@as AUIEncounterJournalFrame]]).encounter
	local info = encounter.info

	if not info[SIDE_TABS[id].key]:IsEnabled() then
		for index, data in ipairs(SIDE_TABS) do
			if info[data.key]:IsEnabled() then
				id = index

				break
			end
		end
	end

	local onBoss, onLoot, onModel = self.boss ~= nil, id == LOOT_TAB, id == MODEL_TAB
	local onQuests = id == QUESTS_TAB
	-- Loot and Quests cover the right page as a list, as Retail's loot list does.
	local onList = onLoot or onQuests

	self.sideTab = id
	encounter.instance:SetShown(not onBoss and not onList)
	info.encounterTitle:SetShown(onBoss and not onList and not onModel)
	info.rightShadow:SetShown((onBoss or onList) and not onModel)
	info.LootContainer:SetShown(onLoot)
	info.QuestContainer:SetShown(onQuests)
	Model:SetShown(onBoss and onModel)

	for index, data in ipairs(SIDE_TABS) do
		local tab = info[data.key]

		tab.selected:SetShown(index == id)
		tab.unselected:SetShown(index ~= id)

		if index == id then
			tab:LockHighlight()
		else
			tab:UnlockHighlight()
		end
	end

	info.detailsScroll:SetShown(onBoss and id == ABILITIES_TAB)
end

---Opens a search result: its instance on the right tab, and for a boss, an ability or an item that boss's page on the
---Abilities or Loot tab, an ability expanded and scrolled into view.
---@param result table from `Options.Search`
function Window:OpenResult(result)
	local instance = result.instance
	local tab = instance.raid and 2 or 1

	self:SelectTab(tab)
	self:OpenInstance(instance)

	if result.kind == "INSTANCE" then
		return
	end

	self.sideTab = result.kind == "ITEM" and LOOT_TAB or ABILITIES_TAB
	self:OpenBoss(result.boss)

	if result.kind == "ABILITY" then
		local details = (self.frame --[[@as AUIEncounterJournalFrame]]).encounter.info.detailsScroll

		Abilities:Focus(result.id, details)
	end
end

---@return boolean
function Window:IsShown()
	return self.frame ~= nil and self.frame:IsShown()
end

function Window:Open()
	if not self.frame then
		self:Create()
	end

	ShowUIPanel(self.frame --[[@as AUIEncounterJournalFrame]])
end

function Window:Close()
	if self:IsShown() then
		HideUIPanel(self.frame)
	end
end

function Window:Toggle()
	if self:IsShown() then
		self:Close()

		return
	end

	self:Open()
end
