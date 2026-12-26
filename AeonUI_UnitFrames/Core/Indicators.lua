---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local FadeRule = UF.FadeRule
local Frames = UF.Frames

local PATH = [[Interface\AddOns\AeonUI_UnitFrames\Media\Textures\Indicators\]]

-- The kinds, in the order the designer lists them, and their names.
local KINDS = { "marker", "leader", "combat", "resting" }
local LABELS = { marker = L["Raid Marker"], leader = LEADER, combat = COMBAT, resting = TUTORIAL_TITLE30 }

-- The client's sheet of the eight raid markers, and test mode's marker on it: the skull, and where it lies.
local MARKERS = [[Interface\TargetingFrame\UI-RaidTargetingIcons]]
local TEST_MARKER = 8
local TEST_MARKER_COORDS = { 0.75, 1, 0.25, 0.5 }

-- The client's icons of a group's leader, of the guide of a group the dungeon finder made, and of a raid's assistant.
local LEADER_ATLAS = "UI-HUD-UnitFrame-Player-Group-LeaderIcon"
local GUIDE_ATLAS = "UI-HUD-UnitFrame-Player-Group-GuideIcon"
local ASSISTANT = [[Interface\GroupFrame\UI-Group-AssistantIcon]]

-- The frame of a flipbook that stands for it where it is drawn still, counted from 0.
local STILL_FRAME = 20

-- The settings' `apply`.
local APPLY = "ApplyIndicators"

---What an indicator is drawn from: an atlas, or a file and the part of it.
---@class UFIndicatorArt
---@field atlas string?
---@field file string?
---@field coords number[]? left, right, top and bottom of the part of the file; the whole file without
---@field flipbook number[]? for an atlas the client plays as a loop: its rows, columns, frames and seconds

---The textures an indicator offers.
---@class UFIndicatorTextures
---@field keys string[] in the order they are offered; a key is what is stored
---@field names table<string, string>
---@field art table<string, UFIndicatorArt>

---@param list table[] a key, a name and the art, each
---@return UFIndicatorTextures
local function Choices(list)
	local textures = { keys = {}, names = {}, art = {} }

	for index, choice in ipairs(list) do
		local key = choice[1]

		textures.keys[index], textures.names[key], textures.art[key] = key, choice[2], choice[3]
	end

	return textures
end

---@param name string
---@return UFIndicatorArt
local function File(name)
	return { file = PATH .. name }
end

-- The textures of the kinds that have a choice. `blizzard` is each one's default.
---@type table<string, UFIndicatorTextures>
local TEXTURES = {
	combat = Choices({
		{ "blizzard", L["Blizzard"], { atlas = "UI-HUD-UnitFrame-Player-CombatIcon" } },
		{ "pixelswords", L["Pixel Swords"], File("CombatPixelSwords") },
		{ "fist", L["Fist"], File("CombatFist") },
		{ "redcross", L["Red Cross"], File("CombatRedCross") },
		{ "redcircle", L["Red Circle"], File("CombatRedCircle") },
		{ "redsquare", L["Red Square"], File("CombatRedSquare") },
		{ "outlineswords", L["Outline Swords"], File("CombatOutlineSwords") },
		{ "purpleswords", L["Purple Swords"], File("CombatPurpleSwords") },
		{ "whiteswords", L["White Swords"], File("CombatWhiteSwords") },
		{ "blueswords", L["Blue Swords"], File("CombatBlueSwords") },
		{ "steelswords", L["Steel Swords"], File("CombatSteelSwords") },
	}),
	resting = Choices({
		{
			"blizzard",
			L["Blizzard"],
			{ file = [[Interface\CharacterFrame\UI-StateIcon]], coords = { 0, 0.5, 0, 0.421875 } },
		},
		{
			"animated",
			L["Blizzard Animated"],
			{ atlas = "UI-HUD-UnitFrame-Player-Rest-Flipbook", flipbook = { 7, 6, 42, 1.5 } },
		},
		{ "bluezzz", L["Blue Zzz"], File("RestingBlueZzz") },
		{ "grayzzz", L["Gray Zzz"], File("RestingGrayZzz") },
		{ "thought", L["Thought Bubble"], File("RestingThought") },
		{ "darkbluezzz", L["Dark Blue Zzz"], File("RestingDarkBlueZzz") },
		{ "greencircle", L["Green Circle"], File("RestingGreenCircle") },
		{ "greensquare", L["Green Square"], File("RestingGreenSquare") },
		-- The client finds a `.blp` and a `.tga` by the name alone.
		{ "grayglyph", L["Gray Glyph"], File("RestingGrayGlyph.png") },
		{ "whitezzz", L["White Zzz"], File("RestingWhiteZzz") },
	}),
}

