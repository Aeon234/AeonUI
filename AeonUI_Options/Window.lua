---@type AUI, AUIOptions
local AUI, Options = AeonUI, select(2, ...)

local L = AUI.L
local Store = AUI.Store

-- The window's size, in units, and its place: centered across, its middle 200 layout pixels above the screen's.
local WIDTH = 920
local HEIGHT = 724
local POSITION = { "CENTER", "CENTER", 0, 200 }

-- How tall the strip over the title is that drags the window, in units.
local TITLE_HEIGHT = 22

-- What the inner frame's art keeps free of the window's edges: at the sides and the bottom, and at the top. In units.
local INNER_INSET = 17
local INNER_TOP = 64

-- Where the top row starts, how far under the window's top edge its middle lies and what it keeps free between the
-- Edit Mode button and the profile's name, in units.
local TOP_ROW_LEFT = 18
local TOP_ROW_MIDDLE = 45
local TOP_ROW_SPACING = 12

-- Where the sidebar and the pages lie in the window, in units.
local SIDEBAR_LEFT = 18
local SIDEBAR_BOTTOM = 21
local CONTENT_TOP = 76
local PAGE_LEFT = 233
local PAGE_RIGHT = 22
local PAGE_BOTTOM = 22

---What the window keeps across sessions, in the saved root's account scope.
---@class AUIOptionsSaved
---@field page string? the id of the page last shown
---@field tab string? the id of the tab last shown

---The settings window. Nothing of it exists until it first opens.
---@class AUIOptionsWindow
---@field owner AUIEventOwner! listens for the start of combat while the window shows
---@field frame Frame? created by the first `Open`, as are the three below
---@field host Frame! holds the pages
---@field profile FontString! the active profile's name, in the top row
---@field views table<string, AUIOptionsPage> the pages built so far, by page id
---@field view AUIOptionsPage? the page on screen
local Window = { views = {} }
Options.Window = Window
AUI.Options = Window

Window.owner = AUI.Events:Owner(Window)

---Returns the table the window keeps across sessions, made when the saved data has none.
---@return AUIOptionsSaved
local function GetSaved()
	local global = Store.root.global
	local saved = global.options

	if type(saved) ~= "table" then
		saved = {}
		global.options = saved
	end

	return saved
end

---Returns the page of an id: the window's own, or a declared one. When there is none of that id it is the first one
---declared, or the window's own while no addon with a page is loaded.
---@param id any what was asked for or saved
---@return AUIPage
local function FindPage(id)
	local own, list = Options.Profiles, AUI.Pages.list

	if own.id == id then
		return own
	end

	for _, page in ipairs(list) do
		if page.id == id then
			return page
		end
	end

	return list[1] or own
end

