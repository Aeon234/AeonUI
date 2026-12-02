-- Builds the Encounter Journal's data from the installed Forever journal addons: NaowhForever_DungeonJournal for the
-- instances, bosses, models, loot, abilities and names; NeedRoll for each dungeon's level range and the creature display
-- IDs Naowh lacks; ForeverDungeonJournal for each instance's description, and the ranges and display IDs neither of the
-- others has. Boss levels come from Naowh, then AeonUI_Maps' dungeon map pins, then ForeverDungeonJournal. Dungeon
-- quests and their prerequisites come from Naowh, the prerequisites' quest givers from Attune. Each instance Blizzard drew for its own journal takes that journal's button, lore and background
-- pictures, checked against an export of the client's interface art. Writes AeonUI_EncounterJournal/Data/Instances.lua,
-- one Data/Names/<locale>.lua per locale and Data/Missing.md, the list of what the sources lack.
--
-- Usage, from the repository root (Lua 5.1): lua Tools/build_journal_data.lua [AddOns folder] [art export folder]
local ADDONS = (arg[1] or "C:/Games/World of Warcraft/_forever_/Interface/AddOns"):gsub("\\", "/"):gsub("/$", "")
local ART_EXPORT = (arg[2] or "C:/Games/World of Warcraft/_classic_beta_/BlizzardInterfaceArt/Interface/ENCOUNTERJOURNAL")
	:gsub("\\", "/"):gsub("/$", "")
local NAOWH = ADDONS .. "/NaowhForever_DungeonJournal/"
local FDJ_ROOT = ADDONS .. "/ForeverDungeonJournal/"
local NEEDROLL = ADDONS .. "/NeedRoll/"
local ATTUNE = ADDONS .. "/Attune/"
local MAPS_DATA = "AeonUI_Maps/WorldMap/DungeonData.lua"
local OUT = "AeonUI_EncounterJournal/Data/"
local WINDOWS = package.config:sub(1, 1) == "\\"

