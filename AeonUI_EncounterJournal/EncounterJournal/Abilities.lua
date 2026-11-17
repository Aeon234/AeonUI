local AUI = select(2, ...)

local Options = AUI.EncounterJournalOptions

local TEMPLATE = "AeonUIEncounterAbilityTemplate"
-- A description is this much narrower than its header.
local DESCRIPTION_INSET = 20

---@class AUIEncounterAbilityButton : Button
---@field expandedIcon FontString
---@field abilityIcon Texture
---@field title FontString
---@field eLeftUp Texture
---@field eMidUp Texture
---@field eRightUp Texture
---@field eLeftDown Texture
---@field eMidDown Texture
---@field eRightDown Texture
---@field cLeftUp Texture
---@field cMidUp Texture
---@field cRightUp Texture
---@field cLeftDown Texture
---@field cMidDown Texture
---@field cRightDown Texture
---@field states { up: Texture[], down: Texture[] }[] the paper header's pieces, collapsed then expanded
---@field pieces { up: Texture[], down: Texture[] } the pieces for the current state

---@class AUIEncounterAbilityHeader : Frame
---@field button AUIEncounterAbilityButton
---@field description FontString
---@field descriptionBG Texture
---@field descriptionBGBottom Texture
---@field spellID number? the spell it shows

---The boss page's Abilities: one paper header per spell, collapsed to its icon and name, expanded to the client's
---description, stacked as Retail stacks its sections. Pooled headers; open spells are remembered until the instance
---changes; late spell text is followed only while the list is shown.
---@class AUIEncounterAbilities
---@field pool table? the header pool, made with the first list
---@field headers AUIEncounterAbilityHeader[] the shown headers, top to bottom
---@field open table<number, boolean> the spells expanded on this instance
---@field child Frame? the scroll child the headers sit in
---@field following boolean `SPELL_TEXT_UPDATE` is followed
local Abilities = {
	headers = {},
	open = {},
	following = false,
}
AUI.EncounterJournalAbilities = Abilities

---@param button AUIEncounterAbilityButton
---@param down boolean
local function ShowPieces(button, down)
	for _, piece in ipairs(button.pieces.up) do
		piece:SetShown(not down)
	end

	for _, piece in ipairs(button.pieces.down) do
		piece:SetShown(down)
	end
end

---Draws a header's state: the paper, the sign and colors, and the description with its background.
---@param header AUIEncounterAbilityHeader
local function Draw(header)
	local button = header.button
	local expanded = Abilities.open[header.spellID --[[@as number]]] == true
	local color = expanded and PAPER_FRAME_EXPANDED_COLOR or PAPER_FRAME_COLLAPSED_COLOR
	local hasText = (header.description:GetText() or "") ~= ""

	for _, state in ipairs(button.states) do
		for _, piece in ipairs(state.up) do
			piece:Hide()
		end

		for _, piece in ipairs(state.down) do
			piece:Hide()
		end
	end

	button.pieces = button.states[expanded and 2 or 1]
	ShowPieces(button, false)
	button.expandedIcon:SetText(expanded and "-" or "+")
	button.expandedIcon:SetTextColor(color:GetRGB())
	button.title:SetTextColor(color:GetRGB())
	header.description:SetShown(expanded and hasText)
	header.descriptionBG:SetShown(expanded and hasText)
	header.descriptionBGBottom:SetShown(expanded and hasText)
end

---@param header AUIEncounterAbilityHeader
local function SetText(header)
	local text = C_Spell.GetSpellDescription(header.spellID --[[@as number]])

	if text == nil or text == "" then
		C_Spell.RequestLoadSpellData(header.spellID --[[@as number]])
		text = RETRIEVING_DATA
	end

	header.description:SetText(Options.AbilityText(text))
end

---@param button AUIEncounterAbilityButton
local function OnClick(button)
	local header = button:GetParent() --[[@as AUIEncounterAbilityHeader]]

	if IsModifiedClick("CHATLINK") and ChatFrameUtil.GetActiveWindow() then
		ChatFrameUtil.InsertLink(C_Spell.GetSpellLink(header.spellID --[[@as number]]))

		return
	end

	local spellID = header.spellID --[[@as number]]

	Abilities.open[spellID] = not Abilities.open[spellID] or nil
	Draw(header)
	Abilities:Layout()
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
end

