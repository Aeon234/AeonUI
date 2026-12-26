---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local LSM = LibStub("LibSharedMedia-3.0")
local Frames = UF.Frames
local Tags = UF.Tags

-- The keys of a frame's texts in its settings, in order.
local KEYS = { "text1", "text2", "text3", "text4", "text5" }

-- The Font choice that follows the font every unit frame has.
local FONT_DEFAULT = "Default"

-- The font flags of the Outline choices that have an outline.
local FLAGS = { OUTLINE = "OUTLINE", THICK = "THICKOUTLINE" }

-- The longest tag string, in bytes.
local TAG_LENGTH = 120

---What a text is by default.
---@class UFTextDefault
---@field tag string
---@field size number the font size, in units
---@field point FramePoint the text's own point
---@field relativePoint FramePoint? the health bar's point it is held at; `point` without one
---@field x number? how far right of that point, in units
---@field y number? how far above it
---@field width number? the width of the box the client cuts the text in; as wide as its text without one
---@field color number[]?
---@field outline string? the font flags the text has while its Outline is Default and General gives none

---A text on a unit frame, which oUF's Tags element writes.
---@class UFTagText : FontString
---@field __owner table what the element reads the unit and the colors from: the unit frame, or test mode's stand-in
---@field UpdateTag fun(self: UFTagText) writes the text; set while the text is tagged

---A unit frame's texts.
---@class UFTextSet
---@field frame UFUnitFrame
---@field health UFHealthBar the bar the texts are held against
---@field holder Frame the texts' parent: over everything on the frame, and not clipped
---@field texts table<integer, UFTagText> by slot; a slot that was never on has none
---@field owner table test mode's stand-in for the frame, which has the texts read the player

---@class UFTextEntry
---@field tree table the feature's declared texts
---@field sets UFTextSet[] one per frame that was built

---The texts of the unit frames: five slots a frame, each a tag string with its own font, color, width and place. A slot
---that is off or empty has no font string, and a frame that is off has no text tagged.
---@class UFTexts
---@field features table<UFFeature, UFTextEntry>
---@field designs table<table, table<integer, string>> per declared tree, the designed font flags of its slots
local Texts = { features = {}, designs = {} }
UF.Texts = Texts

