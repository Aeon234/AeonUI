if GetLocale() ~= "esES" then
	return
end

local L = select(2, ...).L

-- Window, page and key binding (Encounter Journal)
L["Encounter Journal"] = "Diario de mazmorras"
L["Enable Encounter Journal"] = "Activar diario de mazmorras"
L["Or type /aui journal."] = "O escribe /aui journal."

-- Chat (Encounter Journal)
L["The Encounter Journal is off. Turn it on in AeonUI's settings."] = "El diario de mazmorras está desactivado. Actívalo en la configuración de AeonUI."
