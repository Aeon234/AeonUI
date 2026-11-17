local AUI = select(2, ...)

local L = AUI.L
local Options = AUI.EncounterJournalOptions
local Window = AUI.EncounterJournalWindow

-- The hidden button the key binding clicks (Bindings.xml).
local TOGGLE_BUTTON = "AeonUIEncounterJournalToggle"
local BINDING = "CLICK " .. TOGGLE_BUTTON .. ":LeftButton"
local DEFAULT_KEY = "SHIFT-J"

_G["BINDING_NAME_" .. BINDING] = L["Encounter Journal"]

---The Encounter Journal module (Forever): the window, opened with `/aui journal` or the key binding, which takes
---Shift+J once per account while that key is free. Nothing is built until the window first opens.
---@class AUIEncounterJournal
---@field active boolean started this session
local EncounterJournal = {
	active = false,
}
AUI.EncounterJournal = EncounterJournal

---@return boolean on
function EncounterJournal:IsOn()
	return AUI.can.encounterJournal == true and AUI.Profile:Get(Options.ENABLED_PATH) == true
end

function EncounterJournal:Toggle()
	if not self.active then
		return
	end

	if not self:IsOn() then
		AUI:Print(AUI:Branded(L["The Encounter Journal is off. Turn it on in AeonUI's settings."]))

		return
	end

	Window:Toggle()
end

---Binds Shift+J to the journal the first time the account starts it, unless that key or the binding is already in
---use. Waits for combat to end, since bindings cannot change in combat.
function EncounterJournal:BindDefaultKey()
	local global = AUI.Profile:Global()

	if not global or global.encounterJournalKeyOffered then
		return
	end

	if InCombatLockdown() then
		AUI.Events:Register("PLAYER_REGEN_ENABLED", self, function()
			AUI.Events:Unregister("PLAYER_REGEN_ENABLED", self)
			self:BindDefaultKey()
		end)

		return
	end

	global.encounterJournalKeyOffered = true

	if (GetBindingAction(DEFAULT_KEY) or "") == "" and GetBindingKey(BINDING) == nil then
		SetBinding(DEFAULT_KEY, BINDING)
		SaveBindings(GetCurrentBindingSet())
	end
end

---@param path string? the changed setting; nil when the whole profile changed
function EncounterJournal:OnProfileChanged(path)
	if (path == nil or path == Options.ENABLED_PATH) and not self:IsOn() then
		Window:Close()
	end
end

function EncounterJournal:Start()
	if self.active or not AUI.can.encounterJournal then
		return
	end

	self.active = true
	AUI.Callbacks:Register("Profile", self, self.OnProfileChanged)

	if self:IsOn() then
		self:BindDefaultKey()
	end
end

local toggle = CreateFrame("Button", TOGGLE_BUTTON, UIParent)

toggle:SetScript("OnClick", function()
	EncounterJournal:Toggle()
end)
