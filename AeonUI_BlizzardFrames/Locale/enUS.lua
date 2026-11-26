local AUI = select(2, ...)

---@class AUILocale : table<string, string>
local L = setmetatable({}, { __index = AUI.L })
AUI.L = L

-- Player Frame page (Settings)
L["Blizzard Player Frame"] = "Blizzard Player Frame"
L["Center Name"] = "Center Name"
L["Custom Font"] = "Custom Font"
L["Class-Colored Health"] = "Class-Colored Health"
L["Hide Resource"] = "Hide Resource"
L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."] = "Health fills the power bar's row; a druid's mana keeps its own row in an animal form."
L["Text Position"] = "Text Position"
L["Top"] = "Top"
L["Middle"] = "Middle"
L["Bottom"] = "Bottom"
L["Power Text"] = "Power Text"