-- What the kinds without a choice are drawn from where no unit gives it: the skull, and the leader's icon.
---@type table<string, UFIndicatorArt>
local FIXED = {
	marker = { file = MARKERS, coords = TEST_MARKER_COORDS },
	leader = { atlas = LEADER_ATLAS },
}

-- The events that change each kind.
local EVENTS = {
	marker = { "RAID_TARGET_UPDATE" },
	leader = { "PARTY_LEADER_CHANGED", "GROUP_ROSTER_UPDATE" },
	combat = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" },
	resting = { "PLAYER_UPDATE_RESTING" },
}

---What an indicator is by default.
---@class UFIndicatorDefault
---@field enabled boolean
---@field size number in units
---@field point FramePoint the indicator's own point
---@field relativePoint FramePoint? the health bar's point it is held at; `point` without one
---@field x number? how far right of that point, in units
---@field y number? how far above it

---An indicator on a unit frame.
---@class UFIndicatorPart
---@field icon Texture
---@field assistant Texture? the leader's second icon, on the first
---@field loop AnimationGroup? plays a flipbook on the icon; made with the first one chosen
---@field flip Animation? the loop's one animation
---@field animated boolean? whether the icon's texture is a flipbook
---@field key string? the texture the icon was last given
---@field on boolean whether the indicator is in use: it follows its unit, or shows its sample in test mode

---A unit frame's indicators.
---@class UFIndicatorSet
---@field feature UFFeature
---@field frame UFUnitFrame
---@field health UFHealthBar the bar the indicators are held against
---@field holder Frame the indicators' parent, which is the texts'
---@field parts table<string, UFIndicatorPart> by kind; a kind that was never on has none

---@class UFIndicatorEntry
---@field kinds string[] the kinds the feature declared, in order
---@field tree table the feature's declared indicators
---@field sets UFIndicatorSet[] one per frame that was built

---The indicators of the unit frames: a raid marker, the group's leader or a raid's assistant, combat and resting. One
---that is off has no texture, and a kind no frame shows has no event. A value the client may keep secret goes to the
---client unread.
---@class UFIndicators
---@field features table<UFFeature, UFIndicatorEntry>
---@field sets table<UFUnitFrame, UFIndicatorSet>
---@field listening table<string, boolean> the kinds whose events are registered
local Indicators = { features = {}, sets = {}, listening = {} }
UF.Indicators = Indicators

local owner = AUI.Events:Owner(Indicators)

---Returns what draws one still picture of an indicator's art: for a flipbook, one frame of its sheet.
---@param art UFIndicatorArt
---@return string|number asset a file or an atlas
---@return boolean isAtlas
---@return number[]? coords the part of a file
function Indicators:Still(art)
	local flipbook = art.flipbook
	local info = flipbook and C_Texture.GetAtlasInfo(art.atlas --[[@as string]])

	if not flipbook or not info then
		return (art.atlas or art.file) --[[@as string]], art.atlas ~= nil, art.coords
	end

	local rows, columns = flipbook[1], flipbook[2]
	local width = (info.rightTexCoord - info.leftTexCoord) / columns
	local height = (info.bottomTexCoord - info.topTexCoord) / rows
	local left = info.leftTexCoord + STILL_FRAME % columns * width
	local top = info.topTexCoord + math.floor(STILL_FRAME / columns) * height

	return (info.file or info.filename) --[[@as string|number]], false, { left, left + width, top, top + height }
end

---Returns the art an indicator is drawn from in a drawing of its frame.
---@param kind string
---@param key string? the chosen texture, of a kind that has a choice
---@return UFIndicatorArt
function Indicators:Art(kind, key)
	local textures = TEXTURES[kind]

	if textures then
		return key and textures.art[key] or textures.art.blizzard
	end

	return FIXED[kind]
end

---Returns the settings of a frame's indicators, for the feature's tree under `indicators`.
---@param defaults table<string, UFIndicatorDefault> by kind: the indicators the frame has
---@return table
function Indicators:Settings(defaults)
	local tree = {}

	for kind, default in pairs(defaults) do
		local textures = TEXTURES[kind]
		local point = default.point

		tree[kind] = {
			enabled = { kind = "boolean", default = default.enabled, label = ENABLE, apply = APPLY },
			texture = textures and {
				kind = "choice",
				default = "blizzard",
				values = textures.keys,
				names = textures.names,
				label = L["Texture"],
				picture = function(key)
					return self:Still(textures.art[key])
				end,
				apply = APPLY,
			} or nil,
			size = {
				kind = "number",
				default = default.size,
				min = 8,
				max = 64,
				step = 1,
				label = HUD_EDIT_MODE_SETTING_MINIMAP_SIZE,
				apply = APPLY,
			},
			position = {
				kind = "position",
				default = { point, default.relativePoint or point, default.x or 0, default.y or 0 },
				label = L["Position"],
				apply = APPLY,
			},
		}
	end

	return tree
