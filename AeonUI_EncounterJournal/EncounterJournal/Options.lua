local AUI = select(2, ...)

local Schema = AUI.Schema

---The Encounter Journal's settings field and frame-free rules: which instances each tab lists and the names the client
---locale shows.
---@class AUIEncounterJournalOptions
---@field ENABLED_PATH string the page's switch
---@field TABS string[] the bottom tabs' kinds, in tab order
---@field TIER_ATLAS string the instance list's background
local Options = {
	ENABLED_PATH = "encounterJournal.enabled",
	TABS = { "DUNGEONS", "RAIDS" },
	TIER_ATLAS = "UI-EJ-Classic",
}
AUI.EncounterJournalOptions = Options

Schema:Boolean(Options.ENABLED_PATH, true)

---@param data AUIJournalData
---@param kind string a `TABS` entry
---@return table[] instances the tab's instances, in the data's order
function Options.Instances(data, kind)
	local raids = kind == "RAIDS"
	local list = {}

	for _, instance in ipairs(data.instances) do
		if (instance.raid ~= nil) == raids then
			list[#list + 1] = instance
		end
	end

	return list
end

---@param instance table
---@return table[] bosses the instance's bosses across its wings, in order, without its trash and chest rows
function Options.Bosses(instance)
	local list = {}

	for _, wing in ipairs(instance.wings) do
		for _, boss in ipairs(wing.bosses) do
			if not boss.trash and not boss.chest then
				list[#list + 1] = boss
			end
		end
	end

	return list
end

---@param data AUIJournalData
---@param boss table
---@return string name the client locale's name, or the English one
function Options.BossName(data, boss)
	local names = data.names

	return names and boss.npc and names.bosses[boss.npc] or boss.name
end

---@param data AUIJournalData
---@param instance table
---@return string? lore the client locale's description, or the English one
function Options.Lore(data, instance)
	local names = data.names

	return names and names.lore[instance.key] or instance.lore
end

---@param data AUIJournalData
---@param instance table
---@return string name the client locale's name, or the English one
function Options.InstanceName(data, instance)
	local names = data.names

	return names and names.instances[instance.key] or instance.name
end
