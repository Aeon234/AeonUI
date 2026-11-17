if GetLocale() ~= "ptBR" then
	return
end

local L = select(2, ...).L

-- Window, page and key binding (Encounter Journal)
L["Encounter Journal"] = "Diário de Masmorras"
L["Enable Encounter Journal"] = "Ativar Diário de Masmorras"
L["Or type /aui journal."] = "Ou digite /aui journal."

-- Chat (Encounter Journal)
L["The Encounter Journal is off. Turn it on in AeonUI's settings."] = "O Diário de Masmorras está desativado. Ative-o nas configurações do AeonUI."
