local AUI = select(2, ...)

local L = AUI.L

---The Encounter Journal page, under the Windows header, on Forever: the module's switch and the Access card.
---@class AUISettingsEncounterJournal
local SettingsEncounterJournal = {}
AUI.SettingsEncounterJournal = SettingsEncounterJournal

---@return boolean
function SettingsEncounterJournal:IsAvailable()
	return AUI.can.encounterJournal == true
end

---@param window table
function SettingsEncounterJournal:Declare(window)
	local Options = AUI.EncounterJournalOptions

	local page = window:Page("encounterJournal", {
		title = L["Encounter Journal"],
		under = "windowsHeader",
		switch = {
			path = Options.ENABLED_PATH,
			default = AUI.Settings:Default(Options.ENABLED_PATH),
			label = L["Enable Encounter Journal"],
		},
	})

	if not page then
		return
	end

	page:Section("encounterJournalAccess", L["Access"]):Button({
		id = "encounterJournalKeys",
		label = KEY_BINDINGS,
		description = L["Or type /aui journal."],
		verb = L["Open"],
		run = function()
			AUI.Bindings:Open()
		end,
	})
end

AUI.Modules:Register({
	group = "windows",
	page = SettingsEncounterJournal,
	start = function()
		AUI.EncounterJournal:Start()
	end,
	commands = {
		journal = function()
			AUI.EncounterJournal:Toggle()
		end,
	},
})
