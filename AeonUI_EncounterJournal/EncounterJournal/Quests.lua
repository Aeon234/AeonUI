local AUI = select(2, ...)

local Options = AUI.EncounterJournalOptions

local ROW_TEMPLATE = "AeonUIEncounterQuestLineTemplate"
local HEIGHTS = { SUMMARY = 26, QUEST = 22, GIVER = 16, PREREQ = 16 }
local INDENT = 18
local DONE_ICON, ACTIVE_ICON, AVAILABLE_ICON = "common-icon-checkmark", "Interface/GossipFrame/ActiveQuestIcon",
	"QuestNormal"
-- The parchment's text colors: a quest, its details, and anything already handed in.
local QUEST_COLOR, DETAIL_COLOR, DONE_COLOR = { 0.25, 0.1484375, 0.02 }, { 0.42, 0.3, 0.17 }, { 0.45, 0.42, 0.38 }
local COMPLETE_MARKUP = CreateAtlasMarkup(DONE_ICON, 14, 14)
local EVENTS = { "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_DATA_LOAD_RESULT" }

---@class AUIEncounterQuestLine : Button
---@field icon Texture
---@field text FontString
---@field line table? the line it shows
---@field waypoint number[]? where a click points the map: `{ map, x, y }`, x and y in percent
---@field ready boolean? its scripts are set

---@class AUIEncounterQuestContainer : Frame
---@field ScrollBox WowScrollBoxList
---@field ScrollBar EventFrame

---The Quests tab: the instance's dungeon quests for the player's faction, each with whether it is handed in, where its
---giver stands (a click sets a map waypoint) and the quests it needs first. Quest names come from the client when it
---knows them; quest events are followed only while the list is shown.
---@class AUIEncounterQuests
---@field container AUIEncounterQuestContainer? the list, set up on first use
---@field following boolean the quest events are followed
---@field list table[]? the shown instance's quests for the player's faction
local Quests = {
	following = false,
}
AUI.EncounterJournalQuests = Quests

---@param questID number
---@return boolean
local function IsDone(questID)
	return C_QuestLog.IsQuestFlaggedCompleted(questID) == true
end

---@param questID number
---@param fallback string? the data's English name for the quest
---@return string name the client's name for the quest, else the data's, else a placeholder until it loads
local function QuestName(questID, fallback)
	local title = C_QuestLog.GetTitleForQuestID(questID)

	if title and title ~= "" then
		return title
	end

	C_QuestLog.RequestLoadQuestByID(questID)

	return fallback or AUI.JournalData.questNames[questID] or RETRIEVING_DATA
end

---@param questID number
---@return string|number icon
---@return boolean atlas
local function StatusIcon(questID)
	if IsDone(questID) then
		return DONE_ICON, true
	elseif C_QuestLog.IsOnQuest(questID) then
		return ACTIVE_ICON, false
	end

	return AVAILABLE_ICON, true
end

---@param texture Texture
---@param icon string|number
---@param atlas boolean
local function SetIcon(texture, icon, atlas)
	if atlas then
		texture:SetAtlas(icon --[[@as string]])
	else
		texture:SetTexture(icon)
	end
end

---Points the map at a spot, as AeonUI's world map markers do.
---@param waypoint number[] `{ map, x, y }`, x and y in percent
local function SetWaypoint(waypoint)
	local map, x, y = waypoint[1], waypoint[2], waypoint[3]

	if C_Map.CanSetUserWaypointOnMap(map) then
		C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100))
		C_SuperTrack.SetSuperTrackedUserWaypoint(true)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	end
end

---@param row AUIEncounterQuestLine
local function OnClick(row)
	if row.waypoint then
		SetWaypoint(row.waypoint)
	end
end

---@param row AUIEncounterQuestLine
local function OnEnter(row)
	if row.text:IsTruncated() then
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(row.text:GetText(), nil, nil, nil, nil, true)
	end
end

