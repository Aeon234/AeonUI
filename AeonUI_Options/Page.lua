---@type AUI, AUIOptions
local AUI, Options = AeonUI, select(2, ...)

local Store = AUI.Store

-- How far under the page's top edge the divider is, in units.
local DIVIDER_TOP = 50

-- The tab row: where its first tab starts, how far under the page's top edge its line is, how tall a tab's button is,
-- what lies between two tabs and what a tab keeps free beside its text, both sides together. In units.
local TABS_LEFT = 7
local TABS_BOTTOM = 82
local TAB_HEIGHT = 30
local TAB_GAP = 5
local TAB_PADDING = 40

-- The color of the line under the tabs, #FFBE82 at 28%.
local TABS_LINE = { 1, 190 / 255, 130 / 255, 0.28 }

-- How far under the page's top edge the first row starts with tabs, and what the rows keep free at the right, in
-- units.
local ROWS_TOP_TABBED = 94
local ROWS_RIGHT = 20

---A tab of the client's Settings panel, with the fields and methods of its template that the page uses.
---@class AUIOptionsTabButton : Button
---@field Text FontString
---@field over boolean? the template's: the cursor is on the tab
---@field IsSelected fun(self: AUIOptionsTabButton): boolean
---@field SetSelected fun(self: AUIOptionsTabButton, selected: boolean)
---@field OnSelected fun(self: AUIOptionsTabButton, selected: boolean) the template calls it when the selection changes

---A tab of the window's own page, which is built by hand and has no rows of settings.
---@class AUIOptionsOwnTab : AUIPageTab
---@field build fun(body: Frame): fun() creates the tab's content in its frame and returns what reads it again

---A section's header among a part's rows.
---@class AUIOptionsHeader : Frame
---@field gate AUISetting? the section's
---@field setting nil

---The rows of one tab, or all of a page without tabs.
---@class AUIOptionsPagePart
---@field id string? the tab's id; nil on a page without tabs
---@field gate AUISetting? the tab's
---@field body Frame holds the rows
---@field rows (AUIOptionsRow|AUIOptionsHeader)[]
---@field button AUIOptionsTabButton? the tab's button
---@field refresh fun()? reads the content of a tab that was built by hand

---One page of the settings window, built from a page's declaration: a title, then tabs or a divider, then rows.
---@class AUIOptionsPage : Frame
---@field page AUIPage
---@field parts AUIOptionsPagePart[]
---@field gates table<AUISetting, boolean> the page's gate and those of its tabs and sections
---@field shown AUIOptionsPagePart! the part on screen, set by `SetTab`
---@field mark Texture? lies behind the row search has found, until the page shows a tab again
local PageMixin = {}
Options.PageMixin = PageMixin

---Gives a tab's text the size of the window's other text. The template draws it smaller.
---@param button AUIOptionsTabButton
local function PaintTab(button)
	button.Text:SetFontObject((button:IsSelected() or button.over) and "GameFontHighlight" or "GameFontNormal")
end

---@param button AUIOptionsTabButton
---@param selected boolean
local function OnTabSelected(button, selected)
	MinimalTabMixin.OnSelected(button, selected)
	PaintTab(button)
end

---Creates a tab's button, right of the one before it.
---@param self AUIOptionsPage
---@param tab AUIPageTab
---@param previous AUIOptionsTabButton?
---@return AUIOptionsTabButton
local function CreateTab(self, tab, previous)
	local button = CreateFrame("Button", nil, self, "MinimalTabTemplate") --[[@as AUIOptionsTabButton]]

	button.OnSelected = OnTabSelected
	button:HookScript("OnEnter", PaintTab)
	button:HookScript("OnLeave", PaintTab)
	-- The template's own click would deselect the tab that is selected.
	button:SetScript("OnClick", function()
		Options.Window:Open(self.page.id, tab.id)
	end)
	-- The template takes its text and its width from a key the client sets before the frame loads.
	button.Text:SetText(tab.label)
	PaintTab(button)
	button:SetSize(button.Text:GetStringWidth() + TAB_PADDING, TAB_HEIGHT)

	if previous then
		button:SetPoint("BOTTOMLEFT", previous, "BOTTOMRIGHT", TAB_GAP, 0)
	else
		button:SetPoint("BOTTOMLEFT", self, "TOPLEFT", TABS_LEFT, -TABS_BOTTOM)
	end

	return button
end

---Creates the rows of a tab, or of a page without tabs, hidden. A section's gate joins the page's gates.
---@param self AUIOptionsPage
---@param items (AUISetting|AUIPageHeader)[]
---@param top number how far under the page's top edge the first row starts
---@param write fun(setting: AUISetting, value: any) what a row writes through
---@return AUIOptionsPagePart
local function CreatePart(self, items, top, write)
	local body = CreateFrame("Frame", nil, self)
	local rows = {}

	body:Hide()
	body:SetPoint("TOPLEFT", 0, -top)
	body:SetPoint("BOTTOMRIGHT", -ROWS_RIGHT, 0)

	for index, item in ipairs(items) do
		local row = CreateFrame("Frame", nil, body)

		if item.header then
			---@cast row AUIOptionsHeader
			Options.Rows:Header(row, item.header)
			row.gate = item.gate

			if item.gate then
				self.gates[item.gate] = true
			end
		else
			---@cast row AUIOptionsRow
			Mixin(row, Options.RowMixin):Init(item --[[@as AUISetting]], write)
		end

		if index == 1 then
			row:SetPoint("TOPLEFT")
			row:SetPoint("TOPRIGHT")
		else
			row:SetPoint("TOPLEFT", rows[index - 1], "BOTTOMLEFT", 0, -Options.Rows.spacing)
			row:SetPoint("TOPRIGHT", rows[index - 1], "BOTTOMRIGHT", 0, -Options.Rows.spacing)
		end

		rows[index] = row
	end

	return { body = body, rows = rows }
