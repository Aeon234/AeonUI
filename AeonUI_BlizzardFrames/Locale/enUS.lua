local AUI = select(2, ...)

---@class AUILocale : table<string, string>
local L = setmetatable({}, { __index = AUI.L })
AUI.L = L

-- Player Frame page (Settings)
L["Player Frame"] = "Player Frame"
L["Center Name"] = "Center Name"
L["Custom Font"] = "Custom Font"
L["Health Text"] = "Health Text"
L["Power Text"] = "Power Text"
