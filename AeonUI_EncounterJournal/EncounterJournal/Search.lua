local AUI = select(2, ...)

local Options = AUI.EncounterJournalOptions

local GENERIC_CREATURE = "Interface/EncounterJournal/UI-EJ-GenericSearchCreature"
local DEFAULT_BUTTON = "Interface/EncounterJournal/UI-EJ-DUNGEONBUTTON-Default"
-- An instance's square inside its button picture, as Retail crops it for search results.
local INSTANCE_ICON_COORDS = { 0.16796875, 0.51171875, 0.03125, 0.71875 }
local FULL_COORDS = { 0, 1, 0, 1 }
local TYPE_TEXT = {
	INSTANCE = ENCOUNTER_JOURNAL_INSTANCE,
	BOSS = ENCOUNTER_JOURNAL_ENCOUNTER,
	ABILITY = ENCOUNTER_JOURNAL_ABILITY,
	ITEM = ENCOUNTER_JOURNAL_ITEM,
}
-- The positions in a `notYet` entry: facts for items the client cannot describe.
local FACT_QUALITY, FACT_ICON, FACT_NAME = 5, 6, 7

---@class AUIEncounterSearchRow : Button
---@field icon Texture
---@field name FontString
---@field path FontString? the full results' instance and boss
---@field resultType FontString? the full results' kind
---@field result table? the search result it shows
---@field link string? an item result's link, for its tooltip

---@class AUIEncounterSearchBox : EditBox, SearchBoxListMixin

---@class AUIEncounterSearchResults : Frame
---@field TitleText FontString
---@field ScrollBox WowScrollBoxList
---@field ScrollBar EventFrame

---The search box over the journal and its results, searched in the journal's own data as the player types: instances,
---bosses, abilities and items, in a five-row preview under the box and Retail's full results popup. Spell names come
---from the client's spell data; an item counts once the client has it cached or the data names it, and the first search
---asks the client for the rest. Nothing runs between keystrokes.
---@class AUIEncounterSearch
---@field box AUIEncounterSearchBox? set up with the window
---@field popup AUIEncounterSearchResults? the full results
---@field entries table[]? the search index, made on the first search
---@field results table[] the current results
---@field select fun(result: table)? opens a result in the journal
local Search = {
	results = {},
}
AUI.EncounterJournalSearch = Search

---@param entry table
---@return string? name
local function NameOf(entry)
	local data = AUI.JournalData

	if entry.kind == "INSTANCE" then
		return Options.InstanceName(data, entry.instance)
	elseif entry.kind == "BOSS" then
		return Options.BossName(data, entry.boss)
	elseif entry.kind == "ABILITY" then
		return C_Spell.GetSpellName(entry.id)
	end

	local facts = data.notYet[entry.id]

	if C_Item.IsItemDataCachedByID(entry.id) then
		return C_Item.GetItemNameByID(entry.id)
	end

	return facts and facts[FACT_NAME]
end

---@param result table
---@return string? path the instance, and for a boss's ability or item the boss too, as Retail writes it
local function PathOf(result)
	local data = AUI.JournalData
	local instance = Options.InstanceName(data, result.instance)

	if result.kind == "BOSS" then
		return instance
	elseif result.kind ~= "INSTANCE" then
		return instance .. " > " .. Options.BossName(data, result.boss)
	end
end

---Shows a result's icon, name and link on a preview or full results row.
---@param row AUIEncounterSearchRow
---@param result table
local function Fill(row, result)
	local icon, coords, name, link = nil, FULL_COORDS, result.name, nil

	if result.kind == "INSTANCE" then
		icon, coords = result.instance.button or DEFAULT_BUTTON, INSTANCE_ICON_COORDS
	elseif result.kind == "BOSS" then
		icon = GENERIC_CREATURE
	elseif result.kind == "ABILITY" then
		icon = C_Spell.GetSpellTexture(result.id)
	else
		local facts = AUI.JournalData.notYet[result.id]
		local _, itemLink, quality, _, _, _, _, _, _, texture = C_Item.GetItemInfo(result.id)

		link, icon = itemLink, texture or facts and facts[FACT_ICON]
		quality = quality or facts and facts[FACT_QUALITY]

		if quality then
			name = ITEM_QUALITY_COLORS[quality].hex .. name .. FONT_COLOR_CODE_CLOSE
		end
	end

	row.icon:SetTexture(icon)
	row.icon:SetTexCoord(unpack(coords))
	row.name:SetText(name)
	row.result, row.link = result, link
end

