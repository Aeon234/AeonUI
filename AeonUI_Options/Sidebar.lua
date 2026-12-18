---@type AUI, AUIOptions
local AUI, Options = AeonUI, select(2, ...)

-- The sidebar's width, in units, and how far its art reaches left of it: an entry's highlight is wider than the entry.
local WIDTH = 199
local BLEED = 6

-- A group's header: its height, where its name starts and how far inside its right edge its arrow ends, in units.
local HEADER_HEIGHT = 30
local HEADER_TEXT = 20
local HEADER_ARROW = 22

-- An entry: its size, what lies above it, the glyph's size and where the glyph and the name start, in units.
local ENTRY_WIDTH = 175
local ENTRY_HEIGHT = 20
local ENTRY_GAP = 2
local GLYPH_SIZE = 16
local GLYPH_LEFT = 12
local ENTRY_TEXT = 36

-- What lies between two groups, in units.
local GROUP_GAP = 8

---One page's line in the sidebar.
---@class AUIOptionsEntry : Button
---@field back Texture the highlight, for the entry under the cursor and the selected one
---@field label FontString
---@field selected boolean?
---@field over boolean?

---A group of the sidebar: its header, which folds it on a click, and its entries.
---@class AUIOptionsGroup
---@field frame Frame clips the header's art to the group
---@field arrow Texture
---@field entries AUIOptionsEntry[]
---@field folded boolean not stored, so a group is open after a login

---The settings window's list of pages, by group, with the entry of the window's own page pinned under it. It is built
---once, from the pages declared by then.
---@class AUIOptionsSidebar
---@field frame Frame! set by `Create`
---@field groups AUIOptionsGroup[] in the order the groups first appear among the pages
---@field entries table<string, AUIOptionsEntry> by page id, the pinned one included
local Sidebar = { groups = {}, entries = {} }
Options.Sidebar = Sidebar

---Draws an entry as selected, as under the cursor, or plain.
---@param entry AUIOptionsEntry
local function PaintEntry(entry)
	local back = entry.back

	entry.label:SetFontObject(entry.selected and "GameFontHighlight" or "GameFontNormal")
	back:SetShown(entry.selected or entry.over or false)

	if entry.selected then
		back:SetAtlas("Options_List_Active", true)
	elseif entry.over then
		back:SetAtlas("Options_List_Hover", true)
	end
end

---@param entry AUIOptionsEntry
local function OnEntryEnter(entry)
	entry.over = true
	PaintEntry(entry)
end

---@param entry AUIOptionsEntry
local function OnEntryLeave(entry)
	entry.over = false
	PaintEntry(entry)
end

---Stacks the groups from the top, each as tall as its header and the entries it shows.
---@param self AUIOptionsSidebar
local function Layout(self)
	local top = 0

	for _, group in ipairs(self.groups) do
		local count = group.folded and 0 or #group.entries
		local height = HEADER_HEIGHT + count * (ENTRY_GAP + ENTRY_HEIGHT)

		group.frame:SetPoint("TOPLEFT", self.frame, "TOPLEFT", -BLEED, -top)
		group.frame:SetSize(BLEED + WIDTH, height)
		group.arrow:SetAtlas(group.folded and "Options_ListExpand_Right" or "Options_ListExpand_Right_Expanded", true)

		for _, entry in ipairs(group.entries) do
			entry:SetShown(not group.folded)
		end

		top = top + height + GROUP_GAP
	end
end

