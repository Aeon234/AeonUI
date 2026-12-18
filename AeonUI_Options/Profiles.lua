---@type AUI, AUIOptions
local AUI, Options = AeonUI, select(2, ...)

local L = AUI.L
local Rows = Options.Rows
local Store = AUI.Store

-- The dialog that asks before a profile is emptied or overwritten.
local CONFIRM = "AEONUI_PROFILE_CONFIRM"

-- A section's header: its height, and where its text starts from its top left corner, in units.
local HEADER_HEIGHT = 45
local HEADER_LEFT = 7
local HEADER_TOP = 16

---What the dialog is shown with.
---@class AUIOptionsConfirm
---@field button string the text of the button that goes ahead
---@field onAccept fun() runs when that button is clicked

---Registers the dialog. Its text is the whole question, given as it is shown. Escape on it is Cancel.
local function RegisterDialog()
	StaticPopupDialogs[CONFIRM] = {
		text = "",
		button1 = ACCEPT,
		button2 = CANCEL,
		---@param data AUIOptionsConfirm
		OnShow = function(dialog, data)
			dialog:GetButton1():SetText(data.button)
		end,
		---@param data AUIOptionsConfirm
		OnAccept = function(_, data)
			data.onAccept()
		end,
		timeout = 0,
		hideOnEscape = true,
		whileDead = true,
	}
end

---Asks before an action that empties or overwrites a profile.
---@param text string the question
---@param button string the text of the button that goes ahead
---@param onAccept fun()
local function Confirm(text, button, onAccept)
	StaticPopup_Show(CONFIRM, text, nil, { button = button, onAccept = onAccept })
end

---Shows a dropdown's value from its list as it is now. A dropdown shows its value from the list it last built its menu
---from. One whose menu is open built it as it opened, and is being answered: it keeps that menu.
---@param dropdown DropdownButton
local function ShowChoice(dropdown)
	if dropdown:IsMenuOpen() then
		dropdown:Update()
	else
		dropdown:GenerateMenu()
	end
end

---Creates the Profile tab: the active profile and its reset, a new profile, and a copy over the active one.
---@param body Frame the tab's frame
---@return fun() refresh reads the profiles again
local function BuildProfile(body)
	-- Where the next section or row starts under the tab's top edge, in units.
	local top = 0

	-- What the name box holds, trimmed, and what the two dropdowns that write nothing have chosen.
	local name, startFrom, copyFrom = "", nil, nil

	-- The dropdowns' lists: every profile, what a new one may start from, and every profile but the active one.
	-- `sources` names the profile each "Copy of" text stands for.
	local names, starts, sources, others = {}, {}, {}, {}
	local template = L["Tank/DPS Template"]

	---@param text string
	local function AddHeader(text)
		local header = body:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")

		header:SetPoint("TOPLEFT", HEADER_LEFT, -top - HEADER_TOP)
		header:SetText(text)
		top = top + HEADER_HEIGHT + Rows.spacing
	end

	---@param text string the row's label
	---@return Frame
	local function AddRow(text)
		local row = CreateFrame("Frame", nil, body)

		Rows:Label(row, text)
		row:SetPoint("TOPLEFT", 0, -top)
		row:SetPoint("TOPRIGHT", 0, -top)
		top = top + row:GetHeight() + Rows.spacing

		return row
	end

	RegisterDialog()
	-- The dialog goes with the tab, and so with the window.
	body:SetScript("OnHide", function()
		StaticPopup_Hide(CONFIRM)
	end)

	AddHeader(L["Current Profile"])

	local active = Rows:Choice(AddRow(L["Active Profile"]), names, function()
		return Store.profile
	end, function(profile)
		Store:Switch(profile)
	end)

	Rows:Action(AddRow(L["Reset Profile"]), RESET, function()
		Confirm(L["Reset the profile \"%s\" to its defaults?"]:format(Store.profile), RESET, function()
			Store:Reset()
		end)
	end)

	AddHeader(NEW_COMPACT_UNIT_FRAME_PROFILE)

	local nameRow, startRow, createRow = AddRow(NAME), AddRow(L["Start From"]), AddRow("")
	local nameBox
	local start = Rows:Choice(startRow, starts, function()
		return startFrom
	end, function(text)
		startFrom = text
	end)

	---Makes the profile, or the copy, and empties the name box. The store switches to it.
	---@param target string
	---@param source string? the profile to copy; none for the template, which is the defaults
	local function Create(target, source)
		local ok, reason = Store:Create(target, source)

		if ok then
			nameBox:SetText("")
		else
			AUI:Print("%s", reason)
		end
	end

	local create = Rows:Action(createRow, CALENDAR_CREATE, function()
		local target, source = name, sources[startFrom]

		-- From the template, a name that has a profile is only switched to. A copy of another profile would replace it.
		if source and source ~= target and Store.root.profiles[target] then
			Confirm(L["Replace the profile \"%s\" with a copy of \"%s\"?"]:format(target, source), ACCEPT, function()
				Create(target, source)
			end)
		else
			Create(target, source)
		end
	end)
	create:SetEnabled(false)
	nameBox = Rows:Name(nameRow, function(text)
		name = text
		create:SetEnabled(name ~= "")
	end)

	AddHeader(L["Copy and Delete"])

	local copyRow = AddRow(L["Copy From"])
	local copy = Rows:Choice(copyRow, others, function()
		return copyFrom
	end, function(profile)
		copyFrom = profile
	end)
	local copyButton = Rows:Action(copyRow, CALENDAR_COPY_EVENT, function()
		local target, source = Store.profile, copyFrom

		Confirm(L["Replace the profile \"%s\" with a copy of \"%s\"?"]:format(target, source), ACCEPT, function()
			Store:Create(target, source)
		end)
	end, copy)

	return function()
		-- A question on screen names profiles as they were.
		StaticPopup_Hide(CONFIRM)
		wipe(names)
		wipe(starts)
		wipe(sources)
		wipe(others)
		starts[1] = template

		for index, profile in ipairs(Store:List()) do
			local text = L["Copy of %s"]:format(profile)

			names[index] = profile
			starts[index + 1] = text
			sources[text] = profile

			if profile ~= Store.profile then
				others[#others + 1] = profile
			end
		end

		-- A choice whose profile is gone, or has become the active one, falls back.
		if not sources[startFrom] then
			startFrom = template
		end

		if not tContains(others, copyFrom) then
			copyFrom = others[1]
		end

		ShowChoice(active)
		ShowChoice(start)
		ShowChoice(copy)
		copy:SetEnabled(copyFrom ~= nil)
		copyButton:SetEnabled(copyFrom ~= nil)
	end
end

-- The window's own page, first in the sidebar and in a group of its own. Its tabs are built by hand.
table.insert(AUI.Pages.list, 1, {
	id = "profiles",
	group = GENERAL,
	label = L["Profiles"],
	glyph = "socialqueuing-icon-group",
	tabs = {
		{ id = "profile", label = L["Profile"], rows = {}, build = BuildProfile },
	},
})