---@param row AUIEncounterSearchRow
local function ShowItemTooltip(row)
	if row.link then
		local info = CreateBaseTooltipInfo("GetHyperlink", row.link)

		info.compareItem = true
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:ProcessInfo(info)
	end
end

---@param row AUIEncounterSearchRow
local function Open(row)
	if row.result and Search.select then
		Search.select(row.result)
	end

	Search:ClosePopup()
end

---@param button AUIEncounterSearchRow
---@param result table
local function InitializeFullRow(button, result)
	Fill(button, result);
	(button.path --[[@as FontString]]):SetText(PathOf(result) or "");
	(button.resultType --[[@as FontString]]):SetText(TYPE_TEXT[result.kind])

	if not button.ready then
		button.ready = true
		button:SetScript("OnEnter", ShowItemTooltip)
		button:SetScript("OnLeave", GameTooltip_Hide)
		button:SetScript("OnClick", function()
			Open(button)
			PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN)
		end)
	end
end

---Builds the index on the first search and asks the client for the loot items it has not cached.
function Search:Index()
	if self.entries then
		return
	end

	self.entries = Options.SearchIndex(AUI.JournalData)

	for _, entry in ipairs(self.entries) do
		if entry.kind == "ITEM" and not C_Item.IsItemDataCachedByID(entry.id) then
			C_Item.RequestLoadItemDataByID(entry.id)
		end
	end
end

---Searches the current text and refreshes the preview, or the full results while they show.
function Search:Update()
	local box = self.box --[[@as AUIEncounterSearchBox]]

	if not box:IsCurrentTextValidForSearch() then
		self.results = {}
		box:HideSearchPreview()
		self:ClosePopup()

		return
	end

	self:Index()
	self.results = Options.Search(self.entries --[[@as table[] ]], box:GetText(), NameOf)

	if (self.popup --[[@as AUIEncounterSearchResults]]):IsShown() then
		self:ShowAll()

		return
	end

	for index, button in ipairs(box:GetButtons()) do
		local row = button --[[@as AUIEncounterSearchRow]]
		local result = self.results[index]

		if result then
			Fill(row, result)
			row:Show()
		else
			row:Hide()
		end
	end

	if #self.results == 0 then
		box:HideSearchPreview()

		return
	end

	box:UpdateSearchPreview(true, true, #self.results)
end

---Shows every result in the full results popup and closes the preview.
function Search:ShowAll()
	local box, popup = self.box --[[@as AUIEncounterSearchBox]], self.popup --[[@as AUIEncounterSearchResults]]

	if #self.results == 0 then
		popup:Hide()

		return
	end

	popup.TitleText:SetText(ENCOUNTER_JOURNAL_SEARCH_RESULTS:format(box:GetText(), #self.results))
	popup:Show()
	popup.ScrollBox:SetDataProvider(CreateDataProvider(self.results))
	box:Close()
end

function Search:ClosePopup()
	if self.popup then
		self.popup:Hide()
	end
end

---Empties the box and closes the preview and the full results.
function Search:Clear()
	local box = self.box

	if box then
		box:SetText("")
		box:HideSearchPreview()
	end

	self:ClosePopup()
end

---@param box AUIEncounterSearchBox
---@param popup AUIEncounterSearchResults
function Search:Setup(box, popup)
	self.box, self.popup = box, popup
	box:SetSearchResultsFrame(popup)
	box:SetScript("OnTextChanged", function(edit)
		SearchBoxListMixin.OnTextChanged(edit)
		self:Update()
	end)
	box:SetScript("OnEditFocusGained", function(edit)
		SearchBoxListMixin.OnFocusGained(edit)
		self:Update()
	end)

	for _, button in ipairs(box:GetButtons()) do
		local row = button --[[@as AUIEncounterSearchRow]]

		row:SetScript("OnEnter", function()
			SearchBoxListElementMixin.OnEnter(row)
			ShowItemTooltip(row)
		end)
		row:SetScript("OnLeave", GameTooltip_Hide)
		row:SetScript("OnClick", function()
			SearchBoxListElementMixin.OnClick(row)
			Open(row)
		end)
	end

	box:GetAllResultsButton():SetScript("OnClick", function(button)
		self:ShowAll()
		SearchBoxListElementMixin.OnClick(button)
	end)

	local view = CreateScrollBoxListLinearView()

	view:SetElementInitializer("AeonUIEncounterSearchLGTemplate", InitializeFullRow)
	ScrollUtil.InitScrollBoxListWithScrollBar(popup.ScrollBox, popup.ScrollBar, view)
end
