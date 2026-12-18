---@type AUI, AUIOptions
local AUI, Options = AeonUI, select(2, ...)

local L = AUI.L
local Rows = Options.Rows
local Store = AUI.Store

-- The dialog that asks before a profile is emptied, overwritten or removed, and the one that asks for a name.
local CONFIRM = "AEONUI_PROFILE_CONFIRM"
local NAME_DIALOG = "AEONUI_PROFILE_NAME"

-- A section's header: its height, and where its text starts from its top left corner, in units.
local HEADER_HEIGHT = 45
local HEADER_LEFT = 7
local HEADER_TOP = 16

---What the dialog is shown with.
---@class AUIOptionsConfirm
---@field button string the text of the button that goes ahead
---@field onAccept fun() runs when that button is clicked

---The client's popup, with the methods of its mixin that the name dialog uses.
---@class AUIOptionsPopup : Frame
---@field GetButton1 fun(self: AUIOptionsPopup): Button
---@field GetEditBox fun(self: AUIOptionsPopup): EditBox

---What the name dialog is shown with.
---@class AUIOptionsNameRequest
---@field button string the text of the button that takes the name
---@field name string what the box starts with
---@field accepts fun(name: string): boolean whether the button takes the name in the box, trimmed
---@field onAccept fun(name: string) runs with that name when the button is clicked

---Enables the name dialog's first button while the request accepts the name in the box.
---@param box EditBox the dialog's
---@param request AUIOptionsNameRequest
local function CheckName(box, request)
	local dialog = box:GetParent() --[[@as AUIOptionsPopup]]

	dialog:GetButton1():SetEnabled(request.accepts(strtrim(box:GetText())))
end

---Registers the two dialogs. The text of each is the whole question, given as it is shown. Escape on either is Cancel.
local function RegisterDialogs()
	StaticPopupDialogs[NAME_DIALOG] = {
		text = "",
		button1 = ACCEPT,
		button2 = CANCEL,
		hasEditBox = true,
		maxLetters = Rows.nameLetters,
		---@param dialog AUIOptionsPopup
		---@param request AUIOptionsNameRequest
		OnShow = function(dialog, request)
			local box = dialog:GetEditBox()

			dialog:GetButton1():SetText(request.button)
			-- The box reports a text only when it changes, so the button is set here as well.
			box:SetText(request.name)
			box:HighlightText()
			CheckName(box, request)
		end,
		---@param dialog AUIOptionsPopup
		---@param request AUIOptionsNameRequest
		OnAccept = function(dialog, request)
			request.onAccept(strtrim(dialog:GetEditBox():GetText()))
		end,
		EditBoxOnTextChanged = CheckName,
		---@param box EditBox
		EditBoxOnEnterPressed = function(box)
			local button = (box:GetParent() --[[@as AUIOptionsPopup]]):GetButton1()

			if button:IsEnabled() then
				button:Click()
			end
		end,
		EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,
		timeout = 0,
		hideOnEscape = true,
		whileDead = true,
	}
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

---Asks before an action that empties, overwrites or removes a profile.
---@param text string the question
---@param button string the text of the button that goes ahead
---@param onAccept fun()
local function Confirm(text, button, onAccept)
	StaticPopup_Show(CONFIRM, text, nil, { button = button, onAccept = onAccept })
end

---Asks for a profile's name.
---@param text string what is asked
---@param request AUIOptionsNameRequest
local function AskName(text, request)
	StaticPopup_Show(NAME_DIALOG, text, nil, request)
end

---Hides either dialog. A question on screen names profiles as they were when it was asked.
local function HideDialogs()
	StaticPopup_Hide(CONFIRM)
	StaticPopup_Hide(NAME_DIALOG)
end

---Prints why the store refused, and has the window read the profiles again after a change the store reports to no one.
---@param ok boolean
---@param reason string?
local function Follow(ok, reason)
	if ok then
		Options.Window:Refresh()
	else
		AUI:Print("%s", reason)
	end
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

---Creates the Profile tab: the active profile with its reset and its new name, a new profile, a copy over the active
---one, and the removal of another.
---@param body Frame the tab's frame
---@return fun() refresh reads the profiles again
local function BuildProfile(body)
	-- Where the next section or row starts under the tab's top edge, in units.
	local top = 0

	-- What the name box holds, trimmed, and what the three dropdowns that write nothing have chosen.
	local name, startFrom, copyFrom, deleteName = "", nil, nil, nil

	-- The dropdowns' lists: every profile, what a new one may start from, every profile but the active one, and of
	-- those every one but Default. `sources` names the profile each "Copy of" text stands for.
	local names, starts, sources, others, deletable = {}, {}, {}, {}, {}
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

	RegisterDialogs()
	-- The dialogs go with the tab, and so with the window.
	body:SetScript("OnHide", HideDialogs)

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

	-- The active profile's entries follow in the store, so nothing is applied again.
	local rename = Rows:Action(AddRow(L["Rename Profile"]), PET_RENAME, function()
		local old = Store.profile

		AskName(L["Enter a new name for the profile \"%s\"."]:format(old), {
			button = PET_RENAME,
			name = old,
			accepts = function(new)
				return new ~= "" and not Store.root.profiles[new]
			end,
			onAccept = function(new)
				Follow(Store:Rename(old, new))
			end,
		})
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

	local deleteRow = AddRow(L["Delete Profile"])
	local delete = Rows:Choice(deleteRow, deletable, function()
		return deleteName
	end, function(profile)
		deleteName = profile
	end)
	local deleteButton = Rows:Action(deleteRow, DELETE, function()
		local target = deleteName

		Confirm(CONFIRM_COMPACT_UNIT_FRAME_PROFILE_DELETION:format(target), DELETE, function()
			Follow(Store:Delete(target))
		end)
	end, delete)

	return function()
		HideDialogs()
		wipe(names)
		wipe(starts)
		wipe(sources)
		wipe(others)
		wipe(deletable)
		starts[1] = template

		for index, profile in ipairs(Store:List()) do
			local text = L["Copy of %s"]:format(profile)

			names[index] = profile
			starts[index + 1] = text
			sources[text] = profile

			if profile ~= Store.profile then
				others[#others + 1] = profile

				-- Default is the first of the list.
				if index > 1 then
					deletable[#deletable + 1] = profile
				end
			end
		end

		-- A choice whose profile is gone, or has become the active one, falls back.
		if not sources[startFrom] then
			startFrom = template
		end

		if not tContains(others, copyFrom) then
			copyFrom = others[1]
		end

		if not tContains(deletable, deleteName) then
			deleteName = deletable[1]
		end

		ShowChoice(active)
		ShowChoice(start)
		ShowChoice(copy)
		ShowChoice(delete)
		rename:SetEnabled(Store.profile ~= names[1])
		copy:SetEnabled(copyFrom ~= nil)
		copyButton:SetEnabled(copyFrom ~= nil)
		delete:SetEnabled(deleteName ~= nil)
		deleteButton:SetEnabled(deleteName ~= nil)
	end
end

-- The window's own page. It is in no group: the sidebar pins its entry under the list. Its tabs are built by hand.
Options.Profiles = {
	id = "profiles",
	label = L["Profiles"],
	glyph = "socialqueuing-icon-group",
	tabs = {
		{ id = "profile", label = L["Profile"], rows = {}, build = BuildProfile },
	},
} --[[@as AUIPage]]