---@param button AUIEncounterAbilityButton
local function OnEnter(button)
	if button.title:IsTruncated() then
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip:SetText(button.title:GetText(), nil, nil, nil, nil, true)
	end
end

---@param _ table the pool
---@param header AUIEncounterAbilityHeader
local function InitHeader(_, header)
	local button = header.button

	button.states = {
		{
			up = { button.cLeftUp, button.cMidUp, button.cRightUp },
			down = { button.cLeftDown, button.cMidDown, button.cRightDown },
		},
		{
			up = { button.eLeftUp, button.eMidUp, button.eRightUp },
			down = { button.eLeftDown, button.eMidDown, button.eRightDown },
		},
	}
	button:SetScript("OnClick", OnClick)
	button:SetScript("OnMouseDown", function()
		ShowPieces(button, true)
	end)
	button:SetScript("OnMouseUp", function()
		ShowPieces(button, false)
	end)
	button:SetScript("OnEnter", OnEnter)
	button:SetScript("OnLeave", GameTooltip_Hide)
end

---@param _ table the pool
---@param header AUIEncounterAbilityHeader
local function ResetHeader(_, header)
	header:Hide()
	header:ClearAllPoints()
	header.spellID = nil
end

---Stacks the shown headers and sizes the scroll child to them.
function Abilities:Layout()
	local sizes = {}

	for index, header in ipairs(self.headers) do
		sizes[index] = {
			height = header:GetHeight(),
			description = header.description:IsShown() and header.description:GetHeight() or nil,
		}
	end

	local offsets, height = Options.AbilityOffsets(sizes, 0)

	for index, header in ipairs(self.headers) do
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", 0, offsets[index])
		header:SetPoint("TOPRIGHT", 0, offsets[index])
	end

	(self.child --[[@as Frame]]):SetHeight(math.max(height, 1))
end

---@param _ string the event
---@param spellID number
function Abilities:OnSpellText(_, spellID)
	for _, header in ipairs(self.headers) do
		if header.spellID == spellID then
			SetText(header)
			Draw(header)
		end
	end

	self:Layout()
end

---@param shown boolean
function Abilities:Follow(shown)
	if shown == self.following then
		return
	end

	self.following = shown

	if shown then
		AUI.Events:Register("SPELL_TEXT_UPDATE", self, self.OnSpellText)
	else
		AUI.Events:Unregister("SPELL_TEXT_UPDATE", self)
	end
end

---Lists a boss's abilities in the scroll child.
---@param child Frame the Abilities scroll child
---@param boss table
function Abilities:Show(child, boss)
	if not self.pool then
		self.child = child
		self.pool = CreateFramePool("Frame", child, TEMPLATE, ResetHeader, false, InitHeader)
	end

	local pool = self.pool --[[@as table]]

	pool:ReleaseAll()
	self.headers = {}

	for index, spellID in ipairs(boss.abilities or {}) do
		local header = pool:Acquire() --[[@as AUIEncounterAbilityHeader]]

		header.spellID = spellID
		header:SetWidth(child:GetWidth())
		header.description:SetWidth(child:GetWidth() - DESCRIPTION_INSET)
		header.button.title:SetText(C_Spell.GetSpellName(spellID) or RETRIEVING_DATA)
		header.button.abilityIcon:SetTexture(C_Spell.GetSpellTexture(spellID))
		SetText(header)
		Draw(header)
		header:Show()
		self.headers[index] = header
	end

	self:Layout()
end

---Expands a spell's header and scrolls it to the top of the list, as a search result points at it.
---@param spellID number
---@param scroll ScrollFrame the Abilities scroll frame
function Abilities:Focus(spellID, scroll)
	for _, header in ipairs(self.headers) do
		if header.spellID == spellID then
			self.open[spellID] = true
			Draw(header)
			self:Layout()

			local _, _, _, _, offset = header:GetPoint(1)

			scroll:SetVerticalScroll(math.min(-offset, scroll:GetVerticalScrollRange()))

			return
		end
	end
end

---Forgets which spells were expanded, as a new instance opens.
function Abilities:Reset()
	self.open = {}
end
