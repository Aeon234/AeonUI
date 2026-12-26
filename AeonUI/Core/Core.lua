---@type string
local addonName = ...

---@class AUI
---@field version string
---@field brand string the addon name in blue and parchment, as an escape-coded string
---@field blue number[] the brand blue, #00A3E3, as `{ r, g, b }`
---@field isRetail boolean
---@field isForever boolean
---@field L AUILocale
---@field Events AUIEvents
---@field Combat AUICombat
---@field Features AUIFeatures
---@field Schema AUISchema
---@field Store AUIStore
---@field Codec AUICodec
---@field Specs AUISpecs? a profile per specialization; nil where its file does not load, which is on Forever
---@field Scale AUIScale
---@field Media AUIMedia
---@field Fonts AUIFonts
---@field Controls AUIControls
---@field Fade AUIFade
---@field Pages AUIPages
---@field Test AUITest
---@field Launcher AUILauncher
---@field GameMenu AUIGameMenu
---@field Options AUIOptionsWindow? the settings window, set when `AeonUI_Options` has loaded
---@field EditMode AUIEditMode
---@field Geometry AUIGeometry
---@field Grid AUIGrid
---@field AnchorMark AUIAnchorMark
---@field Popup AUIPopup
---@field MoverMixin AUIMover
---@field Toolbar AUIToolbar
---@field db table<string, table> the resolved settings of every declared group, by group id
---@field Dev AUIDev? development self-tests, present only in an unpackaged copy
local AUI = select(2, ...)

AeonUI = AUI

local L = AUI.L

AUI.version = C_AddOns.GetAddOnMetadata(addonName, "Version") or "dev"

-- An unpackaged copy still carries the packager's placeholder.
if AUI.version:find("@", 1, true) then
	AUI.version = "dev"
end

AUI.brand = "|cff00a3e3Aeon|r|cfff2e6c8UI|r"
AUI.blue = { 0, 163 / 255, 227 / 255 }

-- WOW_PROJECT_CAMELOT is nil on Retail, where the project ID is a number, so the second test is false there.
AUI.isRetail = WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
AUI.isForever = WOW_PROJECT_ID == WOW_PROJECT_CAMELOT

local PREFIX = AUI.brand .. ": "

---@param message string a format string
---@param ... any
function AUI:Print(message, ...)
	print(PREFIX .. message:format(...))
end

---Returns `value` unless it is a secret value, in which case returns `fallback`.
---@generic T
---@param value T
---@param fallback T?
---@return T? value the value itself when it can be read, otherwise the fallback
function AUI:Readable(value, fallback)
	if issecretvalue(value) then
		return fallback
	end

	return value
end

SLASH_AEONUI1 = "/aui"

SlashCmdList.AEONUI = function(message)
	local command, rest = message:match("^(%S*)%s*(.*)$")

	if command:lower() == "dev" and AUI.Dev then
		AUI.Dev:Command(rest)

		return
	elseif command:lower() == "edit" and AUI.Store.root then
		AUI.EditMode:Toggle()

		return
	elseif command == "" and AUI.Store.root then
		AUI.Launcher:Toggle()

		return
	end

	local client = AUI.isRetail and L["Retail"] or AUI.isForever and L["Forever"] or UNKNOWN

	AUI:Print(L["Version %s on %s."], AUI.version, client)
end

SLASH_AEONUIRELOAD1 = "/rl"

SlashCmdList.AEONUIRELOAD = ReloadUI

SLASH_AEONUICD1 = "/cd"

-- The client's countdown does nothing with a bare /cd, so that alone toggles the Cooldown Manager. Anything typed
-- after it goes to the countdown's own handler, untouched.
SlashCmdList.AEONUICD = function(message)
	local handler = message == "" and SlashCmdList.COOLDOWNMANAGER or SlashCmdList.COUNTDOWN

	-- The client registers each of the two only in the game modes that have it.
	if handler then
		handler(message)
	end
end
