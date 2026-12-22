local AUI = select(2, ...)

local L = AUI.L
local Grid = AUI.Grid
local Schema = AUI.Schema
local Store = AUI.Store
local Toolbar = AUI.Toolbar

-- The popup that asks what becomes of unsaved moves when edit mode is left.
local UNSAVED_POPUP = "AEONUI_EDITMODE_UNSAVED"

-- Which way each arrow key moves the selected mover, and how far, in layout pixels: alone and with Shift.
local ARROWS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local NUDGE = 1
local NUDGE_SHIFT = 10

---AeonUI's own edit mode: a mover over every frame a running feature has registered one for. Nothing is created until it
---first opens.
---@class AUIEditMode
---@field settings table<string, AUISetting>! what the toolbar changes, written to the profile at once
---@field owner AUIEventOwner! listens for combat: for its start while edit mode is open, for its end while it is paused
---@field root Frame? covers the screen and holds the movers; shown while edit mode is open and not paused
---@field movers table<AUISetting, AUIMover> every mover made, by the position setting it edits
---@field selected AUIMover?
---@field outline boolean movers are drawn as outlines; not stored, so it is off at login
---@field pending table<AUISetting, boolean> the settings whose value is previewed and not what the profile holds
---@field onLeave fun()? what `Open` was given to call when edit mode has left
---@field onClose fun()? what the last `Close` was given, which is called in its place
local EditMode = { movers = {}, outline = false, pending = {} }
AUI.EditMode = EditMode

EditMode.owner = AUI.Events:Owner(EditMode)

-- No feature owns the group, so a write to it calls nothing: the toolbar is the only writer and shows the change itself.
EditMode.settings = Store:Declare("editmode", {
	grid = { kind = "number", default = 32, min = 16, max = 128, step = 8, label = L["Grid Size"] },
	snap = { kind = "boolean", default = true, label = L["Snap"] },
})

---@param length AUISetting|number
---@return number
local function Length(length)
	if type(length) == "number" then
		return length
	end

	return Store:Get(length)
end

---Returns the size of what a mover spec stands for, in layout pixels: its frame, or its column of frames.
---@param spec AUIMoverSpec
---@return number width
---@return number height
function EditMode:Size(spec)
	local height, count = Length(spec.height), spec.count

	if count then
		height = count * height + (count - 1) * (spec.gap or 0)
	end

	return Length(spec.width), height
end

---Shows on the toolbar how many movers have an unsaved position, width or height. The popup goes when there is none.
---@param self AUIEditMode
local function ShowUnsaved(self)
	local pending = self.pending
	local count = 0

	for _, mover in pairs(self.movers) do
		local spec = mover.spec

		-- A width or a height that is a number is never a key.
		if pending[spec.position] or pending[spec.width] or pending[spec.height] then
			count = count + 1
		end
	end

	Toolbar:SetUnsaved(count)

	if count == 0 then
		StaticPopup_Hide(UNSAVED_POPUP)
	end
end

---Takes edit mode off the screen, and test mode with it. Nothing is unsaved any more. Then calls what the `Close` that
---led here was given, or else what `Open` was, and forgets both.
---@param self AUIEditMode
local function Leave(self)
	local root = self.root
	---@cast root -nil
	local onLeave = self.onClose or self.onLeave

	self.onClose, self.onLeave = nil, nil
	self:Select(nil)
	self.owner:Release()
	root:Hide()

	if self.outline then
		AUI.Test:Hide()
	end

	if onLeave then
		onLeave()
	end
end

---Registers the popup. Escape on it is Cancel, which keeps edit mode open.
local function RegisterPopup()
	StaticPopupDialogs[UNSAVED_POPUP] = {
		text = HUD_EDIT_MODE_UNSAVED_CHANGES_EXIT_DIALOG_TITLE,
		button1 = HUD_EDIT_MODE_SAVE_AND_EXIT,
		button2 = CANCEL,
		button3 = HUD_EDIT_MODE_EXIT,
		selectCallbackByIndex = true,
		OnButton1 = function()
			EditMode:Save()
			Leave(EditMode)
		end,
		-- Without a function here the client leaves the popup open.
		OnButton2 = nop,
		OnButton3 = function()
			EditMode:Revert()
			Leave(EditMode)
		end,
		timeout = 0,
		hideOnEscape = true,
		whileDead = true,
	}
