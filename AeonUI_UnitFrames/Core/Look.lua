---@type AUI, UF
local AUI, UF = AeonUI, select(2, ...)

local L = AUI.L
local LSM = LibStub("LibSharedMedia-3.0")

-- The font flags of each outline choice that has an outline, and the choices with slug rendering. `NONE` and `SLUG`
-- leave every text the outline the design gives it.
local FLAGS = { OUTLINE = "OUTLINE", THICK = "THICKOUTLINE", SLUG_OUTLINE = "OUTLINE", SLUG_THICK = "THICKOUTLINE" }
local SLUG = { SLUG = true, SLUG_OUTLINE = true, SLUG_THICK = true }

-- The client's own bar art, by the name the Bar Texture list shows it under: the atlases its unit frames fill their
-- power bars with. `PowerBarColor` names an atlas for a power outright, or the last part of the one on the Player
-- Frame. A power with several fills, as Stagger, names none and is left out, and so is an atlas this client does not
-- have.
---@type table<string, string>
local ATLASES = {}

for token, info in pairs(PowerBarColor) do
	local element = info.atlasElementName
	local atlas = info.atlas or element and "UI-HUD-UnitFrame-Player-PortraitOff-Bar-" .. element

	-- The table has each power under its number too.
	if type(token) == "string" and atlas and C_Texture.GetAtlasInfo(atlas) then
		-- `RUNIC_POWER` is listed as Blizzard Runic Power.
		ATLASES["Blizzard " .. token:gsub("_", " "):lower():gsub("%f[%a]%a", string.upper)] = atlas
	end
end

---The `unitframes` settings group, which no feature owns: the font, the outline and the bar texture every unit frame
---shares.
---@class UFLook
---@field settings table the group's declared tree
local Look = {}
UF.Look = Look

---Returns the fill a Bar Texture name stands for: one of the client's atlases, or a file LibSharedMedia has.
---@param name string
---@return (string|number)? asset nil for a name nobody has
---@return boolean isAtlas
function Look:BarTexture(name)
	local atlas = ATLASES[name]

	return atlas or LSM:Fetch(LSM.MediaType.STATUSBAR, name, true), atlas ~= nil
end

---Has the fonts and the bars follow the group: after a write, and when all settings were resolved again.
---@param setting AUISetting? the setting written; nil when all were resolved
local function Follow(setting)
	local db, settings = AUI.db.unitframes, Look.settings

	-- A name nobody has gives nothing here, which is the shipped font and the flat fill. The default font is the shipped
	-- file itself, whichever addon holds its name.
	if setting ~= settings.texture then
		local font = db.font ~= settings.font.default and LSM:Fetch(LSM.MediaType.FONT, db.font, true) or nil

		AUI.Fonts:Set(font, FLAGS[db.outline], SLUG[db.outline])
		UF.Texts:Refont()
	end

	if not setting or setting == settings.texture then
		UF.HealthBar:SetTexture((Look:BarTexture(db.texture)))
	end
end

Look.settings = AUI.Store:Declare("unitframes", {
	font = {
		kind = "string",
		default = "Expressway",
		label = L["Font"],
		list = function()
			return LSM:List(LSM.MediaType.FONT)
		end,
		face = function(name)
			return LSM:Fetch(LSM.MediaType.FONT, name)
		end,
	},
	outline = {
		kind = "choice",
		default = "SLUG_OUTLINE",
		values = { "NONE", "OUTLINE", "THICK", "SLUG", "SLUG_OUTLINE", "SLUG_THICK" },
		names = {
			NONE = NONE,
			OUTLINE = L["Outline"],
			THICK = L["Thick Outline"],
			SLUG = L["Slug"],
			SLUG_OUTLINE = L["Slug Outline"],
			SLUG_THICK = L["Slug Thick Outline"],
		},
		label = L["Outline"],
		tip = L["None and Slug keep each text's designed outline; the others outline every text. Slug is sharper."],
	},
	texture = {
		kind = "string",
		default = "Solid",
		label = L["Bar Texture"],
		sample = function(name)
			return Look:BarTexture(name)
		end,
		-- LibSharedMedia's textures and the client's own, by name.
		list = function()
			local names = {}

			for index, name in ipairs(LSM:List(LSM.MediaType.STATUSBAR)) do
				names[index] = name
			end

			for name in pairs(ATLASES) do
				names[#names + 1] = name
			end

			table.sort(names)

			return names
		end,
	},
}, Follow)

-- The group's sections of the General page, which is in test mode for every unit frame while it is open.
local rows, test = AUI.General.rows, AUI.General.test

rows[#rows + 1] = { header = LOCALE_TEXT_LABEL }
rows[#rows + 1] = Look.settings.font
rows[#rows + 1] = Look.settings.outline
rows[#rows + 1] = { header = HUD_EDIT_MODE_SETTING_ENCOUNTER_EVENTS_TYPE_BARS }
rows[#rows + 1] = Look.settings.texture

for _, id in ipairs({ "player", "target", "targettarget", "focus", "pet", "boss" }) do
	test[#test + 1] = id
end