---Creates a group with its header.
---@param self AUIOptionsSidebar
---@param name string
---@return AUIOptionsGroup
local function CreateGroup(self, name)
	local frame = CreateFrame("Frame", nil, self.frame)
	local header = CreateFrame("Button", nil, frame)
	local art = header:CreateTexture(nil, "ARTWORK")
	local label = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightMedium")
	local group = { frame = frame, arrow = header:CreateTexture(nil, "OVERLAY"), entries = {}, folded = false }

	frame:SetClipsChildren(true)
	header:SetPoint("TOPLEFT", BLEED, 0)
	header:SetSize(WIDTH, HEADER_HEIGHT)
	header:SetScript("OnClick", function()
		group.folded = not group.folded
		Layout(self)
	end)
	-- The art is taller than the header and lies behind the group's entries.
	art:SetAtlas("Options_CategoryHeader_1", true)
	art:SetPoint("TOPLEFT")
	label:SetPoint("LEFT", HEADER_TEXT, -1)
	label:SetText(name)
	group.arrow:SetPoint("RIGHT", -HEADER_ARROW, 0)

	return group
end

---Creates a page's entry. The caller places it.
---@param parent Frame clips the entry's highlight, which is wider than the entry
---@param page AUIPage
---@return AUIOptionsEntry
local function CreateEntry(parent, page)
	local entry = CreateFrame("Button", nil, parent) --[[@as AUIOptionsEntry]]
	local glyph = entry:CreateTexture(nil, "ARTWORK")

	entry.back = entry:CreateTexture(nil, "BACKGROUND")
	entry.label = entry:CreateFontString(nil, "ARTWORK", "GameFontNormal")

	entry:SetSize(ENTRY_WIDTH, ENTRY_HEIGHT)
	entry:SetScript("OnEnter", OnEntryEnter)
	entry:SetScript("OnLeave", OnEntryLeave)
	entry:SetScript("OnClick", function()
		Options.Window:Open(page.id)
	end)
	entry.back:SetPoint("CENTER")
	entry.back:Hide()
	glyph:SetAtlas(page.glyph)
	glyph:SetSize(GLYPH_SIZE, GLYPH_SIZE)
	glyph:SetPoint("LEFT", GLYPH_LEFT, 0)
	entry.label:SetPoint("LEFT", ENTRY_TEXT, 1)
	entry.label:SetText(page.label)

	return entry
end

---Creates the sidebar with a group for each one the pages name and an entry for each page, and the entry of the window's
---own page at its bottom edge. Runs once, when the window is created.
---@param window Frame
---@param left number where the sidebar lies in the window, in units
---@param top number
---@param bottom number
function Sidebar:Create(window, left, top, bottom)
	local frame = CreateFrame("Frame", nil, window)
	local foot = CreateFrame("Frame", nil, frame)
	local own = Options.Profiles
	local pinned = CreateEntry(foot, own)
	local byName = {}

	self.frame = frame
	frame:SetPoint("TOPLEFT", left, -top)
	frame:SetPoint("BOTTOMLEFT", left, bottom)
	frame:SetWidth(WIDTH)

	for _, page in ipairs(AUI.Pages.list) do
		local group = byName[page.group]

		if not group then
			group = CreateGroup(self, page.group)
			byName[page.group] = group
			self.groups[#self.groups + 1] = group
		end

		local index = #group.entries + 1
		local entry = CreateEntry(group.frame, page)

		entry:SetPoint("TOPLEFT", BLEED, -HEADER_HEIGHT - index * (ENTRY_GAP + ENTRY_HEIGHT) + ENTRY_HEIGHT)
		group.entries[index] = entry
		self.entries[page.id] = entry
	end

	-- Under the list and apart from it, so that it shows whatever the list holds.
	foot:SetClipsChildren(true)
	foot:SetPoint("BOTTOMLEFT", -BLEED, 0)
	foot:SetSize(BLEED + WIDTH, ENTRY_GAP + ENTRY_HEIGHT)
	pinned:SetPoint("BOTTOMLEFT", BLEED, 0)
	self.entries[own.id] = pinned

	Layout(self)
end

---Marks one page's entry as the open page's.
---@param id string a page's id
function Sidebar:Select(id)
	for pageId, entry in pairs(self.entries) do
		entry.selected = pageId == id
		PaintEntry(entry)
	end
end
