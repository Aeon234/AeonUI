-- The S0 Encounter Journal probe: records what the client answers for the journal's data, art and shared templates, so
-- Forever's support can be read after a reload. Development only; never packaged.
local AUI = select(2, ...)

local SEARCH_TEXT = "the"
local SEARCH_WAIT = 3

local GLOBALS = {
	"EJ_GetNumTiers", "EJ_GetTierInfo", "EJ_GetCurrentTier", "EJ_SelectTier", "EJ_GetInstanceByIndex",
	"EJ_SelectInstance", "EJ_GetInstanceInfo", "EJ_GetEncounterInfoByIndex", "EJ_GetEncounterInfo",
	"EJ_SelectEncounter", "EJ_GetCreatureInfo", "EJ_GetNumLoot", "EJ_GetLootFilter", "EJ_GetDifficulty",
	"EJ_SetDifficulty", "EJ_IsValidInstanceDifficulty", "EJ_GetContentTuningID", "EJ_SetSearch", "EJ_ClearSearch",
	"EJ_EndSearch", "EJ_GetNumSearchResults", "EJ_GetSearchResult", "EJ_IsSearchFinished", "EJ_GetSearchSize",
	"EJ_GetSearchProgress", "GetSpecializationRoleEnum", "GetFileIDFromPath", "GetBindingAction",
}

local TEMPLATES = {
	"PortraitFrameTemplate", "InsetFrameTemplate", "NavBarTemplate", "SearchBoxListTemplate",
	"SearchBoxListAllButtonTemplate", "BottomPopupScrollBoxTemplate", "ModelSceneMixinTemplate", "WowScrollBoxList",
	"MinimalScrollBar", "UIPanelCloseButton", "PanelTabButtonTemplate", "UIPanelButtonTemplate", "ScrollFrameTemplate",
	"ScrollingFontTemplate", "InlineHyperlinkFrameTemplate",
}

local ATLASES = {
	"UI-EJ-Classic", "UI-EJ-BurningCrusade", "UI-EJ-WrathoftheLichKing", "UI-EJ-Cataclysm", "UI-EJ-MistsofPandaria",
	"UI-EJ-WarlordsofDraenor", "UI-EJ-Legion", "UI-EJ-BattleforAzeroth", "UI-EJ-Shadowlands", "UI-EJ-Dragonflight",
	"UI-EJ-TheWarWithin", "UI-EJ-Midnight", "icons_16x16_tank", "icons_16x16_damage", "icons_16x16_heal",
	"icons_16x16_heroic", "icons_16x16_deadly", "icons_16x16_important", "icons_16x16_interrupt", "icons_16x16_magic",
	"icons_16x16_curse", "icons_16x16_poison", "icons_16x16_disease", "icons_16x16_enrage", "icons_16x16_mythic",
	"icons_16x16_bleed", "search-highlight", "Map-MarkedDefeated", "adventureguide-pane-large",
	"adventureguide-pane-small", "adventureguide-ring", "adventureguide-rewardring",
}

local FILES = {
	"UI-EncounterJournalTextures", "UI-EncounterJournalTextures_Tile", "UI-EJ-BACKGROUND-Default",
	"UI-EJ-BOSS-Default", "UI-EJ-BossModelPaperFrame", "UI-EJ-HeroicTextIcon", "UI-EJ-Icons", "UI-EJ-JournalBG",
	"UI-EJ-LOREBG-Default", "UI-EJ-PortraitIcon", "UI-EJ-GenericSearchCreature",
}

---@class AUIEncounterJournalProbe
local Probe = {}
AUI.Dev.EncounterJournalProbe = Probe

---@param ... any
---@return string
local function Join(...)
	local parts = {}

	for index = 1, select("#", ...) do
		local value = select(index, ...)

		parts[index] = issecretvalue(value) and "<secret>" or tostring(value)
	end

	return table.concat(parts, " | ")
end

---@param lines string[]
---@param encounterID number
local function AddEncounter(lines, encounterID)
	local name, _, _, rootSectionID = EJ_GetEncounterInfo(encounterID)

	EJ_SelectEncounter(encounterID)
	lines[#lines + 1] = ("    E %d %s root=%s loot=%s"):format(encounterID, tostring(name), tostring(rootSectionID),
		tostring(EJ_GetNumLoot()))

	for index = 1, 9 do
		local id, creature, _, displayInfo, _, sceneID = EJ_GetCreatureInfo(index)

		if not id then
			break
		end

		lines[#lines + 1] = ("      C %s %s display=%s scene=%s sceneInfo=%s"):format(tostring(id), tostring(creature),
			tostring(displayInfo), tostring(sceneID), tostring(sceneID and C_ModelInfo.GetModelSceneInfoByID(sceneID) ~= nil))
	end

	local section = rootSectionID and C_EncounterJournal.GetSectionInfo(rootSectionID)

	if section then
		lines[#lines + 1] = ("      S %d %q header=%s child=%s sibling=%s flags=%s"):format(rootSectionID, section.title,
			tostring(section.headerType), tostring(section.firstChildSectionID), tostring(section.siblingSectionID),
			Join(unpack(C_EncounterJournal.GetSectionIconFlags(rootSectionID) or {})))
	end

	local item = EJ_GetNumLoot() > 0 and C_EncounterJournal.GetLootInfoByIndex(1)

	if item then
		lines[#lines + 1] = ("      L %d %s slot=%s armor=%s"):format(item.itemID, tostring(item.name), tostring(item.slot),
			tostring(item.armorType))
	end