end

---Arrows move the selected mover. Escape deselects it, and leaves edit mode when none is selected. Every other key goes
---on to the game, as does Escape while the prompt or a dropdown's menu is open, which closes on it.
---@param root Frame
---@param key string
local function OnKeyDown(root, key)
	local selected = EditMode.selected
	local arrow = selected and ARROWS[key]
	local escape = key == "ESCAPE"
		and not StaticPopup_Visible(UNSAVED_POPUP)
		and not Menu.GetManager():IsAnyMenuOpen()

	root:SetPropagateKeyboardInput(not (arrow or escape))

	if selected and arrow then
		local step = IsShiftKeyDown() and NUDGE_SHIFT or NUDGE

		selected:Nudge(arrow[1] * step, arrow[2] * step)
	elseif escape then
		if selected then
			EditMode:Select(nil)
		else
			EditMode:Close()
		end
	end
end

---Lets every release through, so a movement key that was down before an arrow was pressed does not stay down.
---@param root Frame
local function OnKeyUp(root)
	root:SetPropagateKeyboardInput(true)
end

---Creates the root with the grid and the toolbar on it. Runs once, when edit mode first opens.
---@return Frame
local function CreateRoot()
	local root = CreateFrame("Frame", "AeonUIEditMode", UIParent)

	root:Hide()
	root:SetFrameStrata("BACKGROUND")
	root:SetAllPoints(UIParent)
	root:EnableKeyboard(true)
	root:SetScript("OnKeyDown", OnKeyDown)
	root:SetScript("OnKeyUp", OnKeyUp)
	Grid:Create(root)
	Toolbar:Create(root)
	RegisterPopup()

	return root
end

---Shows a mover for each one registered whose frame can be moved now, and hides the rest. A feature that is off has none
---registered. The selected mover stays selected while it shows, and a held one is let go where the settings have it.
---@param self AUIEditMode
---@param root Frame
local function ShowMovers(self, root)
	local movers, pending = self.movers, self.pending

	-- A profile switch has undone every preview.
	for setting in pairs(pending) do
		if Schema:Equal(Store:Get(setting), Store:Saved(setting)) then
			pending[setting] = nil
		end
	end

	if self.selected then
		self.selected:CancelDrag()
	end

	for _, mover in pairs(movers) do
		mover:Hide()
	end

	for _, feature in ipairs(AUI.Features.list) do
		for _, spec in ipairs(feature.owner.movers) do
			local frame = spec.GetFrame()

			if frame then
				local mover = movers[spec.position]

				if not mover then
					mover = Mixin(CreateFrame("Frame", nil, root), AUI.MoverMixin) --[[@as AUIMover]]
					mover:Init()
					movers[spec.position] = mover
				end

				mover:Attach(spec, frame)
			end
		end
	end

	if self.selected and not self.selected:IsShown() then
		self:Select(nil)
	end

	ShowUnsaved(self)
end

---Brings everything on screen in line with the settings, the features and the display. With Outline on, every frame is
---in test mode after it.
---@param self AUIEditMode
---@param root Frame
local function Update(self, root)
	ShowMovers(self, root)
	Toolbar:SetGrid(Store:Get(self.settings.grid))
	Toolbar:SetSnap(Store:Get(self.settings.snap))
	Grid:Draw()

	if self.outline then
		AUI.Test:Show(nil, L["All Frames"])
	end
end

---Whether edit mode is on screen. It is not while it is paused for combat.
---@return boolean
function EditMode:IsOpen()
	return self.root ~= nil and self.root:IsShown()
end

