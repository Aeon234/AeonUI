local AUI = select(2, ...)

local L = AUI.L
local Options = AUI.EncounterJournalOptions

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

---@class AUIEncounterInstanceButton : Button
---@field name FontString
---@field bgImage Texture
---@field instance table? the instance it opens

---@class AUIEncounterInstanceSelect : Frame
---@field bg Texture
---@field Title FontString
---@field ScrollBox WowScrollBoxList
---@field ScrollBar EventFrame

---@class AUIEncounterBossButton : Button
---@field creature Texture
---@field boss table? the boss it shows

---@class AUIEncounterLorePage : Frame
---@field loreBG Texture
---@field titleBG Texture
---@field title FontString
---@field LoreScrollingFont ScrollingFontTemplate
---@field LoreScrollBar EventFrame

---@class AUIEncounterInstanceIcon : Button
---@field icon Texture

---@class AUIEncounterInfo : Frame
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
---@field Tabs Button[]

---The journal's window (`AeonUIEncounterJournal`), built on first open from `AeonUIEncounterJournalTemplate`: the nav
---bar, the Dungeons and Raids tabs, the instance grid and each instance's page.
---@class AUIEncounterJournalWindow
---@field frame AUIEncounterJournalFrame? the window, once built
---@field lists table<string, table[]> each tab's instances, by `Options.TABS` kind
---@field selectedTab integer? the shown tab's ID
---@field instance table? the instance the page shows
local Window = {
	lists = {},
}
AUI.EncounterJournalWindow = Window

---Places an instance's picture: Blizzard's button art, else its loading screen whole, else Blizzard's default.
---@param texture Texture
---@param instance table
local function SetPicture(texture, instance)
	local picture, coords = instance.button or DEFAULT_BUTTON, BUTTON_COORDS

	if not instance.button and instance.art then
		picture, coords = instance.art, LOADING_SCREEN_COORDS
	end

	texture:SetTexture(picture)
	texture:SetTexCoord(unpack(coords))
end

---@param button AUIEncounterInstanceButton
local function OnInstanceClick(button)
	Window:OpenInstance(button.instance --[[@as table]])
	PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN)
end

---@param button AUIEncounterInstanceButton
---@param instance table
local function InitializeButton(button, instance)
	button.name:SetText(Options.InstanceName(AUI.JournalData, instance))
	SetPicture(button.bgImage, instance)
	button.instance = instance
	button:SetScript("OnClick", OnInstanceClick)
end

---@param button AUIEncounterBossButton
---@param boss table
local function InitializeBossButton(button, boss)
	button:SetText(Options.BossName(AUI.JournalData, boss))
	button.creature:SetTexture(boss.portrait or DEFAULT_BOSS)
	button.boss = boss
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

	self.instance = instance
	frame.instanceSelect:Hide()
	encounter:Show()

	lore.title:SetText(name)
	lore.titleBG:SetWidth(lore.title:GetStringWidth() + 80)
	lore.loreBG:SetTexture(instance.loreImage or DEFAULT_LORE)
	lore.LoreScrollingFont:SetText(Options.Lore(AUI.JournalData, instance) or "")
	lore.LoreScrollBar:SetShown(lore.LoreScrollingFont:HasScrollableExtent())

	info.instanceTitle:SetText(name)
	SetPicture(info.instanceButton.icon, instance)
	info.BossesScrollBox:SetDataProvider(CreateDataProvider(Options.Bosses(instance)))

	if not noButton then
		NavBar_AddButton(frame.navBar, {
			name = name,
			OnClick = function()
				self:OpenInstance(self.instance --[[@as table]], true)
			end,
			listFunc = InstanceEntries,
		})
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