end

---Lists every tier's dungeons and raids with their encounter counts, and the first encounter of each list in detail.
---@param lines string[]
local function AddInstances(lines)
	lines[#lines + 1] = ("tiers %d current %s difficulty %s"):format(EJ_GetNumTiers(), tostring(EJ_GetCurrentTier()),
		tostring(EJ_GetDifficulty()))

	for tier = 1, EJ_GetNumTiers() do
		EJ_SelectTier(tier)
		lines[#lines + 1] = ("T %d %s"):format(tier, Join(EJ_GetTierInfo(tier)))

		for _, raid in ipairs({ false, true }) do
			for index = 1, 100 do
				local instanceID, name, _, _, buttonImage, _, _, _, _, _, mapID = EJ_GetInstanceByIndex(index, raid)

				if not instanceID then
					break
				end

				EJ_SelectInstance(instanceID)

				local encounters = 0

				while EJ_GetEncounterInfoByIndex(encounters + 1) do
					encounters = encounters + 1
				end

				local _, _, bgImage, _, loreImage = EJ_GetInstanceInfo()

				lines[#lines + 1] = ("  %s %d %s map=%s bosses=%d button=%s bg=%s lore=%s"):format(raid and "R" or "D",
					instanceID, tostring(name), tostring(mapID), encounters, tostring(buttonImage), tostring(bgImage),
					tostring(loreImage))

				if index == 1 and encounters > 0 then
					AddEncounter(lines, select(3, EJ_GetEncounterInfoByIndex(1)))
				end
			end
		end
	end
end

---@param lines string[]
local function AddArt(lines)
	local probe = UIParent:CreateTexture()

	for _, name in ipairs(ATLASES) do
		lines[#lines + 1] = ("atlas %s %s"):format(name, tostring(C_Texture.GetAtlasExists(name)))
	end

	for _, name in ipairs(FILES) do
		local path = "Interface\\EncounterJournal\\" .. name

		probe:SetTexture(path)
		lines[#lines + 1] = ("file %s id=%s texture=%s"):format(name,
			tostring(GetFileIDFromPath and GetFileIDFromPath(path)), tostring(probe:GetTexture()))
	end

	probe:SetTexture(nil)
	probe:Hide()

	-- Looked up, not created: some templates assert on keys their user sets, and OnLoad errors escape pcall.
	for _, name in ipairs(TEMPLATES) do
		local ok, info = pcall(C_XMLUtil.GetTemplateInfo, name)

		lines[#lines + 1] = ("template %s %s"):format(name, ok and info and ("%s %sx%s from %s"):format(info.type,
			info.width, info.height, info.sourceLocation) or ("MISSING " .. tostring(info)))
	end
end

---Saves the dump, then reads the search after it has had time to run.
function Probe:Save()
	local global = AUI.Profile:Global()

	if not global then
		AUI:Print("ej: no account data to save into.")

		return
	end

	local version, build = GetBuildInfo()
	local lines = { ("build %s.%s locale %s project %s"):format(version, build, GetLocale(), tostring(WOW_PROJECT_ID)) }

	for _, name in ipairs(GLOBALS) do
		lines[#lines + 1] = ("global %s %s"):format(name, type(_G[name]))
	end

	local spec = C_SpecializationInfo.GetSpecialization()

	lines[#lines + 1] = ("spec %s role %s"):format(tostring(spec),
		tostring(GetSpecializationRoleEnum and spec and GetSpecializationRoleEnum(spec)))
	lines[#lines + 1] = ("SHIFT-J %s"):format(tostring(GetBindingAction("SHIFT-J")))
	lines[#lines + 1] = ("rule %s disabled %s EJIsDisabled %s tiers %s"):format(
		tostring(Enum.GameRule.EncounterJournalDisabled),
		Join(pcall(C_GameRules.IsGameRuleActive, Enum.GameRule.EncounterJournalDisabled)),
		Join(pcall(GameRulesUtil.EJIsDisabled)), tostring(EJ_GetNumTiers()))

	local ok, problem = pcall(AddInstances, lines)

	if not ok then
		lines[#lines + 1] = "instances FAIL " .. tostring(problem)
	end

	AddArt(lines)
	global.devEncounterJournal = lines

	AUI:Print("ej: saved %d lines%s; reading the search in %d s.", #lines, ok and "" or " (the data calls failed)",
		SEARCH_WAIT)

	if type(EJ_SetSearch) ~= "function" then
		return
	end

	EJ_SetSearch(SEARCH_TEXT)
	C_Timer.After(SEARCH_WAIT, function()
		lines[#lines + 1] = ("search %q results %s finished %s size %s progress %s first %s"):format(SEARCH_TEXT,
			tostring(EJ_GetNumSearchResults()), tostring(EJ_IsSearchFinished()), tostring(EJ_GetSearchSize()),
			tostring(EJ_GetSearchProgress()), Join(EJ_GetSearchResult(1)))
		EJ_EndSearch()
		AUI:Print("ej: search recorded; /reload writes %d lines to SavedVariables.", #lines)
	end)
end

---@param rest string "clear" removes the dump; anything else saves it
function Probe:Command(rest)
	if rest == "clear" then
		local global = AUI.Profile:Global()

		if global then
			global.devEncounterJournal = nil
		end

		AUI:Print("ej: cleared; /reload writes that to SavedVariables.")

		return
	end

	self:Save()
end

AUI.Dev:Register("ej", function(rest)
	Probe:Command(rest)
end)