---Opens edit mode, or says in chat that it cannot be opened in combat. A settings window that shows is hidden first.
---@param onLeave fun()? called once when edit mode has left, by any of its ways out
function EditMode:Open(onLeave)
	if InCombatLockdown() then
		AUI:Print("%s", ERR_NOT_IN_COMBAT)

		return
	end

	local window = AUI.Options

	if window and window:IsOpen() then
		window:Close()
	end

	self.onLeave = onLeave
	self.root = self.root or CreateRoot()
	self:Resume()
end

---Brings edit mode on screen as it was left. Runs when it opens and when combat ends.
function EditMode:Resume()
	local owner, root = self.owner, self.root
	---@cast root -nil

	owner:Release()
	owner:On("PLAYER_REGEN_DISABLED", self.Pause)
	Update(self, root)
	root:Show()
end

---Takes edit mode off the screen until combat ends. The frames stay where they are and unsaved moves are kept; a held
---mover is dropped.
function EditMode:Pause()
	local owner, root = self.owner, self.root
	---@cast root -nil

	if self.selected then
		self.selected:StopDrag()
	end

	StaticPopup_Hide(UNSAVED_POPUP)
	root:Hide()
	owner:Release()
	owner:On("PLAYER_REGEN_ENABLED", self.Resume)
	AUI:Print(L["Edit mode is paused until combat ends."])
end

---Follows the features after a profile switch or a display change. While edit mode is paused, the end of combat does it.
function EditMode:Refresh()
	local root = self.root

	if root and root:IsShown() then
		-- A frame in test mode has not followed its settings.
		if self.outline then
			AUI.Test:Hide()
		end

		Update(self, root)
	end
end

---Closes edit mode. With unsaved moves it asks first, and stays open until the answer is to leave.
---@param onLeave fun()? called once when this call or its prompt has edit mode leave, in place of what `Open` was given
function EditMode:Close(onLeave)
	if not self:IsOpen() then
		return
	end

	-- A prompt answered with Cancel leaves the function of its `Close` behind, which the next `Close` replaces.
	self.onClose = onLeave

	if self.selected then
		self.selected:StopDrag()
	end

	if next(self.pending) then
		StaticPopup_Show(UNSAVED_POPUP)
	else
		Leave(self)
	end
end

function EditMode:Toggle()
	if self:IsOpen() then
		self:Close()
	else
		self:Open()
	end
end

---Selects a mover. One that was selected and is held is dropped where it is.
---@param mover AUIMover? nil to select none
function EditMode:Select(mover)
	local last = self.selected

	if mover == last then
		return
	end

	self.selected = mover

	if last then
		last:StopDrag()
		last:SetSelected(false)
	end

	if mover then
		mover:SetSelected(true)
	end
end

---Draws every mover as an outline and puts every frame in test mode, so each is seen under its mover; or draws the
---movers filled and ends test mode.
---@param outline boolean
function EditMode:SetOutline(outline)
	self.outline = outline

	if outline then
		AUI.Test:Show(nil, L["All Frames"])
	else
		AUI.Test:Hide()
	end

	-- A hidden mover is drawn when it shows again.
	for _, mover in pairs(self.movers) do
		if mover:IsShown() then
			mover:Paint()
		end
	end
end

---Previews a value for a frame's position or size. It stays out of the profile.
---@param setting AUISetting
---@param value any
function EditMode:Change(setting, value)
	if Store:Preview(setting, value) then
		self.pending[setting] = not Schema:Equal(value, Store:Saved(setting)) or nil
		ShowUnsaved(self)
	end
end

---Writes every previewed setting to the profile.
function EditMode:Save()
	local pending = self.pending

	for setting in pairs(pending) do
		Store:Set(setting, Store:Get(setting))
	end

	wipe(pending)
	ShowUnsaved(self)
end

---Brings every previewed setting back to what the profile holds.
function EditMode:Revert()
	local pending = self.pending

	for setting in pairs(pending) do
		Store:Preview(setting, Store:Saved(setting))
	end

	wipe(pending)

	for _, mover in pairs(self.movers) do
		if mover:IsShown() then
			mover:Place()
		end
	end

	ShowUnsaved(self)
end