---@return string[]
local function FontList()
	local list = { FONT_DEFAULT }

	for _, name in ipairs(LSM:List(LSM.MediaType.FONT)) do
		list[#list + 1] = name
	end

	return list
end

---@param name string
---@return string
local function FontFace(name)
	return LSM:Fetch(LSM.MediaType.FONT, name ~= FONT_DEFAULT and name or AUI.db.unitframes.font) --[[@as string]]
end

---@param value string
---@return boolean
local function ValidTag(value)
	return Tags:Valid(value)
end

---Returns the settings of a frame's five texts, for the feature's tree under `texts`.
---@param defaults UFTextDefault[] the texts the frame has by default, from the first slot; the other slots are empty
---@return table
function Texts:Settings(defaults)
	local tree, designs = {}, {}

	for index, key in ipairs(KEYS) do
		local default = defaults[index]
		local point = default and default.point or "CENTER"

		tree[key] = {
			enabled = { kind = "boolean", default = default ~= nil, label = ENABLE, apply = "ApplyTexts" },
			tag = {
				kind = "string",
				default = default and default.tag or "",
				maxLength = TAG_LENGTH,
				label = L["Tag"],
				tip = L["A name in brackets is filled in by the frame: [name], [level], [curhp:abbr], [maxhp:abbr], [perhp], [curpp:abbr], [perpp], [absorbs:abbr], [name:target], [status]. A color tag colors what follows it: [raidcolor], [powercolor], [levelcolor]. In [prefix$>name<$suffix] the prefix and the suffix show only while the name has a value."],
				valid = ValidTag,
				apply = "ApplyTexts",
			},
			font = {
				kind = "string",
				default = FONT_DEFAULT,
				label = L["Font"],
				list = FontList,
				face = FontFace,
				apply = "ApplyTexts",
			},
			outline = {
				kind = "choice",
				default = "DEFAULT",
				values = { "DEFAULT", "NONE", "OUTLINE", "THICK" },
				names = { DEFAULT = DEFAULT, NONE = NONE, OUTLINE = L["Outline"], THICK = L["Thick Outline"] },
				label = L["Outline"],
				apply = "ApplyTexts",
			},
			size = {
				kind = "number",
				default = default and default.size or 20,
				min = 8,
				max = 40,
				step = 1,
				label = FONT_SIZE,
				apply = "ApplyTexts",
			},
			color = {
				kind = "color",
				default = default and default.color or { 1, 1, 1 },
				label = COLOR,
				apply = "ApplyTexts",
			},
			width = {
				kind = "number",
				default = default and default.width or 0,
				min = 0,
				max = 600,
				step = 1,
				label = L["Width"],
				tip = L["A longer text is cut at this width. At 0 the text is as wide as it needs."],
				apply = "ApplyTexts",
			},
			position = {
				kind = "position",
				default = {
					point,
					default and default.relativePoint or point,
					default and default.x or 0,
					default and default.y or 0,
				},
				label = L["Position"],
				apply = "ApplyTexts",
			},
		}
		designs[index] = default and default.outline
	end

	self.designs[tree] = designs

	return tree
end

---Gives a text its font, color, width and place from its slot.
---@param text UFTagText
---@param health UFHealthBar
---@param slot table the slot's resolved settings
---@param design string? the slot's designed font flags
local function Style(text, health, slot, design)
	local own = slot.outline ~= "DEFAULT"
	local flags = design
	local file = slot.font ~= FONT_DEFAULT and LSM:Fetch(LSM.MediaType.FONT, slot.font, true)
	local position, color = slot.position, slot.color
	local point = position[1]

	if own then
		flags = FLAGS[slot.outline]
	end

	local loaded, set = false, false

	if file then
		-- `SetFont` raises an error for a file the client cannot load.
		loaded, set = pcall(text.SetFont, text, file, slot.size, AUI.Fonts:Flags(flags, own))
	end

	-- A font nobody has, or a file the client cannot load, leaves the text the font every unit frame has.
	if not (loaded and set) then
		text:SetFontObject(AUI.Fonts:Get(slot.size, flags, own or nil))
	end

	text:SetTextColor(color[1], color[2], color[3], color[4] or 1)
	-- At 0 the text is as wide as it needs.
	text:SetWidth(slot.width)
	text:SetJustifyH(point:find("LEFT") and "LEFT" or point:find("RIGHT") and "RIGHT" or "CENTER")
	text:ClearAllPoints()
	text:SetPoint(point, health, position[2], position[3], position[4])
end

---Brings a feature's texts in line with their settings and with whether each frame is on. A text is tagged while its
---frame is on or in test mode, where it reads the player. A feature calls it after its frames were turned on or off
---and as test mode's content; it is also what applies a text's setting. Nothing here is protected.
---@param feature UFFeature
function Texts.Sync(feature)
	local entry = Texts.features[feature]
	local sets = entry.sets

	-- A feature whose frames are still to be made has no settings to read yet either.
	if not sets[1] then
		return
	end

	local db, designs, testing = feature.db.texts, Texts.designs[entry.tree], feature.testing

	for _, set in ipairs(sets) do
		local frame, texts = set.frame, set.texts
		local live = testing or not Frames.parked[frame]
		local unit = frame.__unit

		for index, key in ipairs(KEYS) do
			local slot, text = db[key], texts[index]
			local wanted = slot.enabled and slot.tag ~= ""

			-- A text is made with its first tag, so every text there is has a font.
			if wanted and live and not text then
				text = set.holder:CreateFontString(nil, "OVERLAY") --[[@as UFTagText]]
				text:SetWordWrap(false)
				texts[index] = text
			end

			if not text then
				-- A slot that was never on has nothing to take off.
			elseif wanted and live then
				Style(text, set.health, slot, designs[index])
				-- Takes the text's last tag string off first.
				frame:Tag(text, slot.tag)
				text:Show()

				if testing then
					text.__owner = set.owner
					text:UpdateTag()
				elseif frame:IsVisible() and (UnitExists(unit) or UnitIsVisible(unit)) then
					-- oUF writes a frame's texts as it shows, which this frame did before the text was tagged.
					text:UpdateTag()
				end
			else
				frame:Untag(text)
				text:Hide()
			end
		end
	end
end

---Brings every frame's texts in line again, after the font or the outline every unit frame has was changed: a text
---with a font of its own takes the outline from there.
function Texts:Refont()
	for feature in pairs(self.features) do
		Texts.Sync(feature)
	end
end

---Returns the Text and Indicators tab of a feature's settings page: a designer with the feature's five texts and, on the
---strip's second line, its indicators.
---@param feature UFFeature one `Attach` was called for
---@return AUIPageTab
function Texts:Tab(feature)
	local entry = self.features[feature]
	local elements = {}

	for index, key in ipairs(KEYS) do
		local slot = entry.tree[key]

		elements[index] = {
			label = L["Text %d"]:format(index),
			enabled = slot.enabled,
			position = slot.position,
			width = slot.width,
			rows = { slot.tag, slot.font, slot.outline, slot.size, slot.color, slot.width, slot.position },
			GetRegion = function()
				local set = entry.sets[1]
				-- A slot that was never on has no text.
				local text = set and set.texts[index] --[[@as UFTagText?]]

				-- A text that was turned off, or whose frame is, keeps its last look.
				if text and text:IsShown() then
					return text
				end
			end,
		}
	end

	-- `Indicators.lua` loads after this file.
	for _, element in ipairs(UF.Indicators:Elements(feature)) do
		elements[#elements + 1] = element
	end

	return {
		id = "text",
		label = L["Text and Indicators"],
		rows = {},
		designer = {
			-- The texts are held against the health bar, which its border's frame holds. A frame still to be made has
			-- its settings' size.
			GetSize = function()
				local set = entry.sets[1]

				if set then
					return set.health.border.owner:GetSize()
				end

				return feature.db.width, feature.db.height
			end,
			GetBorder = function()
				return feature.db.border
			end,
			GetBar = function()
				local set = entry.sets[1]

				if set then
					return set.health, UF.HealthBar.texture
				end
			end,
			elements = elements,
		},
	}
end

---Gives a feature `ApplyTexts`, which applies every setting of its texts.
---@param feature UFFeature
---@param tree table what `Settings` returned for it
function Texts:Attach(feature, tree)
	self.features[feature] = { tree = tree, sets = {} }
	feature.ApplyTexts = Texts.Sync
end

---Creates what holds a frame's texts. The texts are made by `Sync`.
---@param feature UFFeature
---@param frame UFUnitFrame
---@param health UFHealthBar the frame's health bar, which the texts are held against
---@return Frame holder the texts' parent
function Texts:Build(feature, frame, health)
	local holder = CreateFrame("Frame", nil, frame)
	local sets = self.features[feature].sets

	holder:SetAllPoints(health)
	-- Over the health bar's parts and what else a frame lays over them.
	holder:SetFrameLevel(frame:GetFrameLevel() + UF.BarText.level + 3)
	sets[#sets + 1] = {
		frame = frame,
		health = health,
		holder = holder,
		texts = {},
		owner = { __unit = "player", colors = frame.colors },
	}

	return holder
end
