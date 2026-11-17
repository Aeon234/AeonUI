local AUI = select(2, ...)

---@class AUILocale : table<string, string>
local L = setmetatable({}, { __index = AUI.L })
AUI.L = L

-- Window, page and key binding (Encounter Journal)
L["Encounter Journal"] = "Encounter Journal"
L["Enable Encounter Journal"] = "Enable Encounter Journal"
L["Or type /aui journal."] = "Or type /aui journal."

-- Chat (Encounter Journal)
L["The Encounter Journal is off. Turn it on in AeonUI's settings."] =
	"The Encounter Journal is off. Turn it on in AeonUI's settings."