end

---Starts or stops the loop of an indicator whose texture is a flipbook.
---@param part UFIndicatorPart
---@param on boolean
local function Loop(part, on)
	local loop = part.loop

	if not loop then
		return
	end

	if on and part.animated then
		if not loop:IsPlaying() then
			loop:Play()
		end
	else
		loop:Stop()
	end
end

---Gives an indicator's icon its texture.
---@param part UFIndicatorPart
---@param art UFIndicatorArt
local function Paint(part, art)
	local icon, flipbook, coords = part.icon, art.flipbook, art.coords

	-- A loop cuts whatever its texture holds into frames.
	Loop(part, false)

	if art.atlas then
		icon:SetAtlas(art.atlas)
	else
		icon:SetTexture(art.file)

		if coords then
			icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
		else
			icon:SetTexCoord(0, 1, 0, 1)
		end
	end

	if flipbook then
		local loop, flip = part.loop, part.flip

		if not loop then
			loop = icon:CreateAnimationGroup()
			flip = loop:CreateAnimation("FlipBook")
			loop:SetLooping("REPEAT")
			part.loop, part.flip = loop, flip
		end

		---@cast flip -nil
		flip:SetFlipBookRows(flipbook[1])
		flip:SetFlipBookColumns(flipbook[2])
		flip:SetFlipBookFrames(flipbook[3])
		flip:SetDuration(flipbook[4])
	end

	part.animated = flipbook ~= nil
end

-- Brings an indicator in line with its unit. The raid marker's index and the two answers about the group may be secret:
-- the index is tested against nil alone, which the client allows, and all three go to the client unread.
---@type table<string, fun(part: UFIndicatorPart, unit: string)>
local UPDATE = {
	marker = function(part, unit)
		local icon = part.icon
		local index = GetRaidTargetIndex(unit)

		if index then
			SetRaidTargetIconTexture(icon, index)
			icon:Show()
		else
			icon:Hide()
		end
	end,
	leader = function(part, unit)
		part.icon:SetAtlas(HasLFGRestrictions() and GUIDE_ATLAS or LEADER_ATLAS)
		part.icon:SetAlphaFromBoolean(UnitIsGroupLeader(unit), 1, 0)
		part.assistant--[[@as Texture]]:SetAlphaFromBoolean(UnitIsGroupAssistant(unit), 1, 0)
	end,
	combat = function(part)
		part.icon:SetShown(FadeRule:InCombat())
	end,
	resting = function(part)
		local resting = IsResting()

		part.icon:SetShown(resting)
		Loop(part, resting)
	end,
}

-- Shows an indicator's sample, for test mode.
---@type table<string, fun(part: UFIndicatorPart)>
local SAMPLE = {
	marker = function(part)
		SetRaidTargetIconTexture(part.icon, TEST_MARKER)
		part.icon:Show()
	end,
	leader = function(part)
		part.icon:SetAtlas(LEADER_ATLAS)
		part.icon:SetAlpha(1)
		part.assistant--[[@as Texture]]:SetAlpha(0)
	end,
	combat = function(part)
		part.icon:Show()
	end,
	resting = function(part)
		part.icon:Show()
		Loop(part, true)
	end,
}

---Creates an indicator, hidden.
---@param holder Frame
---@param kind string
---@return UFIndicatorPart
local function Create(holder, kind)
	-- Under the frame's texts, which are the holder's too.
	local icon = holder:CreateTexture(nil, "ARTWORK")
	---@type UFIndicatorPart
	local part = { icon = icon, on = false }

	if kind == "marker" then
		icon:SetTexture(MARKERS)
	elseif kind == "leader" then
		local assistant = holder:CreateTexture(nil, "ARTWORK")

		assistant:SetTexture(ASSISTANT)
		assistant:SetAllPoints(icon)
		part.assistant = assistant
	end

	return part
end

---Shows or hides everything an indicator has. One that follows its unit is shown, and what of it is seen is the
---unit's.
---@param part UFIndicatorPart
---@param on boolean
local function Toggle(part, on)
	part.on = on
	part.icon:SetShown(on)

	if part.assistant then
		part.assistant:SetShown(on)
	end

	if not on then
		Loop(part, false)
	end
end

---Updates one kind on every frame that shows it. A hidden frame is updated as it shows, and one in test mode keeps its
---sample.
---@param kind string
local function Refresh(kind)
	local update = UPDATE[kind]

	for frame, set in pairs(Indicators.sets) do
		local part = set.parts[kind]

		if part and part.on and not set.feature.testing and frame:IsVisible() then
			update(part, frame.__unit)
		end
	end
end

