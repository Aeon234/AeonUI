local AUI = select(2, ...)

local Schema = AUI.Schema

---The Encounter Journal's settings field and frame-free rules: which instances each tab lists and the names the client
---locale shows.
---@class AUIEncounterJournalOptions
---@field ENABLED_PATH string the page's switch
---@field TABS string[] the bottom tabs' kinds, in tab order
---@field TIER_ATLAS string the instance list's background
---@field HEADER_TOP number the first ability header's offset below the scroll child's top
---@field HEADER_GAP number the space below a collapsed header
---@field DESCRIPTION_GAP number the space a shown description adds besides its own height
---@field SEARCH_KINDS string[] the search result kinds, in the order results list them
---@field MODEL_MIN_SIZE number the smallest extent a model is framed as, so a tiny or empty box keeps a usable zoom
---@field ZOOM_PER_SIZE number the camera's distance per unit of the model's largest extent
---@field ZOOM_IN number the closest the wheel zooms, as a share of the framed distance
---@field ZOOM_OUT number the farthest the wheel zooms, as a share of the framed distance
local Options = {
	ENABLED_PATH = "encounterJournal.enabled",
	TABS = { "DUNGEONS", "RAIDS" },
	TIER_ATLAS = "UI-EJ-Classic",
	HEADER_TOP = 8,
	HEADER_GAP = 6,
	DESCRIPTION_GAP = 27,
	SEARCH_KINDS = { "INSTANCE", "BOSS", "ABILITY", "ITEM" },
	MODEL_MIN_SIZE = 1,
	ZOOM_PER_SIZE = 1.8,
	ZOOM_IN = 0.5,
	ZOOM_OUT = 1.5,
}
AUI.EncounterJournalOptions = Options

Schema:Boolean(Options.ENABLED_PATH, true)

