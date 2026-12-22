---@type AUI, AUIOptions
local AUI, Options = AeonUI, select(2, ...)

local L = AUI.L
local Rows = Options.Rows

-- The box: its size, and how far its right end lies from the window's right edge, in units.
local BOX_WIDTH = 220
local BOX_HEIGHT = 20
local BOX_RIGHT = 24

-- The result list: what it keeps free at the right for the scroll bar, a result's height, where a result's text starts
-- and how much further in a place of a setting that is listed once for several places starts. In units.
local LIST_RIGHT = 24
local RESULT_HEIGHT = 26
local RESULT_LEFT = 12
local PLACE_INDENT = 20

-- How many places a setting has before it is one result that opens.
local GROUP_FROM = 3

-- What stands between the parts of a result's place.
local PATH_BREAK = " » "

-- A found word's rank by where it was found: as a whole word of the label, at the start of one, inside one, in a choice
-- or a keyword, in the tooltip.
local WHOLE, START, INSIDE, CHOICE, TIP = 1, 2, 3, 4, 5

---One thing search can find: a page, a tab, or a setting at one place.
---@class AUIOptionsSearchEntry
---@field label string what the result shows
---@field path string where it is: the group, the page, the tab and the section that hold it
---@field page AUIPage
---@field tab string? the id of the tab it is or is on
---@field setting AUISetting? nil for a page and a tab
---@field own string the label, in small letters
---@field more string a setting's choices and keywords, in small letters
---@field tip string a setting's tooltip, in small letters
---@field place string the names of what holds it, in small letters: found there, a word narrows the search only

---One row of the result list: an entry, or a setting with several places, which opens to a row for each.
---@class AUIOptionsSearchRow
---@field entry AUIOptionsSearchEntry? nil for a setting with several places
---@field label string
---@field rank number
---@field places AUIOptionsSearchRow[]? a row for each place
---@field at integer? where the row was found among the rows, which orders rows of one rank
---@field open boolean? whether the places are listed under it
---@field placed boolean? whether the row is one of those places

---A result's button.
---@class AUIOptionsSearchButton : Button
---@field label FontString! made with `path` and `chosen` the first time the list hands the button out
---@field path FontString!
---@field chosen Texture! shown on the result the keys are on
---@field GetElementData fun(self: AUIOptionsSearchButton): AUIOptionsSearchRow the list's: the row the button shows

---The client's list, with the methods of its mixin that search uses.
---@class AUIOptionsSearchList : Frame
---@field SetDataProvider fun(self: AUIOptionsSearchList, provider: table, retainScrollPosition: boolean?)
---@field ForEachFrame fun(self: AUIOptionsSearchList, func: fun(button: AUIOptionsSearchButton))
---@field ScrollToElementData fun(self: AUIOptionsSearchList, row: table, alignment: number)

---Search over the declared pages. Nothing of it exists until the window is created, the index is built from the
---declarations the first time the box holds text, and nothing runs while the box is empty.
---@class AUIOptionsSearch
---@field box EditBox! created with the window
---@field host Frame! the page area
---@field index AUIOptionsSearchEntry[]? built by the first search
---@field view Frame? the result list's frame, created by the first search
---@field title FontString!
---@field none FontString! the line that says nothing was found
---@field scrollBox AUIOptionsSearchList!
---@field rows AUIOptionsSearchRow[] the rows of the last search, without the places of rows that are not open
---@field chosen AUIOptionsSearchRow? the row the keys are on
local Search = { rows = {} }
Options.Search = Search