end

---Creates the page's parts. The caller places the page; `SetTab` then shows a tab.
---@param page AUIPage
function PageMixin:Init(page)
	local title = self:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
	local line = self:CreateTexture(nil, "ARTWORK")
	local tabs = page.tabs

	-- A value the store refuses changes nothing, and the row then shows the old one. A gate turns a frame or a cast bar on
	-- or off, which a frame in test mode does not follow: test mode ends before the write and starts again after it.
	local function Write(setting, value)
		local gate = self.gates[setting]

		if gate then
			AUI.Test:Hide()
		end

		local ok, reason = Store:Set(setting, value)

		if not ok and reason then
			AUI:Print("%s", reason)
		end

		if gate then
			Options.Window:ShowTest()
		end

		self:Refresh()
	end

	self.page, self.parts, self.gates = page, {}, {}

	if page.gate then
		self.gates[page.gate] = true
	end

	title:SetPoint("TOPLEFT", Options.Rows.titleLeft, -Options.Rows.titleTop)
	title:SetText(page.label)

	if not tabs then
		line:SetAtlas("Options_HorizontalDivider", true)
		line:SetPoint("TOP", 0, -DIVIDER_TOP)
		-- A page with tabs has a list of them; one without has rows.
		self.parts[1] = CreatePart(self, page.rows --[[@as (AUISetting|AUIPageHeader)[] ]], Options.Rows.rowsTop, Write)

		return
	end

	line:SetColorTexture(unpack(TABS_LINE))
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", TABS_LEFT, -TABS_BOTTOM)
	line:SetPoint("TOPRIGHT", 0, -TABS_BOTTOM)

	for index, tab in ipairs(tabs) do
		local part = CreatePart(self, tab.rows, ROWS_TOP_TABBED, Write)
		local previous = self.parts[index - 1]
		local build = (tab --[[@as AUIOptionsOwnTab]]).build

		part.id, part.gate = tab.id, tab.gate

		if build then
			part.refresh = build(part.body)
		elseif tab.designer then
			part.refresh = Options.Designer:Build(part.body, tab.designer)
		end

		if tab.gate then
			self.gates[tab.gate] = true
		end

		part.button = CreateTab(self, tab, previous and previous.button)
		self.parts[index] = part
	end
end

---Shows a tab and reads its rows. A page that has no tab of that id shows its first, and a page without tabs its rows.
---@param id string?
---@return string? id the id of the tab on screen; nil on a page without tabs
function PageMixin:SetTab(id)
	local chosen = self.parts[1]

	for _, part in ipairs(self.parts) do
		if part.id == id then
			chosen = part
		end
	end

	if self.mark then
		self.mark:Hide()
	end

	for _, part in ipairs(self.parts) do
		part.body:SetShown(part == chosen)

		if part.button then
			part.button:SetSelected(part == chosen)
		end
	end

	self.shown = chosen
	self:Refresh()

	return chosen.id
end

---Marks the row of a setting on the tab on screen, which search has found. The mark stays until the page shows a tab
---again.
---@param setting AUISetting
function PageMixin:Mark(setting)
	for _, row in ipairs(self.shown.rows) do
		if row.setting == setting then
			local mark = self.mark

			if not mark then
				mark = self:CreateTexture(nil, "BACKGROUND")
				mark:SetColorTexture(1, 1, 1, Options.Rows.markAlpha)
				self.mark = mark
			end

			mark:SetAllPoints(row)
			mark:Show()

			return
		end
	end
end

---Reads the rows on screen again. A row is grayed while the page's gate or its tab's gate is off, unless it is that
---gate's own row. A row under a header with a gate follows that gate alone. A row whose setting says it does nothing as
---things are is grayed too. A tab that was built by hand reads its own content.
function PageMixin:Refresh()
	local part = self.shown
	local pageGate, tabGate = self.page.gate, part.gate
	local pageOn = not pageGate or Store:Get(pageGate) == true
	local tabOn = not tabGate or Store:Get(tabGate) == true
	-- The gate of the section the rows are in, and whether it is on.
	local sectionGate, sectionOn

	for _, row in ipairs(part.rows) do
		local setting = row.setting

		if not setting then
			sectionGate = row.gate
			sectionOn = sectionGate ~= nil and Store:Get(sectionGate) == true
		else
			local on

			if sectionGate then
				on = sectionOn or setting == sectionGate
			else
				on = (pageOn or setting == pageGate) and (tabOn or setting == tabGate)
			end

			row:Refresh(on and not (setting.off and setting.off()))
		end
	end

	if part.refresh then
		part.refresh()
	end
end