---Creates the window, hidden, at its default place. Runs once, when the window first opens.
---@param self AUIOptionsWindow
---@return Frame
local function Create(self)
	local frame = CreateFrame("Frame", "AeonUIOptions", UIParent, "SettingsFrameTemplate")
	local inner = frame:CreateTexture(nil, "OVERLAY", nil, 2)
	local host = CreateFrame("Frame", nil, frame)
	local profile = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	-- Edit mode hides the window as it opens.
	local editMode = AUI.Controls:Button(frame, HUD_EDIT_MODE_MENU, function()
		AUI.EditMode:Open(function()
			self:Open()
		end)
	end)

	frame:Hide()
	frame:SetFrameStrata("HIGH")
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	AUI.Placement:Apply(frame, POSITION, WIDTH, HEIGHT)
	AUI.Controls:Handle(frame, TITLE_HEIGHT)
	frame.NineSlice.Text:SetText("AeonUI")
	-- The template's own click hides the window as one of the client's panels.
	frame.ClosePanelButton:SetScript("OnClick", function()
		frame:Hide()
	end)
	-- Both scripts also run when the whole interface is hidden and shown again, which may be in a fight that started
	-- meanwhile.
	frame:SetScript("OnShow", function()
		if InCombatLockdown() then
			self:OnCombat()

			return
		end

		self.owner:On("PLAYER_REGEN_DISABLED", self.OnCombat)
		Store:Watch(self.Refresh, self)
		profile:SetFormattedText(L["Profile: %s"], Store.profile)
		self:ShowTest()
	end)
	-- Escape hides the frame itself, so what closing does is done here.
	frame:SetScript("OnHide", function()
		self.owner:Release()
		Store:Watch(nil)
		AUI.Test:Hide()
	end)
	tinsert(UISpecialFrames, "AeonUIOptions")

	-- The client's own window has a row of buttons under this art. This one has none, and the art reaches down instead.
	inner:SetAtlas("Options_InnerFrame")
	inner:SetPoint("TOPLEFT", INNER_INSET, -INNER_TOP)
	inner:SetPoint("BOTTOMRIGHT", -INNER_INSET, INNER_INSET)
	editMode:SetPoint("LEFT", frame, "TOPLEFT", TOP_ROW_LEFT, -TOP_ROW_MIDDLE)
	profile:SetPoint("LEFT", editMode, "RIGHT", TOP_ROW_SPACING, 0)
	host:SetPoint("TOPLEFT", PAGE_LEFT, -CONTENT_TOP)
	host:SetPoint("BOTTOMRIGHT", -PAGE_RIGHT, PAGE_BOTTOM)
	Options.Sidebar:Create(frame, SIDEBAR_LEFT, CONTENT_TOP, SIDEBAR_BOTTOM)
	Options.Search:Create(frame, host, TOP_ROW_MIDDLE)
	self.host, self.profile = host, profile

	return frame
end

---Whether the window is on screen.
---@return boolean
function Window:IsOpen()
	return self.frame ~= nil and self.frame:IsShown()
end

---Shows the window on a page and a tab, each the one last shown when none is named or there is none of that id. The
---first call creates the window, and a page is built the first time it is shown.
---@param id string? a page's id
---@param tab string? the id of one of that page's tabs
function Window:Open(id, tab)
	local frame = self.frame or Create(self)
	local saved = GetSaved()
	local page = FindPage(id or saved.page)
	local view = self.views[page.id]

	self.frame = frame
	-- A page that is asked for takes the result list's place.
	Options.Search:Clear()

	if not view then
		view = Mixin(CreateFrame("Frame", nil, self.host), Options.PageMixin) --[[@as AUIOptionsPage]]
		view:SetAllPoints()
		view:Init(page)
		self.views[page.id] = view
	end

	if self.view and self.view ~= view then
		self.view:Hide()
	end

	self.view = view
	view:Show()
	saved.page = page.id

	local shown = view:SetTab(tab or saved.tab)

	-- Only a tab that was asked for is kept. A page without tabs, or without the kept one, leaves it as it is, for the
	-- next page that has it.
	saved.tab = tab and shown or saved.tab
	Options.Sidebar:Select(page.id)

	-- A window that shows starts test mode itself.
	if frame:IsShown() then
		self:ShowTest()
	else
		frame:Show()
	end
end

---Hides the window. It has been opened before.
function Window:Close()
	local frame = self.frame
	---@cast frame -nil

	frame:Hide()
end

---Puts the open page's features in test mode and ends it for every other one. A page that names none ends it for all.
function Window:ShowTest()
	local page = self.view and self.view.page

	if page and page.test then
		AUI.Test:Show(page.test, page.label)
	else
		AUI.Test:Hide()
	end
end

---Shows the active profile's name, reads the open page's rows again and starts test mode afresh, since a frame in test
---mode has not followed its settings. The store calls it while the window shows, after a change that was not one row's
---write.
function Window:Refresh()
	self.profile:SetFormattedText(L["Profile: %s"], Store.profile)

	if self.view then
		self.view:Refresh()
	end

	AUI.Test:Hide()
	self:ShowTest()
end

---Closes the window as combat starts. It does not come back.
function Window:OnCombat()
	self:Close()
	AUI:Print(L["The settings window closed for combat."])
end
