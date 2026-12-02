local AUI = select(2, ...)

---@class AUILocale : table<string, string>
local L = setmetatable({}, { __index = AUI.L })
AUI.L = L

-- Player Frame page (Settings)
L["Blizzard Player Frame"] = "Blizzard Player Frame"
L["Center Name"] = "Center Name"
L["Class-Colored Health"] = "Class-Colored Health"
L["Hide Resource"] = "Hide Resource"
L["Blizzard Health"] = "Blizzard Health"
L["Blizzard Power"] = "Blizzard Power"
L["Health fills the power bar's row; a druid's mana keeps its own row in an animal form."] = "Health fills the power bar's row; a druid's mana keeps its own row in an animal form."
L["Position"] = "Position"
L["Top"] = "Top"
L["Middle"] = "Middle"
L["Bottom"] = "Bottom"
L["Text Inset"] = "Text Inset"
L["Moves the left and right texts in from the bar's ends."] = "Moves the left and right texts in from the bar's ends."
L["Spell Tray"] = "Spell Tray"
L["Show Spell Tray"] = "Show Spell Tray"
L["Slots"] = "Slots"
L["Your racial and best consumables under the frame, with their cooldowns."] = "Your racial and best consumables under the frame, with their cooldowns."
L["Racial"] = "Racial"
L["Healthstone"] = "Healthstone"
L["Healing Potion"] = "Healing Potion"
L["Mana Potion"] = "Mana Potion"
L["Bandage"] = "Bandage"
L["Ammo Gauge"] = "Ammo Gauge"
L["Show Ammo Gauge"] = "Show Ammo Gauge"
L["Shows your equipped ammo and how much is left on the player portrait."] = "Shows your equipped ammo and how much is left on the player portrait."

-- Ammo gauge tooltip (PlayerFrame/Ammo.lua)
L["%s left"] = "%s left"
L["%s throws left"] = "%s throws left"
L["This ammo doesn't fit your weapon."] = "This ammo doesn't fit your weapon."