---@param row AUIEncounterQuestLine
---@param line table from `Options.QuestLines`
local function InitializeRow(row, line)
	local kind, color, indent, icon, atlas = line.kind, DETAIL_COLOR, INDENT, nil, false

	row.line, row.waypoint = line, nil
	row:SetHeight(HEIGHTS[kind] --[[@as number]])

	if kind == "SUMMARY" then
		local text, complete = Quests.CountText(Options.QuestProgress(Quests.list or {}, IsDone))

		row.text:SetText(text)
		color, indent = complete and { GREEN_FONT_COLOR:GetRGB() } or QUEST_COLOR, 0
	elseif kind == "QUEST" then
		local quest = line.quest

		row.text:SetText(("[%d] %s"):format(quest.level, QuestName(quest.id, quest.name)))
		icon, atlas = StatusIcon(quest.id)
		color, indent = IsDone(quest.id) and DONE_COLOR or QUEST_COLOR, 0
	elseif kind == "GIVER" then
		local quest = line.quest

		row.text:SetText(quest.where or "")
		row.waypoint = quest.map and { quest.map, quest.x, quest.y } or nil
	else
		local names = {}
		local ids = type(line.step) == "table" and line.step or { line.step }

		for index, id in ipairs(ids) do
			local giver = AUI.JournalData.questGivers[id]

			names[index] = QuestName(id)

			if not row.waypoint and giver and not IsDone(id) then
				row.waypoint = { giver.map, giver.x, giver.y }
			end
		end

		row.text:SetText(REQUIRES_LABEL .. " " .. table.concat(names, " / "))
		icon, atlas = Options.StepDone(line.step, IsDone) and DONE_ICON or AVAILABLE_ICON, true
		color = Options.StepDone(line.step, IsDone) and DONE_COLOR or DETAIL_COLOR
	end

	row.icon:SetShown(icon ~= nil)

	if icon then
		SetIcon(row.icon, icon, atlas)
	end

	row.icon:ClearAllPoints()
	row.icon:SetPoint("LEFT", indent, 0)
	row.text:ClearAllPoints()
	row.text:SetPoint("LEFT", indent + (icon and 18 or 0), 0)
	row.text:SetPoint("RIGHT", -4, 0)
	row.text:SetFontObject(kind == "QUEST" and "GameFontNormal" or kind == "SUMMARY" and "GameFontNormalMed3"
		or "GameFontNormalSmall")
	row.text:SetTextColor(unpack(color))
end

---@param container AUIEncounterQuestContainer
function Quests:Setup(container)
	local view = CreateScrollBoxListLinearView()

	view:SetElementExtentCalculator(function(_, line)
		return HEIGHTS[line.kind]
	end)
	view:SetElementInitializer(ROW_TEMPLATE, function(row, line)
		if not row.ready then
			row.ready = true
			row:SetScript("OnClick", OnClick)
			row:SetScript("OnEnter", OnEnter)
			row:SetScript("OnLeave", GameTooltip_Hide)
		end

		InitializeRow(row, line)
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(container.ScrollBox, container.ScrollBar, view)
	container:SetScript("OnShow", function()
		self:Follow(true)
	end)
	container:SetScript("OnHide", function()
		self:Follow(false)
	end)
	self.container = container
end

---Lists an instance's quests for the player's faction.
---@param instance table
function Quests:Show(instance)
	local container = self.container --[[@as AUIEncounterQuestContainer]]

	self.list = Options.Quests(instance, (UnitFactionGroup("player")))
	container.ScrollBox:SetDataProvider(CreateDataProvider(Options.QuestLines(self.list)))
end

---@param done integer quests handed in
---@param total integer
---@return string text `Quests 3/7`, behind a check mark once all are handed in
---@return boolean complete every quest is handed in
function Quests.CountText(done, total)
	local complete = total > 0 and done == total
	local text = ("%s %d/%d"):format(QUESTS_LABEL, done, total)

	return complete and COMPLETE_MARKUP .. " " .. text or text, complete
end

---@param instance table
---@return integer done
---@return integer total
function Quests:Progress(instance)
	return Options.QuestProgress(Options.Quests(instance, (UnitFactionGroup("player"))), IsDone)
end

function Quests:Refresh()
	local container = self.container

	if container then
		container.ScrollBox:ForEachFrame(InitializeRow)
	end
end

---@param shown boolean
function Quests:Follow(shown)
	if shown == self.following then
		return
	end

	self.following = shown

	for _, event in ipairs(EVENTS) do
		if shown then
			AUI.Events:Register(event, self, function()
				AUI.Events:Coalesce("encounterJournalQuests", function()
					self:Refresh()
				end)
			end)
		else
			AUI.Events:Unregister(event, self)
		end
	end
end
