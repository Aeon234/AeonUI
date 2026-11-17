-- Checks AeonUI_EncounterJournal outside the game: the generated data's shape, each tab's instances and the locale's
-- names, the settings field and page, the `/aui journal` command, the module opening and closing a stand-in window
-- (off, on, turned off while open), Shift+J bound once per account only while free and waiting for combat, and nothing
-- started on a client without the feature. The window itself is built from XML templates the stubs do not have, so
-- its drawing, the grid and the tabs are not exercised.
-- Run from any directory with Lua 5.1: lua Tools/check_encounterjournal.lua
-- Loads the real files against the shared stub client. Exits non-zero on the first failed check.

local root = (arg and arg[0] or ""):match("^(.-)[^/\\]*$") .. "../"
local client = assert(loadfile(root .. "Tools/stub_client.lua"))({ project = "forever" })
local Equal = client.Equal

-- Environment ---------------------------------------------------------------------------------------------

SlashCmdList = {}
C_AddOns = { GetAddOnMetadata = function(_, field)
	return field == "Version" and "dev" or "AeonUI"
end }
KEY_BINDINGS = "Key Bindings"

local locale = "enUS"
function GetLocale()
	return locale
end

local bindings, saved = {}, 0
function GetBindingAction(key)
	return bindings[key] or ""
end
function GetBindingKey(action)
	for key, bound in pairs(bindings) do
		if bound == action then
			return key
		end
	end
end
function SetBinding(key, action)
	assert(not client.combat, "SetBinding in combat")
	bindings[key] = action
end
function GetCurrentBindingSet()
	return 2
end
function SaveBindings(set)
	Equal("bindings saved to the character's set", set, 2)
	saved = saved + 1
end