local LOCALES = { "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
-- ForeverDungeonJournal has no Mexican Spanish; its Spanish stands in, as the client does for missing esMX strings.
local FDJ_LOCALE = { esMX = "esES" }

local BOSS_KEYS = { "npc", "name", "model", "portrait", "level", "kind", "creatureType", "title", "rare", "optional", "quest",
	"trash", "chest", "encounters", "abilities", "loot", "chance" }
local INSTANCE_KEYS = { "key", "name", "instanceID", "raid", "new", "closed", "note", "levels", "zone", "area",
	"territory", "entrance", "button", "art", "loreImage", "background", "lore", "wings", "quests" }
local QUEST_KEYS = { "id", "name", "level", "side", "shareable", "where", "map", "x", "y", "prereqs" }
-- The positions in a Naowh quest record (its `C.QUEST`).
local QUEST_ID, QUEST_NAME, QUEST_LEVEL, QUEST_SIDE, QUEST_SHAREABLE, QUEST_WHERE, QUEST_MAP, QUEST_X, QUEST_Y =
	1, 2, 3, 4, 5, 6, 7, 8, 9

-- The name each instance's pictures carry in Blizzard's journal (`UI-EJ-DUNGEONBUTTON-<name>`, `UI-EJ-LOREBG-<name>`,
-- `UI-EJ-BACKGROUND-<name>`), by Naowh's key; BUTTON_NAMES holds the buttons named differently.
local BLIZZARD_NAMES = {
	RagefireChasm = "RagefireChasm", Deadmines = "Deadmines", WailingCaverns = "WailingCaverns",
	ShadowfangKeep = "ShadowfangKeep", BlackfathomDeeps = "BlackfathomDeeps", Stockade = "TheStockade",
	Gnomeregan = "Gnomeregan", RazorfenKraul = "RazorfenKraul", ScarletMonasteryGraveyard = "ScarletMonastery",
	ScarletMonasteryLibrary = "ScarletMonastery", ScarletMonasteryArmory = "ScarletMonastery",
	ScarletMonasteryCathedral = "ScarletMonastery", RazorfenDowns = "RazorfenDowns", Uldaman = "Uldaman",
	ZulFarrak = "ZulFarrak", Maraudon = "Maraudon", SunkenTemple = "SunkenTemple", BlackrockDepths = "BlackrockDepths",
	LowerBlackrockSpire = "BlackrockSpire", UpperBlackrockSpire = "UpperBlackrockSpire", DireMaul = "DireMaul",
	Scholomance = "Scholomance", Stratholme = "Stratholme", OnyxiasLair = "OnyxiasLair",
}
local BUTTON_NAMES = { OnyxiasLair = "Onyxia" }
-- NeedRoll's name for an instance Naowh names differently, with only letters and digits kept.
local NEEDROLL_NAMES = { SunkenTemple = "templeofatalhakkar" }
local ART_PATH = "Interface/EncounterJournal/"

---@param prefix string the picture's kind, as `UI-EJ-DUNGEONBUTTON-`
---@param name string?
---@return string? path the client path, when the export has the file
local function Picture(prefix, name)
	if not name then
		return nil
	end

	local file = io.open(ART_EXPORT .. "/" .. prefix .. name .. ".blp", "rb")

	if not file then
		return nil
	end

	file:close()

	return ART_PATH .. prefix .. name
end

---@param path string
---@return string
local function Read(path)
	local file = assert(io.open(path, "rb"), "cannot read " .. path)
	local text = file:read("*a")

	file:close()

	return text
end

---@param path string
---@param text string
local function Write(path, text)
	local file = assert(io.open(path, "wb"), "cannot write " .. path)

	file:write((text:gsub("\r?\n", "\r\n")))
	file:close()
end

---@param path string
---@param ... any the arguments the file receives as `...`
local function Run(path, ...)
	assert(loadfile(path))(...)
end

---@param name string
---@return string
local function Normalize(name)
	return (name:lower():gsub("^the ", ""):gsub("[^%w]", ""))
end

-- Naowh's journal ------------------------------------------------------------------------------------------------------

local naowh = { Journal = {}, Shared = { ItemFacts = {} }, LOCALE = "enUS" }
local dungeons = {}

function naowh.Journal.AddDungeon(key, dungeon)
	dungeon.key = key
	dungeons[#dungeons + 1] = dungeon
end

_G.NaowhForever = naowh

Run(NAOWH .. "Data/Build.lua")
Run(NAOWH .. "Data/Items.lua")
Run(NAOWH .. "Data/Abilities.lua")
Run(NAOWH .. "Data/BossInfo.lua")
Run(NAOWH .. "Data/Art.lua")
Run(NAOWH .. "Data/Quests.lua")
Run(NAOWH .. "Data/QuestChains.lua")

for file in Read(NAOWH .. "DungeonJournal.xml"):gmatch('<Script file="Data\\Dungeons\\([^"]+)"') do
	Run(NAOWH .. "Data/Dungeons/" .. file)
end

local names = {}

for _, locale in ipairs(LOCALES) do
	naowh.LOCALE, naowh.Journal.Names = locale, nil
	Run(NAOWH .. "Data/Names/" .. locale .. ".lua")
	names[locale] = naowh.Journal.Names or {}
end

local version = Read(NAOWH .. "NaowhForever_DungeonJournal.toc"):match("## Version:%s*([^\r\n]+)")

-- ForeverDungeonJournal ------------------------------------------------------------------------------------------------

local fdj = { Constants = {}, ContentLocales = {} }

_G.ForeverDungeonJournal_NS = fdj

local fdjToc = Read(FDJ_ROOT .. "ForeverDungeonJournal.toc")

for _, file in ipairs({ "Localization/Content_deDE.lua", "Localization/Content_frFR.lua",
	"Localization/Content_esES.lua", "Localization/Content_ruRU.lua", "Localization/Content_itIT.lua",
	"Localization/Content_ptBR.lua", "Localization/Content_koKR.lua", "Localization/Content_zhCN.lua",
	"Localization/Content_zhTW.lua", "Localization/Content_NewDungeons.lua", "Data/Dungeons.lua" }) do
	Run(FDJ_ROOT .. file, "ForeverDungeonJournal", fdj)
end

local fdjVersion = fdjToc:match("## Version:%s*([^\r\n]+)")
local fdjByName = {}

for name, entry in pairs(fdj.DB) do
	fdjByName[Normalize(name)] = { name = name, entry = entry }
end

Run(FDJ_ROOT .. "Data/Bosses.lua", "ForeverDungeonJournal", fdj)

-- NeedRoll -------------------------------------------------------------------------------------------------------------

local needroll = {}
local needrollNs = { Data = { Register = function(_, entry)
	needroll[#needroll + 1] = entry
end } }
local needrollList = io.popen(WINDOWS and ('dir /b "%s"'):format((NEEDROLL .. "Data/Dungeons"):gsub("/", "\\"))
	or ('ls "%sData/Dungeons"'):format(NEEDROLL))

for file in (needrollList and needrollList:read("*a") or ""):gmatch("[^\r\n]+") do
	if file:match("%.lua$") then
		Run(NEEDROLL .. "Data/Dungeons/" .. file, "NeedRoll", needrollNs)
	end
end

if needrollList then
	needrollList:close()
end

local needrollVersion = Read(NEEDROLL .. "NeedRoll.toc"):match("## Version:%s*([^\r\n]+)")
local needrollDisplay = {}

for _, entry in ipairs(needroll) do
	for _, encounter in ipairs(entry.encounters or {}) do
		if encounter.npc and encounter.display then
			needrollDisplay[encounter.npc] = encounter.display
		end
	end
end

---An instance's level range from NeedRoll: its own entry, or every wing filed under its name (Dire Maul's East, North
---and West), spanning the lowest and highest; else ForeverDungeonJournal's range.
---@param dungeon table Naowh's instance
---@param source table? its ForeverDungeonJournal entry
---@return number[]? levels `{ lowest, highest }`
local function Levels(dungeon, source)
	local key = NEEDROLL_NAMES[dungeon.key] or Normalize(dungeon.name)
	local low, high

	for _, exact in ipairs({ true, false }) do
		for _, entry in ipairs(needroll) do
			local name = Normalize(entry.name)
			local range = entry.levelRange

			if range and (exact and name == key or not exact and name:sub(1, #key) == key) then
				low, high = math.min(low or range[1], range[1]), math.max(high or range[2], range[2])
			end
		end

		if low then
			return { low, high }
		end
	end

	local text = source and source.entry.level and tostring(source.entry.level)
	local first, last = (text or ""):match("^(%d+)%-?(%d*)$")

	if not first then
		return nil
	end

	return { tonumber(first) --[[@as number]], tonumber(last ~= "" and last or first) --[[@as number]] }
end

-- Assembly -------------------------------------------------------------------------------------------------------------

local INFO_LOW, INFO_HIGH, INFO_KIND, INFO_TYPE, INFO_TITLE = 1, 2, 3, 4, 5
local PORTRAIT_PREFIX = "UI-EJ-BOSS-"

-- Blizzard's boss portraits by name with only letters and digits kept, since the files spell names inconsistently
-- (`UI-EJ-BOSS-EdwinVancleef`, `UI-EJ-BOSS-Lady Anacondra`).
local portraits = {}
local listing = io.popen(WINDOWS and ('dir /b "%s"'):format(ART_EXPORT:gsub("/", "\\")) or ('ls "%s"'):format(ART_EXPORT))

for file in (listing and listing:read("*a") or ""):gmatch("[^\r\n]+") do
	local name = file:match("^" .. PORTRAIT_PREFIX:gsub("%-", "%%-") .. "(.+)%.[bB][lL][pP]$")

	if name and name ~= "Default" then
		portraits[(name:lower():gsub("[^%w]", ""))] = ART_PATH .. PORTRAIT_PREFIX .. name
	end
end

if listing then
	listing:close()
end

-- Boss levels AeonUI_Maps' dungeon map pins carry, by the instance's map ID and the boss's name with only letters and
-- digits kept.
local mapLevels = {}
local maps = {}

Run(MAPS_DATA, "AeonUI", maps)

for instanceID, map in pairs(maps.WorldMapDungeonData()) do
	local levels = {}

	for _, pins in pairs(map.pins) do
		for _, pin in ipairs(pins) do
			if pin.boss and pin.level then
				levels[Normalize(pin.boss)] = pin.level
			end
		end
	end

	mapLevels[instanceID] = levels
end

---A boss's level from the first source that has it: Naowh's boss info, AeonUI_Maps' pins, then ForeverDungeonJournal.
---@param boss table Naowh's boss
---@param info table? its Naowh boss info
---@param dungeon table its Naowh instance
---@param fdjName string? the instance's ForeverDungeonJournal name
---@return number[]? level `{ lowest, highest }`
local function BossLevel(boss, info, dungeon, fdjName)
	if info and info[INFO_LOW] then
		return { info[INFO_LOW], info[INFO_HIGH] or info[INFO_LOW] }
	end

	local key = Normalize(boss.name)
	local level = dungeon.instance and (mapLevels[dungeon.instance] or {})[key]

	if not level and fdjName then
		for name, value in pairs((fdj.BOSS_LEVELS or {})[fdjName] or {}) do
			if Normalize(name) == key then
				level = tonumber(value)
			end
		end
	end

	return level and { level, level } or nil
end

---@param boss table Naowh's boss
---@param dungeon table its Naowh instance
---@param fdjName string? the instance's ForeverDungeonJournal name
---@return table
local function Boss(boss, dungeon, fdjName)
	local info = boss.npc and naowh.Journal.BossInfo[boss.npc]
	local out = {}

	for _, key in ipairs({ "npc", "name", "model", "rare", "optional", "quest", "trash", "chest", "encounters", "loot",
		"chance" }) do
		out[key] = boss[key]
	end

	if not out.model and boss.npc and not boss.trash and not boss.chest then
		out.model = needrollDisplay[boss.npc] or (fdj.STATIC_DISPLAY_IDS or {})[boss.npc]
	end

	out.abilities = boss.npc and naowh.Journal.Abilities[boss.npc]
	out.portrait = not boss.trash and not boss.chest and portraits[(boss.name:lower():gsub("[^%w]", ""))] or nil

	if not boss.trash and not boss.chest then
		out.level = BossLevel(boss, info, dungeon, fdjName)
	end

	if info then
		out.kind, out.creatureType, out.title = info[INFO_KIND], info[INFO_TYPE], info[INFO_TITLE]
	end

	return out
end

-- Quests -----------------------------------------------------------------------------------------------------------------

_G.Attune_Data = {}
Run(ATTUNE .. "AttuneQuestGivers.lua")

local attuneVersion = Read(ATTUNE .. "Attune.toc"):match("## Version:%s*([^\r\n]+)")
local questsByMap = {}

for _, entry in ipairs(naowh.Journal.QuestData) do
	questsByMap[entry.map] = entry.quests
end

-- Facts about every quest a dungeon quest needs first: its name and where its giver stands.
local questNames, questGivers = {}, {}

---@param id number a prerequisite's quest ID
local function NoteQuest(id)
	questNames[id] = questNames[id] or naowh.Journal.QuestChainNames[id]

	local giver = Attune_Data.questGivers[id]

	if giver and not questGivers[id] then
		questGivers[id] = { map = giver[1], x = giver[2], y = giver[3], name = giver[4] }
	end
end

---An instance's dungeon quests, each with the quests it needs first (a step may be any one of several).
---@param dungeon table Naowh's instance
---@return table[]? quests
local function Quests(dungeon)
	local list = dungeon.instance and questsByMap[dungeon.instance]

	if not list then
		return nil
	end

	local out = {}

	for index, quest in ipairs(list) do
		local prereqs = naowh.Journal.QuestPrereqs[quest[QUEST_ID]]

		for _, step in ipairs(prereqs or {}) do
			for _, id in ipairs(type(step) == "table" and step or { step }) do
				NoteQuest(id)
			end
		end

		out[index] = {
			id = quest[QUEST_ID],
			name = quest[QUEST_NAME],
			level = quest[QUEST_LEVEL],
			side = quest[QUEST_SIDE],
			shareable = quest[QUEST_SHAREABLE],
			where = naowh.Journal.QuestWhere[quest[QUEST_ID]] or quest[QUEST_WHERE],
			map = quest[QUEST_MAP],
			x = quest[QUEST_X],
			y = quest[QUEST_Y],
			prereqs = prereqs,
		}
	end

	return out
end

local instances = {}

for _, dungeon in ipairs(dungeons) do
	local source = fdjByName[Normalize(dungeon.name)]
	local wings = {}

	for _, wing in ipairs(dungeon.wings) do
		local bosses = {}

		for _, boss in ipairs(wing.bosses) do
			bosses[#bosses + 1] = Boss(boss, dungeon, source and source.name)
		end

		wings[#wings + 1] = { name = wing.name, bosses = bosses }
	end

	instances[#instances + 1] = {
		key = dungeon.key,
		name = dungeon.name,
		instanceID = dungeon.instance,
		raid = dungeon.raid,
		new = dungeon.new,
		closed = dungeon.closed,
		note = dungeon.note,
		levels = not dungeon.raid and Levels(dungeon, source) or nil,
		zone = dungeon.zone,
		area = dungeon.area,
		territory = dungeon.territory,
		entrance = dungeon.entrance,
		button = Picture("UI-EJ-DUNGEONBUTTON-", BUTTON_NAMES[dungeon.key] or BLIZZARD_NAMES[dungeon.key]),
		art = naowh.Journal.DungeonArt[dungeon.key],
		loreImage = Picture("UI-EJ-LOREBG-", BLIZZARD_NAMES[dungeon.key]),
		background = Picture("UI-EJ-BACKGROUND-", BLIZZARD_NAMES[dungeon.key]),
		lore = source and source.entry.description,
		wings = wings,
		quests = Quests(dungeon),
		fdjName = source and source.name,
	}
end

-- Serialization --------------------------------------------------------------------------------------------------------

---@param value string
---@return string
local function Quote(value)
	return '"' .. value:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\r", "\\r"):gsub("\n", "\\n") .. '"'
end

---@param value number|string|boolean
---@return string
local function Scalar(value)
	if type(value) == "string" then
		return Quote(value)
	elseif type(value) == "number" and value == math.floor(value) then
		return ("%d"):format(value)
	end

	return tostring(value)
end

---@param list table
---@return boolean
local function IsScalarList(list)
	if #list == 0 then
		return next(list) == nil
	end

	for key, value in pairs(list) do
		if type(key) ~= "number" or type(value) == "table" then
			return false
		end
	end

	return true
end

local Serialize

---@param map table string keys
---@param order string[]? the keys written first, in this order
---@param depth integer
---@return string
local function Map(map, order, depth)
	local indent = ("\t"):rep(depth + 1)
	local keys, seen = {}, {}

	for _, key in ipairs(order or {}) do
		if map[key] ~= nil then
			keys[#keys + 1], seen[key] = key, true
		end
	end

	local rest = {}

	for key in pairs(map) do
		if not seen[key] then
			rest[#rest + 1] = key
		end
	end

	table.sort(rest, function(a, b)
		return tostring(a) < tostring(b)
	end)

	for _, key in ipairs(rest) do
		keys[#keys + 1] = key
	end

	local lines = {}

	for _, key in ipairs(keys) do
		local label = type(key) == "number" and ("[%d]"):format(key)
			or key:match("^[%a_][%w_]*$") and key or ("[%s]"):format(Quote(key))

		lines[#lines + 1] = ("%s%s = %s,"):format(indent, label, Serialize(map[key], depth + 1, key))
	end

	return "{\n" .. table.concat(lines, "\n") .. "\n" .. ("\t"):rep(depth) .. "}"
end

---@param value any
---@param depth integer
---@param key any the field holding the value
---@return string
function Serialize(value, depth, key)
	if type(value) ~= "table" then
		return Scalar(value)
	end

	if IsScalarList(value) then
		local parts = {}

		for index, item in ipairs(value) do
			parts[index] = Scalar(item)
		end

		return "{ " .. table.concat(parts, ", ") .. (#parts > 0 and " }" or "}")
	end

	if #value > 0 then
		local indent = ("\t"):rep(depth + 1)
		local order = key == "bosses" and BOSS_KEYS or key == "instances" and INSTANCE_KEYS
			or key == "quests" and QUEST_KEYS or nil
		local lines = {}

		for index, item in ipairs(value) do
			lines[index] = indent .. (type(item) == "table" and Map(item, order, depth + 1) or Scalar(item)) .. ","
		end

		return "{\n" .. table.concat(lines, "\n") .. "\n" .. ("\t"):rep(depth) .. "}"
	end

	return Map(value, key == "entrance" and { "map", "x", "y" } or nil, depth)
end

local HEADER = ("-- Generated by Tools/build_journal_data.lua from NaowhForever_DungeonJournal %s (game data %s),"
	.. "\n-- NeedRoll %s, ForeverDungeonJournal %s and Attune %s. Regenerate rather than edit.\n"):format(version,
	naowh.Journal.DATA_BUILD, needrollVersion, fdjVersion, attuneVersion)

-- Instances.lua ----------------------------------------------------------------------------------------------------------

local exported = {}

for index, instance in ipairs(instances) do
	local copy = {}

	for field, value in pairs(instance) do
		if field ~= "fdjName" then
			copy[field] = value
		end
	end

	exported[index] = copy
end

Write(OUT .. "Instances.lua", HEADER .. "local AUI = select(2, ...)\n\n"
	.. "---@class AUIJournalData\n"
	.. "---@field build string the Forever build the source data was read from\n"
	.. "---@field instances table[] dungeons and raids in level order\n"
	.. "---@field notYet table<number, table> facts for loot items the client does not know yet\n"
	.. "---@field questNames table<number, string> the English names of quests a dungeon quest needs first\n"
	.. "---@field questGivers table<number, table> where those quests' givers stand: `map`, `x`, `y`, `name`\n"
	.. "---@field names table? the client locale's names, from Names/<locale>.lua\n"
	.. "AUI.JournalData = " .. Map({ build = naowh.Journal.DATA_BUILD, instances = exported,
		notYet = naowh.Journal.NotYet, questNames = questNames, questGivers = questGivers },
		{ "build", "instances", "notYet", "questNames", "questGivers" }, 0) .. "\n")

-- Names/<locale>.lua ----------------------------------------------------------------------------------------------------

local missingByLocale = {}

for _, locale in ipairs(LOCALES) do
	local source = names[locale]
	local content = (fdj.ContentLocales[FDJ_LOCALE[locale] or locale] or {}).dungeons or {}
	local wingNames = {}

	for localized, english in pairs(source.subzones or {}) do
		wingNames[english] = wingNames[english] or localized
	end

	local out = { instances = {}, lore = {}, bosses = {}, chests = {}, titles = {}, wings = {}, zones = {} }
	local missing = {}

	local function Need(kind, label)
		missing[#missing + 1] = ("%s: %s"):format(kind, label)
	end

	for _, instance in ipairs(instances) do
		local translated = instance.fdjName and content[instance.fdjName] or {}
		local name = (source.places or {})[instance.name] or translated.name

		if name then
			out.instances[instance.key] = name
		else
			Need("instance name", instance.name)
		end

		if translated.description then
			out.lore[instance.key] = translated.description
		elseif instance.lore then
			Need("lore", instance.name)
		end

		local zone = (source.places or {})[instance.zone]

		if zone then
			out.zones[instance.zone] = zone
		end

		for _, wing in ipairs(instance.wings) do
			if wing.name then
				if wingNames[wing.name] then
					out.wings[wing.name] = wingNames[wing.name]
				else
					Need("wing name", instance.name .. " / " .. wing.name)
				end
			end

			for _, boss in ipairs(wing.bosses) do
				local localized = boss.npc and (source.npcs or {})[boss.npc]
					or boss.chest and (source.objects or {})[boss.chest]

				if localized then
					out[boss.npc and "bosses" or "chests"][boss.npc or boss.chest] = localized
				elseif not boss.trash then
					Need("boss name", instance.name .. " / " .. boss.name)
				end

				if boss.npc and boss.title and (source.titles or {})[boss.npc] then
					out.titles[boss.npc] = source.titles[boss.npc]
				elseif boss.title then
					Need("boss title", instance.name .. " / " .. boss.name)
				end
			end
		end
	end

	missingByLocale[locale] = missing

	Write(OUT .. "Names/" .. locale .. ".lua", HEADER .. ('if GetLocale() ~= "%s" then\n\treturn\nend\n\n'):format(locale)
		.. "select(2, ...).JournalData.names = " .. Map(out, { "instances", "zones", "wings", "bosses", "chests",
			"titles", "lore" }, 0) .. "\n")
end

-- Missing.md ------------------------------------------------------------------------------------------------------------

local report = {
	"# Encounter Journal: missing data",
	"",
	("Generated by `Tools/build_journal_data.lua` from NaowhForever_DungeonJournal %s (game data %s), NeedRoll %s, "
		.. "ForeverDungeonJournal %s and Attune %s. Rerun it after any of them updates."):format(version,
		naowh.Journal.DATA_BUILD, needrollVersion, fdjVersion, attuneVersion),
	"",
	"## Never in the sources",
	"",
	"- **Overview tab:** no role sections (tank, damage, healer) and no bullet text; the tab stays hidden.",
	"- **Abilities:** spell IDs only, with no section tree, flags or per-difficulty variants.",
	"- **Model camera:** no `uiModelSceneID`; every creature uses one default camera.",
	"- **Difficulties:** none; Forever has one difficulty.",
	"",
	"## By instance (English)",
	"",
	"An instance lists each field it lacks: `instanceID` (the game's instance ID), `lore` (its description), "
		.. "`levels` (a dungeon's level range; raids show none), `picture` (neither Blizzard's button nor a loading screen, so the button shows "
		.. "Blizzard's default), `loreImage` (Blizzard's lore picture, so the page shows its default), and "
		.. "`ForeverDungeonJournal entry` when that addon has no entry under its name.",
	"",
	"A boss lists each field it lacks: `model` (no creature display ID, so no 3D model and no round portrait), "
		.. "`portrait` (no Blizzard boss picture, so its row shows a round portrait from its model, or the default "
		.. "without one), `abilities`, "
		.. "`encounters` (no kill tracking), `loot`, `chance` (no drop chances), `level`. Trash and chest rows are "
		.. "checked for loot only.",
	"",
}

local totals = { instances = 0, bosses = 0 }

for _, instance in ipairs(instances) do
	local gaps = {}

	for _, field in ipairs({ "instanceID", "lore", "levels", "loreImage" }) do
		-- Raids show no range: every raid is level 60.
		if instance[field] == nil and not (field == "levels" and instance.raid) then
			gaps[#gaps + 1] = field
		end
	end

	if not instance.button and not instance.art then
		gaps[#gaps + 1] = "picture"
	end

	if not instance.fdjName then
		gaps[#gaps + 1] = "ForeverDungeonJournal entry"
	end

	local lines = {}

	for _, wing in ipairs(instance.wings) do
		for _, boss in ipairs(wing.bosses) do
			local lacks = {}
			local fields = (boss.trash or boss.chest) and { "loot" }
				or { "model", "portrait", "abilities", "encounters", "loot", "chance", "level" }

			for _, field in ipairs(fields) do
				if boss[field] == nil then
					lacks[#lacks + 1] = field
				end
			end

			if #lacks > 0 then
				lines[#lines + 1] = ("  - %s: %s"):format(boss.name, table.concat(lacks, ", "))
				totals.bosses = totals.bosses + 1
			end
		end
	end

	if #gaps > 0 or #lines > 0 then
		totals.instances = totals.instances + 1
		report[#report + 1] = ("- **%s**%s%s"):format(instance.name, instance.raid and (" (raid, %d)"):format(
			instance.raid) or "", #gaps > 0 and (": " .. table.concat(gaps, ", ")) or "")

		for _, line in ipairs(lines) do
			report[#report + 1] = line
		end
	end
end

report[#report + 1] = ""
report[#report + 1] = ("%d of %d instances and %d rows lack something."):format(totals.instances, #instances,
	totals.bosses)
report[#report + 1] = ""
report[#report + 1] = "## Translations"
report[#report + 1] = ""
report[#report + 1] = "Text the client shows in English for that locale."
report[#report + 1] = ""

for _, locale in ipairs(LOCALES) do
	local missing = missingByLocale[locale]

	report[#report + 1] = ("### %s (%d)"):format(locale, #missing)
	report[#report + 1] = ""

	for _, line in ipairs(missing) do
		report[#report + 1] = "- " .. line
	end

	report[#report + 1] = ""
end

Write(OUT .. "Missing.md", table.concat(report, "\n"))

print(("journal data: %d instances from NaowhForever_DungeonJournal %s, %d matched in ForeverDungeonJournal %s; "
	.. "%d instances and %d rows lack something (Data/Missing.md)."):format(#instances, version,
	(function()
		local count = 0

		for _, instance in ipairs(instances) do
			count = count + (instance.fdjName and 1 or 0)
		end

		return count
	end)(), fdjVersion, totals.instances, totals.bosses))