-- Each kind's event handler.
---@type table<string, AUIEventHandler>
local HANDLERS = {}

for _, kind in ipairs(KINDS) do
	HANDLERS[kind] = function()
		Refresh(kind)
	end
end

---Registers the events of the kinds some frame shows, and drops those of the others.
local function Listen()
	local listening, used = Indicators.listening, {}

	for _, set in pairs(Indicators.sets) do
		for kind, part in pairs(set.parts) do
			used[kind] = used[kind] or part.on
		end
	end

	for kind, events in pairs(EVENTS) do
		local wanted = used[kind] == true

		if wanted ~= (listening[kind] == true) then
			listening[kind] = wanted

			for _, event in ipairs(events) do
				if wanted then
					owner:On(event, HANDLERS[kind])
				else
					owner:Off(event)
				end
			end
		end
	end
end

---Brings a feature's indicators in line with their settings and with whether each frame is on. An indicator follows
---its unit while its frame is on, and shows its sample in test mode. A feature calls it after its frames were turned
---on or off and as test mode's content; it is also what applies an indicator's setting. Nothing here is protected.
---@param feature UFFeature
function Indicators.Sync(feature)
	local entry = Indicators.features[feature]
	local sets = entry.sets

	-- A feature whose frames are still to be made has no settings to read yet either.
	if not sets[1] then
		return
	end

	local db, testing = feature.db.indicators, feature.testing

	for _, set in ipairs(sets) do
		local frame, parts = set.frame, set.parts
		local live = testing or not Frames.parked[frame]

		for _, kind in ipairs(entry.kinds) do
			local slot, part = db[kind], parts[kind]
			local wanted = slot.enabled and live

			if wanted and not part then
				part = Create(set.holder, kind)
				parts[kind] = part
			end

			if not part then
				-- An indicator that was never on has nothing to hide.
			elseif wanted then
				local icon, position, texture = part.icon, slot.position, slot.texture

				icon:SetSize(slot.size, slot.size)
				icon:ClearAllPoints()
				icon:SetPoint(position[1], set.health, position[2], position[3], position[4])

				if texture and texture ~= part.key then
					part.key = texture
					Paint(part, Indicators:Art(kind, texture))
				end

				Toggle(part, true)

				if testing then
					SAMPLE[kind](part)
				elseif frame:IsVisible() then
					UPDATE[kind](part, frame.__unit)
				end
			else
				Toggle(part, false)
			end
		end
	end

	Listen()
end

---Brings a frame's indicators in line with its unit. A feature calls it from the frame's `PostUpdate`, which oUF runs
---when the unit changes and when the frame shows.
---@param frame UFUnitFrame
function Indicators:Update(frame)
	local set = self.sets[frame]

	if not set or set.feature.testing then
		return
	end

	for kind, part in pairs(set.parts) do
		if part.on then
			UPDATE[kind](part, frame.__unit)
		end
	end
end

---Returns a feature's indicators as the designer's elements, in the kinds' order, on the strip's second line.
---@param feature UFFeature
---@return AUIDesignerElement[]
function Indicators:Elements(feature)
	local entry = self.features[feature]
	---@type AUIDesignerElement[]
	local elements = {}

	if not entry then
		return elements
	end

	for _, kind in ipairs(entry.kinds) do
		local slot = entry.tree[kind]
		local texture = slot.texture

		elements[#elements + 1] = {
			label = LABELS[kind],
			line = 2,
			enabled = slot.enabled,
			position = slot.position,
			size = slot.size,
			rows = texture and { texture, slot.size, slot.position } or { slot.size, slot.position },
			icon = function()
				return self:Still(self:Art(kind, texture and AUI.Store:Get(texture)))
			end,
		}
	end

	return elements
end

---Gives a feature `ApplyIndicators`, which applies every setting of its indicators.
---@param feature UFFeature
---@param tree table what `Settings` returned for it
function Indicators:Attach(feature, tree)
	local kinds = {}

	for _, kind in ipairs(KINDS) do
		if tree[kind] then
			kinds[#kinds + 1] = kind
		end
	end

	self.features[feature] = { kinds = kinds, tree = tree, sets = {} }
	feature.ApplyIndicators = Indicators.Sync
end

---Keeps a frame for its feature's indicators. The indicators are made by `Sync`.
---@param feature UFFeature
---@param frame UFUnitFrame
---@param health UFHealthBar the frame's health bar, which the indicators are held against
---@param holder Frame what `Texts:Build` returned for the frame
function Indicators:Build(feature, frame, health, holder)
	local sets = self.features[feature].sets
	---@type UFIndicatorSet
	local set = { feature = feature, frame = frame, health = health, holder = holder, parts = {} }

	sets[#sets + 1] = set
	self.sets[frame] = set
end