local errors = {}
function CallErrorHandler(message)
	errors[#errors + 1] = message
end

-- Addon ---------------------------------------------------------------------------------------------------

local AUI = {}
assert(loadfile(root .. "AeonUI/Core/Core.lua"))("AeonUI", AUI)
AUI.can = { encounterJournal = true }

for _, file in ipairs({ "AeonUI/Core/Callbacks.lua", "AeonUI/Core/Events.lua", "AeonUI/Profile/Schema.lua" }) do
	assert(loadfile(root .. file))("AeonUI", AUI)
end

AUI.L = setmetatable({}, { __index = function(_, key)
	return key
end })

local printed = {}
function AUI:Print(message)
	printed[#printed + 1] = message
end
function AUI:Branded(text)
	return text
end

local values, global = {}, {}
AUI.Profile = {
	Get = function(_, path)
		local value = values[path]

		if value == nil then
			local field = AUI.Schema:Field(path)
			value = field and field.default
		end

		return value
	end,
	Global = function()
		return global
	end,
}

local function Set(path, value)
	values[path] = value
	AUI.Callbacks:Fire("Profile", path)
end

-- A stand-in for the window, which the module reaches through `AUI.EncounterJournalWindow`.
local window = { shown = false, opened = 0 }
function window:IsShown()
	return self.shown
end
function window:Toggle()
	self.shown = not self.shown
	self.opened = self.opened + (self.shown and 1 or 0)
end
function window:Close()
	self.shown = false
end
AUI.EncounterJournalWindow = window

for _, file in ipairs({ "AeonUI_EncounterJournal/Data/Instances.lua", "AeonUI_EncounterJournal/Data/Names/deDE.lua",
	"AeonUI_EncounterJournal/EncounterJournal/Options.lua", "AeonUI_EncounterJournal/EncounterJournal/EncounterJournal.lua" }) do
	assert(loadfile(root .. file))("AeonUI", AUI)
end

local Data, Options = AUI.JournalData, AUI.EncounterJournalOptions

-- Data ----------------------------------------------------------------------------------------------------

Equal("the source build", type(Data.build), "string")
Equal("no names loaded for English", Data.names, nil)

local raids, dungeons, mismatched, keys = 0, 0, {}, {}

for _, instance in ipairs(Data.instances) do
	Equal("an instance's key is unique: " .. instance.key, keys[instance.key], nil)
	keys[instance.key] = true
	Equal("an instance has a name", type(instance.name), "string")
	Equal("an instance has wings: " .. instance.key, #instance.wings > 0, true)

	if instance.raid then
		raids = raids + 1
	else
		dungeons = dungeons + 1
	end

	for _, wing in ipairs(instance.wings) do
		for _, boss in ipairs(wing.bosses) do
			if boss.chance and #boss.chance ~= #boss.loot then
				mismatched[#mismatched + 1] = boss.name
			end
		end
	end
end

Equal("every drop chance matches its loot", table.concat(mismatched, ", "), "")
Equal("each tab's instances", #Options.Instances(Data, "DUNGEONS") .. " " .. #Options.Instances(Data, "RAIDS"),
	dungeons .. " " .. raids)
Equal("raids carry their size", Options.Instances(Data, "RAIDS")[1].raid > 0, true)

local dungeonsByLevel, previous = Options.Instances(Data, "DUNGEONS"), nil

for _, instance in ipairs(dungeonsByLevel) do
	Equal("every dungeon has a level range: " .. instance.key, type(instance.levels), "table")

	if previous then
		local a, b = previous.levels, instance.levels

		Equal("dungeons ascend by lowest, then highest level: " .. instance.key,
			a[1] < b[1] or a[1] == b[1] and a[2] <= b[2], true)
	end

	previous = instance
end

local raidsByName = Options.Instances(Data, "RAIDS")

for index = 2, #raidsByName do
	Equal("raids ascend by name", raidsByName[index - 1].name < raidsByName[index].name, true)
end

for _, raid in ipairs(raidsByName) do
	Equal("a raid shows no range: " .. raid.key, raid.levels, nil)
end

local levelData = { instances = {
	{ key = "c", name = "Charlie", levels = { 20, 30 }, wings = {} },
	{ key = "a", name = "Alpha", levels = { 20, 25 }, wings = {} },
	{ key = "b", name = "Bravo", levels = { 15, 30 }, wings = {} },
	{ key = "d", name = "Delta", wings = {} },
	{ key = "e", name = "Echo", levels = { 20, 25 }, wings = {} },
} }
local order = {}

for index, instance in ipairs(Options.Instances(levelData, "DUNGEONS")) do
	order[index] = instance.key
end

Equal("ties fall to the highest level, then the name; no range last", table.concat(order, " "), "b a e c d")
Equal("a range's text", Options.LevelText({ 13, 18 }), "13-18")
Equal("a single level's text", Options.LevelText({ 60, 60 }), "60")
Equal("no range, no text", Options.LevelText(nil), "")
Equal("English names without a locale table", Options.InstanceName(Data, Data.instances[1]), Data.instances[1].name)

locale = "deDE"
assert(loadfile(root .. "AeonUI_EncounterJournal/Data/Names/deDE.lua"))("AeonUI", AUI)
Equal("German names attach to the data", type(Data.names), "table")

local wailing

for _, instance in ipairs(Data.instances) do
	if instance.key == "WailingCaverns" then
		wailing = instance
	end
end

Equal("a German instance name", Options.InstanceName(Data, wailing) ~= wailing.name, true)
Equal("Blizzard's button picture for a classic dungeon", wailing.button,
	"Interface/EncounterJournal/UI-EJ-DUNGEONBUTTON-WailingCaverns")
Equal("and its lore picture", wailing.loreImage, "Interface/EncounterJournal/UI-EJ-LOREBG-WailingCaverns")

local wailingBosses = Options.Bosses(wailing)
local germanBoss = Options.BossName(Data, wailingBosses[1])

Equal("German boss names", type(germanBoss) == "string" and germanBoss ~= "", true)
Equal("German lore", Options.Lore(Data, wailing) ~= wailing.lore, true)

local function Dungeon(key)
	for _, instance in ipairs(Data.instances) do
		if instance.key == key then
			return instance
		end
	end
end

Equal("Dire Maul's range spans its wings", Options.LevelText(Dungeon("DireMaul").levels), "55-60")
Equal("Stratholme's spans its two", Options.LevelText(Dungeon("Stratholme").levels), "58-60")
Equal("the Sunken Temple matched under NeedRoll's name", Options.LevelText(Dungeon("SunkenTemple").levels), "50-56")
Equal("a new boss's display ID filled from NeedRoll", Dungeon("AlcazPrison").wings[1].bosses[1].model ~= nil, true)
Equal("a boss level from Naowh", Options.LevelText(Dungeon("RagefireChasm").wings[1].bosses[1].level), "16")
Equal("one Naowh lacks, from ForeverDungeonJournal", Options.LevelText(Dungeon("HallOfThanes").wings[1].bosses[1].level),
	"16")

for _, wing in ipairs(Dungeon("Deadmines").wings) do
	for _, boss in ipairs(wing.bosses) do
		Equal("trash and chests carry no level: " .. boss.name, (boss.trash or boss.chest) and boss.level or nil, nil)
	end
end

local direMaul, rowsWithTrash = Dungeon("DireMaul"), 0

for _, wing in ipairs(direMaul.wings) do
	rowsWithTrash = rowsWithTrash + #wing.bosses
end

local direBosses = Options.Bosses(direMaul)

Equal("a boss list spans every wing", #direMaul.wings > 1 and #direBosses > #direMaul.wings[1].bosses, true)
Equal("and leaves out trash and chests", #direBosses < rowsWithTrash, true)

for _, boss in ipairs(direBosses) do
	Equal("no trash or chest row: " .. boss.name, boss.trash or boss.chest, nil)
end

Equal("a classic boss's portrait, matched by name", Dungeon("BlackfathomDeeps").wings[1].bosses[1].portrait,
	"Interface/EncounterJournal/UI-EJ-BOSS-Ghamoo-Ra")

-- Abilities -----------------------------------------------------------------------------------------------

local offsets, height = Options.AbilityOffsets({ { height = 24 }, { height = 24, description = 40 }, { height = 24 } }, 0)

Equal("the first header sits below the top, as Retail's", offsets[1], -14)
Equal("a collapsed header leaves a 6 gap", offsets[2], -14 - 24 - 6)
Equal("an expanded one its description and 27", offsets[3], -14 - 24 - 6 - 24 - 40 - 27)
Equal("the headers' height", height, 14 + 24 + 6 + 24 + 40 + 27 + 24 + 6)
Equal("lore above the headers pushes them down by its height", Options.AbilityOffsets({ { height = 24 } }, 30)[1], -44)
Equal("no headers, no height", select(2, Options.AbilityOffsets({}, 0)), 14)
Equal("white spell names turn dark", Options.AbilityText("Casts |cffffffffFireball|r at |cffff0000you|r."),
	"Casts Fireball at |cffff0000you|r.")
Equal("a boss's abilities are spell IDs", type(Dungeon("BlackfathomDeeps").wings[1].bosses[1].abilities[1]), "number")

-- Loot ----------------------------------------------------------------------------------------------------

local fixture = { wings = {
	{ bosses = {
		{ name = "First", loot = { 1, 2 } },
		{ name = "Second", loot = { 2, 3 } },
		{ name = "Trash", trash = true, loot = { 4 } },
	} },
	{ bosses = {
		{ name = "Third", loot = { 2 } },
		{ name = "Tribute", chest = 99, loot = { 5 } },
		{ name = "Lootless" },
	} },
} }

local instanceLoot = Options.InstanceLoot(fixture)
local itemOrder = {}

for index, row in ipairs(instanceLoot) do
	itemOrder[index] = row.itemID
end

Equal("instance loot: each item once, first-seen order, no trash", table.concat(itemOrder, " "), "1 2 3 5")
Equal("an item shared by three bosses lists them in order", instanceLoot[2].bosses[1].name .. " "
	.. instanceLoot[2].bosses[2].name .. " " .. instanceLoot[2].bosses[3].name, "First Second Third")
Equal("a chest is a source", instanceLoot[4].bosses[1].name, "Tribute")
Equal("a boss's own loot keeps its order", Options.BossLoot(fixture.wings[1].bosses[2])[2].itemID, 3)
Equal("a boss without loot has none", #Options.BossLoot(fixture.wings[2].bosses[3]), 0)
Equal("every data loot row resolves", #Options.InstanceLoot(Dungeon("Deadmines")) > 0, true)

-- Quests --------------------------------------------------------------------------------------------------

local questInstance = { quests = {
	{ id = 1, name = "Alliance", side = "A", level = 14, prereqs = { 10, { 11, 12 } } },
	{ id = 2, name = "Horde", side = "H", level = 15 },
	{ id = 3, name = "Both", side = "B", level = 16 },
} }
local function Ids(list)
	local ids = {}

	for index, quest in ipairs(list) do
		ids[index] = quest.id
	end

	return table.concat(ids, " ")
end
local finished = { [1] = true, [11] = true }
local function Finished(id)
	return finished[id] == true
end

Equal("an Alliance player's quests", Ids(Options.Quests(questInstance, "Alliance")), "1 3")
Equal("a Horde player's", Ids(Options.Quests(questInstance, "Horde")), "2 3")
Equal("no faction sees every quest", Ids(Options.Quests(questInstance, nil)), "1 2 3")
Equal("no quests, an empty list", #Options.Quests({}, "Alliance"), 0)
Equal("handed in of total", table.concat({ Options.QuestProgress(Options.Quests(questInstance, "Alliance"), Finished) },
	"/"), "1/2")
Equal("a single prerequisite not done", Options.StepDone(10, Finished), false)
Equal("either of two, one done", Options.StepDone({ 11, 12 }, Finished), true)

local lineKinds = {}

for index, line in ipairs(Options.QuestLines(Options.Quests(questInstance, "Alliance"))) do
	lineKinds[index] = line.kind
end

Equal("the tab's lines: summary, each quest, its giver, its prerequisites",
	table.concat(lineKinds, " "), "SUMMARY QUEST GIVER PREREQ PREREQ QUEST GIVER")
Equal("the Hall of Thanes has its quests", #Dungeon("HallOfThanes").quests > 0, true)
Equal("a quest records its giver's spot", Dungeon("HallOfThanes").quests[1].map ~= nil, true)
Equal("the raids have no quest data yet", Dungeon("HyjalSummit").quests, nil)

local named = 0

for _ in pairs(Data.questNames) do
	named = named + 1
end

Equal("prerequisites' names imported", named > 0, true)

-- Model camera --------------------------------------------------------------------------------------------

local targetZ, zoom, minZoom, maxZoom = Options.CameraFit({ -1, -1, 0 }, { 1, 1, 4 })

Equal("the camera aims at the model's middle height", targetZ, 2)
Equal("its distance follows the largest extent", zoom, 4 * Options.ZOOM_PER_SIZE)
Equal("the wheel zooms in to half", minZoom, zoom * Options.ZOOM_IN)
Equal("and out to one and a half", maxZoom, zoom * Options.ZOOM_OUT)
Equal("a wide model is framed by its width", select(2, Options.CameraFit({ -5, -1, 0 }, { 5, 1, 2 })),
	10 * Options.ZOOM_PER_SIZE)
Equal("an empty box keeps a usable zoom", select(2, Options.CameraFit({ 0, 0, 0 }, { 0, 0, 0 })),
	Options.MODEL_MIN_SIZE * Options.ZOOM_PER_SIZE)
Equal("a boss's model is a display ID", type(Dungeon("BlackfathomDeeps").wings[1].bosses[1].model), "number")

-- Search --------------------------------------------------------------------------------------------------

local searchData = { instances = {
	{ key = "Caverns", name = "Wailing Caverns", wings = { { bosses = {
		{ npc = 1, name = "Lord Cobrahn", abilities = { 10 }, loot = { 100, 101 } },
		{ npc = 2, name = "Lady Anacondra", abilities = { 10, 11 }, loot = { 101 } },
		{ name = "Trash", trash = true, loot = { 102 } },
	} } } },
	{ key = "Raid", name = "Onyxia's Lair", raid = 40, wings = { { bosses = {
		{ npc = 3, name = "Onyxia", abilities = { 12 }, loot = { 101 } },
	} } } },
} }
local index = Options.SearchIndex(searchData)
local kinds = {}

for position, entry in ipairs(index) do
	kinds[position] = entry.kind .. (entry.id and (":" .. entry.id) or "")
end

Equal("the index groups instances, bosses, abilities, items", table.concat(kinds, " "),
	"INSTANCE INSTANCE BOSS BOSS BOSS ABILITY:10 ABILITY:10 ABILITY:11 ABILITY:12 ITEM:100 ITEM:101 ITEM:101")
Equal("an item is listed under the first boss in each instance", index[11].boss.name, "Lord Cobrahn")

local spellNames = { [10] = "Lightning Bolt", [11] = "Druid's Slumber", [12] = "Flame Breath" }
local itemNames = { [100] = "Cobrahn's Grasp", [101] = "Serpent Gloves" }
local function NameOf(entry)
	if entry.kind == "INSTANCE" then
		return entry.instance.name
	elseif entry.kind == "BOSS" then
		return entry.boss.name
	elseif entry.kind == "ABILITY" then
		return spellNames[entry.id]
	end

	return itemNames[entry.id]
end

local function Found(query)
	local found = {}

	for position, result in ipairs(Options.Search(index, query, NameOf)) do
		found[position] = result.kind .. " " .. result.name
	end

	return table.concat(found, ", ")
end

Equal("a search ignores case and keeps the order", Found("COBRAHN"), "BOSS Lord Cobrahn, ITEM Cobrahn's Grasp")
Equal("instances and bosses match by name", Found("on"), "INSTANCE Onyxia's Lair, BOSS Lady Anacondra, BOSS Onyxia")
Equal("an ability is found once per boss that has it", Found("bolt"), "ABILITY Lightning Bolt, ABILITY Lightning Bolt")
Equal("special characters are plain text", Found("'s"), "INSTANCE Onyxia's Lair, ABILITY Druid's Slumber, "
	.. "ITEM Cobrahn's Grasp")
Equal("an item is found once per instance", Found("gloves"), "ITEM Serpent Gloves, ITEM Serpent Gloves")
itemNames[100] = nil
Equal("an item whose name is unknown is skipped", Found("grasp"), "")
Equal("no match, no results", Found("zzz"), "")
Equal("the real data indexes", #Options.SearchIndex(Data) > #Data.instances, true)

Data.names = nil

-- Settings ------------------------------------------------------------------------------------------------

Equal("on by default", AUI.Schema:Field(Options.ENABLED_PATH).default, true)

AUI.Media = { sidebar = {} }
AUI.Settings = { Default = function(_, path)
	return AUI.Schema:Field(path).default
end }

local declared
AUI.Modules = { Register = function(_, module)
	declared = module
end }
assert(loadfile(root .. "AeonUI_EncounterJournal/Settings/EncounterJournal.lua"))("AeonUI", AUI)

local page = { sections = {} }
page.Section = function(self, id, title)
	local section = { id = id, title = title, rows = {} }

	section.Button = function(owner, row)
		owner.rows[#owner.rows + 1] = row
	end
	self.sections[#self.sections + 1] = section

	return section
end

local pageID, pageInfo
AUI.SettingsEncounterJournal:Declare({ Page = function(_, id, info)
	pageID, pageInfo = id, info

	return page
end })

Equal("the page's ID", pageID, "encounterJournal")
Equal("its title", pageInfo.title, "Encounter Journal")
Equal("under Windows", pageInfo.under, "windowsHeader")
Equal("its switch", pageInfo.switch.path .. " " .. tostring(pageInfo.switch.default), Options.ENABLED_PATH .. " true")
Equal("its switch's label", pageInfo.switch.label, "Enable Encounter Journal")
Equal("one card, the Access card", #page.sections .. " " .. page.sections[1].title, "1 Access")
Equal("its Key Bindings row", page.sections[1].rows[1].label .. " / " .. page.sections[1].rows[1].description,
	"Key Bindings / Or type /aui journal.")
Equal("available on Forever", AUI.SettingsEncounterJournal:IsAvailable(), true)
Equal("the module's group", declared.group, "windows")
Equal("the /aui command", type(declared.commands.journal), "function")
Equal("the binding's name", _G["BINDING_NAME_CLICK AeonUIEncounterJournalToggle:LeftButton"], "Encounter Journal")

-- Before the start: nothing opens ---------------------------------------------------------------------------

local Journal = AUI.EncounterJournal

declared.commands.journal()
Equal("nothing opens before the start", window.opened, 0)

-- Shift+J, bound once and only while free -----------------------------------------------------------------

client:SetCombat(true)
declared.start()
Equal("started", Journal.active, true)
Equal("the default key waits for combat to end", bindings["SHIFT-J"], nil)
client:SetCombat(false)
client:Fire("PLAYER_REGEN_ENABLED")
Equal("Shift+J bound after combat", bindings["SHIFT-J"], "CLICK AeonUIEncounterJournalToggle:LeftButton")
Equal("saved once", saved, 1)
Equal("offered once per account", global.encounterJournalKeyOffered, true)

bindings["SHIFT-J"] = nil
Journal:BindDefaultKey()
Equal("not bound again once offered", bindings["SHIFT-J"], nil)

global.encounterJournalKeyOffered = nil
bindings["SHIFT-J"] = "TOGGLESOMETHING"
Journal:BindDefaultKey()
Equal("a taken key is left alone", bindings["SHIFT-J"], "TOGGLESOMETHING")
Equal("still marked offered", global.encounterJournalKeyOffered, true)

global.encounterJournalKeyOffered = nil
bindings["SHIFT-J"], bindings["CTRL-J"] = nil, "CLICK AeonUIEncounterJournalToggle:LeftButton"
Journal:BindDefaultKey()
Equal("a binding the player already chose is kept", bindings["SHIFT-J"], nil)

-- Opening and closing -------------------------------------------------------------------------------------

_G.AeonUIEncounterJournalToggle.scripts.OnClick()
Equal("the key binding opens the window", window.shown, true)
declared.commands.journal()
Equal("the command closes it", window.shown, false)
declared.commands.journal()
Set(Options.ENABLED_PATH, false)
Equal("turning it off closes the window", window.shown, false)
declared.commands.journal()
Equal("it stays closed while off", window.shown, false)
Equal("and says so", printed[#printed], "The Encounter Journal is off. Turn it on in AeonUI's settings.")
Set(Options.ENABLED_PATH, true)
declared.commands.journal()
Equal("on again", window.shown, true)

-- A client without the feature ----------------------------------------------------------------------------

Journal.active = false
window.shown, window.opened = false, 0
AUI.can.encounterJournal = false
Equal("not available without it", AUI.SettingsEncounterJournal:IsAvailable(), false)
declared.start()
Equal("not started without it", Journal.active, false)
declared.commands.journal()
Equal("nothing opens without it", window.opened, 0)

Equal("no errors reported", #errors, 0)

print(("check_encounterjournal: %d checks passed"):format(client.checks))