---@param data AUIJournalData
---@param kind string a `TABS` entry
---@return table[] instances the tab's instances: dungeons by lowest level, then highest, then name; raids by name. An
---instance without a range sorts after those with one.
function Options.Instances(data, kind)
	local raids = kind == "RAIDS"
	local list, names = {}, {}

	for _, instance in ipairs(data.instances) do
		if (instance.raid ~= nil) == raids then
			list[#list + 1] = instance
			names[instance] = Options.InstanceName(data, instance)
		end
	end

	table.sort(list, function(a, b)
		local left, right = a.levels, b.levels

		if not raids and (left or right) and (left and left[1]) ~= (right and right[1]) then
			return left ~= nil and (right == nil or left[1] < right[1])
		end

		if not raids and left and right and left[2] ~= right[2] then
			return left[2] < right[2]
		end

		return names[a] < names[b]
	end)

	return list
end

---@param levels number[]? an instance's `{ lowest, highest }`
---@return string text the range as the instance button shows it, `13-18`, or one level alone, or nothing
function Options.LevelText(levels)
	if not levels then
		return ""
	end

	return levels[1] == levels[2] and tostring(levels[1]) or ("%d-%d"):format(levels[1], levels[2])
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

---Frames a loaded model for the orbit camera: the target at the model's middle height, the zoom distance in
---proportion to its largest extent, and the wheel's zoom range around it.
---@param bottom number[] the bounding box's low corner, `{ x, y, z }`
---@param top number[] the bounding box's high corner
---@return number targetZ
---@return number zoom
---@return number minZoom
---@return number maxZoom
function Options.CameraFit(bottom, top)
	local size = math.max(top[1] - bottom[1], top[2] - bottom[2], top[3] - bottom[3], Options.MODEL_MIN_SIZE)
	local zoom = size * Options.ZOOM_PER_SIZE

	return (bottom[3] + top[3]) / 2, zoom, zoom * Options.ZOOM_IN, zoom * Options.ZOOM_OUT
end

---@param boss table
---@return table[] rows the boss's loot, one row per item: `{ itemID = number }`
function Options.BossLoot(boss)
	local rows = {}

	for index, itemID in ipairs(boss.loot or {}) do
		rows[index] = { itemID = itemID }
	end

	return rows
end

---@param instance table
---@return table[] rows the instance's loot from its bosses and chests, each item once in first-seen order, with the
---bosses that drop it: `{ itemID = number, bosses = table[] }`
function Options.InstanceLoot(instance)
	local rows, byItem = {}, {}

	for _, wing in ipairs(instance.wings) do
		for _, boss in ipairs(wing.bosses) do
			if not boss.trash then
				for _, itemID in ipairs(boss.loot or {}) do
					local row = byItem[itemID]

					if not row then
						row = { itemID = itemID, bosses = {} }
						byItem[itemID] = row
						rows[#rows + 1] = row
					end

					row.bosses[#row.bosses + 1] = boss
				end
			end
		end
	end

	return rows
end

-- A faction's code in the quest data; "B" marks a quest for both.
local FACTION_CODES = { Alliance = "A", Horde = "H" }

---@param instance table
---@param faction string? the player's faction group, `Alliance` or `Horde`; any other shows every quest
---@return table[] quests the instance's dungeon quests the faction can take, in the data's order
function Options.Quests(instance, faction)
	local code, list = FACTION_CODES[faction or ""], {}

	for _, quest in ipairs(instance.quests or {}) do
		if not code or quest.side == "B" or quest.side == code then
			list[#list + 1] = quest
		end
	end

	return list
end

---@param quests table[] from `Options.Quests`
---@param isDone fun(questID: number): boolean
---@return integer done the quests handed in
---@return integer total
function Options.QuestProgress(quests, isDone)
	local done = 0

	for _, quest in ipairs(quests) do
		if isDone(quest.id) then
			done = done + 1
		end
	end

	return done, #quests
end

---@param step number|number[] a prerequisite: one quest, or any one of several
---@param isDone fun(questID: number): boolean
---@return boolean done
function Options.StepDone(step, isDone)
	for _, id in ipairs(type(step) == "table" and step or { step }) do
		if isDone(id) then
			return true
		end
	end

	return false
end

---The Quests tab's lines: a summary, then each quest, its giver and the quests it needs first, indented beneath it.
---@param quests table[] from `Options.Quests`
---@return table[] lines `{ kind = "SUMMARY" }`, `{ kind = "QUEST", quest = table }`, `{ kind = "GIVER", quest = table }`
---or `{ kind = "PREREQ", step = number|number[] }`
function Options.QuestLines(quests)
	local lines = { { kind = "SUMMARY" } }

	for _, quest in ipairs(quests) do
		lines[#lines + 1] = { kind = "QUEST", quest = quest }
		lines[#lines + 1] = { kind = "GIVER", quest = quest }

		for _, step in ipairs(quest.prereqs or {}) do
			lines[#lines + 1] = { kind = "PREREQ", step = step }
		end
	end

	return lines
end

---Lists everything the search can find, grouped as Retail's results are: instances, bosses, abilities, then items.
---An ability appears once per boss that has it; an item once per instance, under the first boss that drops it.
---@param data AUIJournalData
---@return table[] entries `{ kind = "INSTANCE"|"BOSS"|"ABILITY"|"ITEM", instance = table, boss = table?, id = number? }`
function Options.SearchIndex(data)
	local groups = { INSTANCE = {}, BOSS = {}, ABILITY = {}, ITEM = {} }

	for _, instance in ipairs(data.instances) do
		local items = {}

		groups.INSTANCE[#groups.INSTANCE + 1] = { kind = "INSTANCE", instance = instance }

		for _, boss in ipairs(Options.Bosses(instance)) do
			groups.BOSS[#groups.BOSS + 1] = { kind = "BOSS", instance = instance, boss = boss }

			for _, spellID in ipairs(boss.abilities or {}) do
				groups.ABILITY[#groups.ABILITY + 1] = { kind = "ABILITY", instance = instance, boss = boss, id = spellID }
			end

			for _, itemID in ipairs(boss.loot or {}) do
				if not items[itemID] then
					items[itemID] = true
					groups.ITEM[#groups.ITEM + 1] = { kind = "ITEM", instance = instance, boss = boss, id = itemID }
				end
			end
		end
	end

	local entries = {}

	for _, kind in ipairs(Options.SEARCH_KINDS) do
		for _, entry in ipairs(groups[kind]) do
			entries[#entries + 1] = entry
		end
	end

	return entries
end

---@param entries table[] from `Options.SearchIndex`
---@param query string
---@param nameOf fun(entry: table): string? the name the client shows for an entry, nil while it is unknown
---@return table[] results the entries whose name contains the query, ignoring case, in index order, each with its
---`name` set
function Options.Search(entries, query, nameOf)
	local results = {}

	query = query:lower()

	for _, entry in ipairs(entries) do
		local name = nameOf(entry)

		if name and name:lower():find(query, 1, true) then
			entry.name = name
			results[#results + 1] = entry
		end
	end

	return results
end

---Places the ability headers top to bottom: each below the previous one by its height and the gap, or by its height,
---its description and the description's gap while expanded.
---@param headers { height: number, description: number? }[] each header's height and, while expanded, its description's
---@param lore number the height of the text above the first header
---@return number[] offsets each header's top, as a negative offset from the scroll child's top
---@return number height the space the headers take, from the child's top to the last one's bottom
function Options.AbilityOffsets(headers, lore)
	local offsets = {}
	local y = -(Options.HEADER_TOP + lore + Options.HEADER_GAP)

	for index, header in ipairs(headers) do
		offsets[index] = y
		y = y - header.height - (header.description and header.description + Options.DESCRIPTION_GAP or Options.HEADER_GAP)
	end

	return offsets, -y
end

---Removes white color codes from an ability's description, so spell names stay dark on the parchment.
---@param text string
---@return string
function Options.AbilityText(text)
	return (text:gsub("|cffffffff(.-)|r", "%1"))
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
