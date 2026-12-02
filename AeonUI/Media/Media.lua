local AUI = select(2, ...)

local LSM = LibStub("LibSharedMedia-3.0")

local MEDIA = "Interface\\AddOns\\AeonUI\\Media\\"
-- The flat look every AeonUI bar uses: a plain bar texture recolored to solid white, then tinted.
local FLAT_BASE = "Interface\\TargetingFrame\\UI-StatusBar"
-- The client's role icons, the DEFAULT role style.
local ROLE_ATLASES = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }

---@param folder string the style's folder under Media/Textures/Roles
---@param extension string
---@return table<string, string> files the style's icon for each role
local function RoleFiles(folder, extension)
	local base = MEDIA .. "Textures\\Roles\\" .. folder .. "\\"

	return {
		TANK = base .. "Tank." .. extension,
		HEALER = base .. "Healer." .. extension,
		DAMAGER = base .. "DPS." .. extension,
	}
end

---Fonts, textures and sounds through LibSharedMedia, with the client's fonts as the fallback, and the role icon
---styles.
---@class AUIMedia
---@field FLAT string the texture choice meaning AeonUI's flat fill
---@field STRIPED string LibSharedMedia's name for AeonUI's thin stripes
---@field SHIELD string LibSharedMedia's name for Blizzard's shield fill
---@field TOOLTIP_BAR string LibSharedMedia's name for the fill of Blizzard's tooltip health bar
---@field BAR_ATLAS string LibSharedMedia's media type for bar atlases, which texture pickers list beside bar textures
---@field shared table<string, table<string, string>> the files AeonUI registers with LibSharedMedia, by media type,
---then by name
---@field ROLE_STYLES string[] the role icon styles, in the order a setting lists them; DEFAULT is the client's
---@field roles table<string, table<string, string>> each role icon style's files but DEFAULT's, by role
---@field sidebar table<string, string> the settings sidebar's page icons, white line glyphs, by page id
local Media = {
	FLAT = "flat",
	STRIPED = "AeonUI Thin Stripes",
	SHIELD = "Blizzard Shield",
	TOOLTIP_BAR = "Blizzard Tooltip",
	BAR_ATLAS = "statusbar_atlas",
	shared = {
		[LSM.MediaType.BORDER] = {
			["border thick 1 s16 o0"] = MEDIA .. "Borders\\BorderThick1S16O0.tga",
			["border thick 1 s16 o4"] = MEDIA .. "Borders\\BorderThick1S16O4.tga",
			["border thick 2 s16 o4"] = MEDIA .. "Borders\\BorderThick2S16O4.tga",
			["border thick 3 s16 o4"] = MEDIA .. "Borders\\BorderThick3S16O4.tga",
			["border thick 4 s16 o4"] = MEDIA .. "Borders\\BorderThick4S16O4.tga",
			["border thin 1 s16 o0"] = MEDIA .. "Borders\\BorderThin1S16O0.tga",
			["border thin 1 s16 o8"] = MEDIA .. "Borders\\BorderThin1S16O8.tga",
		},
		[LSM.MediaType.FONT] = {
			["Albertus Nova Bold"] = MEDIA .. "Fonts\\AlbertusNovaBold.ttf",
			["Avant Garde Gothic ITC"] = MEDIA .. "Fonts\\AvantGardeGothicITC.ttf",
			["Exo2 Bold"] = MEDIA .. "Fonts\\Exo2Bold.ttf",
			["Expressway"] = MEDIA .. "Fonts\\Expressway.ttf",
			["Figtree Bold"] = MEDIA .. "Fonts\\FigtreeBold.ttf",
			["Fira Sans Condensed Medium"] = MEDIA .. "Fonts\\FiraSansCondensedMedium.ttf",
			["Gilroy Bold"] = MEDIA .. "Fonts\\GilroyBold.ttf",
			["Gotham Narrow Ultra"] = MEDIA .. "Fonts\\GothamNarrowUltra.ttf",
			["Instrument Serif Regular"] = MEDIA .. "Fonts\\InstrumentSerifRegular.ttf",
			["ITC Avant Garde Pro Md"] = MEDIA .. "Fonts\\ITCAvantGardeProMd.ttf",
			["Lato Bold"] = MEDIA .. "Fonts\\LatoBold.ttf",
			["Roboto Condensed Black"] = MEDIA .. "Fonts\\RobotoCondensedBlack.ttf",
			["Roboto Condensed Bold"] = MEDIA .. "Fonts\\RobotoCondensedBold.ttf",
			["TeX Gyre Adventor Bold"] = MEDIA .. "Fonts\\TexGyreAdventorBold.otf",
		},
		[LSM.MediaType.SOUND] = {
			["Sylvanas Bloodlust"] = MEDIA .. "Sounds\\SylvanasBloodlust.ogg",
			["Whisper FX"] = MEDIA .. "Sounds\\WhisperFX.ogg",
		},
		[LSM.MediaType.STATUSBAR] = {
			["AeonUI Thin Stripes"] = MEDIA .. "Statusbars\\ThinStripes.png",
			["Blizzard Shield"] = "Interface\\RaidFrame\\Shield-Fill",
			["Blizzard Tooltip"] = "Interface\\TargetingFrame\\UI-TargetingFrame-BarFill",
			["Absorblutely"] = MEDIA .. "Statusbars\\Absorblutely.tga",
			["Aeon"] = MEDIA .. "Statusbars\\Aeon.tga",
			["Aeon Alt"] = MEDIA .. "Statusbars\\AeonAlt.png",
			["Aeon Flat"] = MEDIA .. "Statusbars\\AeonFlat.tga",
			["Aeon Gradient"] = MEDIA .. "Statusbars\\AeonGradient.tga",
			["Aeon Light"] = MEDIA .. "Statusbars\\AeonLight.tga",
			["Aeon Shadow"] = MEDIA .. "Statusbars\\AeonShadow.tga",
			["Aeon Shadow Dark"] = MEDIA .. "Statusbars\\AeonShadowDark.tga",
			["Aeon Smooth"] = MEDIA .. "Statusbars\\AeonSmooth.tga",
			["Aeon Thin"] = MEDIA .. "Statusbars\\AeonThin.tga",
			["Atrocity"] = MEDIA .. "Statusbars\\Atrocity.tga",
			["Blizzard Gradient"] = MEDIA .. "Statusbars\\BlizzardGradient.tga",
			["Eltreum Norm"] = MEDIA .. "Statusbars\\EltreumNorm.tga",
			["GW2"] = MEDIA .. "Statusbars\\GW2.tga",
			["Kait"] = MEDIA .. "Statusbars\\Kait.tga",
			["Toxi Half"] = MEDIA .. "Statusbars\\ToxiHalf.tga",
		},
	},
	logo = MEDIA .. "Textures\\Logo.png",
	ROLE_STYLES = { "DEFAULT", "BLIZZARD", "COLOR", "ELVUI", "SQUARE", "WHITE" },
	roles = {
		BLIZZARD = RoleFiles("Blizzard", "tga"),
		COLOR = RoleFiles("Color", "tga"),
		ELVUI = RoleFiles("ElvUI", "tga"),
		SQUARE = RoleFiles("Square", "png"),
		WHITE = RoleFiles("White", "png"),
	},
	sidebar = {
		allFrames = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarAllFrames.tga",
		unitPlayer = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarUnitPlayer.tga",
		unitTarget = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarUnitTarget.tga",
		unitTargetTarget = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarUnitTargetTarget.tga",
		playerResources = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarPlayerResources.tga",
		general = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarGeneral.tga",
		castBar = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarCastBar.tga",
		minimap = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarMinimap.tga",
		worldMap = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarWorldMap.tga",
		tooltipGeneral = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarTooltipGeneral.tga",
		tooltipUnits = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarTooltipUnits.tga",
		tooltipItems = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarTooltipItems.tga",
		automation = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarAutomation.tga",
		deleteCheapestItem = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarDeleteCheapestItem.tga",
		merchantWindow = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarMerchantWindow.tga",
		hiddenSettings = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarHiddenSettings.tga",
		macros = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarMacros.tga",
		playerMenu = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarPlayerMenu.tga",
		input = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarInput.tga",
		alerts = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarAlerts.tga",
		interface = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarInterface.tga",
		screenText = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarScreenText.tga",
		cursor = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarCursor.tga",
		notifications = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarNotifications.tga",
		movementAlert = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarMovementAlert.tga",
		travelersLog = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarTravelersLog.tga",
		raidMarkers = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarRaidMarkers.tga",
		profiles = "Interface\\AddOns\\AeonUI\\Media\\Textures\\SidebarProfiles.tga",
	},
}
AUI.Media = Media

