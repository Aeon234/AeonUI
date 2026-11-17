if GetLocale() ~= "itIT" then
	return
end

local L = select(2, ...).L

-- Window, page and key binding (Encounter Journal)
L["Encounter Journal"] = "Diario delle spedizioni"
L["Enable Encounter Journal"] = "Attiva il diario delle spedizioni"
L["Or type /aui journal."] = "Oppure digita /aui journal."

-- Chat (Encounter Journal)
L["The Encounter Journal is off. Turn it on in AeonUI's settings."] = "Il diario delle spedizioni è disattivato. Attivalo nelle impostazioni di AeonUI."