---Adds a page's entry, its tabs' and those of the settings among their rows.
---@param index AUIOptionsSearchEntry[]
---@param page AUIPage
local function AddPage(index, page)
	local group = page.group
	-- A page named as its group is named once.
	local pagePath = group and group ~= page.label and group .. PATH_BREAK .. page.label or page.label

	---@param label string
	---@param path string
	---@param tab AUIPageTab?
	---@param setting AUISetting?
	local function Add(label, path, tab, setting)
		local more, tip = {}, ""

		if setting then
			for _, value in ipairs(setting.values or {}) do
				more[#more + 1] = setting.names and setting.names[value] or value
			end

			more[#more + 1] = setting.keywords
			tip = setting.tip or ""
		end

		index[#index + 1] = {
			label = label,
			path = path,
			page = page,
			tab = tab and tab.id,
			setting = setting,
			own = label:lower(),
			more = table.concat(more, " "):lower(),
			tip = tip:lower(),
			place = path:lower(),
		}
	end

	---@param rows (AUISetting|AUIPageHeader)[]
	---@param path string
	---@param tab AUIPageTab?
	local function AddRows(rows, path, tab)
		local section = path

		for _, row in ipairs(rows) do
			if row.header then
				section = path .. PATH_BREAK .. row.header
			else
				---@cast row AUISetting
				Add(row.label --[[@as string]], section, tab, row)
			end
		end
	end

	Add(page.label, group and group ~= page.label and group or "")

	if page.rows then
		AddRows(page.rows, pagePath)
	end

	for _, tab in ipairs(page.tabs or {}) do
		Add(tab.label, pagePath, tab)
		AddRows(tab.rows, pagePath .. PATH_BREAK .. tab.label, tab)
	end
end

---Builds the index from every declared page and the window's own.
---@return AUIOptionsSearchEntry[]
function Search:BuildIndex()
	local index = {}

	for _, page in ipairs(AUI.Pages.list) do
		AddPage(index, page)
	end

	AddPage(index, Options.Profiles)

	return index
end

---Returns how well a word is found in a label: as a whole word, at the start of one, or inside one.
---@param label string in small letters
---@param word string in small letters
---@return number? rank nil when the label does not have the word
local function RankInLabel(label, word)
	local best
	local from = 1

	while true do
		local first, last = label:find(word, from, true)

		if not first then
			return best
		end

		---@cast last -nil
		local starts = first == 1 or not label:sub(first - 1, first - 1):find("%w")
		local ends = last == #label or not label:sub(last + 1, last + 1):find("%w")
		local rank = starts and (ends and WHOLE or START) or INSIDE

		best = math.min(best or rank, rank)
		from = first + 1
	end
end

---Returns an entry's rank for the words of a search: that of the word found worst among those found in the entry itself.
---Every word must be found, in the entry or in the names of what holds it, and one at least in the entry.
---@param entry AUIOptionsSearchEntry
---@param words string[] in small letters
---@return number? rank nil when the entry is no result
local function Rank(entry, words)
	local worst

	for _, word in ipairs(words) do
		local rank = RankInLabel(entry.own, word)

		if not rank and entry.more:find(word, 1, true) then
			rank = CHOICE
		elseif not rank and entry.tip:find(word, 1, true) then
			rank = TIP
		end

		if rank then
			worst = math.max(worst or rank, rank)
		elseif not entry.place:find(word, 1, true) then
			return nil
		end
	end

	return worst
end

---Returns the rows for a search: pages and tabs first, then settings, each kind by rank, then the shorter label, then
---in the order of the pages. A setting found at several places is one row, at its first place, which holds a row for
---each place.
---@param index AUIOptionsSearchEntry[]
---@param text string
---@return AUIOptionsSearchRow[]
function Search:Find(index, text)
	local words, found, count = {}, {}, {}

	for word in text:lower():gmatch("%S+") do
		words[#words + 1] = word
	end

	for _, entry in ipairs(index) do
		local rank = Rank(entry, words)

		if rank then
			-- Pages and tabs come before every setting.
			found[#found + 1] = { entry = entry, label = entry.label, rank = entry.setting and rank + TIP or rank }

			-- Counted among settings alone, so a page or a tab of the same name is a row of its own.
			if entry.setting then
				count[entry.label] = (count[entry.label] or 0) + 1
			end
		end
	end

	local rows, groups = {}, {}

	for _, row in ipairs(found) do
		local label = row.label

		if count[label] and count[label] >= GROUP_FROM then
			local group = groups[label]

			if not group then
				group = { label = label, rank = row.rank, places = {}, at = #rows + 1 }
				groups[label] = group
				rows[#rows + 1] = group
			end

			row.placed = true
			group.places[#group.places + 1] = row
			group.rank = math.min(group.rank, row.rank)
		else
			row.at = #rows + 1
			rows[#rows + 1] = row
		end
	end

	table.sort(rows, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		elseif #a.label ~= #b.label then
			return #a.label < #b.label
		end

		return a.at < b.at
	end)

	return rows
end

---Returns the rows on screen: the found rows, with the places of each one that is open under it.
---@param rows AUIOptionsSearchRow[]
---@return AUIOptionsSearchRow[]
local function Flatten(rows)
	local shown = {}

	for _, row in ipairs(rows) do
		shown[#shown + 1] = row

		if row.open then
			for _, place in ipairs(row.places) do
				shown[#shown + 1] = place
			end
		end
	end

	return shown
end

---Returns the pages a setting with several places is on, each named once, in the order found.
---@param places AUIOptionsSearchRow[]
---@return string
local function PageNames(places)
	local names, seen = {}, {}

	for _, place in ipairs(places) do
		-- A place is the row of an entry.
		local name = (place.entry --[[@as AUIOptionsSearchEntry]]).page.label

		if not seen[name] then
			seen[name] = true
			names[#names + 1] = name
		end
	end

	return table.concat(names, ", ")
end

---Writes a result's button: a page, a tab or a setting with where it is, a setting with several places with their
---count and their pages, or one of those places with the place alone.
---@param button AUIOptionsSearchButton
---@param row AUIOptionsSearchRow
local function InitButton(button, row)
	if not button.label then
		button.label = button:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		button.path = button:CreateFontString(nil, "ARTWORK", "GameFontDisable")
		button.chosen = button:CreateTexture(nil, "BACKGROUND")
		button.path:SetPoint("LEFT", button.label, "RIGHT", 8, 0)
		button.path:SetPoint("RIGHT", -RESULT_LEFT, 0)
		button.path:SetJustifyH("LEFT")
		button.path:SetWordWrap(false)
		button.chosen:SetAllPoints()
		button.chosen:SetColorTexture(1, 1, 1, Rows.markAlpha)
		button:SetHighlightTexture([[Interface\QuestFrame\UI-QuestTitleHighlight]], "ADD")
		button:SetScript("OnClick", function(self)
			Search:Take(self:GetElementData())
		end)
	end

	local entry, places = row.entry, row.places

	button.label:SetPoint("LEFT", RESULT_LEFT + (row.placed and PLACE_INDENT or 0), 0)

	if places then
		button.label:SetText(row.label)
		button.path:SetFormattedText(L["%d places: %s"], #places, PageNames(places))
	elseif entry then
		button.label:SetText(row.placed and entry.path or row.label)
		button.path:SetText(row.placed and "" or entry.path)
	end

	button.chosen:SetShown(row == Search.chosen)
end

---Creates the result list in the page area, hidden.
---@param self AUIOptionsSearch
---@return Frame
local function CreateView(self)
	local view = CreateFrame("Frame", nil, self.host)

	view:Hide()

	local title = view:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
	local none = view:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	local scrollBox = CreateFrame("Frame", nil, view, "WowScrollBoxList") --[[@as AUIOptionsSearchList]]
	local scrollBar = CreateFrame("EventFrame", nil, view, "MinimalScrollBar")
	local list = CreateScrollBoxListLinearView()

	view:SetAllPoints()
	title:SetPoint("TOPLEFT", Rows.titleLeft, -Rows.titleTop)
	title:SetText(SETTINGS_SEARCH_RESULTS)
	none:SetPoint("TOPLEFT", RESULT_LEFT, -Rows.rowsTop)
	none:SetPoint("RIGHT", -LIST_RIGHT, 0)
	none:SetJustifyH("LEFT")
	none:SetText(SETTINGS_SEARCH_NOTHING_FOUND)
	scrollBox:SetPoint("TOPLEFT", 0, -Rows.rowsTop)
	scrollBox:SetPoint("BOTTOMRIGHT", -LIST_RIGHT, 0)
	scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, 0)
	scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 0)
	scrollBar:SetHideIfUnscrollable(true)
	list:SetElementExtent(RESULT_HEIGHT)
	list:SetElementInitializer("Button", InitButton)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, list)
	self.title, self.none, self.scrollBox = title, none, scrollBox

	return view
end

---Lists the rows again, with the scroll position kept, and has the keys on the first row when they are on none.
---@param self AUIOptionsSearch
---@param keep boolean? whether the list stays where it is scrolled to
local function Show(self, keep)
	local shown = Flatten(self.rows)

	self.chosen = self.chosen or shown[1]
	self.none:SetShown(#shown == 0)
	self.scrollBox:SetDataProvider(CreateDataProvider(shown), keep)
end

---Follows the box's text: lists what it finds in place of the open page, or shows the page again while it is empty.
function Search:Update()
	local text = strtrim(self.box:GetText())
	-- The window has a page from its first opening on, before the box can hold text.
	local page = Options.Window.view --[[@as AUIOptionsPage]]

	if text == "" then
		if self.view then
			self.view:Hide()
		end

		page:Show()

		return
	end

	self.index = self.index or self:BuildIndex()
	self.view = self.view or CreateView(self)
	self.rows, self.chosen = self:Find(self.index, text), nil
	page:Hide()
	self.view:Show()
	Show(self)
end

---Moves the keys' row one up or down, and brings it into view.
---@param step integer 1 for down, -1 for up
function Search:Move(step)
	if not self.view or not self.view:IsShown() then
		return
	end

	local shown = Flatten(self.rows)

	for at, row in ipairs(shown) do
		if row == self.chosen then
			self.chosen = shown[at + step] or row

			break
		end
	end

	self.scrollBox:ForEachFrame(function(button)
		button.chosen:SetShown(button:GetElementData() == self.chosen)
	end)

	if self.chosen then
		self.scrollBox:ScrollToElementData(self.chosen, ScrollBoxConstants.AlignNearest)
	end
end

---Takes a row: a setting with several places opens or closes, and anything else empties the box and opens its page on
---its tab, with a found setting's row marked. With no row to take, the keyboard is given back.
---@param row AUIOptionsSearchRow? the keys' row when nil
function Search:Take(row)
	row = row or self.chosen

	if not row or not self.view or not self.view:IsShown() then
		self.box:ClearFocus()

		return
	end

	local entry = row.entry

	if not entry then
		row.open = not row.open
		self.chosen = row
		Show(self, true)

		return
	end

	self:Clear()
	Options.Window:Open(entry.page.id, entry.tab)

	if entry.setting then
		-- The page that was opened.
		(Options.Window.view --[[@as AUIOptionsPage]]):Mark(entry.setting)
	end
end

---Empties the box and gives the keyboard back, so the open page shows again.
function Search:Clear()
	local box = self.box

	if box:GetText() ~= "" then
		box:SetText("")
	end

	box:ClearFocus()
end

---Creates the box in the window's top row. Runs once, when the window is created.
---@param window Frame
---@param host Frame the page area, which the result list fills
---@param middle number how far under the window's top edge the top row's middle lies, in units
function Search:Create(window, host, middle)
	local box = CreateFrame("EditBox", nil, window, "SearchBoxTemplate")

	self.box, self.host = box, host
	box:SetSize(BOX_WIDTH, BOX_HEIGHT)
	box:SetPoint("RIGHT", window, "TOPRIGHT", -BOX_RIGHT, -middle)
	-- After the template's own, which shows and hides its clear button.
	box:HookScript("OnTextChanged", function()
		self:Update()
	end)
	box:SetScript("OnEnterPressed", function()
		self:Take()
	end)
	box:SetScript("OnEscapePressed", function()
		self:Clear()
	end)
	box:SetScript("OnArrowPressed", function(_, key)
		if key == "UP" or key == "DOWN" then
			self:Move(key == "DOWN" and 1 or -1)
		end
	end)
	box:HookScript("OnHide", box.ClearFocus)
end
