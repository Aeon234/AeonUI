if GetLocale() ~= "frFR" then
	return
end

local L = select(2, ...).L

-- Window, page and key binding (Encounter Journal)
L["Encounter Journal"] = "Codex des donjons"
L["Enable Encounter Journal"] = "Activer le codex des donjons"
L["Or type /aui journal."] = "Ou tapez /aui journal."

-- Chat (Encounter Journal)
L["The Encounter Journal is off. Turn it on in AeonUI's settings."] = "Le codex des donjons est désactivé. Activez-le dans les paramètres d'AeonUI."
