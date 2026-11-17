if GetLocale() ~= "esMX" then
	return
end

local L = select(2, ...).L

-- Window, page and key binding (Encounter Journal)
L["Encounter Journal"] = "Diario de calabozos"
L["Enable Encounter Journal"] = "Activar diario de calabozos"
L["Or type /aui journal."] = "O escribe /aui journal."

-- Chat (Encounter Journal)
L["The Encounter Journal is off. Turn it on in AeonUI's settings."] = "El diario de calabozos está desactivado. Actívalo en la configuración de AeonUI."