-- `SetFont` flags for each outline choice; the Slug choices use the client's Slug text renderer.
local OUTLINE_FLAGS = {
	NONE = "",
	OUTLINE = "OUTLINE",
	THICKOUTLINE = "THICKOUTLINE",
	SLUG = "SLUG",
	SLUG_OUTLINE = "SLUG, OUTLINE",
	SLUG_THICKOUTLINE = "SLUG, THICKOUTLINE",
}

for kind, files in pairs(Media.shared) do
	for name, file in pairs(files) do
		LSM:Register(kind, name, file)
	end
end

---@param token string a power token such as "COMBO_POINTS"
---@return string words "Combo Points"
local function TokenWords(token)
	local words = {}

	for word in token:gmatch("[^_]+") do
		words[#words + 1] = word:sub(1, 1):upper() .. word:sub(2):lower()
	end

	return table.concat(words, " ")
end

---Blizzard's power bar art as LibSharedMedia bar atlases, under the names WeakAuras' forks give them: a power's own
---atlas as "Blizzard <Power>", else the player frame's portrait-off bar as "Blizzard <element>". An atlas the client
---lacks is left out.
---@param colors table? `PowerBarColor`
---@return table<string, string> atlases by name
function Media:PowerBarAtlases(colors)
	local atlases = {}

	for power, entry in pairs(type(colors) == "table" and colors or {}) do
		local info = type(entry) == "table" and entry or {}
		local name, atlas

		if type(power) == "string" and type(info.atlas) == "string" then
			name, atlas = "Blizzard " .. TokenWords(power), info.atlas
		elseif type(info.atlasElementName) == "string" then
			name = "Blizzard " .. info.atlasElementName
			atlas = "UI-HUD-UnitFrame-Player-PortraitOff-Bar-" .. info.atlasElementName
		end

		if name and C_Texture.GetAtlasInfo(atlas) then
			atlases[name] = atlas
		end
	end

	return atlases
end

for name, atlas in pairs(Media:PowerBarAtlases(PowerBarColor)) do
	LSM:Register(Media.BAR_ATLAS, name, atlas)
end

---@param name string a LibSharedMedia font name
---@return string path the font, or the client's standard font when the name is not registered for this locale
function Media:Font(name)
	return LSM:Fetch(LSM.MediaType.FONT, name, true) or STANDARD_TEXT_FONT
end

---@param style string a `ROLE_STYLES` choice; an unknown one is DEFAULT
---@param role string "TANK", "HEALER" or "DAMAGER"
---@param size number the icon's width and height
---@return string? markup the role's icon in that style as text markup, or nil for any other role
function Media:RoleMarkup(style, role, size)
	local files = self.roles[style]
	local file = files and files[role]

	if file then
		return ("|T%s:%d:%d|t"):format(file, size, size)
	end

	local atlas = ROLE_ATLASES[role]

	return atlas and CreateAtlasMarkup(atlas, size, size) or nil
end

---@param outline string a schema outline choice
---@return string flags `SetFont` flags
function Media:FontFlags(outline)
	return OUTLINE_FLAGS[outline] or ""
end

---@return string[] names LibSharedMedia's borders, sorted, without its empty "None"
function Media:BorderNames()
	local names = {}

	for _, name in ipairs(LSM:List(LSM.MediaType.BORDER)) do
		if name ~= "None" then
			names[#names + 1] = name
		end
	end

	return names
end

---@param name string
---@return string? file the LibSharedMedia border by that name, or nil when none is registered
function Media:BorderFile(name)
	return LSM:Fetch(LSM.MediaType.BORDER, name, true)
end

---Gives a status bar a texture choice: AeonUI's flat fill, a LibSharedMedia bar texture or a bar atlas.
---@param bar StatusBar
---@param choice string `Media.FLAT`, or a LibSharedMedia bar texture or bar atlas name; an unknown name falls back to
---flat
---@return boolean atlas the choice is an atlas, which carries its own color
function Media:SetBarTexture(bar, choice)
	local path = choice ~= self.FLAT and LSM:Fetch(LSM.MediaType.STATUSBAR, choice, true)

	if path then
		bar:SetStatusBarTexture(path)

		return false
	end

	local atlas = choice ~= self.FLAT and LSM:Fetch(self.BAR_ATLAS, choice, true)

	if atlas then
		bar:SetStatusBarTexture(atlas)

		return true
	end

	bar:SetStatusBarTexture(FLAT_BASE)
	bar:GetStatusBarTexture():SetColorTexture(1, 1, 1, 1)

	return false
end
