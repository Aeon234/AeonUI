if GetLocale() ~= "deDE" then
	return
end

local L = select(2, ...).L

-- Window, page and key binding (Encounter Journal)
L["Encounter Journal"] = "Dungeonkompendium"
L["Enable Encounter Journal"] = "Dungeonkompendium aktivieren"
L["Or type /aui journal."] = "Oder gib /aui journal ein."

-- Chat (Encounter Journal)
L["The Encounter Journal is off. Turn it on in AeonUI's settings."] = "Das Dungeonkompendium ist aus. Schalte es in den Einstellungen von AeonUI ein."
